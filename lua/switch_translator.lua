-- lua/switch_translator.lua —— 调度中枢
-- ══════════════════════════════════════════════════════════
-- 【30秒入口】
-- 管道：input → should_enable? → get_translator → query → candidate_filter → yield
--        ↑option ↑min_len ↑filter      ↑schema隔离        ↑max_cands
-- 三条硬约束：
--   ① 对C++组件只有"调用/不调用"二元权限，一切防护在query之前
--   ② 候选坐标必须用seg全局绝对偏移，严格限制在[seg._start, seg._end]
--   ③ 双方案共享调度，源级filter分流
-- 开关：char / word / yin / sentence / english_word
-- 阅读路径：
--   改开关/上限/优先级   → ① sources
--   改调度顺序/输入预检  → ② lua_translator
--   加新源/换实现        → ① 模板 + ③ get_translator
--   排障/回归            → 待办 + ④ 历史
--   整体理解             → 本入口
-- ══════════════════════════════════════════════════════════

-- 【设计决策记录】（已内化，可略读；改契约前必读）
-- 需求：候选栏失控——虎单虎词音码英文混排、无开关、排位随词典权重漂移；
--       截留式过滤以卡顿告终（switch_filter 2.1史）
-- 外部条件（不可更改）：
--   1. 引擎注册表原生翻译器不受开关控制；Lua只能控制自己Component.Translator创建的组件
--   2. filter在候选合并之后运作：滤掉高排位候选会迫使管道挖穿C++深回溯，且无法中断
--   3. 候选流惰性：不被拉取的候选不会生成——"不调用"是唯一免费的关闭方式
--   4. Candidate坐标是composition全串绝对偏移
--   5. prism分轨决定编码规则，方案切换牵动prism归属
-- 设计决策：
--   1. 控制性生产替代控制性截留：候选的"生"受控，而非产出后"死"受控
--   2. 调度中枢收编：四源统一由本文件动态创建、开关联动、限数排序
--   3. 有界查询+输入预检：对C++组件只有调用/不调用二元权限
--   4. 坐标契约：重制候选=整段输出（seg全局坐标）
--   5. 方案分流在源级filter完成，双方案共享一套调度逻辑
-- 被否决：filter截留（卡顿）/ filter层quality降权（合并后排序已定，无效）
-- 边界：引擎注册表裸通道与上游lua全家不在本调度范围，由switch_filter（comment清洗+单码completion隐藏）等外部手段补充

-- [[ 注释方法论 ]] 保留记录用于统一后续注释风格
-- 分别从目的、手段、技术支撑的角度剖析整个lua，”目的“是我的设计及其延伸，是非技术性的，”手段“是ai的具体实现，是不一定非要这么做的，”bug“则是具体手段的缺陷，”技术/技术支撑“则是手段的根基，一般是非结构性的，逻辑无关的，一般只和rime的”接口/底层“有关
-- 手段是目的的实现，但在实现过程中的也可能延伸出次一级目的和手段，这种次级目的可能会随该上级手段的改变而消失。
-- 手段是有目的的行为，
-- 该解释架构最大的障碍是出于对接外部的需求，设计的参数、排序、补丁等，仅从代码内部可能难以解释，称之为外部目的
-- ”bug“是具体手段的缺陷，但它在出现之后在暂时没被根治的情况下可能以”外部目的“的形式回归，也就是补丁
-- 所以除概括性的总目的外，目的分为3种，目的、次级目的、外部目的。同一行为的目的一般只分类为其中一种，同时拥有多目的的行为极少，次要/附带意图仅选择性谨慎补充
-- 
--   首先此lua总的目的是做一个开关系统，总的技术支撑是Rime 的 Lua 扩展机制允许编写  translator  脚本，可以调用  Component.Translator  动态创建子翻译器实例，并通过  yield(Candidate(...))  输出候选词。，所以总的手段就是在此基础上，使用 Lua 翻译器替代无法用代码控制的普通翻译器，在 Lua 层面统一调度多个子翻译器，按条件决定是否查询、过滤候选、排序输出。（举例一种在另一种技术支撑下的另一种开关实现手段，使用过滤器在普通翻译器候选词中通过特征分类截留特定条件的候选词，即控制性截留而非现在的控制性生产，因为截留这种手段存在未能解决的重大缺陷所以抛弃了它，控制生产这种手段当然也遇到了bug但暂未排除可以根治的可能）
--   （已完成）ai协助我完成注释设想，即填充目的、手段、技术支撑这3种注释，并规范现有非标准格式即未标注为目的、手段、技术支撑等类型的注释。上述诸如目的的多种细分类型，如次级目的、外部目的（包括补丁）也视为已规范，一般是我手动细分，ai新增时只分类为目的即可，上述没有提到的视为不规范
--   无需注释的情况：1不言自明的目的、手段或技术2主要需要注释与rime相关的技术支撑，其它如lua等语言问题的底层技术支撑无需解释3已经标注了且只标注了目的、手段、技术支撑中的其中一两种，此时视为其它项不言自明，无需补充4bug已在最后总结，无需在文中赘述
-- 以上文本无需修改，需要保留

