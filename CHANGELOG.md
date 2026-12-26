# 万象虎 变更日志

> 覆盖层「万象虎改动部分」的版本历史，**最新在上**。
> 每版只记"改了哪些文件、为什么"；原理与排查过程见配套的《万象虎-rime 知识治理》。
> 版本号：`5.x.y`（同一天多次修订递增第三位）→ 跨日或功能变化升次位 → 大版本升首位。
> 基线：5.4 之前无记录；5.9 起基线为上游 `amzxyz/rime-wanxiang` 分支 `wanxiang-tiger-fuzhu`。

---

## 5.9.3　2026-12-26　发版链跑通

- 完整包改为 `wanxianghu_full_5.9.3.zip`（原中文名被 GitHub 吃成 `_full_5.9.2.zip`）。
- 构建 8–9 分钟、205 条目、解压 176 MB；下载验收 README 与 `tiger.schema.yaml` 的 md5 与本地产物一致。
- 后续由 GitHub Actions 自动出包，tag 即版本。

## 5.9.2　2026-12-26　GitHub 自动出包首次成功

- 工作流补 `permissions: contents: write`（新仓库默认只读，缺它 Release 无附件）。
- 产物首次挂上 Release，但资产名中文被替换，见 5.9.3。

## 5.9.1　2026-12-26　覆盖审计与修复

打包前用三方 md5 审计（5.8 原件 / 新包 / 18.4.2），发现 1 个真问题 + 3 类漏搬：

- `README.md` 被上游版顶掉 → 恢复为自有版本。
- `dicts/lianxiang.pro`、`dicts/shici.pro` 曾被误判"上游已删"，实际是**拼音方案必须用带码版**，
  漏搬 35 MB 导致 `wanxiang_pro` 静默缺词库 → 恢复并改回 `wanxiang_pro.dict.yaml` 的 import。
- 恢复 `dicts/cn&en`（中英混输）、`custom_phrase.txt`、`变更说明_5.4~5.7` 等历史文件。
- 交付拆成两个包：`_patch_`（108 文件 / 36 MB，需合上游）与 `_full_`（184 文件 / 66 MB，解压即用），
  验证「上游 + patch == full」零差异。

## 5.9　2026-12-26　合并上游 18.4.2

**本版性质**：覆盖层。解压覆盖到 18.4.2 的 `wanxiang-tiger-fuzhu` 分支上使用，虎码配置/自有 lua/主题资源全部保留。

**上游 15.9.10 → 18.4.2 影响本方案的结构变化**

1. db 路径去掉 `lua/` 前缀：`lua/predict`→`predict`、`lua/sequence`→`sequence`、`lua/stats`→`stats`
2. opencc 从 `lua/data/*.txt` 迁到 `opencc/wanxiang/*.ocd2`
3. `custom_phrase` 从 translator 改为 lua filter
4. filters 10→15 项、translators 16→17 项（所有 `@beforeN` 错位）
5. 改名：`set_schema`→`set_input_types`、`unicode`→`unicode_conversion`、`number_translator`→`number_conversion`
6. `charset` 段 → `charset_filter`（list 结构）
7. 新增 lua：`super_symbols` / `random_tools` / `bit` / `custom_phrase` / `unicode_conversion`

**本版实际改动**

1. `tiger.schema.yaml` 的 switches 改为完整单表（25 项：上游 15 + 虎码专用合并去重）。
   ⚠️ 不能再用 `switches/+` 追加——实测会重复定义（`chaifen`/`pinyin` 各出现两次），整表解析异常、**所有候选为空**。
2. `wanxiang_pro.custom.yaml` 同步同一份开关表。
3. engine 挂载重算：filters 整表重写（上游 15 + 自有 8，`uniquifier` 收尾）；translators 用 `@before1/@before6/@before11`；processors `@before1` 挂 `quick_symbol_text2`。
4. `english_word` → `english`（上游改名，`db.lua` / `switch_translator.lua` 已同步）。
5. `force_upper_aux.lua` 修 API（不改则每次按键报 `attempt to call a nil value`）：
   `is_function_mode_active` → `is_function_mode`，`s2t_conversion` 并入 `is_special_mode`。
6. `super_processor.lua` 用 18.4.2 版并重新移植自有改动：`[9]` 五种切分、`[10]` 扩成 7 种、`>10` 码改递归枚举全部 2/3 混合切法。
7. `charset_filter/@0/addlist` 补生僻部件串（原 `charset/@0/addlist` 写法已失效）。
8. `wanxiang_lookup.key: "‡"` 同时把 `‡` 加进 `speller/alphabet`（原来漏加，一直不生效）。
9. `default.yaml`：5 个方案清单 + 两行快捷键（沿用自有）。
10. `wanxiang_pro.dict.yaml`：保留 18.4.2 七张词库，补回 `dicts/lianxiang.pro`、`dicts/shici.pro`，加 `zuci/ext`、`zuci/moegirl`。
11. **`zuci/` 组句词表按 18.4.2 重建**（原库由旧版 dicts 去编码而来，词条落后）：
    - `zuci/jichu.pro` 147.4 万 → **157.5 万**条，权重同步新版（如「阿爸」275→716）
    - `zuci/diming.pro` 7.1 万 → **8.9 万**条
    - `zuci/duoyin.pro` 5389 → **4355** 条（新版本身精简，另合并重复 94）
    - `lianxiang` / `shici` / `moegirl` / `renming` / `ext` / `wuzhong`：18.4.2 无对应源，保留原样
    - 规则：只留 `text + weight` 两列，同词多条取最大权重
    - 验证：`tiger.table.bin` 117 MB → **124 MB**，新词条已进词典

