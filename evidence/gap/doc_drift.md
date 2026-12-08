# 文档漂移清单（旧名残留 / 文档超前 / 文档滞后）

基线：`audit-20261208/work/dev_head/`，各仓 dev 头 SHA 见 gap_matrix.md §0。所有行号为该 SHA 下文件行号。
白名单说明：`foray_docs`、`ZQU-Foray`（org 名）、`foray_mcu`、`foray_web`、`foray-fork`、`foray-HelloWorld`、`foray_localization`(工控老仓)、`foray_sim_ws`、`foray-build`、`Foray`、`FORAY` 属 `diesel_ws/scripts/check_naming.sh` 的既有白名单；下列「残留」均已扣除这些。

---

## 1. 旧名残留（FORAY_* / diesel_vision / diesel_auto_aim / /mnt/hgfs / foray_decision / foray_interfaces）

### 1.1 diesel_decision `63f3560`（最严重：README 是「唯一需求来源」，但整段失效）

| 位置 | 原文片段 | 现状 |
|---|---|---|
| `diesel_decision/README.md#L71` | `--base-paths /mnt/hgfs/ZQU-Foray/foray_decision` | `/mnt/hgfs` 旧挂载点；仓名已改 |
| `README.md#L74` | `-DDIESEL_NAV_SOURCE_DIR=/mnt/hgfs/ZQU-Foray/diesel_navigation` | 路径旧 |
| `README.md#L77-78` | `python3 /mnt/hgfs/ZQU-Foray/foray_decision/test/smoke_ros_runtime.py`、`smoke_diesel_ros_runtime.py` | 路径旧 |
| `README.md#L86` | 同 `/mnt/hgfs/ZQU-Foray/foray_decision` | 旧 |
| `README.md#L228` | `./build/foray_decision_demo` | 目标实际为 `diesel_decision_demo`（`CMakeLists.txt#L39` `add_executable(diesel_decision_demo examples/decision_demo.cpp)`）；**旧二进制名** |
| `README.md#L284-285` | 「正式开发源码目录为 `D:\ZQU-Foray\foray_decision`…`foray_decision_v1` 保留」 | 旧 Windows 路径 |
| `README.md#L308` | `-DFORAY_BUILD_ROS=ON … foray_navigation_dev` | **开关已改名 `DIESEL_BUILD_ROS`**（`CMakeLists.txt#L5`） |
| `README.md#L309` | `ctest --test-dir ~/foray_build/p8/build/foray_decision` | 旧构建目录 |
| `README.md#L323` | `/mnt/hgfs/.../test/diesel_ros_runtime_test.py` | 旧路径 |
| `README.md#L354-357` | `-DFORAY_BUILD_ROS=ON` + `test/ros_runtime_test.py` | **开关旧名**；脚本实际为 `test/smoke_ros_runtime.py` |
| `README.md#L422` | 「新增 `FORAY_BUILD_ROS=ON`，自动启用技能层」 | 旧名；实际 `CMakeLists.txt#L7-8` 为 `if(DIESEL_BUILD_ROS) set(DIESEL_BUILD_SKILLS ON)` |
| `README.md#L444`、`#L446` | `foray_decision` + `FORAY_BUILD_ROS` | 旧 |
| `README.md#L447` | `ros2 launch foray_decision decision.launch.py` | 包名实际 `diesel_decision`（`package.xml#L3`）；launch 实际在 `launch/decision.launch.py` |
| `README.md#L459` | 旧名 | 旧 |
| `README.md#L469` | `FORAY_BUILD_SKILLS=ON` | **开关已改名 `DIESEL_BUILD_SKILLS`**（`CMakeLists.txt#L4`） |
| `README.md#L486` | 「安装在 share/foray_decision/behavior_trees」 | 旧包名 |
| `README.md#L492` | `cmake -S /mnt/hgfs/ZQU-Foray/foray_decision … -DFORAY_BUILD_SKILLS=ON` | 旧路径+旧开关 |
| `README.md#L495` | `~/foray_build/p2/foray_patrol_demo …/behavior_trees/patrol.xml` | **`patrol.xml` 已不存在**：`behavior_trees/` 只有 `sentry_main.xml` |
| `README.md#L610` | 上游表列 `diesel_vision` | 已拆分为 `diesel_vision_frontend` / `diesel_vision_backend` |
| `plan.md#L50`、`#L67`、`#L124`、`#L125`、`#L145`、`#L146` | `foray_*` URL、`foray_interfaces`、`/home/yilon/foray_build/p1`、`~/foray_build/p3` | plan 内历史叙述为主（可辩），但 `#L67`/`#L146` 的 `foray_interfaces` 是**待办决策项的对象名**，未随改名更新 |

