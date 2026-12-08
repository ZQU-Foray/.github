# 距可发布还差多远（按仓的证据缺口）

基线：`audit-20261208/work/dev_head/`（SHA 见各节标题）与 `gh` 远端。原则：**只写有证据的缺口**，不推测；「有证据」指仓内文件、CI 定义或 `plan.md` 自述里能指到具体位置的内容。

五类证据口径：
- **构建通过**：存在可执行的构建入口（package.xml/CMakeLists）且 CI 或 plan 有可见回执；
- **测试通过**：存在测试文件且 CI 作业或 plan 有可见回执；
- **实机验证**：有硬件侧回执（台架/实车/相机/雷达）；
- **契约冻结**：协议文件带 `status: frozen` 或 decision 明确「已冻结」；
- **版本锁定**：`package.xml` 版本 / git tag / `.repos` pin 三者可对齐。

---

## diesel_interfaces `9235f493`

| 缺口 | 证据 |
|---|---|
| **构建通过** | 无 package.xml / CMakeLists（`decision.md#L78-79` 显式否决），`colcon build` 不可用；CI `build-ros2` 靠 `find package.xml` 探测 ⇒ 恒跳过 |
| **测试通过** | 仅 `gen-check` 里 g++ 编译两个断言测试（`ci.yml#L231-237`）；无 ctest 集成 |
| **契约冻结** | vision 已 frozen v1.0.0（`protocol/vision.yaml#L18-20`）；**lower_link 与 robolink 均未冻结**（两稿并存，`README.md#L43`） |
| **版本锁定** | 无 package.xml 版本号；`.repos` pin `9235f493` 与 dev 头一致（唯一对齐者） |
| 后发布必做 | ActionMask/Decision/裁判系统 7 条消息（`plan.md#L24-27`）全部 `[ ]`，下游 decision/vision_backend 的「正式契约」无处落地 |

## diesel_platform `6813659`

| 缺口 | 证据 |
|---|---|
| **构建通过** | CI 只做 CMake（三包 Release + install）；**无 colcon 步骤**，`plan.md#L392` Acceptance「本仓能独立 colcon build」仍 `[ ]` |
| **测试通过** | 308 / 107 / 45 条为本地口径（Release + stub + `ctest -j8 --repeat until-fail:10`），CI 只跑同配置一次；**ASan/UBSan/TSan 三套不在 CI**（`grep fsanitize ci.yml` = 0） |
| **实机验证** | Livox 实机已通过（plan.md:355-365 有 IP/SN/会话）；Hikvision 实机取流通过但无留档链接；**雷达网络自举 HIL、USB CDC 与 MCU 联调**均未做（Acceptance 未勾两行） |
| **契约冻结** | RoboLink v0.2 只有「黄金字节」，`foray_mcu` 侧 `tool/robolink/README.md#L15` 称末尾 8 B 字段**待 `foray_interfaces` 合入**（Decision-20261126-02）→ 双端协议未闭合 |
| **版本锁定** | 三包 `<version>0.1.0</version>` + `<license>TODO</license>`（三个 package.xml）；无 tag；`.repos` pin `403f408` ≠ dev 头 `6813659` |
| 后发布必做 | CI 绿灯（`plan.md#L394` 未勾）；驱动默认 OFF 导致默认 CI 只验证 stub（`ci.yml` 硬编码两开关 OFF） |

## diesel_localization `ec3da24`

| 缺口 | 证据 |
|---|---|
| **构建通过** | 已勾（`plan.md` Acceptance「2026-11-16 宿主 5 包 2 min 2 s exit 0」）；CI run 43240311471 有记录 |
| **测试通过** | ON 146 / OFF 139 条目 0 failures、gtest 18 文件 128 例；**但缺 launch 级集成测试**（`plan.md#L36-39` 原文） |
| **实机验证** | **完全没有**：M5c 实车 bag 回放 `[ ]`；GICP 5 Hz/p99 ≤40 ms、ATE ≤5 cm 均无实车数据 |
| **契约冻结** | 自有 4 个 msg 在 `diesel_localization_ros/msg/`；`plan.md:470-479` 自述「`diesel_interfaces` 的 0.2.0 消息尚未落地，首版消息暂放本仓」→ **消息归属未定** |
| **版本锁定** | `core/map/ros` 三包 `<license>TODO</license>`，`bringup/relocalization` 为 Proprietary（口径不统一）；`.repos` pin `7f4d81a` ≠ dev 头 `ec3da24` |
| 后发布必做 | ① `map→odom` TF 在 `kExternal` 策略下打戳恒 0（`localization_node.cpp#L788,#L803`，`last_align_stamp_ns_` 仅在 `#L593` 赋值）——纯外部位姿部署会**一帧 TF 不发但状态报 OK**；② `max_odom_lag_sec_` 只增不减（plan.md:452-453）；③ M14 i9 PR #14 `mergeStateStatus=BLOCKED`（等 1 个 approving review）；④ i6 装配层注入未验证 |

