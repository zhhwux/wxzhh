-- lua/force_upper_aux.lua
-- @description: 自动施加辅助码。适配自定义词库格式，修复长词切分塌陷问题。
-- 修订：二次按键改为基于首次冻结的码与切点回退，不再依赖已被改写的 input 的 vertices
-- @author: amzxyz, modified by Assistant

local ForceUpperAux = {}
local wanxiang = require("wanxiang/wanxiang")

-- 获取 UTF-8 字符
local function get_utf8_char(str, index)
    local start_byte = utf8.offset(str, index)
    if not start_byte then return nil end
    local end_byte = utf8.offset(str, index + 1)
    return string.sub(str, start_byte, (end_byte and end_byte - 1) or nil)
end

-- 获取 UTF-8 前缀
local function get_utf8_prefix(str, n)
    if not str or str == "" or n <= 0 then return "" end
    local offset = utf8.offset(str, n + 1)
    return offset and string.sub(str, 1, offset - 1) or str
end

-- 查询并处理辅助码：取 '-' 之前的部分（即该字的唯一码长），转大写
local function lookup_aux_code(env, char)
    if not env.dict then return "" end
    if env.aux_cache[char] then return env.aux_cache[char] end

    local raw_codes_str = env.dict:lookup(char)
    if not raw_codes_str or raw_codes_str == "" then return "" end

    for code in raw_codes_str:gmatch("%S+") do
        -- 1. 剔除 , ￣ 0（纯存储占位）
        local s = code:gsub("[,0]", ""):gsub("￣", "")
        -- 2. 剔除 - 及之后所有内容（- 是长度终结符）
        s = s:gsub("-.*$", "")
        -- 3. 剩余即该字唯一码
        if s ~= "" then
            local final_code = s:upper()
            env.aux_cache[char] = final_code
            return final_code
        end
    end

    env.aux_cache[char] = ""
    return ""
end

-- 初始化
function ForceUpperAux.init(env)
    local config = env.engine.schema.config
    env.trigger_key = config:get_string("force_upper_aux/hotkey") or "Tab"
    env.aux_cache = {}
    env.dict = ReverseLookup(config:get_string("translator/dictionary") or "8105")

    env.history_first = {}
    env.press_count = 0
    env.is_cycling = false
    env.original_input = ""
    env.last_cand_len = 0
    env.freeze_codes = nil
    env.freeze_cuts = nil
    env.freeze_base = ""

    env.on_update = function(ctx)
        ctx = ctx or env.engine.context
        if not ctx or not ctx:is_composing() then
            if ctx and not ctx:is_composing() then
                env.history_first = {}
                env.press_count = 0
                env.is_cycling = false
                env.freeze_codes = nil
                env.freeze_cuts = nil
            end
            return
        end

        local segment = ctx.composition:back()
        if not segment then return end

        local cand = segment:get_candidate_at(0)
        if cand and cand.text then
            local cand_len = utf8.len(cand.text) or 0
            if cand_len < (env.last_cand_len or 0) then
                for k in pairs(env.history_first) do
                    if k > cand_len then env.history_first[k] = nil end
                end
            end
            env.last_cand_len = cand_len

            local spans = segment:spans()
            local span_count = (type(spans.count) == "function" and spans:count() or spans.count) or 0
            if not env.history_first[span_count] then
                env.history_first[span_count] = get_utf8_prefix(cand.text, span_count)
            end
        end
    end
    env.update_conn = env.engine.context.update_notifier:connect(env.on_update)
end

function ForceUpperAux.fini(env)
    if env.update_conn then env.update_conn:disconnect() end
end

-- 核心逻辑
function ForceUpperAux.func(key_event, env)
    if key_event:release() then return 2 end
    local ctx = env.engine.context
    local raw_in = ctx.input or ""
    if raw_in == "" or not raw_in:match("^[a-zA-Z0-9]") then return 2 end

    -- 拦截特殊模式
    -- 18.4.2 改名：is_function_mode_active → is_function_mode；s2t_conversion 并入 is_special_mode
    local is_special_mode = wanxiang.is_special_mode and wanxiang.is_special_mode(ctx)
    if (wanxiang.is_function_mode and wanxiang.is_function_mode(ctx)) or is_special_mode then return 2 end

    local current_key = key_event:repr()

    if current_key == env.trigger_key then
        if not ctx:is_composing() then return 2 end

        if env.press_count == 0 then
            env.original_input = ctx.input
            env.freeze_codes = nil
            env.freeze_cuts = nil
            env.freeze_base = ctx.input
        end
        env.press_count = env.press_count + 1
        env.is_cycling = true

        -- ===== 偶数次：基于首次冻结的码与切点，回退一个字 =====
        if env.press_count % 2 == 0 then
            local codes = env.freeze_codes or {}
            local cuts = env.freeze_cuts or {}
            local base = env.freeze_base or env.original_input or ""
            local n = #codes
            if n < 2 then
                ctx.input = env.original_input
                ctx.caret_pos = #ctx.input
                return 1
            end
            local keep = n - 1
            local parts = {}
            for i = 1, keep do parts[i] = codes[i] end
            local cut = cuts[keep] or #base
            local suffix = base:sub(cut + 1)
            ctx.input = table.concat(parts) .. suffix
            ctx.caret_pos = #ctx.input
            return 1
        end

        -- ===== 奇数次：全量逐字固定 =====
        local segment = ctx.composition:back()
        if not segment then return 2 end
        local cand = segment:get_candidate_at(0)
        if not cand then return 2 end

        local cand_text = cand.text
        local cand_len = utf8.len(cand_text)
        local spans = segment:spans()
        local vertices = (type(spans.vertices) == "function" and spans:vertices() or spans.vertices)
        if not vertices or #vertices == 0 then return 2 end

        local new_input_parts = {}
        local codes = {}
        local cuts = {}
        for i = 1, cand_len do
            local char = get_utf8_char(cand_text, i)
            local code = lookup_aux_code(env, char)
            if code and code ~= "" then
                new_input_parts[i] = code
            else
                -- 查不到就保留该位置原来的输入片段（大写化）
                local start_v = vertices[i] or 0
                local end_v = vertices[i + 1] or vertices[#vertices]
                new_input_parts[i] = ctx.input:sub(start_v + 1, end_v):upper()
            end
            codes[i] = new_input_parts[i]
            cuts[i] = vertices[i + 1] or vertices[#vertices]
        end

        env.freeze_codes = codes
        env.freeze_cuts = cuts
        env.freeze_base = ctx.input

        local cut_pos = vertices[cand_len + 1] or vertices[#vertices]
        local suffix = ctx.input:sub(cut_pos + 1)
        local new_input = table.concat(new_input_parts) .. suffix
        if new_input ~= ctx.input then
            ctx.input = new_input
            ctx.caret_pos = #ctx.input
        end
        return 1

    elseif current_key == "BackSpace" and env.is_cycling then
        if env.original_input ~= "" then
            ctx.input = env.original_input
            ctx.caret_pos = #ctx.input
        end
        env.press_count = 0
        env.is_cycling = false
        env.freeze_codes = nil
        env.freeze_cuts = nil
        return 1
    else
        env.press_count = 0
        env.is_cycling = false
        return 2
    end
end

return ForceUpperAux
