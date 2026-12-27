# 01 · 整体架构与运行原理

本篇解释「万象虎」在 Rime 体系中的位置、仓库分层，以及一次按键到候选上屏的完整链路。分析基线为 GitHub `main` 的 `v5.9.4`。

---

## 1. Rime 的运行模型

Rime（librime）是**配置驱动**的输入法引擎。一个方案通过 YAML 规定四类组件的执行顺序：

```text
processors  →  segmentors  →  translators  →  filters
（处理器）      （分段器）       （翻译器）        （过滤器）
```

| 阶段 | 职责 | 本项目例子 |
|------|------|-----------|
| **processor** | 处理原始按键，可改写输入、触发模式或上屏 | `force_upper_aux`、`quick_symbol_text2`、`super_processor`、`speller` |
| **segmentor** | 切分输入串并打上 `tag`，决定后续由谁翻译 | `abc_segmentor`、`matcher`、`affix_segmentor@yin_add_user` |
| **translator** | 针对输入段产生候选 | `switch_translator`、`table_translator`、`script_translator`、`new_statistics` |
| **filter** | 对候选流做增删改、注释和排序 | `db`、`temporary_word`、`chaifen`、`auto_commit`、`uniquifier` |

组件可由 librime 内置提供，也可来自 Lua：

```yaml
engine:
  processors:
    - lua_processor@*quick_symbol_text2
  translators:
    - lua_translator@*switch_translator
  filters:
    - lua_filter@*db
```

### `@*` 前缀的含义

- `lua_xxx@name`：直接加载对应 Lua 模块。
- `lua_xxx@*name`：从上游 **`rime.lua` 注册的全局组件名**取得实现。

本仓库大量使用 `@*name`，因此补丁层必须与含 `rime.lua` 和上游运行库的基础方案合并。Release 的 `wanxianghu_full_*.zip` 已完成这一步。

---

## 2. 仓库的分层结构

```text
┌─────────────────────────────────────────────────────────┐
│ L6  交付与维护层                                         │
│     .github/workflows/build-full.yml / CHANGELOG.md      │
│     工具/校验覆盖.py / custom/patch方法论.md              │
├─────────────────────────────────────────────────────────┤
│ L5  入口配置层                                            │
│     default.yaml / default.custom.yaml                   │
├─────────────────────────────────────────────────────────┤
│ L4  方案定义层                                            │
│     tiger / mets / xumn / 9jianhu / tigress / tiger_en   │
│     *.schema.yaml 与 wanxiang_pro.custom.yaml            │
├─────────────────────────────────────────────────────────┤
│ L3  逻辑扩展层（Lua）                                     │
│     lua/*.lua 与 lua/wanxiang/*.lua                      │
├─────────────────────────────────────────────────────────┤
│ L2  数据层                                                │
│     tiger_dicts/ / zuci/ / dicts/ / custom_phrase/       │
│     opencc/ / new_symbols.yaml / wxh_algebra.yaml        │
├─────────────────────────────────────────────────────────┤
│ L1  呈现层                                                │
│     *.trime.yaml / custom/主题 / soundeffect/ / backgrounds│
└─────────────────────────────────────────────────────────┘
```

---

## 3. 引擎管线的实际内容

### 3.1 主方案与拼音方案