## diesel_vision_frontend `ac11181`

| 缺口 | 证据 |
|---|---|
| **构建通过** | 本地 CMake+ctest 通过（Acceptance `[x]`）；**CI 需现场 `curl` 下载 ORT 1.20.1**（`ci.yml#L173-177`），无本地 ORT 直接 `FATAL_ERROR` |
| **测试通过** | 7 个测试文件 732 行 / 28 条断言（本地 5 组 16 条 + I5 后 28 条口径），CI 无独立口径 |
| **实机验证** | `tools/camera_debug.cpp` 存在，但「现场核对角点与距离」「红蓝同帧」「模拟器画面验收」三项 `[ ]`（`plan.md#L7,#L13,#L15`） |
| **契约冻结** | 消费 X2 `vision.yaml` frozen v1.0.0；**本仓不再产出 WorldSnapshot**（`grep WorldSnapshot` = 0） |
| **版本锁定** | 根 `package.xml` `<version>0.0.1</version>`、`<license>TODO</license>`；**未声明 onnxruntime/eigen 依赖** |
| 后发布必做 | ① CI 绿灯（Acceptance `[ ]`）；② 文档/实现的 `detector.hpp` 不一致（`plan.md` 称已删，文件在）；③ README 接口表仍把 WorldSnapshot 列为本仓产出 |

## diesel_vision_backend `b97bed6`

| 缺口 | 证据 |
|---|---|
| **构建通过** | 已勾（本地 1 package finished）；CI 绿灯 `[ ]`「待 PR 触发」 |
| **测试通过** | 13 个 `ament_add_gtest`（与 `tree.md` 一致），本地 13/13 |
| **实机验证** | **无**：`plan.md#L33`「当前 MVS 枚举不到海康相机」；`README.md#L62`「时间对齐尚未实现，真实控制仍禁用」；`plan.md` 的 E 段（对时/开火门限/usb/外轮廓/禁能联调）全 `[ ]` |
| **契约冻结** | 产出 WorldSnapshot 需 X2 frozen schema（已就绪）；**伺服环待做、弹道不做**（`plan.md#L7` 原文） |
| **版本锁定** | `<version>0.0.1</version>`、`<license>TODO</license>`；**7/15 头文件仍是 `FORAY_AUTO_AIM_*` guard** |
| 后发布必做 | ① 接前端逐帧 Observation（`plan.md#L3` `[ ]`）；② 友军过滤接入链路（`plan.md#L5`「待接入链路」）；③ 整车底盘平移接云台世界原点（`plan.md#L35`） |

## diesel_navigation `66c2e5a`

| 缺口 | 证据 |
|---|---|
| **构建通过** | 已勾（「2026-11-07 CI build-ros2 真跑过」）；CI 有 `build-ros2`（ubuntu-22.04 + humble） |
| **测试通过** | 离线 8 个测试 + 105/94 压测；**`ros/nav_node.cpp` 无 ctest 用例**，只有一次性手动冒烟 |
| **实机验证** | **无**（`plan.md` Acceptance「PR #1 合入：只差 Approve 与实机验证」`[ ]`） |
| **契约冻结** | 自有接口未冻结（`plan.md` 模糊点「本仓接口未冻结」）；与 localization 的位姿/TF 未接（直接吃 `odom`） |
| **版本锁定** | `package.xml#L5` `0.1.0` + `#L8` Apache-2.0（**已合规**）；无 tag |
| 后发布必做 | ① 无 layer-gate 作业（`.diesel-layer` 声明无人校验）；② 接 localization TF/位姿、接视觉动态障碍（4 处 `diesel_vision` 旧名待改）；③ 独立恢复状态机、任务级端到端；④ 地图语义层与区域表未标注（影响 RMUL 隧道/坡道可靠性） |

## diesel_decision `63f3560`

