# 万象虎 Code Wiki

> 面向开发者、维护者与高级用户的完整代码/配置说明文档。
> 项目仓库：[`zhhwux/wxzhh`](https://github.com/zhhwux/wxzhh)
> 文档基线：GitHub `main` · tag `v5.9.4` · 提交 `9a13fdc`（2026-12-26）

---

## 1. 项目是什么

**万象虎** 是一套基于 [Rime（中州韵 / librime）](https://github.com/rime/librime) 的**中文输入法方案**，由万象方案（优质词库 + 语言模型整句）改造而来，并深度整合 **虎码**（一种形码 / 字根编码）。

它不是独立的可执行程序，而是由 **Rime 配置、词库、Lua 扩展、同文主题和构建脚本**组成的方案包，运行于：

- 桌面端：小狼毫（Windows）、鼠须管（macOS）、fcitx5-rime / ibus-rime（Linux）
- 移动端：同文输入法（Trime）、小企鹅、中文输入法、仓输入法（iOS）

### 两种交付形态

| 形态 | 使用方式 |
|------|---------|
| **GitHub 仓库 / 补丁层** | 需覆盖到上游 `amzxyz/rime-wanxiang` 的 `wanxiang-tiger-fuzhu` 基线上；5.9 起基线为 **18.4.2** |
| **Release 完整包** `wanxianghu_full_<版本>.zip` | 已由 GitHub Actions 合成「上游 + 本仓库补丁层」，解压即可部署，无需再次合并 |

仓库仍不包含上游全部文件（如 `wanxiang_pro.schema.yaml`、`rime.lua`、语言模型等），因此**不能只克隆仓库就直接当作完整 Rime 用户目录使用**。详见 [06-部署与运行](06-deployment.md)。

---

## 2. 核心特性（摘要）

| 特性 | 说明 |
|------|------|
| 虎码候选调度 | 虎句 / 虎词 / 虎单 / 音码 / 英文可由开关独立控制，统一由 Lua 调度候选 |
| 灵活反查 | 拆分滤镜、拼音滤镜、自动拆分显示、通配符、多种拼音反查 |
| 候选凝固 | 默认 `Tab` 将首选逐字改写为唯一大写编码，连续按键可逐字回退 |
| 超强分词 | 连续分词符循环切换 2/3 码切分，支持 9/10 码及更长输入的递归枚举 |
| 词库与整句 | 虎码字表、简词和 `zuci/` 组句词表结合万象语言模型 |
| 多方案共存 | 万象虎 / 万象拼音 / 二三整句 / 原码整句 / 九键虎 |
| 智能造词 | 选字造词、4 码临时简词、文件简词、永久简词 |
| 输入扩展 | 快符、符号、计算器、Unicode、日期金额大写、文件管理、阅读、速度统计 |
| 自动发版 | tag 触发上游合成、体检、完整包打包、Release 与 artifact 发布 |

---

## 3. 文档目录

| 文档 | 内容 |
|------|------|
| [01-整体架构](01-architecture.md) | Rime 运行模型、仓库分层、引擎管线、模块加载机制、数据流 |
| [02-方案配置](02-schemas.md) | 每个 `*.schema.yaml` / `*.custom.yaml` 的结构、开关、按键、拼写运算 |
| [03-Lua 模块](03-lua-modules.md) | 全部 Lua 模块的职责、挂载点、关键函数、`env` 用法与配置依赖 |
| [04-词库与数据](04-dictionary-data.md) | 词典、码表、OpenCC、重码、注音、符号、主题、音效等数据资产 |
| [05-功能与指令](05-features-and-commands.md) | 面向用户的开关、快捷键、斜杠指令、输入功能速查 |
| [06-部署与运行](06-deployment.md) | 补丁层/完整包部署、自动构建、外部依赖、自定义 patch、排错 |

项目自身的变更记录见 [CHANGELOG.md](https://github.com/zhhwux/wxzhh/blob/main/CHANGELOG.md)。

---

## 4. 仓库一览（v5.9.4）

```text
wxzhh/
├── default.yaml / default.custom.yaml  # 全局配置与用户补丁
├── tiger.schema.yaml                  # 万象虎主方案
├── mets / xumn / 9jianhu.schema.yaml  # 虎码其它整句方案
├── tigress / tiger_en / tiger_lookup.*# 字词、中英混合、拆分反查
├── wanxiang_pro.custom.yaml           # 拼音方案补丁及虎系管线挂载
├── wanxiang_pro.dict.yaml             # 拼音词库聚合声明
├── tiger.dict.yaml / tigress.dict.yaml# 虎码主词库、官虎字词
├── tiger_dicts/                       # 8105 字表、tigress 简词等（已直接入库）
├── zuci/                              # 无编码 text+weight 组句词表
├── dicts/                             # 拼音带码词库及中英混输等补充词库
├── lua/                               # 虎码自有 Lua 扩展与数据
│   └── wanxiang/                      # 定制版 force_upper_aux、super_processor
├── custom_phrase/                     # 快符及运行时用户词库目录
├── custom_phrase.txt                  # 动态候选格式化示例
├── opencc/                            # 拼音显示 OpenCC 配置与词表
├── custom/                            # 主题变体、patch 方法论文档、生态说明
├── soundeffect/                       # 同文按键音（字母朗读 mp3）
├── backgrounds/                       # 主题背景图说明
├── sdcard/android/rime/               # Android 附带数据
├── .github/workflows/build-full.yml   # 自动合成完整包并发布 Release
├── 工具/校验覆盖.py                    # 旧版/新包/上游三方覆盖审计
├── CHANGELOG.md                       # 5.x 覆盖层变更记录
├── 万象虎.trime.yaml                  # 同文主题与键盘布局
├── 万象虎-新手教程.docx                # 用户手册
└── README.md                          # 项目说明
```

---

## 5. 30 秒理解架构

```mermaid
flowchart LR
    A[用户按键] --> B[Rime 引擎<br/>librime]
    B --> C[方案配置<br/>schema + custom patch]
    C --> D[处理器 processors]
    D --> E[分段器 segmentors]
    E --> F[翻译器 translators]
    F --> G[过滤器 filters]
    G --> H[候选词 / 上屏]
    D -.调用.-> L[Lua 模块]
    F -.调用.-> L
    G -.调用.-> L
    C -.引用.-> K[(词库 / 码表 / 模型)]
    F -.查询.-> K
    G -.查询.-> K
```

Rime 把输入拆成 **「处理 → 分段 → 翻译 → 过滤」** 四阶段；本仓库负责：

1. 用方案 YAML 定义和覆盖引擎组件；
2. 用 Lua 实现候选调度、拆分、简词、重码、候选凝固等能力；
3. 用虎码词库与万象词库/模型提供翻译数据；
4. 用 CI 将补丁层和固定上游版本合成为可部署完整包。

详细展开见 [01-整体架构](01-architecture.md)。

---

## 6. 关键事实速查

| 项 | 值 |
|----|----|
| Wiki 分析基线 | `v5.9.4` / `9a13fdc` |
| 上游基线 | 万象 `18.4.2`，`wanxiang-tiger-fuzhu` 分支 |
| 默认方案 | `tiger`（万象虎，2–4 任意码虎句） |
| 全局 `config_version` | `LTS` |
| 主词库 | `tiger` |
| 单字/词词库 | `tigress`，`initial_quality: 9999` |
| 拼音词库 | `wanxiang_pro`，聚合上游 `dicts/` 与本仓库补充词库 |
| 拆分反查库 | `tiger_lookup` |
| 英文开关 | `english`（旧名 `english_word` 已停用） |
| 候选凝固热键 | `Tab`（旧默认 `F1` 已覆盖） |
| 菜单每页候选数 | 6 |
| 音效目录 | `soundeffect/` |
| 完整包命名 | `wanxianghu_full_<版本>.zip` |

---

> 本文档按 GitHub `main` 的 `v5.9.4` 快照更新。源码链接指向 GitHub `main`，后续演进请以最新提交与 [CHANGELOG.md](https://github.com/zhhwux/wxzhh/blob/main/CHANGELOG.md) 为准。