实测：`bash diesel_ws/scripts/check_naming.sh diesel_decision` **rc=1**，命中 tree.md:72/99、plan.md:20/24/30/50/67/71/124/125/145/146 等十余处。
另：`grep -c "foray_decision\|FORAY_BUILD\|/mnt/hgfs" diesel_decision/README.md` = **23**。

### 1.2 diesel_vision_backend `b97bed6`（**头文件 include guard 未改名**）

| 位置 | 原文 |
|---|---|
| `include/diesel_vision_backend/freshness_policy.hpp#L1-2`、`#L86` | `FORAY_AUTO_AIM_FRESHNESS_POLICY_HPP` |
| `include/diesel_vision_backend/native_control_loop.hpp#L1-2` | `FORAY_AUTO_AIM_NATIVE_CONTROL_LOOP_HPP` |
| `include/diesel_vision_backend/sp_association.hpp#L1-2` | `FORAY_AUTO_AIM_SP_ASSOCIATION_HPP` |
| `include/diesel_vision_backend/target.hpp#L1-2` | `FORAY_AUTO_AIM_TARGET_HPP` |
| `include/diesel_vision_backend/tracked_aim.hpp#L1-2`、`#L47` | `FORAY_AUTO_AIM_TRACKED_AIM_HPP` |
| `include/diesel_vision_backend/tracker.hpp#L1-2`、`#L184` | `FORAY_AUTO_AIM_TRACKER_HPP` |
| `include/diesel_vision_backend/world_aim_solver.hpp#L1-2`、`#L41` | `FORAY_AUTO_AIM_WORLD_AIM_SOLVER_HPP` |

共 **7/15 个头文件**仍用 `FORAY_AUTO_AIM_*` guard（其余 8 个已改）；`grep -rn "FORAY_" diesel_vision_backend/include` = 18 行。
文档处旧名：`plan.md#L31`（`foray_auto_aim_runtime`）、`README.md#L62`、`decision.md#L7`、`#L144`（`foray_platform`）、`#L152`（`foray_interfaces`）、`#L462`。
`check_naming.sh diesel_vision_backend` **rc=1**。

### 1.3 diesel_platform `6813659`（**唯一一处「旧名在活代码里而非历史叙述」**）

| 位置 | 原文 | 性质 |
|---|---|---|
| `src/diesel_platform_core/test/link/robolink_golden_vector_test.cpp#L2,L26,L97` | 指向 `foray_interfaces/protocol/robolink.md` | 编译期测试注释与来源声明 |
| `src/diesel_platform_core/test/link/data/golden_v0_2.txt#L2` | 「来源：foray_interfaces …」 | **黄金向量溯源**，是真正的上游身份 |
| `src/diesel_platform_core/test/link/data/README.md#L7-10` | 上游仓 `foray_mcu`、路径 `foray_mcu/test/data/robolink/golden_v0_2.txt`、生成器 `foray_mcu/tool/robolink/make_golden.py`、协议 `foray_interfaces/protocol/robolink.md` 提交 `5973436` | 同上（`foray_mcu` 在白名单，`foray_interfaces` 不在） |
| `src/diesel_platform_core/CMakeLists.txt#L170` | `foray_interfaces` | 构建注释 |
| `.github/workflows/ci.yml#L566-567` | 「forbidden+=('diesel_robots' 'foray_robots')」+ 注释 | layer-gate 的**永久禁依赖串** |
| `README.md#L142` | 「不依赖 `diesel_auto_aim` 内部类型」 | 旧仓名（已改 `diesel_vision_backend`） |
| `README.md#L247` | 下游表列 `diesel_vision` · `diesel_auto_aim` | **两个仓名均已不存在** |

`check_naming.sh diesel_platform` **rc=1**（4 行命中）。

### 1.4 diesel_localization `ec3da24` / diesel_vision_frontend `ac11181` / diesel_navigation `66c2e5a`

