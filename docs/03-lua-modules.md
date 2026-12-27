# 03 · Lua 模块与关键函数

本仓库 Lua 扩展位于 [`lua/`](https://github.com/zhhwux/wxzhh/tree/main/lua)，分析基线为 `v5.9.4`。按挂载类型分为：

| 类型 | 挂载写法 | 入口约定 |
|------|---------|---------|
| **processor** | `lua_processor@*name` | `function(key_event, env)` 或 `{init, func, fini}` |
| **translator** | `lua_translator@*name` | `function(input, seg, env)` |
| **filter** | `lua_filter@*name` | `function(input, env)` 或 `{init, func, fini}` |

`*` 表示组件名来自上游 `rime.lua` 注册。模块可直接返回函数，也可返回含生命周期的表。

## 模块速览

| 模块 | 类型 | 主要职责 | 行数 |
|------|------|---------|------|
| [quick_symbol_text2](#1-quick_symbol_text2lua--重复上屏) | processor | 重复上屏 / 快符引导 | 179 |
| [switch_translator](#2-switch_translatorlua--多翻译器聚合) | translator | 聚合多来源候选 | 313 |
| [set_schema_pro](#3-set_schema_prolua--方案切换指令) | translator | 斜杠指令改方案/双拼类型 | 296 |
| [wj](#4-wjlua--文件检索与管理) | translator | `/wj` 文件管理 | 710 |
| [chaifen](#5-chaifenlua--拆分注释) | filter | 候选拆分注释 | 152 |
| [db](#6-dblua--重码简词英文注音聚合过滤器) | filter | 重码/简词/英文/注音 | 697 |
| [temporary_word](#7-temporary_wordlua--临时简词与造词) | filter | 4 码临时简词、造词 | 398 |
| [auto_commit](#8-auto_commitlua--4码自动上屏) | filter | 4 码上屏 / 5 码顶屏 | 187 |
| [read](#9-readlua--阅读功能) | filter | `/re` 阅读模式 | 463 |
| [unicode_display](#10-unicode_displaylua--unicode-显示) | filter | U+ 编码注释 | 61 |
| [switch_filter](#11-switch_filterlua--注释清洗与去冗余) | filter | 清洗注释、去冗余候选 | 20 |
| [yin](#12-yinlua--拼音候选生成孤儿模块) | translator | 包装拼音翻译器（未挂载） | 47 |
| [new_statistics](#13-new_statisticslua--输入速度统计) | translator | `/st` `/en` 速度统计 | 173 |
| [force_upper_aux](#14-force_upper_auxlua--候选凝固) | processor | Tab 候选凝固 | 212 |
| [super_processor](#15-super_processorlua--全能按键处理器) | processor | 快符、分词、选词、数字键等 | 890 |
| [tiger_code_table](#16-码表数据模块) | data | 字→虎码 | 8501 |
| [wubi_code_table](#16-码表数据模块) | data | 字→五笔 | 8109 |

旧版 `common_filter.lua` 已删除，字符集过滤由上游 `wanxiang.charset_filter` 接管。

---

## 公共概念：`env` 与环境对象

| 字段 | 含义 |
|------|------|
| `env.engine` / `env.engine.context` | 引擎与输入上下文 |
| `env.engine.schema.schema_id` / `.config` | 当前方案 id / 配置读取器 |
| `context.input` / `context.caret_pos` | 当前输入串 / 光标位置 |
| `context:get_option(name)` | 读取开关状态 |
| `context.composition:back()` | 当前输入段 |
| `commit_notifier` / `select_notifier` / `update_notifier` | 事件订阅 |
| `env.engine:commit_text(text)` | 直接上屏 |

Rime 处理器常见返回值：`kRejected=0`、`kAccepted=1`、`kNoop=2`。

---

## 1. quick_symbol_text2.lua —— 重复上屏

- **类型**：processor（`{init, fini, func}`），挂在 `processors/@before1`，紧跟 `force_upper_aux`。
- **作用**：维护最近 **100 条**上屏历史，支持重复上屏、合并输出和清空历史，并处理 `;;` → `；`。

### 关键函数

| 函数 | 说明 |
|------|------|
| `is_ios_device()` | 判断 `HOME` 是否含 `/var/mobile/` |
| `init(env)` | 读取 `recognizer/patterns/quick_text`，设置默认触发 `''` 和合并触发 `` '` ``，连接 commit/update notifier |
| `processor(key_event, env)` | 当前实现始终返回 `kNoop`，不拦截按键；实际功能由通知器完成 |
| `fini(env)` | iOS 保存历史并断开通知器 |

### 触发规则

| 输入 | 行为 |
|------|------|
| `/spql` | 清空历史，提示「历史记录已清除」 |
| `;;` | 若 `quick_text` 未配置为 `;;`，上屏中文分号 |
| `` '` `` | 合并输出全部历史 |
| `''` 或自定义触发 | 上屏最近一条 |

### 持久化与修复点

- 环形缓冲区容量 100，空槽统一使用 `""`，不再用 `false` 哨兵，避免 `number expected, got boolean`；
- iOS 写入 `$HOME/Documents/rime_history.txt`，每次 commit 后保存；
- 其它平台使用模块级内存表 `commit_history`。

---

## 2. switch_translator.lua —— 多翻译器聚合

- **类型**：translator，挂在 `translators/@before1`。
- **作用**：统一调度 `char_word / yin_engine / sentence / wx_english`，在**查询之前**决定是否调用子翻译器。

### `sources` 调度表

| source | 开关/过滤 | 上限 | 优先级 | 关键契约 |
|--------|-----------|------|--------|---------|
| `char_word` | 无统一 option；候选级按 `char`/`word` 与字数过滤 | 5 | 300 | 单字受 `char`，多字词受 `word` |
| `yin_engine` | `yin`，排除 `wanxiang_pro` | 20 | -1 | 音码垫底 |
| `sentence` | `sentence`，最短 4 码；非拼音方案需 ≥8 码且输入匹配 `^[a-z]+$` | 通常 50；拼音方案开音码时 1 | 50 | 非拼音方案只保留 `completion/sentence` 类型 |
| `wx_english` | `english`，排除 `wanxiang_pro` | 100 | 300 | 英文高排位 |

### 关键函数

| 函数 | 说明 |
|------|------|
| `should_enable_source(...)` | 依次检查 option、最小输入长度、源级 filter |
| `get_translator(env, source)` | `Component.Translator` 按需创建，以 **`schema_id@name`** 缓存，隔离不同 prism |
| `create_candidate(...)` | 用 `seg._start/seg._end` 构造全串绝对坐标并钳制边界，`quality=priority-index` |
| `lua_translator(input, seg, env)` | 输入预检 → 启用判断 → query → 候选过滤 → 限数 yield |

设计要点：

- 对 C++ 子翻译器采用「调用/不调用」的控制性生产，避免 filter 截留引发深回溯；
- `check_input` 阻止非拼音方案在特殊字符输入时调用虎句 `script_translator`；
- 不再透传无效的 `preedit`；注释拼接避免空 tag 产生尾随空格；
- 源码末尾保留问题 A–D 的排障记录，修改调度契约前应先阅读。

---

## 3. set_schema_pro.lua —— 方案切换指令

- **类型**：translator，挂 `translators/@before6`。
- **作用**：把斜杠指令解析为改写 `*.custom.yaml` 的操作，重新部署后生效。
- **依赖**：`require("wanxiang/wanxiang")`。

### 指令范围

| 类别 | 指令 |
|------|------|
| 整句规则 | `/wxh`、`/mets`、`/xumn`、`/kjzb`、`/wxwb` |
| 键位映射 | `/shiba`、`/shiwu`、`/shisi` |
| 辅助码 | `/zjf`、`/jjf` |
| 双拼类型 | `/flypy`、`/mspy`、`/zrm`、`/sogou`、`/znabc`、`/ziguang`、`/pyjj`、`/gbpy`、`/lxsq`、`/zrlong`、`/hxlong`、`/pinyin`、`/wxsp` |

### 关键函数

| 函数 | 说明 |
|------|------|
| `copy_file(src, dest)` / `file_exists(path)` | 文件工具 |
| `replace_schema(file_path, target)` | 按目标文件替换 `wanxiang_algebra:/...` 方案名 |
| `translator(input, seg, env)` | 识别指令、读取旧文件、生成受控 YAML 头部、写回并输出提示候选 |

特殊行为：

- 当前方案为 `wanxiang_pro` 时禁用一切指令；
- 原码/二三/九键规则还会同步写 `delimiter`、`alphabet` 和 `sentence/prism`；
- 脚本兼容旧版 marker 分隔；新版配置重排后若找不到 marker，按回退逻辑插入受控头部并保留原内容。

---

## 4. wj.lua —— 文件检索与管理

- **类型**：translator（`{init, func}`），挂 translators 末尾，前缀 `/wj`。
- **作用**：在输入法内完成文件检索、读取、替换、删除、新建、复制、移动、集合运算、分组、重码合并和组词库处理。

| 函数 | 说明 |
|------|------|
| `parse_suffix_idx` | 解析末尾数字，用于选择第 N 项 |
| `scan_fs` / `search_filter` | 扫描目录、空格分词模糊检索 |
| `handle_file` / `handle_replace` | 文件内容读取、行内替换、整体覆盖 |
| `handle_fs` / `handle_cp_mv` | 新建、删除、复制、移动 |
| `handle_set_ops` | 取重、合并、去重及行级/行内集合运算 |
| `handle_group` / `handle_dup` | 分组与重码合并 |
| `handle_zuci` | 批量处理组词词库 |
| `T.func` | 总入口，按顺序尝试各 handler |

完整语法见 [05 · §4.6](05-features-and-commands.md#46-文件管理wjlua-wj-前缀)。模块使用 `io.popen`，Windows 与类 Unix 分支不同。

---

## 5. chaifen.lua —— 拆分注释

- **类型**：filter，暴露 `{CF, ZH, func=ZH.func, clear_char_cache}`。
- **作用**：通过 `ReverseLookup("tiger_lookup")` 为候选附加部首拆分；五笔方案用 `wubi_lookup`。

缓存结构：

```lua
global_cache[schema_id] = { dict, mode, char_cache, display_mode }
```

| 函数 | 说明 |
|------|------|
| `CF.init(env)` | 按方案初始化并复用缓存 |
| `process_single_char` | 单字查表并缓存 |
| `CF.run(cand, env)` | 单字直接拆分；多字在 `all` 模式逐字拼接 |
| `ZH.init(env)` | 依据 `chaifen`、反查 tag 或反引号/通配符输入决定是否启用 |
| `ZH.func(input, env)` | 写候选 comment 或透传 |
| `CF.clear_char_cache(schema_id)` | 词典更新后清缓存 |

`enum/chaifen` 控制 `char`（仅单字）或 `all`（完全拆分）。

---

## 6. db.lua —— 重码/简词/英文/注音聚合过滤器

- **类型**：filter（`{init, func, fini}`），在 filters 整表中位于上游 `auto_phrase` 之后、`super_comment_preedit` 之前。
- **依赖**：`wanxiang/wanxiang`、`wanxiang/userdb`。

### 四个子库

| 子模块 | 数据源 | 职责 |
|--------|--------|------|
| `collision_dict` | `chongma_tiger.txt` / `chongma_wubi.txt` | 重码词替换，DFS 最多 10 种组合 |
| `tigress_ci_dict` | `tiger_dicts/tigress/tigress_ci.dict.yaml` | 3 码简词补全 |
| `en_dict` | `dicts/en.dict.yaml` | 英文/中英词检索，最多 50 条 |
| `zhuyin` | `zhuyin.txt`、`zhuyin_zi.txt`、`ReverseLookup("wanxiang_pro")` | 多音字注音 |

所有子库使用 `userdb.LevelDb` 和 `fast_init_db` 做版本化缓存；重码库还使用 `calc_file_signature` 检测源文件变化。重建日志写入 `lua/data/db_rebuild.log`。

### 关键函数

| 函数 | 说明 |
|------|------|
| `find_dict_path` / `get_level_db` | 数据定位与 LevelDB 弱引用缓存 |
| `collision_dict.find_valid_matches/apply_replacements` | 重码匹配、DFS 组合与替换 |
| `tigress_ci_dict.get_candidates(prefix)` | 只接受 3 码前缀 |
| `en_dict.func(ctx, input_code)` | 英文候选生成 |
| `zhuyin.func(ctx, cand)` | 注音写入 comment |
| `merged_dict.func(input, env)` | 注音 → 重码替换 → 简词 → 英文 |

英文开关已从旧 `english_word` 改为 **`english`**；若混用旧配置，英文候选逻辑会失效。

---

## 7. temporary_word.lua —— 临时简词与造词

- **类型**：filter，在 filters 整表中位于 `super_comment_preedit` 之后。
- **作用**：实现 4 码临时简词、文件简词、永久简词与相关指令。
- **依赖**：可选 `wanxiang/userdb`，缺失时降级。

### 造词取码

- 2 字：各取前 2 码；
- 3 字：前两字各 1 码 + 末字 2 码；
- ≥4 字：前 3 字各 1 码，`1234` 模式取第 4 字，否则取末字；
- `enum/jianci` 控制 `1230/1234`。

### 关键函数与数据

| 函数/数据 | 说明 |
|-----------|------|
| `CodeTableDB.init(env, mode)` | 将虎码/五笔码表灌入 LevelDB，版本 `1.0` |
| `get_tiger_code(env, word)` | 生成词码 |
| `M.process_user_txt` | 解析 `user.txt`，缺失编码自动补全 |
| `M.build_reverse_index` | 建立码→词反查索引 |
| `M.update_history` | 记录上屏并处理永久化 |
| `M.func` | 指令处理及临时/永久⭐/文件📁候选输出 |

永久简词保存到 `custom_phrase/jianci.lua`；iOS 为 `$HOME/Documents/rime_user_words.lua`。

---

## 8. auto_commit.lua —— 4 码自动上屏

配置来自 `char_word/*`：

```yaml
four_auto_commit: true
four_auto_clear: false
five_commit_four: true
```

`M.func` 在虎句关闭且非反查场景中：

1. 统计 `table/user_table` 候选；
2. 4 码唯一且 `four_auto_commit` 时直接上屏；
3. 4 码空码且 `four_auto_clear` 时清屏；
4. 4 码不唯一时记录首候选，5 码且 `five_commit_four` 时顶屏，并用对应字母表生成下一字候选。

---

## 9. read.lua —— 阅读功能

- 文本：`custom_phrase/read.txt`；
- 进度：`lua/read_state.txt`；
- 每次缓存 1000 行，再按中英文标点切为片段；
- `/re` 开启，`/` 关闭。

关键函数：`save_read_state/load_read_state`、`read_lines_by_skip`、`parse_line_segments`、`load_read_txt`、`get_current_candidate/next_candidate`、`handle_switch_commands`。

---

## 10. unicode_display.lua —— Unicode 显示

`udpf_switch` 开启时，用 `utf8.codepoint` 给单字候选追加 `[U+xxxx]` 注释；只处理 `utf8.len==1` 的候选。

---

## 11. switch_filter.lua —— 注释清洗与去冗余

1. 清除候选注释中的 `' - , 0 ￣` 等格式字符；
2. 输入长度为 1 时，丢弃文本等于输入的冗余 `completion` 候选。

它是 `switch_translator` 之外的补充清洗器，不承担主要开关调度。

---

## 12. yin.lua —— 拼音候选生成（孤儿模块）

文件头已明确标注：**未被任何 schema 引用**。它用 `Component.Translator(..., "script_translator@yin_engine")` 生成带 `🎼` 注释的候选，是独立/备用实现。

当前修正包括：`seg.start` → `seg._start`，Candidate comment 参数改为 `""`。拼音方案的实际候选由原生 `script_translator` 提供，虎系音码由 `switch_translator` 调度。

---

## 13. new_statistics.lua —— 输入速度统计

- **类型**：translator（`{init, func}`），5.9 起挂载到 `translators/@before11`；
- `/st` 开始、`/en` 结束；
- 输出输入条数、总字数、平均速度、最快一分钟等；
- 结果持久化到 `lua/input_stats.lua`；
- `format_custom_summary` 生成报告，commit notifier 累加统计，排除 `※◉` 开头的系统文本。

---

## 14. force_upper_aux.lua —— 候选凝固

路径：[`lua/wanxiang/force_upper_aux.lua`](https://github.com/zhhwux/wxzhh/blob/main/lua/wanxiang/force_upper_aux.lua)

- **类型**：processor（`ForceUpperAux.init/func/fini`），由上游 engine 挂载；
- **默认热键**：`Tab`，读取 `force_upper_aux/hotkey`；
- **词典**：`ReverseLookup(translator/dictionary)`；
- **作用**：把当前首选逐字改写为唯一大写编码并写回输入串。

### 关键流程

| 函数 | 说明 |
|------|------|
| `lookup_aux_code(env, char)` | 查字码，去 `, ￣ 0`，截取 `-` 前内容并转大写，写入 `aux_cache` |
| `ForceUpperAux.init` | 读热键和词典，初始化冻结状态，订阅 update notifier |
| `ForceUpperAux.func` | 奇数次按键逐字凝固；偶数次基于首次冻结的码与切点回退一字；BackSpace 恢复原输入 |
| `ForceUpperAux.fini` | 断开 update notifier |

`freeze_codes/freeze_cuts/freeze_base` 解决二次按键失效和长串丢尾；写回时同步 `ctx.caret_pos`。特殊功能模式由上游 `wanxiang.is_function_mode` / `is_special_mode` 拦截。已知边界：部分三码重码字凝固后仍可能有多个候选。

---

## 15. super_processor.lua —— 全能按键处理器

路径：[`lua/wanxiang/super_processor.lua`](https://github.com/zhhwux/wxzhh/blob/main/lua/wanxiang/super_processor.lua)

这是基于上游 18.4.2 重新移植自有改动的 processor（`M.init/fini/func`），整合：

- 小键盘数字、字母选词、符号快打；
- 连续分词符循环切换；
- 重复输入限制、退格限制、声调回退；
- 预测按键和双拼偶数编码边界保护。

### 超强分词

`SEG_PATTERNS` 预置 3–10 码切分：

- 9 码有 5 种：`{2,2,2,3}` 的排列及 `{3,3,3}`；
- 10 码有 7 种：`{2,2,2,2,2}` 与 2/3 混合切分；
- **大于 10 码**由 `gen(remain)` 递归枚举全部 2/3 码组合。

`handle_segmentation` 根据连续分词符数量循环候选切法，并结合缓存的 preedit 分段长度确定起始位置。`super_processor/enable_seg_loop` 可关闭循环。

`M.func` 的处理顺序为：释放键 → 预测 → 偶数码空格 → 快符 → 退格 → 分词 → 重复限制 → 字母选词 → 数字/声调。

---

## 16. 码表数据模块

| 文件 | 结构 | 用途 |
|------|------|------|
| [tiger_code_table.lua](https://github.com/zhhwux/wxzhh/blob/main/lua/tiger_code_table.lua) | `["啊"]="dtzk"` 等约 8498 条 | 虎码简词造码 |
| [wubi_code_table.lua](https://github.com/zhhwux/wxzhh/blob/main/lua/wubi_code_table.lua) | 同上，五笔编码 | 五笔版造词 |

由 `temporary_word.lua` 的 `CodeTableDB.init` 灌入 LevelDB。

---

## 17. 模块与配置的耦合速查

| 配置键 | 使用模块 |
|--------|---------|
| `char_word/dictionary` | chaifen、temporary_word、db、auto_commit |
| `enum/chaifen` | chaifen |
| `enum/jianci` | temporary_word |
| `enum/zhuyin` | db |
| `char_word/four_auto_commit/four_auto_clear/five_commit_four` | auto_commit |
| `recognizer/patterns/quick_text` | quick_symbol_text2 |
| `force_upper_aux/hotkey` | force_upper_aux |
| `translator/dictionary` | force_upper_aux 的 ReverseLookup |
| `super_processor/enable_seg_loop` | super_processor |
| `english` | switch_translator、db |
| `sentence/word/char/yin/completion` | switch_translator、auto_commit 等 |

---

**下一篇** → [04 · 词库与数据资产](04-dictionary-data.md)