| 缺口 | 证据 |
|---|---|
| **构建通过** | 本地 `colcon build` + ctest 9/9（`plan.md` M1 段，2026-12-06 用户确认）；**plan 的 Acceptance 却仍 `[ ]`** |
| **测试通过** | CI 三作业：`ci.yml`（Humble，默认开关 OFF，核心 CTest）、`skills.yml`（jazzy）、`ros-runtime.yml`（jazzy + `DIESEL_BUILD_ROS=ON`）；**Humble 下 ROS 运行时未验证** |
| **实机验证** | **无**；`plan.md#L214-223` 真机地图点位、动态障碍联调全 `[ ]`；「联合构建 platform_core + 自瞄后端」`[ ]` |
| **契约冻结** | **`msg/` 只有 `PrototypeWorld.msg` / `PrototypeDecision.msg`**；ActionMask/Decision/裁判消息在 X2 侧不存在（`grep ActionMask` = 0）→ 决策层正式契约无法落地 |
| **版本锁定** | `package.xml#L4` `0.1.0` + `#L7` Apache-2.0（已合规）；`.repos` pin `490fde0` **落后 dev 头一整条 M1 线**（`.repos` 条目未升到 `63f3560`） |
| 后发布必做 | ① README 是「唯一需求来源」却整段 `/mnt/hgfs` + `FORAY_BUILD_*` + 已不存在的 `patrol.xml`（23 处）；② `DIESEL_NAV_SOURCE_DIR` 适配器直接编译导航仓源码（`CMakeLists.txt#L46-57`），**不在任何 CI**；③ 与 foray_mcu 的 RoboLink 交互未实机验证（依赖 platform 的 USB CDC） |

## diesel_robots `3311fe5`

| 缺口 | 证据 |
|---|---|
| **构建通过** | **不可能**：无 package.xml / CMakeLists / src（`ls` 仅 6 个 md + 5 个合规件） |
| **测试通过** | 无 |
| **实机验证** | 无 |
| **契约冻结** | 依赖 7 个上游仓，其中 X2 的 ActionMask/Decision 未存在 ⇒ 装配根无接口可编排 |
| **版本锁定** | 无版本号；无 tag |
| 后发布必做 | **整仓距可发布最远**：5 条 plan 全部 `[ ]`，`plan.md` Agent State = `PLAN_READY`；但它被 decision/vision/localization/navigation 四仓当作「装配根」引用（README 上下游），构成**单点缺席** |

## diesel_simulation `d5f2145`

| 缺口 | 证据 |
|---|---|
| **构建通过** | 本机 2 包通过；全链需容器（宿主缺 docker/rviz2/gz/nav2*/ros_gz*/point_lio，`plan.md` 有清单） |
| **测试通过** | `colcon test` dev 3 tests / 本分支 4 tests 0 failures；三脚本门禁 + selftest 全绿；**`test_doc_trace.py` 报基线已有 D42–D59 缺口** |
| **实机验证** | 仿真类为主；**A12 FAIL**（XY 0.0531 m > 0.05、yaw 1.345° > 0.5°）、**A3 超时**（`cross_samples=0`）、**A10 双向停止未通过**（停桥后真值仍动 0.157 m）、**A15 全部 `NOT_MEASURED`** |
| **契约冻结** | 与 localization 的地图契约 A4/A5 通过（IoU 0.9335）；与 MCU 的 RoboLink 桥接 A10/A11 部分通过 |
| **版本锁定** | 5 个 `src/*` 包；**`.repos` 里没有 `diesel_simulation`**（`plan.md#L336` I8 `[ ]`）⇒ 整机一键构建拉不到仿真仓 |
| 后发布必做 | ① 容器回归不在 CI（`ci.yml#L201-203`）；② A13 断言口径错误（80 ms 下限被写成 8 ms）；③ I10 GICP 不收敛（mean residual 0.1069 m / inlier 0.437 vs 0.10/0.55）阻塞 A3/A6 |

## diesel_ws `6f6f884`

| 缺口 | 证据 |
|---|---|
| **构建通过** | 本地 `colcon_build.sh` 38 包通过（`--packages-skip rmoss_cam rmoss_gz_cam`）；**CI 的 build-ros2 恒跳过**（`plan.md#L22-23`） |
| **测试通过** | 无（元仓无测试） |
| **实机验证** | 不适用 |
| **契约冻结** | `.repos` 已 pin 8 个自研仓；**缺 `diesel_simulation`** |
| **版本锁定** | **整机 tag 未打**（`plan.md#L32` `[ ]`，`VERSIONS.md`「整机 tag 尚未产生（M6）」）；Dev 头 vs pin 有三处漂移：platform `403f408`≠`6813659`、decision `490fde0`≠`63f3560`、localization `7f4d81a`≠`ec3da24` |
| 后发布必做 | ① 集成 CI 未落地；② 命名门禁结论过期（plan.md:28 说 11 仓全绿，实测 5 仓 rc=1）；③ README 说「自研仓待接口冻结后加入」但已 pin 8 个 |

## foray_mcu `1ab53a9`