| 仓 | 位置 | 内容 | 判定 |
|---|---|---|---|
| localization | `README.md#L346` | 下游表列 `diesel_vision` | 旧名残留（应为 `diesel_vision_frontend`/`_backend`） |
| localization | `plan.md#L307-308`、`decision.md#L2137` | `foray_localization` | **历史叙述**（记录改名前后），可接受 |
| vision_frontend | `README.md#L129` | 下游表列 `diesel_auto_aim` | 旧名残留（该仓已改名 `diesel_vision_backend`） |
| vision_frontend | `README.md#L122` | 「自瞄的目标感知细节在 `diesel_auto_aim`」 | 旧名残留 |
| vision_frontend | `decision.md#L62,L117,L123,L125,L195,L209` | `foray_vision`、`foray_auto_aim`、`.foray-layer` | decision 历史留痕（可接受，但 `check_naming.sh` 仍判失败） |
| navigation | `README.md#L40,#L42,#L179,#L202` | `diesel_vision`（4 处） | 旧名残留（未随 2026-11-14 拆分改名） |
| navigation | `plan.md#L33,#L54`、`decision.md#L95,#L109,#L137`、`docs/nav_architecture.md#L25,#L35-36,#L103,#L118,#L321`、`include/diesel/nav/types.hpp#L112` | `diesel_vision` | 同上，**含头文件注释** |

### 1.5 foray_mcu（远端 `1ab53a9`）

| 位置 | 内容 | 判定 |
|---|---|---|
| `README.md#L9` | 「组织自研仓 `foray_interfaces` —— 链路协议 RoboLink v0.2」 | **旧仓名**（契约仓已改 `diesel_interfaces`）；protocol 文件是 `lower_link.md`/`robolink.md`，`robolink.md` 仍在仓内 |
| `README.md#L49-72` 上下游表与 ASCII 图 | `foray_interfaces/protocol/robolink.md`、`foray_platform / foray_decision / ...` | 旧名残留 |
| `README.md#L76` | 「组织合规件：`.foray-layer`（layer: MCU）」 | 合规文件名仍是 `.foray-layer`，与上位机统一改用的 `.diesel-layer` 不一致 |
| `tree.md#L9,L13,L164` | `foray_mcu`、`.foray-layer`、`layer: MCU / depends_on_layers: [X2]` | `foray_mcu` 在白名单 |
| `src/middleware/robolink/messages.hpp#L10`、`wire.hpp#L8` | 注释「foray_interfaces protocol/robolink.md」 | 活代码注释旧名 |
| `tool/robolink/README.md#L3` | 「上下位机链路协议 RoboLink v0.2（`foray_interfaces` 的 `protocol/robolink.md`，提交 `5973436`）」 | 同 1.3 的溯源问题 |
| `tool/robolink/README.md#L15` | 「协议表与 §6 的 80 B 上限待 `foray_interfaces` 合入（Decision-20261126-02）」 | **跨仓未合入的阻塞项**，与 platform 的逐字节对账缺口同源 |

> 跨仓一致性事实：`foray_mcu` 引用的协议仓在**上位机侧已改名 `diesel_interfaces`**，但 `foray_interfaces` 这个 GitHub 仓与 `diesel_interfaces` 的 `robolink.md` 是否为同一内容无留痕；platform 的双端对账因此停在「黄金向量」阶段。

### 1.6 diesel_ws `6f6f884` 命名门禁与自述结论

- `plan.md#L28` 声称「2026-11-12 实跑：11 个上位机仓全部『白名单外无旧命名残留』」。
- **2026-12-08 复跑**（`bash diesel_ws/scripts/check_naming.sh <repo>`）：interfaces rc=0、navigation rc=0、simulation rc=0、robots rc=0、ws rc=0；**platform / localization / vision_frontend / vision_backend / decision 全部 rc=1**。
- 门禁脚本本身可用（`scripts/check_naming.sh` 有白名单 + 排除自身 + 「白名单为空 exit 2」保护；`naming-selftest` 用 `fora""y_naming_selfcheck` 探针验证能抓到），**是结论过期而非门禁失效**。

---

## 2. 「文档说纯文档仓，其实有代码」/「文档说有代码，其实没有」

### 2.1 反例 A：diesel_interfaces —— 自述「尚无源码」，实际有生成器与测试

- 文档：`diesel_interfaces/README.md#L13`「本仓处于**初始化状态，尚无源码**。以下流程随 P0/P1 落地逐步可用」。
- 实际：`scripts/gen_lower_link.py`、`scripts/gen_vision.py`（2 个生成器）、`generated/`（2 个 hpp + 5 个 .msg）、`tests/`（2 个 C++ 测试 + 2 个 pytest）、`protocol/vision.yaml` `status: frozen`。CI 有 5 类作业含 `gen-check`。
- 判定：**文档滞后**。
- 附带：`README.md#L15-28` 的「快速开始」给 `rosdep install` + `colcon build --symlink-install`，但仓内**无 package.xml**（`decision.md#L78-79` 明文否决过「本批同时建 ROS 2 package」）→ 命令不可执行。

### 2.2 反例 B：diesel_robots —— 自述「尚无源码」，**确实没有**（一致）