-- ═══ 0. 基础手段 ═══
-- 手段：缓存全局函数为局部变量（纯lua性能，略）
local ipairs = ipairs
local utf8_len = utf8.len
local yield = yield
local Candidate = Candidate
local Component = Component

-- 手段：以schema_id@name为键缓存翻译器实例，避免重复实例化
local translator_cache = {}

-- 技术支撑：Lua编译期绑定词法作用域，②区主入口体内引用的③区执行器
-- 必须先声明（否则落入全局查找，运行时nil）——新增函数时同守此纪律
local lua_translator
local should_enable_source
local get_translator
local create_candidate

-- ═══ ① 目的声明区：sources = 调度目的的清单 ═══
-- 目的：将调度契约（四个子目的）声明为数据；字段是子目的的执行参数
-- 技术支撑：table_translator查码表确定性输出；script_translator带grammar
-- 组句；Component.Translator(env.engine,"",节名)按yaml对应节动态实例化
-- 字段模板：[目的] 为什么 / [契约] 可验证的不变量 / [手段] 实现方式 / [外部] 补丁或外部约束
local sources = {
    {
        -- 子目的①：虎单/虎词置顶
        -- [目的] 短码区确定性直查（分治哲学）；单字与词须可独立开关
        -- [契约] char开单字·word开多字词·quality=300-i置顶·上限5·min_len=0
        -- [手段] table_translator + candidate_filter按utf8_len分流
        name = "char_word",
        option = nil,
        type = "table_translator",
        tag = "",
        max_candidates = 5,
        priority = 300,
        min_input_length = 0,
        candidate_filter = function(cand, env)
            local char_len = utf8_len(cand.text)
            local context = env.engine.context
            if context:get_option("char") and char_len == 1 then return true end
            if context:get_option("word") and char_len > 1 then return true end
            return false
        end,
        candidate_config = { fallback = { type = "table", start = 0, dynamic_end = true } },
        use_native_type = true
    },
    {
        -- 子目的②：音码垫底
        -- [目的] 拼音混输要给但绝不抢虎码排位
        -- [契约] yin开音码·quality=-1垫底·wanxiang_pro下禁用·上限20
        -- [手段] script_translator + 源级filter排除wanxiang_pro
        -- [外部] wanxiang_pro自有通道，避免冲突
        name = "yin_engine",
        option = "yin",
        type = "script_translator",
        tag = "",
        max_candidates = 20,
        priority = -1,
        min_input_length = 0,
        filter = function(schema_id, input_len)
            return schema_id ~= "wanxiang_pro"
        end,
        candidate_config = { fallback = { type = "pinyin", start = 0, dynamic_end = true } },
        use_native_type = true
    },
    {
        -- 子目的③：虎句组句
        -- [目的] 长码区概率组句（≥8码=短码/长码分治边界），受sentence开关
        -- [契约] sentence开组句·虎码方案只留completion/sentence类型·
        --        上限50（wanxiang_pro+yin时1）·min_len=4·非纯字母输入预检拦截
        -- [手段] script_translator + check_input预检 + candidate_filter类型筛选
        -- [外部·补丁] 规避非wanxiang_pro下特殊字符诱发的卡死（问题A，根治悬置）
        name = "sentence",
        option = "sentence",
        type = "script_translator",
        tag = "",
        max_candidates = function(schema_id, env)
            if not env then return 10 end
            local context = env.engine.context
            local yin_enabled = context:get_option("yin")
            return (schema_id == "wanxiang_pro" and yin_enabled) and 1 or 50
        end,
        priority = 50,
        min_input_length = 4,
        check_input = function(input, schema_id)
            if schema_id == "wanxiang_pro" then return true end
            return string.match(input, "^[a-z]+$") ~= nil
        end,
        filter = function(schema_id, input_len)
            return schema_id == "wanxiang_pro" or input_len >= 8
        end,
        candidate_filter = function(cand, env)
            local schema_id = env.engine.schema.schema_id
            if schema_id ~= "wanxiang_pro" then
                return cand.type == "completion" or cand.type == "sentence"
            end
            return true
        end,
        candidate_config = {
            wanxiang_pro = { type = "sentence", start = 0, dynamic_end = true },
            fallback = { type = "sentence", start = 0, dynamic_end = true }
        },
        use_native_type = true
    },
    {
        -- 子目的④：英文置顶
        -- [目的] 英文词与虎码并列高排位展示
        -- [契约] english_word开英文·quality=300-i·wanxiang_pro下禁用·上限100
        -- [手段] table_translator + 源级filter排除wanxiang_pro
        -- [外部] wanxiang_pro自有通道
        name = "wx_english",
        option = "english_word",
        type = "table_translator",
        tag = "",
        max_candidates = 100,
        priority = 300,
        min_input_length = 0,
        filter = function(schema_id, input_len)
            return schema_id ~= "wanxiang_pro"
        end,
        candidate_config = { fallback = { type = "table", start = 0, dynamic_end = true } },
        use_native_type = true
    },
}

