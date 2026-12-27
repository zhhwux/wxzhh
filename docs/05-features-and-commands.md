# 05 · 功能与指令速查

本篇汇总面向使用者的功能：开关、快捷键、斜杠指令和引导前缀。内容以 GitHub `main` 的 `v5.9.4` 配置为准。

---

## 1. 推荐使用习惯

1. **万象虎**：2–4 任意码「虎句」+ 虎单/词，穿插交替上屏；
2. **万象拼音**：双拼整句 + 虎单穿插；
3. **虎码二三整句**：虎句/单/词交替（1–2 根字 2 码，3–n 根字 3 码）；
4. **虎码原码整句**：最短首选编码，1 码字后加 `'`，分词符为 `_`；
5. **九键虎**：九宫格定位码整句。

---

## 2. 功能开关与快捷键

开关可在「万象状态面板」（``Ctrl+` ``）中切换。虎码专用快捷键如下：

| 快捷键 | 开关 | 状态/作用 |
|--------|------|-----------|
| `Control+a` | `sentence` | 关 / 虎句 |
| `Control+s` | `word` | 关 / 虎词 |
| `Control+d` | `char` | 关 / 虎单 |
| `Control+z` | `chaifen` | 隐 / 拆 |
| `Control+y` | `pinyin` | 字 / pīn |
| `Control+m` | `english` | 英文关 / 英文开（旧名 `english_word` 已改名） |
| `Control+q` | `yin` | 关 / 音码 |
| `Control+r` | `completion` | 关 / 提示 |
| `Control+Shift+1` | 方案切换 | 在最近两个方案之间切换 |
| `Tab` | 候选凝固 | 将首选逐字改写为唯一大写编码；再次按下逐字回退 |
| `BackSpace` | 凝固取消 | 凝固循环中恢复原始输入 |

> 虎单 / 虎词 / 虎句可组合使用；「虎句关 + 虎单/词开」时启用 `auto_commit.lua` 的 4 码自动上屏、空码清屏和 5 码顶屏逻辑。若 `Tab` 被主题占用，可修改 `force_upper_aux/hotkey`。

### 主要状态面板选项

除上述开关外，还包括：

- `ascii_mode`、`ascii_punct`、`full_shape`、`emoji`；
- `english_chinese`（英译中）、`chinese_english`（中译英）；
- `charset_filter`、`super_tips`、`chaifen_switch`；
- `user_predict_off / user_predict_reorder / user_predict_post`；
- `raw_input / tone_display / full_pinyin`；
- `comment_off / fuzhu_hint`、`s2s / s2t / s2hk / s2tw`；
- `char_priority`、`prediction`、`udpf_switch`；
- `chongma_on / chongma_off / tishi_off`（默认「提示关」）。

---

## 3. 输入方式与引导前缀

| 引导/按键 | 含义 | 实现位置 |
|-----------|------|---------|
| 直接编码 | 虎码字/词/句 | `tiger` translator |
| `'前缀` | 拼音反查 / 拼音造词 | `yin_add_user` |
| `` `后缀 `` | 拼音反查 | `yin_add_user` |
| `` `前缀 `` | 虎码自造词 | `add_user_dict` |
| `;前缀` | 快符（如 `;q` → `：`） | `custom_phrase/kf.dict.yaml` |
| `o前缀` | 部分快符 | punctuator / 上游快符 |
| `*` | 通配符（方案支持时替代编码位） | speller algebra |
| 连续 `'` | 循环切换 2/3 码分词方案 | `super_processor` |
| `/前缀` | 斜杠指令 / 符号 / 功能 | 各 translator |
| `''` | 重复上屏最近一条 | `quick_symbol_text2` |
| `` '` `` | 合并输出最近 100 条上屏历史 | `quick_symbol_text2` |
| `z` / `[` / `]` | 重复上屏（手机/电脑/电脑3） | `historySJ/DM/DM3` |
| `V前缀` | 计算器 | 上游计算器模块 |
| `N前缀` | 数字转日期大写 | 上游数字转换模块 |
| `R前缀` | 数字转金额大写 | 上游数字转换模块 |
| `U前缀` | Unicode 编码转文字 | 上游 Unicode 模块 |
| `‡` | 上游反查引导符 | `wanxiang_lookup` |
| `\后缀` | 成对符号包裹 | 上游符号模块 |

> 5.5 起 `new_symbols.yaml` 删除了单引号的成对引号映射，避免标点处理器抢占分词键；需要成对单引号时可使用 `/jz` 等符号入口。

---

## 4. 斜杠指令总表

### 4.1 方案与键位切换（`set_schema_pro.lua`）

| 指令 | 效果 |
|------|------|
| `/wxh` | 万象虎整句规则 |
| `/mets` | 虎码二三整句规则 |
| `/xumn` | 虎码原码整句规则 |
| `/kjzb` | 九键虎整句规则 |
| `/wxwb` | 万象五笔整句规则 |
| `/shiba` `/shiwu` `/shisi` | 18 / 15 / 14 键位映射（需配合主题） |
| `/zjf` `/jjf` | 直接辅助 / 间接辅助 |
| `/flypy` | 小鹤双拼 |
| `/mspy` | 微软双拼 |
| `/zrm` | 自然码 |
| `/sogou` | 搜狗双拼 |
| `/znabc` | 智能 ABC |
| `/ziguang` | 紫光双拼 |
| `/pyjj` | 拼音加加 |
| `/gbpy` | 国标双拼 |
| `/lxsq` | 乱序 17 |
| `/zrlong` | 自然龙 |
| `/hxlong` | 汉心龙 |
| `/pinyin` | 全拼 |
| `/wxsp` | 万象双拼 |