- `README.md#L11` + `tree.md#L21`「本仓为初始化状态，尚无源码目录」。实测 `find . -name "*.cpp" -o -name "CMakeLists.txt" -o -name "package.xml"` 为空。
- 但 `tree.md#L13-17` 列出了 `.diesel-layer` 与 `.github/workflows/ci.yml`——二者实际存在（`.diesel-layer` layer: R），自述一致。
- 判定：文档与实现**一致**；只是 README 快速开始（`README.md#L13-27`）的 rosdep/colcon 同样不可执行。

### 2.3 反例 C：diesel_vision_frontend —— 自述「已删 detector.hpp」，实际还在

- 文档：`plan.md` I3 段「删 detector.hpp/.cpp/test_detector.cpp」；`README.md#L19`「旧 [1,26,N] 单模型已移除」。
- 实际：`include/diesel_vision_frontend/detector.hpp#L1-20` **仍存在**（作为统一接口抽象基类，被 `DetectorRegistry`/`DualDetector` 继承）。只删了 `detector.cpp` 与 `test_detector.cpp`。
- 判定：**部分实现**（文档超前于实现；对功能无害，但「移除」不成立）。

### 2.4 反例 D：diesel_vision_frontend 接口表 —— 同一份 README 自相矛盾

- `README.md#L7`「多源融合、跟踪与 WorldSnapshot 生成**归 diesel_vision_backend**」。
- `README.md#L89-96` 接口表却把 `WorldSnapshot` 列为**本仓产出**。
- 实测：`grep -rln "WorldSnapshot" diesel_vision_frontend/{src,include,test}` = **0**；后端有 `include/diesel_vision_backend/world_snapshot.hpp`。
- 判定：**文档滞后**（表格未随架构调整更新）。

### 2.5 反例 E：diesel_decision plan 自述「Acceptance 未完成」，同一文件上半段已给出 9/9 回执

- `plan.md` Acceptance 三条（独立 colcon build / CI 绿灯 / 每模块独立测试）**全为 `[ ]`**。
- 同一文件 M1 段：「Ubuntu 虚拟机执行 `colcon build` + 全量 `ctest`（9/9 PASS）…（2026-12-06 用户确认）」「PR #2 6/6 CI 绿」；`CMakeLists.txt` 确有 9 个 `add_test`。
- 判定：**文档滞后**（自身矛盾）。

### 2.6 反例 F：diesel_ws README 快照过期

- `README.md#L11`「自研仓待接口冻结后加入」；`README.md#L62-66` 依赖表只列 4 个自研仓「其余仓待接口冻结后逐项加入」；`README.md#L121`「`.repos` pin …以及四个自研仓」。
- 实际：`.repos` 已 pin **8 个**自研仓（`src/diesel_interfaces`…`src/diesel_robots`）。
- 判定：**文档滞后**。

### 2.7 反例 G：diesel_navigation tree.md 计数过期

- `tree.md#L16`「库 diesel_navigation + **六个测试** + **两个工具**」。
- 实际：`test/` 8 个（grid_map/costmap/astar_planner/pursuit_controller/nav_engine/regions + types/params）、`apps/` 4 个（nav_demo/nav_fuzz/nav_trace/nav_plot）。
- 判定：**文档滞后**。
- 附：`README.md#L173-176` 写 `ros/smoke_nav_node.py`，`tree.md#L57` 写 `smoke_test.py`；实际文件是 `ros/smoke_nav_node.py` → **tree.md 错**。

### 2.8 反例 H：foray_mcu_controller —— 只有 1 行 README，却有 267 个源文件

- `README.md`（dev `c370447`，1 行）：「mc02(h723)和官方c板（f407）电控代码」。无 plan/tree/decision，无 `.github/`，无构建脚本。
- 实际：`Application/`（Entry/Task/Module/Imu）、`Libraries/`（Algorithm/Component/Device/Protocol）、`Platform/`（Interface/PortKit/STM32H7），共 267 个 C/C++ 文件。
- 判定：**仅文档/未实现**（文档体系与 CI 完全缺失）；代码状态**无法验证**（无构建入口）。

---

## 3. 声明了但 CI 没覆盖的能力