-- ═══ ② 手段·调度入口（控制力执行点）═══
-- [目的] 遍历子翻译器，按条件启用并收集候选——控制性生产的执行循环
-- [契约] 对每个启用源：预检→should_enable→query→过滤→限数→yield
--        对C++组件只有调用/不调用；一切防护在query之前
function lua_translator(input, seg, env)
    if input == "" then return end

    local context = env.engine.context
    local schema_id = env.engine.schema.schema_id
    local full_input_len = #context.input

    for _, source in ipairs(sources) do
        local input_ok = true
        if source.check_input then
            input_ok = source.check_input(input, schema_id)
        end

        if input_ok and should_enable_source(source, context, schema_id, full_input_len) then
            local translator = get_translator(env, source)
            local translation = translator and translator:query(input, seg)

            if translation then
                local count = 0
                local filter = source.candidate_filter
                local max_cands = type(source.max_candidates) == "function"
                                  and source.max_candidates(schema_id, env)
                                  or source.max_candidates

                for cand in translation:iter() do
                    if not filter or filter(cand, env) then
                        count = count + 1
                        yield(create_candidate(env, source, cand, count, seg))
                        if count >= max_cands then break end
                    end
                end
            end
        end
    end
end

-- ═══ ③ 手段·执行器（纯工具层：可替换，无倾向）═══

-- [目的] 判断子翻译器在当前上下文是否启用
-- [契约] option开 && full_input_len≥min_len && filter(schema_id, input_len)
-- [手段] 短路检查：option → min_len → filter
function should_enable_source(source, context, schema_id, full_input_len)
    if source.option and not context:get_option(source.option) then return false end
    if full_input_len < (source.min_input_length or 0) then return false end
    if source.filter and not source.filter(schema_id, full_input_len) then return false end
    return true
end

-- [目的] 获取/创建子翻译器实例，按需加载+缓存复用
-- [契约] 缓存键=schema_id@name，隔离不同方案的prism配置（问题B）
-- [技术支撑] Component.Translator(env.engine,"",full_name)按当前engine状态创建
function get_translator(env, source)
    local schema_id = env.engine.schema.schema_id
    local name = source.name
    local cache_key = schema_id .. "@" .. name

    if not translator_cache[cache_key] then
        local full_name = (source.type or "script_translator") .. "@" .. name
        translator_cache[cache_key] = Component.Translator(env.engine, "", full_name)
    end
    return translator_cache[cache_key]
