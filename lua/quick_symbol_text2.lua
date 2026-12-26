-- quick_symbol_text2.lua
-- 修复历史记录布尔值错误、返回值规范化、输入安全保护

local function is_ios_device()
    return os.getenv("HOME") and os.getenv("HOME"):find("/var/mobile/") ~= nil
end

-- Rime 处理器返回值常量
local kRejected = 0
local kAccepted = 1
local kNoop = 2

-- 模块级局部变量（用于非iOS设备持久化）
local commit_history = {}
local history_index = 1
local history_count = 0

local function init(env)
    local config = env.engine.schema.config

    -- 静态配置读取
    local quick_text_pattern = config:get_string("recognizer/patterns/quick_text")
    env.quick_text_pattern = quick_text_pattern or ""

    env.default_trigger = "''"
    env.trigger_list = {}

    table.insert(env.trigger_list, env.default_trigger)
    if quick_text_pattern ~= "" then
        table.insert(env.trigger_list, quick_text_pattern)
    end

    env.double_more_trigger = "'`"

    -- 历史记录初始化
    if is_ios_device() then
        env.commit_history = {}
        env.history_index = 1
        env.history_count = 0
        env.persistence_file = os.getenv("HOME") .. "/Documents/rime_history.txt"

        local function load_history()
            local file = io.open(env.persistence_file, "r")
            if not file then return end
            local data = file:read("*a")
            file:close()
            if #data > 0 then
                local saved = {}
                for entry in string.gmatch(data, "[^\n]+") do
                    table.insert(saved, entry)
                end
                local count = math.min(#saved, 100)
                for i = 1, 100 do
                    env.commit_history[i] = saved[i] or ""
                end
                env.history_count = count
                env.history_index = (count % 100) + 1
            end
        end

        env.save_history = function()
            local content = {}
            for i = 1, env.history_count do
                local idx = (env.history_index - env.history_count + i - 2) % 100 + 1
                if env.commit_history[idx] ~= "" then
                    table.insert(content, env.commit_history[idx])
                end
            end
            local file = io.open(env.persistence_file, "w")
            if file then
                file:write(table.concat(content, "\n"))
                file:close()
            end
        end

        load_history()
    else
        if #commit_history == 0 then
            for i = 1, 100 do commit_history[i] = "" end
        end
        env.commit_history = commit_history
        env.history_index = history_index
        env.history_count = history_count
    end

    -- 提交监控
    env.commit_notifier = env.engine.context.commit_notifier:connect(function(ctx)
        local text = tostring(ctx:get_commit_text() or "")
        if text == "" then return end

        env.commit_history[env.history_index] = text
        env.history_index = env.history_index % 100 + 1
        env.history_count = math.min(env.history_count + 1, 100)

        -- 同步全局状态或保存到文件
        if is_ios_device() and env.save_history then
            env.save_history()
        else
            history_index = env.history_index
            history_count = env.history_count
        end
    end)

    -- 更新通知器
    env.update_notifier = env.engine.context.update_notifier:connect(function(ctx)
        local input = tostring(ctx.input or "")

        -- 1. 清除历史
        if input == "/spql" then
            for i = 1, 100 do env.commit_history[i] = "" end
            env.history_index = 1
            env.history_count = 0
            if is_ios_device() and env.save_history then env.save_history() end
            env.engine:commit_text("历史记录已清除")
            ctx:clear()
            return
        end

        -- 2. ;; 特殊处理
        if input == ";;" and env.quick_text_pattern ~= ";;" then
            env.engine:commit_text("；")
            ctx:clear()
            return
        end

        -- 3. '`' 触发（输出所有历史）
        if input == env.double_more_trigger and env.history_count > 0 then
            local output = {}
            for i = 1, env.history_count do
                local idx = (env.history_index - env.history_count + i - 2) % 100 + 1
                if env.commit_history[idx] ~= "" then
                    table.insert(output, env.commit_history[idx])
                end
            end
            env.engine:commit_text(table.concat(output))
            ctx:clear()
            return
        end

        -- 4. 自定义触发键
        for _, trigger in ipairs(env.trigger_list) do
            if input == trigger then
                local last_index = (env.history_index - 2) % 100 + 1
                if env.commit_history[last_index] ~= "" then
                    env.engine:commit_text(env.commit_history[last_index])
                    ctx:clear()
                    break
                end
            end
        end
    end)
end

local function fini(env)
    if is_ios_device() and env.save_history then
        env.save_history()
    end
    if env.update_notifier then env.update_notifier:disconnect() end
    if env.commit_notifier then env.commit_notifier:disconnect() end
end

-- 核心处理器：返回 Rime 常量，安全处理 input
local function processor(key_event, env)
    local input = tostring(env.engine.context.input or "")
    local input_len = #input

    if input_len == 2 then
        return kNoop
    end

    for _, trigger in ipairs(env.trigger_list) do
        if input_len == #trigger then
            return kNoop
        end
    end

    return kNoop
end

return { init = init, fini = fini, func = processor }