**关键澄清（修正早期说法）**

`zuci/*` **不是**"不参与出词的死文件"，而是虎码组句的根基词表（无编码，靠 `tiger_dicts` 提供编码）。
反之把 `wanxiang_pro` 指向 `zuci/` 才是错的——拼音方案必须用 `dicts/` 的带码版。两个方向都不能走反。

**实测（librime 1.11.2 + lua）**

- `tiger`：`q` → 都；`coho/` → 不知道；`{Tab}` → `C'OD H'`
- `wanxiang_pro`：`ni` → 你·泥·拟·腻·逆·奶茶
- `mets` / `xumn` / `9jianhu` 均能加载，无 lua 报错
- 约 1 万条 `Encode failure` 与 5.8 同量级，来自拼音词库生僻字，不影响出词

**部署注意**

1. 解压到新目录后必须让 build 重建，否则虎码 prism 不更新。
2. 首次冷启动产生约 1 万行日志，Trime 把日志塞进 PendingIntent 超过 1 MB 会崩（`TransactionTooLargeException`，非方案问题）
   → 建议同名目录覆盖（复用 build），或解压后先删 `build/`。

## 5.8　2026-12-26　候选凝固热键 F1 → Tab

- `tiger.schema.yaml` 末尾追加 `force_upper_aux/hotkey: "Tab"`（自有文件，天然覆盖上游值）。
- `wanxiang_pro.custom.yaml` 的 patch 追加 `force_upper_aux/hotkey: "Tab"`（上游 schema 保持 `F1` 不动）。
- 原因：安卓软键盘没有 F1 键，手机上无法触发候选凝固。
- 实测：`am00{Tab}` → `[AM]` 门；`am00am00{Tab}{Tab}` → `[AM am⁴]` 门门。
- 若 Tab 被键盘占用，换成 `hotkey: "Control+j"` 之类即可。

## 5.7　2026-12-26　switch_translator 注释治理 + 两处副作用修正

- `lua/switch_translator.lua`（14.3 KB → 约 17 KB）：结构重排（剥离注释后与 5.6 逻辑等价），
  另修两处：① comment 拼接在 tag 为空的尾随空格；② 删除无效的 `nc.preedit = cand.preedit or nc.preedit`（插桩实测 preedit 由 `super_comment_preedit` 重建，不读该字段）。
- `lua/yin.lua`：`seg.start` → `seg._start`（统一全串绝对偏移）；comment 参数由数字改为 `""`；
  文件头标注**孤儿文件**（无 schema 引用，`wanxiang_pro` 的拼音由原生 `script_translator` 提供）。
- 明确不动：yin 源排除 `wanxiang_pro`、sentence 上限 50/1（双通道设计，非 bug）；`check_input` 拦截；quality 公式与 300 同权重（待办）。
- 回归：12/20/40 码、4 种开关组合、双方案互切，单次输入 ≤ 90 ms，无报错。

## 5.6　2026-12-26　force_upper_aux 修复版

- 新增 `lua/wanxiang/force_upper_aux.lua`（7,416 B）：按 hotkey 把首选逐字翻成"唯一码"写回输入串（`dict:lookup` → 删 `,` `￣` `0` → 截 `-` 之前 → 转大写）。
- 相对作者原版（7,915 B）修三处：① 二次按键失效（改为冻结 `freeze_codes/freeze_cuts/freeze_base`，偶数次回退一字）；② 长串丢尾（逐字取码并保留未处理尾部）；③ 补 `ctx.caret_pos`。
- 实测：`am{F1}`→`[AM]` 门；`jxyx{F1}`→`[JX]` 你；`am00am00{F1}{F1}`→`[AM am⁴]` 门门。
- 遗留：547 个重码字（3 码如 `NSN` = 辦/辩/辯）凝固后仍多候选。

## 5.5　2026-12-26　algebra 五阶段 + 分词表补全 + 删引号映射

覆盖/新增 8 个文件，其余与 5.4 逐字节一致：

- `lua/switch_translator.lua`（7,826 → 14,326 B）：候选坐标改为全串绝对偏移并加边界钳制。
- `lua/quick_symbol_text2.lua`（6,733 → 5,760 B）：`false` 哨兵改 `""`，消除 `number expected, got boolean`。
- `tiger.schema.yaml`（4,349 → 5,989 B）：algebra 重写为 `S2@` 五阶段流水线。
- `mets` / `9jianhu` / `xumn.schema.yaml`：仅 prism 缩进 4→2 空格，语义等价。
- `new_symbols.yaml`：删除 `full_shape` / `half_shape` 两处 `'''': {pair: ['‘','’']}`，
  解除 punctuator 对 `'` 的抢占，使手动分词可连续触发；代价是该键不再输出成对引号（可用 `/jz` 替代）。
- `lua/wanxiang/super_processor.lua`：`SEG_PATTERNS` 补 `[9]`（5 项）、`[10]` 扩 7 项，`N>10` 改枚举 2/3 全排列。
- 实测：9 码 5 种切分循环闭合（周期 6）、10 码 7 种、11 码出现含 3 码段的混合切分；`'` 不再被标点吞。

## 5.4　基线

此后所有版本均以 5.4 的目录快照为起点，逐字节比对未变文件。

> （注：部分内容由豆包 AI 生成）