| 缺口 | 证据 |
|---|---|
| **构建通过** | CI `firmware` 作业（arm-debug/arm-release）+ `framework` + `framework-m0plus`；plan 记录 8 固件 0 告警 |
| **测试通过** | CI `host-tests`；plan 记录宿主 179/179、pytest 11/11 |
| **实机验证** | **台架通过**（两板、G1/G2/G2b/G3/G4 各一轮，含帧率 422–501、安全门 46.2–52.5 ms）；**实车零回执**（`plan.md#L9`「实车还要两周以上才到」） |
| **契约冻结** | RoboLink v0.2 仅本地实现 + 标准帧核对；**协议字段（角加速度 8 B）待 `foray_interfaces` 合入**（`tool/robolink/README.md#L15`） |
| **版本锁定** | 无版本号/tag（仅 `archive/pre-rebuild`）；`.foray-layer` 未随上位机改 `.diesel-layer` |
| 后发布必做 | ① G4b 参数通信口未定（`plan.md#L88`）；② G5 板级适配、F407 C 板未做（Acceptance 两条 `[ ]`）；③ S1–S6 上车全部 `[ ]`；④ CI 无台架作业，所有台架证据靠人工进度记录 |

## foray_mcu_controller `c370447`（dev）/ `a2cfd16`（main）

| 缺口 | 证据 |
|---|---|
| **构建通过** | **无构建入口**（无 CMakeLists / 无 preset，README 1 行） |
| **测试通过** | 无测试目录 |
| **实机验证** | 无留档 |
| **契约冻结** | 与 `foray_mcu` 的关系未在任一侧成文（foray_mcu README 上下游表无此仓；`tree.md#L10` 只提「legacy remote (ControllerCode)」） |
| **版本锁定** | 无；且 **dev `c370447`(2026-09-20) 比 main `a2cfd16`(2026-10-22) 早一个月**，分支漂移 |
| 后发布必做 | 无法评估（无文档体系、无 CI、无构建脚本），267 个 C/C++ 文件处于「代码在、状态未知」 |

---

## 汇总：距可发布的证据缺口一览

| 仓 | 构建通过 | 测试通过 | 实机验证 | 契约冻结 | 版本锁定 |
|---|---|---|---|---|---|
| diesel_interfaces | ✗（无 package.xml） | △（仅生成物编译） | — | △（vision 冻结，两份链路协议未冻） | ✗（无版本号） |
| diesel_platform | △（仅 CMake，无 colcon；CI 未勾） | △（无 sanitizer 入 CI） | △（Livox 实机过，CDC 未联调） | △（RoboLink 双端未闭合） | ✗（license TODO，pin 落后） |
| diesel_localization | ✓ | △（缺 launch 级集成测试） | ✗ | △（消息暂放本仓） | ✗（license 三类口径） |
| diesel_vision_frontend | △（依赖 ORT 现场下载） | △（本地 28 断言，CI 未勾） | ✗ | ✓（消费 frozen v1.0.0） | ✗（license TODO） |
| diesel_vision_backend | ✓（本地） | ✓（13 gtest） | ✗ | ✓（WorldSnapshot 已实现） | ✗（license TODO + guard 旧名） |
| diesel_navigation | ✓ | △（nav_node 无 ctest） | ✗ | ✗（接口未冻结） | ✓（0.1.0 + Apache-2.0） |
| diesel_decision | ✓（本地，Acceptance 未勾） | △（ROS 运行时仅 jazzy） | ✗ | ✗（只有 Prototype 消息） | ✓（0.1.0 + Apache-2.0）；pin 落后 |
| diesel_robots | ✗（无构建件） | ✗ | ✗ | ✗ | ✗ |
| diesel_simulation | △（容器外不全） | △（A3/A10/A12/A15 未过） | —（仿真） | △（A10/A11 部分） | ✗（未入 .repos） |
| diesel_ws | △（CI 恒跳过） | — | — | △（8/9 自研仓已 pin） | ✗（无整机 tag，3 处 pin 漂移） |
| foray_mcu | ✓ | ✓ | △（台架过，实车无） | ✗（协议字段待合入） | ✗（无 tag） |
| foray_mcu_controller | ✗ | ✗ | ✗ | ✗ | ✗ |

图例：✓ 有可见证据 / △ 部分有 / ✗ 无 / — 不适用或未要求。

**结论**：以「构建 + 测试 + 实机 + 契约 + 版本」五项全绿为准，目前 **0 个仓**达到可发布状态；最接近的是 `diesel_vision_backend`（缺实机与 license/旧名）与 `foray_mcu`（缺实车与协议闭环）；最远的是 `diesel_robots`（整仓未开工）与 `foray_mcu_controller`（无工程化）。**真正的发布阻塞点是横向的三件**：① X2 的 ActionMask/Decision/裁判消息未冻结（卡住 decision↔vision_backend↔robots 三仓）；② `diesel_ws` 无整机 tag 且集成 CI 恒跳过（无法证明「一套 pin 能构建出可上车系统」）；③ 实机验证在 localization/vision/decision 三仓几乎为零。