end

-- [目的] 子翻译器候选→统一Candidate，坐标契约=整段输出
-- [契约·核心] 坐标基于seg全局绝对偏移，严格限制在[seg._start, seg._end]；
--             quality=priority-index（同源内降序）
-- [技术支撑] Rime Candidate构造函数需全局绝对偏移
function create_candidate(env, source, cand, index, seg)
    local schema_id = env.engine.schema.schema_id
    local cfg = source.candidate_config[schema_id] or source.candidate_config.fallback

    local global_start = seg._start + (cfg.start or 0)
    local global_end

    if cfg.dynamic_end then
        global_end = seg._end
    else
        local relative_end = cfg.end_pos or 0
        global_end = seg._start + relative_end
    end

    -- [契约] 边界保护：候选坐标不超出[seg._start, seg._end]
    if global_start < seg._start then global_start = seg._start end
    if global_end > seg._end then global_end = seg._end end
    if global_end < global_start then global_end = global_start end

    local cand_type = source.use_native_type and cand.type or cfg.type
    local nc = Candidate(cand_type, global_start, global_end, cand.text, "")

    -- [契约] 同源内按自然顺序排列：quality = priority - index
    nc.quality = source.priority - index
    -- [契约] 注释=原注释(+源标签)；标签为空时不拼分隔空格，避免产出 " "
    local cm = cand.comment or ""
    if source.tag ~= "" then
        cm = (cm ~= "" and (cm .. " " .. source.tag)) or source.tag
    end
    nc.comment = cm

    return nc
end

-- ═══ 待办 ═══
-- 维护规则：sources>6→外置switch_sources.lua；历史>40行→外置docs/buglog.md；
--           30秒入口>12行→先收敛总策略再加功能
-- ID | 内容 | 类型 | 影响 | 验证方式 | 状态
-- T1 | char_word与wx_english同权重300，排位依赖源序 | 契约 | 可能不符"虎单虎词先于英文"预期 | 实测候选顺序 | open
-- T2 | quality=priority-index抹平grammar梯度 | 手段 | 组句排序可能不佳 | 打点cand.quality验证后改继承 | open

return lua_translator

-- ═══ ④ 仪式区：历史修复记录 ═══
-- 保留用于排障索引与避免重蹈覆辙；已根治项可跳，仍相关项排障时看
--
-- 问题A：无候选时卡死（补丁类，评分5，仍相关）
--   根因：script_translator处理长字符串且末尾有无候选字符(如/)时触发极耗时回溯
--   失败尝试：iter_count计数器（C++内部卡死，Lua未跑完循环）；修正seg._end边界（未阻止递归爆炸）
--   当前方案：check_input预检，非wanxiang_pro方案在输入特殊符号时不触发sentence
--   触发条件：非wanxiang_pro + 输入含非[a-z]
--   根治条件：script_translator内部回溯可中断后，本补丁可删
--
-- 问题B：切换方案后沿用旧prism配置，生成错误候选（已根治，评分9）
--   修复：schema_id@name缓存键隔离翻译器实例
--
-- 问题C：候选分段长度不正确，选字异常/永久循环（已根治为契约，评分9）

-- 问题D：create_candidate 的 comment/preedit 两个副作用（已根治，评分2）
--   D-1 comment 尾随空格：`cand.comment .. " " .. source.tag` 在 tag 为空且 comment 为空串时产出 " "，
--       下游 super_comment_preedit 按空白切分后忽略，无可见影响，但属脏数据。
--       修复：tag 为空时不拼接分隔空格。
--   D-2 preedit 透传：`nc.preedit = cand.preedit or nc.preedit` 实测为无效行——
--       插桩采集显示 char_word 候选 preedit 是 "am"/"jx" 这类码串、sentence 是 "amq ot jxy"，
--       但移除该行后 tiger 与 wanxiang_pro 两个方案的 preedit 显示完全一致（super_comment_preedit
--       依据 comment/context 重建 preedit，不读候选 preedit 字段）。
--       修复：删除该行，留勘误说明。
--   根因：Candidate起止坐标必须用Segment全局绝对偏移，不能用局部input长度
--   修复：统一基于seg._start/seg._end构造，严格限制不越界