[tiger.schema.yaml](https://github.com/zhhwux/wxzhh/blob/main/tiger.schema.yaml) 第一行：

```yaml
__include: wanxiang_pro.schema.yaml:/
```

它继承上游万象拼音方案，再覆盖虎码开关、词库和拼写运算。虎码组件的挂载集中在 [wanxiang_pro.custom.yaml](https://github.com/zhhwux/wxzhh/blob/main/wanxiang_pro.custom.yaml)。

5.9 合并上游 18.4.2 后，管线有两个关键变化：

1. `processors` 改为 `@before1`，使 `quick_symbol_text2` 紧跟上游 `force_upper_aux`；
2. 上游 `filters` 从 10 项增至 15 项，因此不再用零散 `@beforeN`，而是**整表重写 filters**。

核心挂载如下：

```yaml
patch:
  engine/processors/@before1: lua_processor@*quick_symbol_text2
  engine/segmentors/@before4: affix_segmentor@yin_add_user

  engine/translators/@before1: lua_translator@*switch_translator
  engine/translators/@before6: lua_translator@*set_schema_pro
  engine/translators/@before11: lua_translator@*new_statistics
  engine/translators/+:
    - lua_translator@*wj
    - table_translator@tiger_en
    - script_translator@yin_add_user
    - history_translator@historyDM
    - history_translator@historyDM3
    - history_translator@historySJ

  engine/filters:
    - lua_filter@*wanxiang.charset_filter
    - lua_filter@*wanxiang.super_lookup
    - lua_filter@*wanxiang.custom_phrase
    - lua_filter@*wanxiang.user_predict*F
    - lua_filter@*wanxiang.auto_phrase
    - lua_filter@*db
    - lua_filter@*wanxiang.super_comment_preedit
    - lua_filter@*temporary_word
    - simplifier@s2t
    - simplifier@s2hk
    - simplifier@s2tw
    - simplifier@emoji
    - lua_filter@*wanxiang.super_replacer
    - lua_filter@*wanxiang.super_english*F
    - lua_filter@*wanxiang.super_filter
    - lua_filter@*wanxiang.super_sequence*F
    - lua_filter@*read
    - lua_filter@*auto_commit
    - lua_filter@*chaifen
    - lua_filter@*unicode_display
    - lua_filter@*switch_filter
    - uniquifier
```

> **维护约束**：以后上游新增 filter 时，这张整表也要同步补入，否则该上游能力会被补丁遮蔽。`new_statistics` 从 5.9 起正式挂载到 `@before11`。

### 3.2 九键虎（9jianhu）

[9jianhu.schema.yaml](https://github.com/zhhwux/wxzhh/blob/main/9jianhu.schema.yaml) 自带完整 `engine`，显式列出：

```text
processors : quick_symbol_text2, super_processor, partial_commit, super_sequence,
             super_tips, ascii_composer, recognizer, key_binder, lua key_binder,
             speller, punctuator, selector, navigator, express_editor
segmentors : ascii_segmentor, matcher, abc_segmentor,
             affix_segmentor@add_user_dict, punct_segmentor, fallback_segmentor
translators: punct_translator, script_translator, shijian, unicode,
             number_translator, super_calculator, user_dict_set, add_user_dict
filters    : temporary_word, chaifen, simplifier@pinyin, unicode_display,
             switch_filter, uniquifier
```

其中 `super_processor` 的定制实现已随仓库提供；`partial_commit`、`super_sequence`、`super_tips`、`shijian`、`unicode` 等仍由上游补齐。

### 3.3 官虎字词（tigress）

[tigress.schema.yaml](https://github.com/zhhwux/wxzhh/blob/main/tigress.schema.yaml) 也自带完整引擎，是纯字词方案，同时作为 `tiger` 的 `dependencies` 和 `char_word` 词典来源。

---

## 4. 一次输入的完整数据流

```mermaid
sequenceDiagram
    participant U as 用户
    participant P as processors
    participant S as segmentors
    participant T as translators
    participant F as filters
    participant D as 词库/Lua

    U->>P: 敲入编码或功能键
    P->>P: force_upper_aux / super_processor / speller 处理
    P->>S: 提交输入串
    S->>S: 分段并设置 tag
    S->>T: 按 tag 派发
    T->>D: switch_translator 按需创建子翻译器
    D-->>T: 虎单/虎词/虎句/音码/英文候选
    T->>F: 候选流
    F->>D: db 查重码/简词/英文/注音
    F->>D: chaifen 查 tiger_lookup 补拆分
    F->>F: temporary_word / auto_commit / switch_filter
    F-->>U: 候选列表或直接上屏
```

关键设计：

- **控制性生产**：`switch_translator` 在查询子翻译器之前判断开关和输入条件，而不是事后过滤全部候选。
- **实例隔离**：子翻译器以 `schema_id@name` 缓存，避免切换方案后沿用旧 `prism`。
- **坐标契约**：重制候选使用 `seg._start/seg._end` 的全串绝对偏移。
- **长输入保护**：非 `wanxiang_pro` 的虎句源只接受 `^[a-z]+$`，规避特殊字符引发的深回溯。
- **过滤器职责**：`db`、`temporary_word`、`chaifen` 等继续负责候选补充与注释，不承担主要开关调度。

---

## 5. 关键配置的继承与覆盖关系

```text
default.yaml
  ├─ schema_list: [tiger, wanxiang_pro, mets, xumn, 9jianhu]
  ├─ menu / switcher / ascii_composer / recognizer / key_binder
  └─ default.custom.yaml 可再次覆盖 schema_list

上游 wanxiang_pro.schema.yaml（本仓库不含）
  ├─ 定义万象拼音 engine / 词库 / 模型
  ├─ 被 wanxiang_pro.custom.yaml 打补丁
  └─ 被 tiger.schema.yaml __include 继承

tiger.schema.yaml
  ├─ 完整 switches 单表（上游 + 虎码，共 25 项）
  ├─ translator / yin_engine / user_dict_set / add_user_dict / char_word
  ├─ S2@ 五阶段 algebra
  ├─ force_upper_aux/hotkey: Tab
  └─ dependencies: [tiger_en, tiger_lookup, tigress]

mets.schema.yaml    → 继承 tiger，改 prism 与 algebra
xumn.schema.yaml    → 继承 tiger，改 prism、delimiter 与 alphabet
9jianhu.schema.yaml → 继承 tiger，但整体重写 engine 与九键 algebra
```

`__include` 先递归展开，`*.custom.yaml` 再对展开后的最终配置打补丁；部署后可在 `build/` 查看最终形态。

---

## 6. 依赖关系图

```mermaid
graph TD
    tiger[tiger.schema.yaml<br/>万象虎]
    wx[wanxiang_pro.schema.yaml<br/>上游·万象拼音]
    mets[mets.schema.yaml]
    xumn[xumn.schema.yaml]
    nine[9jianhu.schema.yaml]
    tigress[tigress.schema.yaml]
    ten[tiger_en.schema.yaml]
    tlook[tiger_lookup.schema.yaml]

    tiger -->|__include| wx
    mets -->|__include| tiger
    xumn -->|__include| tiger
    nine -->|__include| tiger
    tiger -.dependencies.-> tigress
    tiger -.dependencies.-> ten
    tiger -.dependencies.-> tlook

    tiger -.dict.-> tigerdict[(tiger.dict.yaml)]
    tigerdict --> zuci[(zuci/)]
    tigerdict --> td[(tiger_dicts/)]
    tiger -.char_word.-> tigressdict[(tigress.dict.yaml)]
    tiger -.yin.-> wxd[(wanxiang_pro.dict.yaml)]
    wxd --> dicts[(上游+本仓库 dicts/)]
    tlook -.dict.-> tlookd[(tiger_lookup.dict.yaml)]

    force[lua/wanxiang/force_upper_aux.lua] -.ReverseLookup.-> tigerdict
    chaifen[lua/chaifen.lua] -.ReverseLookup.-> tlookd
    db[lua/db.lua] -.读.-> chongma[(chongma_*.txt / zhuyin*.txt)]
    temporary[lua/temporary_word.lua] -.读.-> codetable[(tiger_code_table.lua)]
```

---

## 7. 哪些内容仍依赖上游

5.9 之后，`tiger_dicts/`、`zuci/`、部分 `dicts/`、`super_processor.lua` 和 `force_upper_aux.lua` 已直接入库，但下列内容仍由上游提供：

| 上游依赖 | 用途 |
|----------|------|
| `wanxiang_pro.schema.yaml` | 拼音根方案及基础 engine |
| `rime.lua` | 注册 `lua_*@*name` 组件 |
| `wanxiang/wanxiang.lua`、`wanxiang/userdb.lua` | 公共工具与 LevelDB 封装 |
| `wanxiang.*` 过滤器、`super_sequence`、`super_tips`、`partial_commit` 等 | 上游候选处理与交互 |
| 时间、Unicode、金额、计算器等上游 Lua | 扩展输入功能 |
| `dicts/zi.pro`、`jichu.pro`、`duoyin.pro`、`diming.pro`、`mingren.pro`、`yiren.pro` 等 | 拼音主词库 |
| `opencc/wanxiang/*.ocd2` | 上游 18.4.2 转换数据 |
| 语言模型及相关运行数据 | 整句组句 |
| `predict/`、`sequence/`、`stats/` 等上游数据目录 | 预测、调序、统计 |

GitHub Actions 通过固定上游提交 `f74f44995e97e45a45ccdfff8f0004b71ddc4c39` 来消除版本漂移。详见 [06-部署与运行](06-deployment.md)。

---

**下一篇** → [02 · 方案配置详解](02-schemas.md)
