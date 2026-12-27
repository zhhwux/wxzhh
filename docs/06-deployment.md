# 06 · 部署与运行

本篇说明如何让「万象虎」真正跑起来：依赖关系、目录合并、部署步骤、平台差异与排错。

---

## 1. 前置认知：仓库是补丁层，Release 可提供完整包

[README.md](https://github.com/zhhwux/wxzhh/blob/main/README.md) 仍说明 GitHub 更新需与带模型的 `rime-wanxiang-tiger-fuzhu` 方案合并。因此，**GitHub 源目录本身仍是补丁层**：手工使用源码时，必须与上游 `amzxyz/rime-wanxiang` 的 `wanxiang-tiger-fuzhu` 基线合并。自 5.9 起基线为上游 **18.4.2**，工作流固定使用提交 `f74f44995e97e45a45ccdfff8f0004b71ddc4c39`。

但 [Release](https://github.com/zhhwux/wxzhh/releases) 自动产物 **`wanxianghu_full_<版本>.zip` 已经包含“上游 + 本补丁层”**，解压即可部署，无需再次合并。只有单独取得的补丁源目录或历史 `_patch_` 包才需要补上游。

### 手工合并时仍需由上游补齐的依赖

| 文件/目录或模块 | 作用 | 缺失后果 |
|---------------|------|---------|
| `wanxiang_pro.schema.yaml` | 万象拼音根方案 + 完整 engine | tiger `__include` 失败，方案无法加载 |
| `rime.lua` | 注册 `lua_*@*name` 全局组件 | 所有 `@*` 组件找不到，输入无候选 |
| `lua/wanxiang/wanxiang.lua`、`lua/wanxiang/userdb.lua` | 工具库 + LevelDB 封装 | `db`/`set_schema_pro`/`temporary_word` 报错 |
| `shijian`、`unicode_conversion`、`number_conversion`、`super_calculator` | 时间/Unicode/金额/计算器 | 对应功能缺失 |
| `super_sequence`、`super_tips`、`partial_commit`、`key_binder`（Lua）等上游组件 | 万象超级处理器族 | 方案加载失败或调序等功能失效 |
| 补丁层未包含的 `dicts/*.pro`，如 `zi.pro`、`jichu.pro`、`cuoyin.pro`、`duoyin.pro`、`diming.pro`、`mingren.pro`、`yiren.pro` | 拼音字表、基础词、错音、多音、地名、人名等 | 拼音缺词或词典编译失败 |
| 语言模型（`*.gram` 等） | 整句组句 | 整句质量下降或不可用 |

`tiger_dicts/`、9 个 `zuci/` 词表以及 6 个新增 `dicts/` 词表均已入库，不能再把它们整体描述为“仓库外依赖”。

---

## 2. 目录合并映射

使用 `_full_` 完整包时，以下合成已经完成。只有从 GitHub 补丁层手工部署时，才需按下表覆盖到上游用户目录：

```
补丁层文件/目录                         合并后位置
────────────────────────────────────────────────────────────────
default.yaml                           → <Rime>/
default.custom.yaml                    → <Rime>/
tiger.schema.yaml                      → <Rime>/
mets.schema.yaml                       → <Rime>/
xumn.schema.yaml                       → <Rime>/
9jianhu.schema.yaml                    → <Rime>/
tigress.schema.yaml                    → <Rime>/
tiger_en.schema.yaml                   → <Rime>/
tiger_lookup.schema.yaml               → <Rime>/
wanxiang_pro.custom.yaml               → <Rime>/（覆盖基础版本，注意维护其 patch）
tiger.dict.yaml                        → <Rime>/
tigress.dict.yaml                      → <Rime>/
tiger_en.dict.yaml                     → <Rime>/
tiger_lookup.dict.yaml                 → <Rime>/
wanxiang_pro.dict.yaml                 → <Rime>/（覆盖基础版本）
new_symbols.yaml                       → <Rime>/
wxh_algebra.yaml                       → <Rime>/
lua/                                   → <Rime>/lua/（与上游 lua/ 合并）
tiger_dicts/                           → <Rime>/tiger_dicts/（保持原名）
dicts/                                 → <Rime>/dicts/（与上游词库合并，勿删除其他文件）
zuci/                                  → <Rime>/zuci/（9 个组句词表已入库）
custom_phrase/                         → <Rime>/custom_phrase/
custom_phrase.txt                      → <Rime>/custom_phrase.txt
opencc/                                → <Rime>/opencc/（与上游 opencc/ 合并）
soundeffect/                           → 同文用户目录 soundeffect/
backgrounds/                           → 同文用户目录 backgrounds/
万象虎.trime.yaml                       → 同文用户目录
custom/万象虎_中文.trime.yaml            → 同文用户目录（按需）
custom/旧_万象虎.trime.yaml              → 同文用户目录（按需）
sdcard/android/rime/lua/data/charset.reverse.bin
                                       → Android 实际 Rime 用户目录的同相对路径
```

> `cn_dicts_tiger/` 已正式改名并以 [tiger_dicts/](https://github.com/zhhwux/wxzhh/tree/main/tiger_dicts) 入库，内部引用也使用该路径，**不再需要部署时再次改名**。词表路径见 [tiger.dict.yaml](https://github.com/zhhwux/wxzhh/blob/main/tiger.dict.yaml) 与 [tigress.dict.yaml](https://github.com/zhhwux/wxzhh/blob/main/tigress.dict.yaml)。

---

## 3. Custom Patch 维护要点

维护自定义配置时，先阅读仓库内的 [custom/patch方法论.md](https://github.com/zhhwux/wxzhh/blob/main/custom/patch方法论.md)：

- 优先级为 **`custom.yaml` > `schema.yaml` > `default.yaml`**；应给目标方案建立对应的 `*.custom.yaml`。
- `__include` 等引用会先递归展开，`build/` 中可以看到最终态；Custom Patch 针对该最终态，不能直接 patch 一个 `__include` 段落本身。
- 同一 custom 文件顶层只能有**一个** `patch:`。
- 局部修改使用 `key/subkey` 路径，如 `menu/page_size: 10`；直接给 `key` 赋整张表会覆盖其原有全部内容，而不是只改其中一项。
- `key/+` 用于列表追加；`@beforeN` 在索引 `N` 前插入，`@N` 替换索引 `N`，列表均从 **0** 开始计数。
- `*.dict.yaml` **不能使用 Custom Patch**；词典内容或聚合关系需直接维护词典文件。
- `engine` 下 processors、segmentors、translators、filters 的**顺序会影响行为**，插入前必须核对最终列表的位置。
- [wanxiang_pro.custom.yaml](https://github.com/zhhwux/wxzhh/blob/main/wanxiang_pro.custom.yaml) 当前对 `engine/filters` 采用**整表重写**；上游以后新增 filter 时，必须把新项同步补进这张表，并继续保持 `uniquifier` 收尾，不能只升级上游后直接使用旧表。

---

## 4. 桌面端部署（小狼毫 / 鼠须管 / fcitx5-rime）

### 4.1 定位用户目录
| 平台 | 路径 |
|------|------|
| Windows（小狼毫） | `%APPDATA%\Rime`（右键托盘 → 用户文件夹） |
| macOS（鼠须管） | `~/Library/Rime` |
| Linux（fcitx5-rime） | `~/.local/share/fcitx5/rime`（ibus-rime：`~/.config/ibus/rime`） |

### 4.2 获取与部署步骤
1. **推荐**：从 [Release](https://github.com/zhhwux/wxzhh/releases) 下载 `wanxianghu_full_<版本>.zip`。该包已合成上游与补丁层，无需再安装或合并基础工程。若使用 GitHub 源目录，则先按 [§2 映射](#2-目录合并映射) 与指定上游基线合成。
2. 备份现有用户数据，将完整包解压内容放入上表的用户目录；桌面端无需部署 Trime 主题、音效及 `sdcard/` 示例数据。
3. **重新部署**：
   - 小狼毫：托盘右键 →「重新部署」；
   - 鼠须管：菜单 →「Deploy」/ `rime_deployer`；
   - Linux：`fcitx5-remote -r` 或重启 fcitx5；
4. `Ctrl+\`` 打开方案选单，选择「万象虎」。

### 4.3 首次部署与 `build/`
大词库首次编译可能需要较长时间，属正常现象，应等待部署完成。[CHANGELOG.md](https://github.com/zhhwux/wxzhh/blob/main/CHANGELOG.md) 特别提示：解压到**全新目录**时必须让 `build/` 重新生成，否则虎码 `prism` 可能不更新；不要把旧编译缓存当作必须保留的用户数据。

---

## 5. 移动端部署（同文输入法 Trime）

1. 同文设置 →「用户数据目录」，确认实际路径；通常可能是 `/storage/emulated/0/rime/` 或应用私有目录，以设置页为准。
2. 解压 `_full_` 完整包，将方案、`tiger_dicts/`、`dicts/`、`zuci/`、`lua/`、`opencc/`、`custom_phrase.txt` 等放入用户目录；`tiger_dicts/` 保持原名。按键音使用 `soundeffect/`，不再是 `sound/`。
3. 将 [万象虎.trime.yaml](https://github.com/zhhwux/wxzhh/blob/main/万象虎.trime.yaml) 放入用户目录；也可按需选用 [custom/万象虎_中文.trime.yaml](https://github.com/zhhwux/wxzhh/blob/main/custom/万象虎_中文.trime.yaml) 或 [custom/旧_万象虎.trime.yaml](https://github.com/zhhwux/wxzhh/blob/main/custom/旧_万象虎.trime.yaml)。
4. 若使用随包 Android 预置数据，将 `sdcard/android/rime/` 下内容按相同相对路径合入实际用户目录，包括 [charset.reverse.bin](https://github.com/zhhwux/wxzhh/blob/main/sdcard/android/rime/lua/data/charset.reverse.bin)。
5. 设置 →「输入法」→ 选择方案「万象虎」；需要字母朗读时，在「虚拟键盘 → 按键效果 → 自定义按键音」选择 `abc`。
6. 如需背景图，在 `backgrounds/` 放 `background.png`，背景配色说明为「**万象虎 / 简明**」。
7. 点击「部署」。

> [CHANGELOG.md](https://github.com/zhhwux/wxzhh/blob/main/CHANGELOG.md) 提醒：解压到新目录需让 `build/` 重建。Trime 首次冷启动可能产生约一万行日志，日志放入 `PendingIntent` 后超过约 1 MB 时可能触发 `TransactionTooLargeException`；这不是方案逻辑本身崩溃。CHANGELOG 建议采用**同名目录覆盖以复用 `build/`**，或**解压后先删除 `build/` 再部署**。

---

## 6. 完整包自动构建与校验（维护者）

### 6.1 GitHub Actions：`.github/workflows/build-full.yml`

[build-full.yml](https://github.com/zhhwux/wxzhh/blob/main/.github/workflows/build-full.yml) 由推送 **`v*` tag** 或 **`workflow_dispatch`** 手动触发，流程如下：

| 步骤 | 行为 |
|------|------|
| checkout | 将本仓库作为补丁层检出到 `patch/` |
| fetch 上游 | 拉取 `amzxyz/rime-wanxiang` 的固定提交 `f74f44995e97e45a45ccdfff8f0004b71ddc4c39`，对应 `wanxiang-tiger-fuzhu` 18.4.2 基线 |
| rsync 合成 | 先复制上游到 `out/`，再将 `patch/` 覆盖合成；排除 `.git`、`.github`、`.gitignore` 和 `wanxianghu_full_*.zip` |
| 体检 | 检查关键方案、词典和 Lua 文件，并验证 `tiger.schema.yaml` 包含 `switches:` |
| zip | 生成 `wanxianghu_full_<版本>.zip`，tag 版本号会去掉开头的 `v` |
| Release | tag 构建自动发布 Release，说明完整包解压直接部署、无需再合并 |
| artifact | 上传同名构建产物，保留 **14 天** |

完整包等于“上游 + 本补丁层”。[CHANGELOG.md](https://github.com/zhhwux/wxzhh/blob/main/CHANGELOG.md) 记录过的 **`_patch_` 包仍需合并上游**，不要与 `_full_` 完整包混淆。

### 6.2 打包前覆盖校验：`工具/校验覆盖.py`

使用 [校验覆盖.py](https://github.com/zhhwux/wxzhh/blob/main/工具/校验覆盖.py) 对比旧版、新包和上游三方文件：

```bash
cd 工具
python3 校验覆盖.py <旧版目录> <新包目录> <上游目录>
```

- **`OVERWRITTEN`**：旧版中的自有文件在新包里变成了上游版本，即自有文件被上游顶掉，需要人工决定是否恢复。
- `MISSING`：旧版文件在新包中缺失；没有覆盖问题时输出 `OK`。

---

## 7. 运行时行为说明

| 行为 | 触发 | 模块 |
|------|------|------|
| 首次启动建库 | 检测到版本/签名变化 | `db.lua`、`temporary_word.lua` |
| 4 码唯一上屏 | 虎句关、虎单/词开 | `auto_commit.lua` |
| 重复上屏历史写入文件 | iOS 每次上屏后保存，模块退出时再次保存 | `quick_symbol_text2.lua` |
| 阅读进度落盘 | `/re` 阅读时 | `read.lua` |
| 速度统计落盘 | `/en` 结束时 | `new_statistics.lua` |
| 方案切换写文件 | `/wxh` 等 | `set_schema_pro.lua` |

---

## 8. 排错指南

| 现象 | 可能原因 | 排查 |
|------|---------|------|
| 方案列表里没有「万象虎」 | `default.yaml` 的 `schema_list` 未含，或未部署 | 检查 [default.yaml](https://github.com/zhhwux/wxzhh/blob/main/default.yaml#L8)，重新部署 |
| 打字无候选 / 报 Lua 错误 | 缺 `rime.lua` / `wanxiang/*`，或 `@*` 组件未注册 | 使用完整包，或确认手工合并的上游依赖完整；查看日志 |
| tiger 方案加载失败 | 缺 `wanxiang_pro.schema.yaml` | 使用 `_full_` 包，或合并指定上游基线 |
| 拼音静默缺词 | `lianxiang.pro`、`shici.pro` 等带码词库缺失，或误用 `zuci/` 无码版 | 按 [wanxiang_pro.dict.yaml](https://github.com/zhhwux/wxzhh/blob/main/wanxiang_pro.dict.yaml) 核对 `dicts/` 文件与编码列 |
| 拆分不显示 | `chaifen` 关闭 / 词典未编译 | `Ctrl+z` 开启；确认 `tiger_lookup` 已部署 |
| 4 码不自动上屏 | 虎句未关、或开关关闭 | `Ctrl+a` 关虎句；检查 `char_word/four_auto_commit` |
| 重码替换不生效 | `chongma_on/off` 状态、或源文件签名未变 | 检查开关；删除 `lua/collision_*` 缓存重启 |
| 注音不显示 | `pinyin` 关闭 / 缺 `zhuyin*.txt` | `Ctrl+y` 开启；确认数据文件存在 |
| 指令无效 | 当前方案是 `wanxiang_pro`（禁用）或未重新部署 | 切到 tiger；部署后再试 |
| 简词码错误 | 码表版本旧 / `enum/jianci` 不匹配 | 删除 `lua/tiger_code` 库重建；核对 `1230/1234` |
| iOS 简词丢失 | 仅内存保存 | 确认写入 `Documents/rime_user_words.lua`；检查权限 |
| 同文无法加载主题 | 主题文件位置/命名错误 | 将根目录主题或 `custom/` 中所需主题放入同文用户目录并选择 |
| Trime 冷启动崩溃并出现 `TransactionTooLargeException` | 首次编译日志过大 | 参见 §5 的 `build/` 处理建议，并检查是否使用新目录 |

日志位置：
- 小狼毫：`%TEMP%\rime.weasel.*.INFO`。
- 通用：用户目录下 `*.log`；本项目另外记录 `lua/data/db_rebuild.log`。

---

## 9. 升级与迁移

1. **保留用户数据**：`custom_phrase/`（尤其 `user.txt`、`zaoci.txt`、`jianci.lua`）、`lua/read_state.txt`、`lua/input_stats.lua`、各 LevelDB 目录。
2. **`default.custom.yaml` 是你的私人配置**，升级时**不要覆盖**（README §6.22 说明它不会被更新覆盖）。
3. 升级方案文件后**重新部署**；LevelDB 会按版本自动重建。若解压到全新目录，按 §4.3 和 §5 处理 `build/`，避免复用不匹配的虎码编译结果。
4. 若方案切换指令曾改写 `*.custom.yaml`，升级前备份这些文件，升级后按需重设。
5. 从旧目录升级时，`tiger_dicts/` 已是正式目录名，`soundeffect/` 取代 `sound/`；不要继续执行旧版改名步骤。OpenCC 的 `hu_cf.json`、`hu_cf.txt` 已删除，无需补回。

---

## 10. 版本信息

| 项 | 值 |
|----|----|
| Wiki 源码基线 | **v5.9.4** |
| 基线提交 | `9a13fdc` |
| 基线日期 | **2026-12-26** |
| 上游基线 | `amzxyz/rime-wanxiang` 的 `wanxiang-tiger-fuzhu`，**18.4.2** |
| 工作流固定上游提交 | `f74f44995e97e45a45ccdfff8f0004b71ddc4c39` |
| [default.yaml](https://github.com/zhhwux/wxzhh/blob/main/default.yaml) 的 `config_version` | **`LTS`** |
| 仓库分支 | [`main`](https://github.com/zhhwux/wxzhh/tree/main) |
| 许可 / 来源 | 基于万象方案 + 虎码，遵循上游开源协议 |

---

**返回** → [Wiki 首页](README.md)
