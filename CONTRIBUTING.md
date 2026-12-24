# 🤝 贡献指南

欢迎为战队代码库贡献！无论你是新队员还是老队员，请先阅读本指南。

---

## 📋 目录

1. [入门](#入门)
2. [开发工作流](#开发工作流)
3. [Commit 规范](#commit-规范)
4. [代码风格](#代码风格)
5. [Pull Request 流程](#pull-request-流程)
6. [文档约定](#文档约定)
7. [仓库文件规范](#仓库文件规范)
8. [多仓协作](#多仓协作)

---

## 入门

### 新队员 Checklist

- [ ] 阅读本贡献指南
- [ ] 配置 Git 用户名和邮箱
- [ ] 了解 [RoboMaster 比赛规则](https://www.robomaster.com)
- [ ] 阅读对应方向的技术文档（见各仓库 README）
- [ ] 开始开发

### 环境准备

```bash
# 配置 Git
git config --global user.name "你的姓名"
git config --global user.email "你的邮箱"
```

---

## 开发工作流

> 一定千万牢记不要在main分支进行任何push和merge操作，违者打死。

```
main          ← 稳定版本，经过测试和 Review
  └─ dev      ← 开发分支，所有更改在此分支进行调试
       └─ feat/xxx   ← 功能分支
       └─ fix/xxx    ← 修复分支
       └─ docs/xxx   ← 文档分支
```

> **例外：文档类仓库**
>
> 以 Markdown / 配置为主、**不含构建产物**的仓库（如 `.github`、`foray_docs`），
> **不需要三级分支模型**，可直接在 `main` 上提交、直接 PR 到 `main`。
>
> 三级分支的价值在于隔离「可能构建失败的开发中代码」；文档没有构建产物，
> 多一层 `dev` 只是多一次合并。

### 标准流程

```bash
# 1. 从 dev 创建功能分支
git checkout dev
git pull origin dev
git checkout -b feat/你的功能名

# 2. 开发 & 提交
git add .
git commit -m "feat(scope): 功能描述"

# 3. 推送到远端
git push origin feat/你的功能名

# 4. 在 GitHub 上创建 Pull Request → dev
```

### 同步上游

```bash
# 开发过程中 dev 分支可能有新提交，定期同步
git checkout dev
git pull origin dev
git checkout feat/你的功能名
git rebase dev
```

---

## Commit 规范

采用 [Conventional Commits](https://www.conventionalcommits.org/) 规范：

```
<type>(<scope>): <简短描述>

<详细描述>（可选）

<关联 Issue>（可选）
```

### Type 类型

| Type | 说明 |
|------|------|
| `feat` | 新功能 |
| `fix` | Bug 修复 |
| `docs` | 文档更新 |
| `style` | 代码格式（不影响功能） |
| `refactor` | 代码重构 |
| `perf` | 性能优化 |
| `test` | 测试相关 |
| `chore` | 构建/工具/依赖 |

### Scope 范围

根据仓库模块划分，例如：

- 视觉仓库: `detector` / `classifier` / `preprocess`
- 电控仓库: `chassis` / `gimbal` / `shooter` / `comm`
- 公共: `ci` / `docs` / `config`

### 示例

```
feat(detector): 添加装甲板灯条检测

使用传统视觉方法提取灯条特征，通过颜色和形状匹配定位装甲板。
测试集准确率 92%。

Closes #12
```

```
fix(chassis): 修复底盘右转时电机卡顿问题

PID 参数在急转工况下积分饱和，添加积分限幅解决。
```

---

## 代码风格

> **唯一源**：配置在组织 [`config/`](config/)（`.clang-format` / `pyproject.toml` / `.editorconfig`）。
> 规范全文与迁移说明见 [foray_docs 的 `naming.md`](https://github.com/ZQU-Foray/foray_docs/blob/main/naming.md)。
> 各仓**把这三份文件复制到自己的仓根**，不要在本仓里改参数——改参数请改组织 `.github` 并发 PR。

### 通用规则

- **缩进**: 统一使用 4 空格
- **换行符**: LF (`\n`)
- **文件末尾**: 保留一个空行
- **编码**: UTF-8

### 按语言

| 语言 | 格式化工具 | 配置来源 |
|------|-----------|------|
| Python | `ruff` + `black` | 组织 `config/pyproject.toml` → 复制到仓根 |
| C/C++ | `clang-format` | 组织 `config/.clang-format` → 复制到仓根 |
| YAML/JSON | `prettier` | 默认配置 |
| 编辑器兜底 | EditorConfig | 组织 `config/.editorconfig` → 复制到仓根 |

### 命名与 include 根

上位机软件控制系统定名 **Diesel**（[Discussion #6](https://github.com/orgs/ZQU-Foray/discussions/6) 投票通过）。

命名分层以 foray_docs 的现行权威为准，本指南不另立规则：

- **Git 仓库名、ROS 节点名、话题与 tf frame、代码风格**：见 [`naming.md`](https://github.com/ZQU-Foray/foray_docs/blob/main/naming.md) §1–§3；Git 仓库名与 ROS 节点名沿用 `diesel_*`，代码顶层命名空间标识沿用 `diesel::`。
- **软件包名、包目录、包级 CMake project、包内 C++ 命名空间/头文件、ROS 2 类型路径**：见 [`package_naming.md`](https://github.com/ZQU-Foray/foray_docs/blob/main/package_naming.md) §1–§2、§6、§8；新包使用四段式 `diesel_<family>_<role>_<domain>`，存量包在下一次破坏性版本迁移（§10）。
- **仓库层级与职责**：见 [`repository_structure.md`](https://github.com/ZQU-Foray/foray_docs/blob/main/repository_structure.md)。

新包示例（`package_naming.md` §8.1）：

```cpp
// 包名 diesel_ros_node_autonomy
// 文件 include/diesel/ros/node/autonomy/foo.hpp
#pragma once

namespace diesel::ros::node::autonomy {   // diesel::<family>::<role>::<domain>

struct Pose2 {
    double x{};
    double y{};
};

}  // namespace diesel::ros::node::autonomy
```

- 不得把完整包名原样用作手写 C++ 命名空间（如 `diesel_ros_node_autonomy::...`）。
- ROS 2 消息/服务/Action 生成类型由实际包名决定（`<package_name>::msg::<Type>`），不套额外的 `diesel::` 前缀（`package_naming.md` §8.2）。

**只有两项不跟着系统名或包名改**（改了会打断生态工具与外队共享接口，见 `naming.md` §3）：

1. **话题名**：`<module>/<entity>`，如 `localization/state`、`localization/dynamic_obstacles`——已带模块域前缀，加 `diesel` 只是噪声；在 ROS 2 中可带前导 `/`，文档示例统一写相对名。
2. **tf frame**：`map` / `odom` / `base_link` 用 ROS REP-105 的标准名，Nav2 / RViz / 第三方插件硬依赖。

> **改包名要整仓一起改**：`package.xml` 的 `<name>` 与 `<depend>`、`CMakeLists.txt` 的 `project()` 与
> `ament_target_dependencies`、包目录、launch 的 `package=`、`.repos` 的 pin，缺一个就编不过；
> 改完必须 `rm -rf build install log` 重建，否则 `install/` 里会残留旧包名的头文件。
> 检查清单见 `package_naming.md` §10.3。

`foray` 只作为**战队品牌**保留：组织名 `ZQU-Foray`，以及非上位机软件栈的仓（`foray_docs` / `foray_mcu` / `foray_mcu_controller` / `foray_web` / `foray-HelloWorld`，以及上游 fork `*-foray-fork`）。

P4 旧→新映射与历史自查见 `naming.md` §4（P4 历史）；新包命名检查见 `package_naming.md` §12；当前门禁见 `naming.md` §7。

### 命名迁移与门禁现状

P4 时期（`foray_*` → `diesel_*`）设计的仓根命名状态声明文件与配套 CI 作业，**未作为当前组织 CI 生效**；不要为新仓创建此类声明文件，也不要依赖它判断命名是否合规。

- 当前组织 CI 为四个可复用工作流（`ci-cxx.yml`、`ci-lint-python.yml`、`ci-ros2.yml`、`ci-test-python.yml`，均为 `workflow_call`），没有读取上述声明文件的命名/风格作业；详见下文「仓库 CI 与组织可复用工作流」。
- 历史设计见 `naming.md` §6，当前门禁与现状见 `naming.md` §7。
- 软件包四段式规则的确定性检查判据见 `package_naming.md` §12，是今后 CI 实现时的判据，不是当前已生效的组织门禁。
- 存量包沿用既有包名，在下一次破坏性版本按 `package_naming.md` §10 迁移；新包直接使用四段式。

### Python 命名

- 变量/函数: `snake_case`
- 类: `PascalCase`
- 常量: `UPPER_SNAKE_CASE`
- 私有成员: 前缀 `_`

### C/C++ 命名

- 变量/函数: `snake_case`
- 结构体/类: `PascalCase`
- 宏/枚举: `UPPER_SNAKE_CASE`

---

## Pull Request 流程

### 提交前自查

- [ ] 本地编译/运行通过
- [ ] 代码符合风格规范（运行了格式化工具，仓根配置与组织 `config/` 一致）
- [ ] 新增/改动的 C++ 命名空间与 include 根符合 `package_naming.md` §8（新包四段式；存量旧格式例外见 §8.3）；ROS 生成类型不套额外命名空间
- [ ] 添加了必要的注释和文档
- [ ] 不包含调试代码、临时文件和密钥

### PR 标题

同 Commit 规范，使用 Conventional Commits 格式。

### PR 描述模板

见 [.github/PULL_REQUEST_TEMPLATE.md](.github/PULL_REQUEST_TEMPLATE.md)

### Review 要求

- 至少 **1 人** Review 并通过后才可以合并
- 视觉/电控方向代码建议由**组长** Review
- **跨仓库契约类改动需 ≥2 人 Review**，且必须评估**兼容性影响**（谁在依赖被改动的字段 / 接口）
- **依赖清单（`.repos` 等）的版本变更至少需 1 人 Review，且必须说明换版本理由**
- Review 关注：逻辑正确性、代码可读性、潜在的 Bug

---

## 文档约定

### 代码注释

- **公共 API/函数**: 必须有 Docstring / Doxygen 注释
- **关键算法**: 注释说明原理和参考来源
- **魔法数字**: 必须注释解释来源（如规则手册页码、标定值）

```
// PID 参数来源于 2024 赛季标定，对应 RM3510 电机
#define KP_VEL 0.5f
```

---

## 仓库文件规范

### 每个仓库必须包含

- `README.md` — 项目介绍、快速开始、依赖说明（**强制，无例外**）
- `docs/` — 详细文档（按需）

> 文件名统一使用大写 `README.md`。Linux 与 ROS 2 环境区分大小写，
> 不要写成 `readme.md`，否则会出现「文档存在但读不到」的问题。

### `README.md` 的最低内容

| 内容 | 说明 |
| --- | --- |
| 一句话定位 | 这个仓是做什么的；若属分层架构，注明**所属层** |
| 快速开始 | 拉取 → 依赖安装 → 构建 → 运行 |
| 依赖说明 | 依赖哪些内部仓（含版本）与哪些第三方 |
| 接口说明 | 本仓对外暴露的话题 / 服务 / 参数 |
| 上下游关系 | 上游是谁、下游是谁 |

### 多仓协作推荐包含

多仓并行开发与 AI Agent 协作时，建议同时维护以下文件：

| 文件 | 职责 |
| --- | --- |
| `AGENTS.md` | AI 开发规范：约定 Agent 在本仓的协作方式与边界 |
| `plan.md` | 开发计划与进度、Before Snapshot，保证任意时刻可中断恢复 |
| `tree.md` | 目录结构说明，新人第一份读物 |
| `decision.md` | 关键工程决策日志：**fork patch、依赖换版本、破坏性接口变更必须留痕** |

### `CODEOWNERS`

每个仓库必须包含 `CODEOWNERS`，把 Review 自动分派到对应方向负责人，
**不要全部堆给队长**——多仓之后那会成为瓶颈。

> ⚠️ **两个前提，缺一则静默失效**：
>
> 1. **必须是每个仓库自己的 `CODEOWNERS`。** 放在组织 `.github` 仓库里**不生效**——
>    默认社区健康文件的支持列表（CODE_OF_CONDUCT / CONTRIBUTING / FUNDING /
>    Issue 与 PR 模板 / SECURITY / SUPPORT 等）**不含 `CODEOWNERS`**。
>    它只能位于各仓库的 `.github/`、根目录或 `docs/` 下。
> 2. **被引用的 team 必须先有该仓库的 Write 权限**，否则不会被派发 Review。
>    即使 team 成员个人已通过组织成员身份或其他 team 获得写权限，**team 本身仍须有该仓的 Write**。

---

## 多仓协作

当项目拆分为多个仓库时，必须有一个**统一的版本锚点**，否则会出现
「赛前一周发现车跑不起来，但没人知道是哪个仓动了」。

### 三层版本机制

| 层级 | 机制 | 说明 |
| --- | --- | --- |
| 仓级 | 语义化版本 + tag | 契约类仓库尤其严格，如 `v1.3.0` |
| 引用级 | 依赖清单 **pin commit** | **不要依赖分支**（`main` / `dev` 会漂移） |
| 整机级 | **meta tag** | 依赖清单快照 + 版本清单，如 `sentry-2026-v1.0.0` |

### 依赖清单

- 多仓项目使用 **vcstool（`.repos`）** 描述依赖，**不要用 `git submodule`**
  （子模块未初始化是新人最常见的坑）
- 每次比赛 / 里程碑打一个 **meta tag**
- 排障第一步：**确认现场跑的是哪个 meta tag**

### 依赖方向

若项目采用分层架构，建议每个仓库在仓根声明所属层级，并在 CI 校验
`L(n)` 不得依赖 `L(>n)`——这是让「解耦」从文档变成事实的唯一手段。

### 仓库 CI 与组织可复用工作流

ROS 2 / colcon 工作空间仓库，除通用检查外必须在 CI 中加入构建与测试。
当前组织提供以下可复用工作流（均为 `workflow_call`），各仓按语言与构建类型调用：

| 工作流 | 作业 | 用途 |
| --- | --- | --- |
| [`ci-cxx.yml`](.github/workflows/ci-cxx.yml) | `lint-c` | C/C++ 格式检查（clang-format） |
| [`ci-lint-python.yml`](.github/workflows/ci-lint-python.yml) | `lint-python` | Python 静态检查（ruff + black） |
| [`ci-ros2.yml`](.github/workflows/ci-ros2.yml) | `build-ros2` | ROS 2 colcon 构建与测试（仓库内无 ROS 2 package 时自动跳过） |
| [`ci-test-python.yml`](.github/workflows/ci-test-python.yml) | `test-python` | Python 测试（pytest） |

另有 selftest 工作流用于校验可复用工作流本身。不得恢复已删除的旧 CI 模板或 P4 历史命名/风格门禁作业；组织 CI 名单与门禁现状以 `naming.md` §7 与 `repository_structure.md` §6.4 为准。

---

## 求助

- 📖 技术文档：[foray_docs 仓库](https://github.com/ZQU-Foray/foray_docs)
- 💬 技术讨论：战队飞书群
- 🐛 问题反馈：对应仓库的 Issues

> 💡 **不确定该怎么做？** 先看别人怎么做的，或者直接问组长。没有人一开始就什么都会！
