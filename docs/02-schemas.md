# 02 · 方案（Schema）配置详解

本篇说明仓库中的方案定义与补丁文件。分析基线为 GitHub `main` 的 `v5.9.4`；源码链接均指向该分支。

文件清单：

| 文件 | 类型 | 作用 |
|------|------|------|
| [default.yaml](https://github.com/zhhwux/wxzhh/blob/main/default.yaml) | 全局默认 | 方案清单、状态面板、中西文切换、快捷键 |
| [default.custom.yaml](https://github.com/zhhwux/wxzhh/blob/main/default.custom.yaml) | 全局补丁 | 覆盖启用的方案清单 |
| [tiger.schema.yaml](https://github.com/zhhwux/wxzhh/blob/main/tiger.schema.yaml) | 方案 | **万象虎**主方案 |
| [wanxiang_pro.custom.yaml](https://github.com/zhhwux/wxzhh/blob/main/wanxiang_pro.custom.yaml) | 方案补丁 | 虎系引擎挂载与上游行为覆盖 |
| [mets.schema.yaml](https://github.com/zhhwux/wxzhh/blob/main/mets.schema.yaml) | 方案 | 虎码二三整句 |
| [xumn.schema.yaml](https://github.com/zhhwux/wxzhh/blob/main/xumn.schema.yaml) | 方案 | 虎码原码整句 |
| [9jianhu.schema.yaml](https://github.com/zhhwux/wxzhh/blob/main/9jianhu.schema.yaml) | 方案 | 九键虎 |
| [tigress.schema.yaml](https://github.com/zhhwux/wxzhh/blob/main/tigress.schema.yaml) | 方案 | 官虎字词 |
| [tiger_en.schema.yaml](https://github.com/zhhwux/wxzhh/blob/main/tiger_en.schema.yaml) | 方案 | 虎码中英混合翻译器 |
| [tiger_lookup.schema.yaml](https://github.com/zhhwux/wxzhh/blob/main/tiger_lookup.schema.yaml) | 方案 | 拆分反查词典 |
| [wxh_algebra.yaml](https://github.com/zhhwux/wxzhh/blob/main/wxh_algebra.yaml) | 片段 | 可复用拼写运算 |
| [new_symbols.yaml](https://github.com/zhhwux/wxzhh/blob/main/new_symbols.yaml) | 数据 | 全类符号表 |

---

## 1. default.yaml —— 全局默认

### 1.1 方案清单与版本

```yaml
config_version: 'LTS'
schema_list:
  - schema: tiger
  - schema: wanxiang_pro
  - schema: mets
  - schema: xumn
  - schema: 9jianhu
```

`default.custom.yaml` 仍随仓库提供，并会在加载补丁时覆盖这份清单（见本篇 §12）。

### 1.2 菜单与万象状态面板

```yaml
menu:
  page_size: 6
switcher:
  caption: 「万象状态面板」
  hotkeys: [Control+grave]
  fold_options: true
  abbreviate_options: true
  option_list_separator: ' / '
```

`save_options` 用于记忆从状态面板切换的选项，包括简繁、全半角、emoji、用户预测、字符集、拆分提醒、声调、辅助码、英文和简码等。需要记忆的开关不能同时设置 `reset`。

### 1.3 中西文切换

```yaml
ascii_composer:
  good_old_caps_lock: true
  switch_key:
    Caps_Lock: clear
    Shift_L: commit_code
    Shift_R: commit_code
    Control_L: noop
    Control_R: noop
```

半途按 Shift 会先上屏原始编码，再切换到英文。

### 1.4 识别器与快捷键

最新 `default.yaml` 的 `recognizer/patterns` 为空；具体识别规则由上游方案和各 schema 的 `recognizer` 补充，例如拼音反查、虎码造词、`;;` 和 `/wj`。

保留的主要全局按键：

- `-` / `=`：上下翻页；
- `Control+Shift+1`（及等价的 `Control+Shift+exclam`）：在最近两个方案间切换；
- `Control+k`：composing 时绑定到不存在的 `xxxxx` 开关，释放该键给万象调序；
- `KP_0`～`KP_9`、小数点、四则运算和 `KP_Enter`：映射到主键盘。

旧版写在全局默认里的 `Control+Shift+3/4`、`Alt+←/→`、全局 email/url pattern 已不在当前文件中，不应再按旧文档假设其存在。

---

## 2. tiger.schema.yaml —— 万象虎主方案

```yaml
__include: wanxiang_pro.schema.yaml:/
```

第一行继承上游万象拼音配置，再覆盖虎码差异。

### 2.1 元信息

```yaml
schema:
  schema_id: tiger
  name: 万象虎
  dependencies: [tiger_en, tiger_lookup, tigress]
```

`dependencies` 让相关词库在部署时一并编译，供翻译器和 `ReverseLookup` 使用。

### 2.2 开关：完整单表（25 项）

5.9 起不能使用 `switches/+` 简单追加上游开关，否则可能重复定义并导致候选为空；当前采用完整单表。

| 配置项 | 状态 | 含义 |
|--------|------|------|
| `ascii_mode` | 中文 / 英文 | 中西文模式 |
| `ascii_punct` | ¥ / $ | 中英标点 |
| `full_shape` | 半角 / 全角 | 全半角 |
| `emoji` | 🙃 / 😄 | emoji |
| `english_chinese` | 翻译关 / 英译中 | 英译中 |
| `chinese_english` | 关 / 翻译 | 中译英 |
| `chaifen_switch` | 拆分关 / 拆分开 | 上游实时拆分提醒 |
| `charset_filter` | 全 / 常 | 字符集过滤，默认「常」 |
| `super_tips` | off / tips | 超级提示 |
| `user_predict_off / user_predict_reorder / user_predict_post` | 关闭预测 / 上下文调频 / 弹出预测 | 用户预测三态 |
| `raw_input / tone_display / full_pinyin` | 原编码 / 有声调 / 无声调 | 编码与声调显示 |
| `comment_off / fuzhu_hint` | 注关 / 辅开 | 辅助码注释 |
| `s2s / s2t / s2hk / s2tw` | 简体 / 通繁 / 港繁 / 臺繁 | 简繁转换 |
| `char_priority` | 词组先 / 单字先 | 字词优先级 |
| `english` | 英文关 / 英文开 | 英文候选；替代旧 `english_word` |
| `prediction` | 预测关 / 预测开 | 预测，默认开 |
| `chaifen` | 隐 / 拆 | 拆分滤镜 |
| `pinyin` | 字 / pīn | 注音滤镜 |
| `yin` | 关 / 音码 | 拼音混输 |
| `sentence` | 关 / 虎句 | 虎句，默认开 |
| `word` | 关 / 虎词 | 虎词，默认开 |
| `char` | 关 / 虎单 | 虎单，默认开 |
| `completion` | 关 / 提示 | completion 提示 |
| `udpf_switch` | 关 / U编 | Unicode 注释 |
| `chongma_on / chongma_off / tishi_off` | 重码开 / 重码关 / 提示关 | 重码替换三态，默认提示关 |

`wanxiang_pro.custom.yaml` 维护同源开关表，但拼音方案的虎句/虎词/虎单默认关闭，英文和 `abbrev` 等默认状态略有不同。

### 2.3 翻译器与词库参数

```yaml
translator:
  dictionary: tiger
  prism: wxh
  enable_user_dict: false
  enable_completion: false
  initial_quality: 99

yin_engine:
  dictionary: wanxiang_pro

user_dict_set:
  dictionary: tiger
  prism: wxh
  initial_quality: 0
  core_word_length: 4
  max_word_length: 7
  spelling_hints: 50
  enable_user_dict: true
  user_dict: custom_phrase/zaoci
  db_class: tabledb

tiger_en:
  dictionary: tiger_en
  db_class: stabledb
  initial_quality: 2

char_word:
  dictionary: tigress
  user_dict: custom_phrase/user
  db_class: stabledb
  initial_quality: 9999
  user_dict_initial_quality: -2
  dictionary_initial_quality: 2
  four_auto_commit: true
  four_auto_clear: false
  five_commit_four: true

enum:
  chaifen: all       # char=仅单字，all=完全拆分
  jianci: 1230       # 1230=前三字+末字，1234=前四字
```

`custom_phrase`、`chengyu`、`wanxiang_english`、`wanxiang_mixedcode` 被显式清空，避免与虎码专用通道重复。

### 2.4 speller 与 S2@ 拼写流水线

```yaml
speller:
  alphabet: zyxwvutsrqponmlkjihgfedcbaZYXWVUTSRQPONMLKJIHGFEDCBA7890;*/\[]
  delimiter: " '"
  auto_select: true
  auto_select_pattern: ^;\w+
```

5.5 起主方案的 `algebra` 重写为 `S2@` 流水线：

1. **派生大写通道**：`derive/^(.*)$/S2@$1/` 为每条编码生成 `S2@` 分支；
2. **大写通道截断**：遇到 `-` 时截去其后内容；
3. **全局清洗**：删除重码标记 `￣` 和 `-`；
4. **大写通道收尾**：清理逗号和 `0`，用 `\U` 转大写，删除无效 `S2@` 残留；
5. **小写通道生成**：从 `双拼,辅助码` 派生前 2 码、前 3 码，并把完整四码末尾转为 `/`。

这条流水线同时服务于普通小写输入和 `force_upper_aux` 的唯一大写编码。`mets`、`xumn`、`9jianhu` 仍有各自的通配符派生规则；不要再把旧版主方案的四条 `*` derive 当作当前实现。

### 2.5 候选凝固与上游规则遮蔽

```yaml
force_upper_aux:
  hotkey: "Tab"

super_replacer:
  rules/@4/option: _en_abbrev_off
```

- 将上游候选凝固热键从 `F1` 改为手机也可用的 `Tab`；
- 把上游无条件启用的英文简码规则指向不存在的开关 `_en_abbrev_off`，避免英文简码挤占虎码候选位。

---

## 3. wanxiang_pro.custom.yaml —— 管线与行为补丁

### 3.1 双拼和辅助码

```yaml
patch:
  force_upper_aux/hotkey: "Tab"
  speller/algebra:
    __patch:
      - wanxiang_algebra:/pro/小鹤双拼
      - wanxiang_algebra:/pro/直接辅助
```

`set_schema_pro.lua` 的双拼/辅助码指令会改写这些目标。旧版文件中的长 marker 注释已随 5.9 配置重排移除；脚本仍保留无 marker 时的回退写入逻辑，手动修改后应检查 YAML 结构。

### 3.2 引擎挂载

- `quick_symbol_text2`：`processors/@before1`；
- `switch_translator`：`translators/@before1`；
- `set_schema_pro`：`translators/@before6`；
- `new_statistics`：`translators/@before11`；
- `filters`：整表重写，见 [01-整体架构 §3.1](01-architecture.md#31-主方案与拼音方案)。

### 3.3 键盘字符集与反查

```yaml
speller/alphabet: ...7890;*/\[]‡
wanxiang_lookup:
  key: "‡"
```

`‡` 同时加入 alphabet 和反查配置后才会真正生效。反引号仍不放入 alphabet，保留给自造词。

### 3.4 其它补丁

```yaml
punctuator:
  digit_separators: ":,."
  __include: new_symbols:/symbol_table
  half_shape/+:
    ';': [：, ；]

recognizer/patterns/+:
  yin_add_user: "^[A-Za-z']*`$|^'[A-Za-z']*$"
  add_user_dict: "^`[A-Za-z']*$"
  semicolon: ";;"
  wj: "^/wj.*$"

key_binder/bindings/+:
  - { when: has_menu, accept: semicolon, send: 2 }
  - { when: has_menu, accept: "Control+m", toggle: english }
  - { when: has_menu, accept: "Control+q", toggle: yin }
  - { when: has_menu, accept: "Control+y", toggle: pinyin }
  - { when: has_menu, accept: "Control+z", toggle: chaifen }
  - { when: has_menu, accept: "Control+r", toggle: completion }
  - { when: has_menu, accept: "Control+a", toggle: sentence }
  - { when: has_menu, accept: "Control+s", toggle: word }
  - { when: has_menu, accept: "Control+d", toggle: char }
```

此外还定义：

- `historySJ`（`z`）、`historyDM`（`[`）、`historyDM3`（`]`）；
- `add_user_dict`：反引号前缀，提示 `〔虎〕`；
- `yin_add_user`：单引号前缀或反引号后缀，提示 `〔音〕`；
- `sentence`：`tiger` 词库、`wxh` prism、启用整句；
- `charset_filter/@0/addlist/+`：补充生僻部件。旧路径 `charset/@0/addlist` 已失效。

---

## 4. mets.schema.yaml —— 虎码二三整句

```yaml
__include: tiger.schema:/
schema: { schema_id: mets, name: 虎码二三整句 }
```

`translator/add_user_dict/user_dict_set/sentence` 均改用 `prism: mets`。编码规则为「1–2 根字 2 码，3–n 根字 3 码」，词库仍为 `tiger`。

其 algebra 使用 `xform/[,-0]//`、`xform/￣.*$//` 和 `*` 派生规则，与主方案的 S2@ 流水线不同。

---

## 5. xumn.schema.yaml —— 虎码原码整句

```yaml
__include: tiger.schema:/
schema: { schema_id: xumn, name: 虎码原码整句 }
```

- `prism: xumn`；
- alphabet 增加 `_` 和 `'`；
- `delimiter: " _"`，手动分词符改为下划线；
- 编码规则为最短首选编码，1 码字后加 `'` 后缀；
- algebra 清洗 `,￣0`、`-`，并保留通配符派生。

---

## 6. 9jianhu.schema.yaml —— 九键虎

自带完整 `engine`，开关只保留中英、拆分、拼音、中英标点、全半角和 U 编。

九键 algebra 分两类：

1. 用选择位字母 `Q/A/D/G/J/M/P/T/X` 区分九键组合，处理四码、三码及更长编码；
2. 将 `[abc]→a`、`[def]→d` … `[qw]→q`，使字母键盘与九键布局兼容。

拼音滤镜使用 `opencc/pinyin.json`，`show_in_comment: true`。

---

## 7. tigress.schema.yaml —— 官虎字词

纯字词方案（`enable_sentence: false`），`initial_quality: 9999`，自带完整 engine。挂载：

- `set_schema_pro`；
- 时间、Unicode、计算器等上游翻译器；
- `yin_add_user`；
- `historyDM / historyDM3 / historySJ`；
- `db`、`chaifen`、`unicode_display` 等过滤器。

`speller` 中 `auto_clear: max_length`、`max_code_length: 4`，`auto_select_pattern` 支持快符与四码唯一上屏。

---

## 8. tiger_en.schema.yaml —— 中英混合翻译器

`table_translator` 专用方案，词库 `tiger_en`。拼写运算由 `虎` 与 `AZtoaz` 两个片段组成，处理拼音清洗、英文大小写派生，被主补丁中的 `table_translator@tiger_en` 使用。

---

## 9. tiger_lookup.schema.yaml —— 拆分反查

只有方案元信息和 `translator.dictionary: tiger_lookup`，没有独立 engine。其作用是确保反查词典参与部署，供 `chaifen.lua` 的 `ReverseLookup("tiger_lookup")` 查询。

---

## 10. wxh_algebra.yaml —— 可复用拼写片段

| 块名 | 作用 |
|------|------|
| `万象虎` | 双拼与辅助码展开（供指令写入，不等同于当前主 schema 的 S2@ 内联实现） |
| `虎码二三整句` | 清洗 `,-0` / `￣` |
| `虎码原码整句` | 清洗 `,￣0` / `-` |
| `九键虎` | 九键映射 |
| `万象五笔` | 五笔兼容与万能 z |
| `通配符` | `*` 派生 |
| `18jian/15jian/14jian` | 键位压缩 |
| `9jian` | 拼音九宫格数字映射 |

`set_schema_pro.lua` 的 `/wxh`、`/mets`、`/xumn`、`/kjzb`、`/shiba` 等指令会引用这些块。

---

## 11. new_symbols.yaml —— 符号表

通过 `punctuator.__include: new_symbols:/symbol_table` 引入，定义全角/半角符号、候选符号列表和成对符号。

5.5 起删除全角与半角两处：

```yaml
'''' : { pair: [ '‘', '’' ] }
```

这样单引号不会被标点处理器抢占，可连续用于手动分词；代价是不再直接由该键产生成对单引号。

---

## 12. default.custom.yaml —— 方案清单补丁

```yaml
patch:
  schema_list:
    - {schema: tiger}
    - {schema: wanxiang_pro}
    - {schema: mets}
    - {schema: xumn}
    #- {schema: 9jianhu}
```

虽然 `default.yaml` 列出了九键虎，但此补丁在生效时会覆盖清单并默认排除九键虎；需要九键时取消注释。补丁优先级高于 `default.yaml`，升级前应备份自己的 custom 文件。

---

**下一篇** → [03 · Lua 模块与关键函数](03-lua-modules.md)