| # | 仓 | 声明 | 实际门禁 |
|---|---|---|---|
| G-1 | diesel_platform | `DIESEL_BUILD_DRIVER_HIKVISION` / `DIESEL_BUILD_DRIVER_LIVOX` 默认 **OFF**（plan.md:311-327） | `ci.yml` build-cmake 与 build-ros2 **硬编码 `-D=OFF`**；真 SDK 路径只在 `build-cmake-hikvision-sdk`（需仓库变量 `DIESEL_MVS_ROOT`，为空即跳过）与 `build-cmake-livox-sdk`（自家 clone SDK2）里跑 → **默认 CI 只验证 stub** |
| G-2 | diesel_platform | 三套 sanitizer（常规 / ASan+UBSan / TSan）在 plan Acceptance 已勾（`plan.md#L386` 附近） | `grep -n "sanitize\|SANITIZE\|fsanitize" diesel_platform/.github/workflows/ci.yml` → **0 命中**；TSan/ASan 只在本地跑 |
| G-3 | diesel_platform | Acceptance「本仓能独立 colcon build」（plan.md:392） | CI **无 colcon 步骤**（只 CMake） |
| G-4 | diesel_platform | layer-gate 校验 `.diesel-layer` 依赖方向 | `ci.yml` 只校验**词表合法性**，`depends_on_layers` 的高低不校验；缺失文件才报错 |
| G-5 | diesel_vision_frontend / backend | onnxruntime 强依赖 | 前端 CI 通过 `curl` 下载 `onnxruntime-linux-x64-1.20.1`（`ci.yml#L173-177`）才可配置；**本地无 ORT 直接 `FATAL_ERROR`**（CMakeLists），后端不依赖 ORT |
| G-6 | diesel_vision_frontend | Acceptance「CI 绿灯」「每新增模块带独立可执行测试」 | 两项均 `[ ]`；`test/` 7 个文件未在 CI 里列口径 |
| G-7 | diesel_navigation | `.diesel-layer` 声明 L4 及依赖 | **CI 无 layer-gate 作业**（对比 simulation/ws/platform 都有） |
| G-8 | diesel_navigation | `ros/smoke_nav_node.py` 集成冒烟 | `README.md#L173` 自述「手动跑，不进 CI」 |
| G-9 | diesel_decision | 技能层 / ROS 运行时 | `skills.yml` 与 `ros-runtime.yml` **跑在 ubuntu-24.04 + ros:jazzy**；整机基线是 **Humble**。`ci.yml`（Humble）用默认开关 OFF，只跑 3 组核心 CTest |
| G-10 | diesel_decision | `DIESEL_NAV_SOURCE_DIR` 进程内适配器 + `diesel_nav_backend_test`（第 9 组 CTest）+ `smoke_diesel_ros_runtime.py` | **不在任何 CI 作业**；`README.md#L86-87` 自述「本机 Ubuntu 手动实跑」 |
| G-11 | diesel_decision | 联合构建（platform_core + 自瞄后端） | `plan.md` P9 两项 `[ ]`；无 CI 作业 |
| G-12 | diesel_ws | 「按 .repos 拉全量 → 全量 build」的集成 CI | `plan.md#L22-23` 自述：`build-ros2` 不执行 `vcs import`，`src/` 被 `.gitignore`，CI 检出后无 package.xml ⇒ **作业恒跳过** |
| G-13 | diesel_interfaces | `build-ros2` 作业 | 靠 `find package.xml` 探测，**恒跳过**（仓内无 package.xml） |
| G-14 | diesel_robots | `ci.yml`（模板） | 仓内无 package.xml、无源码 → 所有作业的探测步骤恒跳过；plan Acceptance「CI 绿灯」无实际内容 |
| G-15 | diesel_ws | `naming` 作业 | 有作业有 selftest，但**实测对 5 个仓判失败**，与 plan.md:28 的自述结论相反（见 §1.6） |
| G-16 | 全仓 | `clang-format` 门禁 | platform 锁 `clang-format==18.1.8`（`ci.yml#L93,L102-107` 校验版本）且排除 `generated/`；interfaces / navigation / simulation / vision 两仓 / decision 均为 `sudo apt-get install -y clang-format`（**未锁版本**，ubuntu-latest 实取 18/19）。simulation 本地「未找到 clang-format，C/C++ 专用格式项未执行」 |
| G-17 | diesel_simulation | 容器全链回归（A0/A1/A2/A3/A6 的运行时回执） | `ci.yml#L201-203` 注释「由 docker/ 镜像 + 本地容器回归承担」，CI 不含；宿主缺 docker/rviz2/gz 时只能靠容器手动跑 |
| G-18 | diesel_interfaces | `generated/` 格式一致性 | `ci.yml#L74-76`、`#L94-96` 均 `-not -path './generated/*'` → **生成物本身不受格式门禁** |
| G-19 | foray_mcu | 台架回归（两块板、每次合入前必过） | `ci.yml` 8 个作业全在 `ubuntu-latest`，**无台架/烧录作业**；台架证据全部是 `plan.md` 人工进度记录 |
| G-20 | foray_mcu_controller | 任何构建验证 | **无 CI、无构建脚本** |