> 这些指令会改写 `*.custom.yaml`，必须重新部署后生效；当前方案为 `wanxiang_pro` 时，脚本禁用这些指令。

### 4.2 造词与简词（`temporary_word.lua`）

| 指令 | 效果 |
|------|------|
| `/wjjc` | 为 `user.txt` 中无编码的词生成编码（不产出候选） |
| `/zyj` | 文件简词 → 永久简词（固定在次选） |
| `/zwj` | 永久简词 → 导出到文件 |
| `/jcql` | 清空全部简词 |

### 4.3 上屏历史（`quick_symbol_text2.lua`）

| 输入 | 效果 |
|------|------|
| `''` | 上屏最近一条 |
| `` '` `` | 合并上屏最近 100 条 |
| `/spql` | 清空上屏历史并提示「历史记录已清除」 |

### 4.4 阅读（`read.lua`）

| 输入 | 效果 |
|------|------|
| `/re` | 开始阅读 `custom_phrase/read.txt` |
| `/` | 阅读模式中关闭阅读 |

### 4.5 速度统计（`new_statistics.lua`）

| 输入 | 效果 |
|------|------|
| `/st` + 空格确认 | 开始临时统计 |
| `/en` | 结束并输出报告 |

### 4.6 文件管理（`wj.lua`，`/wj` 前缀）

| 语法 | 功能 |
|------|------|
| `/wj` | 显示帮助 |
| `文件名@内容` | 检索文件内容 |
| `文件名2@内容3/` | 选择第 2 个文件、第 3 个匹配 |
| `文件名@/` | 合并输出整个文件 |
| `文件名@旧/新/` | 行内替换 |
| `文件名@//新内容/` | 整体覆盖 |
| `new"目录/文件"` / `del"目录/文件"` | 新建 / 删除 |
| `+&源&目标&` / `&源&目标&` | 复制 / 移动 |
| `_@f1@f2@` / `+@f1@f2@` / `-@f1@f2@` | 取重 / 合并 / 去重 |
| `-h@f1@f2@` / `_h@f1@f2@` | 行去重 / 行取重 |
| `-hn@f1@f2@` / `_hn@f1@f2@` | 行内去重 / 行内取重 |
| `_@文件&` | 按首特殊字符分组 |
| `_&文件名&` | 重码合并 |
| `/zuci` | 组词词库处理 |

---

## 5. 虎码造词体系

| 方式 | 操作 | 存储 |
|------|------|------|
| 选字造词 | 逐字选词，`add_user_dict/enable_auto_phrase` 控制 | `custom_phrase/zaoci.txt` |
| 4 码临时简词 | 最近上屏过文本后，用 4 码打出它 | 内存，确认后永久化 |
| 永久简词 | 符合条件的临时简词上屏后保存 | `custom_phrase/jianci.lua` |
| 文件简词 | `user.txt` 每行一条，部署或 `/wjjc` 生成编码 | `custom_phrase/user.txt` |
| 置顶词典 | `user.txt`，不参与组句，受虎词开关控制 | `custom_phrase/user.txt` |

`user.txt` 支持：

```text
文本
文本<TAB>编码
文本<TAB>编码<TAB>权重
文本<TAB>权重
```

无编码行会在加载时自动补全虎码。

---

## 6. 候选词手动调序

| 快捷键 | 动作 |
|--------|------|
| `Ctrl+j` | 向左移动 |
| `Ctrl+k` | 向右移动 |
| `Ctrl+p` | 置顶 |
| `Ctrl+l` | 清除调序信息 |

由上游 `super_sequence` 处理器/过滤器实现。最新 `default.yaml` 还将 `Ctrl+k` 在 composing 时绑定到无效开关 `xxxxx`，用于释放该键给调序逻辑。

---

## 7. 快捷输入（万象上游能力）

| 编码 | 输出 |
|------|------|
| `osj` 或 `/sj` | 当前时间 |
| `orq` 或 `/rq` | 日期 |
| `V…` | 计算器 |
| `R1234.5` | 金额大写 |
| `N…` | 日期大写 |
| `U4e00` | Unicode 汉字 |
| `/(符号名)` | 符号候选 |
| `7890` | 声调（音码用） |

上游 18.4.2 对部分组件做了改名（如 `unicode_conversion`、`number_conversion`）；用户编码习惯不变。

---

## 8. 五笔版本差异

当 `char_word/dictionary: wubici` 时，多个模块自动切换数据源：

| 模块 | 虎码 | 五笔 |
|------|------|------|
| chaifen | `tiger_lookup` | `wubi_lookup` |
| db（collision） | `chongma_tiger.txt` | `chongma_wubi.txt` |
| db（tigress_ci） | `lua/tigress` | `lua/wubici` |
| temporary_word | `tiger_code_table` | `wubi_code_table` |

---

## 9. 常见组合示例

| 目标 | 操作 |
|------|------|
| 纯虎单打字 | `Ctrl+s` 关虎词、`Ctrl+a` 关虎句、`Ctrl+d` 开虎单 |
| 拼音整句 | 切到「万象拼音」方案，双拼整句 |
| 忘记拆分 | 在支持通配符的方案中用 `*` 替代不确定码位 |
| 拼音反查虎码 | 输入 `'pinyin` 或 `pinyin` 后接反引号 |
| 固定当前首选 | 按 `Tab` 凝固；再按逐字回退；`BackSpace` 恢复 |
| 长句分词回改 | 连续按 `'` 循环不同 2/3 码切分 |
| 生成个人词库 | 编辑 `custom_phrase/user.txt` → 部署或 `/wjjc` → `/zyj` |
| 阅读文本 | `/re` 开始，`/` 退出 |

---

**下一篇** → [06 · 部署与运行](06-deployment.md)
