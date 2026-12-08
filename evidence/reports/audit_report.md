# ZQU-Foray「Diesel」上位机系统审计报告

- 审计对象：ZQU-Foray「Diesel」上位机（`diesel_*` 系列仓 + `foray_mcu` / `foray_mcu_controller` 固件侧 + `diesel_ws` 元仓）
- 审计日期：2026-12-08
- 审计方式：GitHub 远端源码 / 设计文档 / CI 取证 + 三套隔离基线上的可执行验证（不写任何既有 checkout，`git status` 全程 0 行，未 commit/push）
- 配套交付：证据索引 `evidence/qa/evidence_index.json`（95 条，路径 + 生成命令 + SHA256）、三份可复跑脚本 `evidence/build/repro.sh` / `evidence/interface/repro.sh` / `evidence/qa/rebuild_index.py`

**方法与口径声明（先读这一段）**

1. **三套基线一律不合并**，本报告每条结论都标基线：
   - **基线 D（dev 头）**：各仓 dev 分支 HEAD —— `diesel_decision@63f3560`、`diesel_platform@6813659`、`diesel_localization@ec3da24`、`diesel_robots@3311fe5`、`diesel_simulation@d5f2145`、`diesel_ws@6f6f884`（完整表见附录 A）；
   - **基线 R（`.repos` 锁定）**：`diesel_ws@6f6f884` 的 `.repos` 20 条 pin，含 8 个自研仓 + 上游；**decision 在此基线被锁在 `490fde0`（纯文档仓，0 个 package.xml）**；
   - **基线 P（PR#8 / `c48309b`）**：CI 集成候选，`.repos` 与 dev 逐字节一致。
2. **三类标记**：【证据】= 有可复跑的日志/源码行号；【推断】= 由证据按常规工程经验外推、未单独验证；【现场待确认】= 需真机/真固件/真硬件才能定论。
3. **状态词固定**：构建记录用 **通过 / 失败 / 受阻待验证 / 未执行**；接口行用 **已接线且验过 / 源码对齐待跑 / 需要适配 / 尚未接线 / 证据不足**；差距项用 **已实现且有验证证据 / 已实现但未验证 / 部分实现 / 仅文档/未实现 / 文档滞后 / 已废弃或被替代**。
4. 本报告已采纳 QA 核对（`evidence/qa/cross_conflicts.md`、`evidence/qa/verification_log.md`）的裁定，**旧证据中被推翻的口径一律作废**，包括：决策速率「5 Hz」→ **20 Hz**；决策「任何机器都构建不出来」→「Humble 下可构建，前置是手工提供 BT.CPP ≥4」；定位无地图「把 (0,0,0) 当合法位姿」→「`pose_valid=false`，危险点在 state 仍 50 Hz 外发」；仿真 livox「静默跳过」→「构建成功、运行时才报插件加载失败」；`colcon test`「644 failures」→「自研真实 gtest 失败 2 例，其余为上游 lint 噪声」。

---

## 0. 摘要：五问直答

| # | 问题 | 一句话结论 | 详见 |
|---|------|-----------|------|
| Q1 | 实现与原设计有哪些出入 | 4 类都成立：**设计已变更** 3 处（视觉职责后移、接口版本口径不一致、两份链路协议并存未收敛）、**文档滞后** 5 处（含 decision README 23 处旧名、ws「11 仓全绿」过期）、**只实现一部分** 5 处（决策/导航/interfaces/视觉后端/装配根）、**有据可查的明显偏差** 7 处（固件状态死值、时钟域分叉、无地图恒等位姿、兵种门控口径不一致等）；另有 **实际不稳定** 3 处。 | §1 |
| Q2 | 分层/仓库边界/装配机制是否需调整 | **是，必须调整，且只需最小范围**：4 类问题里 **装配缺口** 与 **版本治理** 是 P0、**模块职责** P1、**结构调整** P2。现状是「包级可构建、整机无入口」；回退条件是「任何装配路径不能在一台干净机器 + 单一 `.repos` 下复现，就只声明包级可构建，不宣称整机」。 | §2 |
| Q3 | 哨兵全模块 / 步兵 / 重装各能走到哪一步 | **哨兵（全模块）**：依赖 通过 → 干净构建 通过（44/44）→ 本仓测试 失败（自研 2 例真实失败 + 上游 lint 噪声）→ 整车装配启动 **失败**（无入口）→ 跨模块 失败（0/24 行验过）→ 实机 未执行 → 可发布 失败。**步兵（部分模块）**：干净构建 通过（8/8）→ 参数层启动 通过（50.008 Hz）→ 跨模块 受阻待验证 → 实机/可发布 失败。**重装（部分模块）**：构建 通过（8/8）→ 参数层实起 通过（49.999 Hz）但配置自述「为兵种预留、不参与任何默认启动或验收」→ 其余全失败。**第一阻塞全体是「装配根 `diesel_robots` 无任何构建件」**；后续独立阻塞 5 条。 | §3、§4 |
| Q4 | 接口是否统一、运行时能否接通 | **不统一，运行时基本接不通**：24 行数据流中 **已接线且验过 0 行**、源码对齐待跑 5、需要适配 8、尚未接线 11、证据不足 0。能"跑起来"的只有「定位→Nav2→仿真底盘」这一条仿真内链路，而且它靠 `sensor_scan_generation` 伪造 odom；**实车零条端到端链路可跑**。前 5 条阻断断链各带 owner 与验收命令。 | §5 |
| Q5 | 距整机还有多远、最短关键路径 | 四里程碑里 **M1 可构建只对包级成立、M2 可启动只在单仓/仿真内成立、M3 可联通 0 条通过、M4 可发布 0 个仓**。最短关键路径 8 步、整体可压缩到 4–6 周；P0 共 7 项（3 项接口契约、2 项装配与桥、2 项版本治理与整机 CI）。 | §6 |

**最高已证实里程碑（每兵种一句）**

| 兵种 | 最高已证实里程碑 | 依据 |
|------|----------------|------|
| 哨兵（全模块） | **M1-a 包级可构建 / M2-a 单仓可启动** —— `.repos` 全量 44/44 构建通过、`localization_bringup` 2 节点 50.000 Hz 可启动、仿真全栈可启动（RTF≈0.42）；但**整车装配启动 失败** | `evidence/build/logs/A1_build_all.log`、`evidence/build/logs/A2_localization_sentry_mapfixture.log`、`evidence/build/logs/D_launch_navsim_fixed.log` |
| 步兵（部分模块） | **M1-b 8 包干净构建 + M2-b 参数层启动**（无雷达无里程计，`/localization/state` 50.008 Hz，`/tf` 无输出 → 停在 INITIALIZING） | `evidence/build/logs/B_build_infantry.log`、`evidence/build/logs/B_launch_infantry.log` |
| 重装（部分模块） | **M1-b 8 包干净构建 + M2-c 参数层实起（实验性）** 49.999 Hz；`heavy.yaml` 自述不参与默认启动或验收，无兵种参数集与批准记录 | `evidence/build/logs/C_launch_heavy.log`、`evidence/build/logs/B_build_infantry.log` |

---

## 1. 预设实现 vs 实际实现（Q1）

判定词：**设计已变更 / 文档滞后 / 只实现一部分 / 有据可查的明显偏差 / 实际不稳定**（另单列 **设计本身冲突 / 历史快照 / 证据不足**，与上述五类严格区分）。

### 1.1 设计已变更（实现按新设计走，旧设计的字面描述已不再是"缺陷"）

| # | 变更内容 | 证据 | 基线 |
|---|---------|------|------|
| D-1 | 视觉职责 2026-11-14 由 `diesel_vision_frontend` 拆到 `diesel_vision_backend`：检测器仍在 frontend（`detector.hpp` 尚存），但 `WorldSnapshot`/融合/新鲜度归后端 | `evidence/arch/arch_findings.md` B 节；`evidence/gap/gap_matrix.md` VF-4/VF-9/VF-10、VB-4 | D |
| D-2 | 下位机链路以 **RoboLink v0.2 + 2027 协议**为准（`diesel_decision/integration.md`），而 `diesel_interfaces/README.md` 仍写旧协议版本 V1.7.0 | `evidence/arch/arch_findings.md` A6 / B 节 | D |
| D-3 | 两份链路协议候选稿并存未收敛：`protocol/lower_link.yaml`（`messages: []`、`kProtocolVersion 0x0001(draft)`）与 `protocol/robolink.md`（357 行）。**这是"设计本身冲突"，不是单纯文档滞后** | `evidence/interface/contract_findings.md` F-04 / F-17；`evidence/interface/interface_matrix.md` R13 | R |

### 1.2 文档滞后（实现超前于文档，或文档结论已过期）

| # | 滞后内容 | 证据 | 基线 |
|---|---------|------|------|
| L-1 | `diesel_decision` README 有 **23 处**旧名/失效路径（`/mnt/hgfs`、`FORAY_BUILD_*`、已不存在的 `patrol.xml`） | `evidence/gap/doc_drift.md` §1.1 | D |
| L-2 | `diesel_vision_backend` **7/15** 头文件 include guard 仍是 `FORAY_AUTO_AIM_*` | `evidence/gap/doc_drift.md` §1.2 | D |
| L-3 | `diesel_ws` plan 称「11 仓全无旧名残留」，实测 `check_naming.sh` 在 **platform / localization / vision_frontend / vision_backend / decision 5 仓 rc=1**（其余 5 仓 rc=0）——结论过期，门禁本身没失效 | `evidence/gap/doc_drift.md` 结论行 | D |
| L-4 | `diesel_interfaces/README.md:13` 自称「尚无源码」，实际已有 2 个生成器 + 5 个 `.msg` + 4 个测试 | `evidence/gap/doc_drift.md` §2 反例 A | R |
| L-5 | `integration.md` 的 #8/#12/#13 引用的是 `752f8a4 / 467e9d1 / 33f692b` 旧 SHA（**历史快照**），不能当作「已对接」证据 | `evidence/interface/contract_findings.md` §5 | D |
| L-6 | `foray_mcu` README/`.foray-layer` 仍用旧前缀 `foray_*`；platform 唯一活代码 `golden_v0_2.txt:2` 溯源也写旧仓名 | `evidence/gap/doc_drift.md` §1.3 | 远端 |

### 1.3 只实现一部分

| # | 契约/功能 | 已实现 | 缺 | 证据 |
|---|----------|-------|-----|------|
| P-1 | 决策 <br>`diesel_decision@63f3560` | 核心库 + 技能层 + 原型节点（3117 行），Humble 下可构建（BT 4.11.1 前缀 48.7 s）、17/17 测试、Retreat/HoldFire 冒烟正常 | 跨仓契约（ActionMask / Decision / 裁判消息全空）、下行输出无消费者、**不在任何 launch** | `evidence/decision_humble_evidence.md`；`evidence/arch/arch_findings.md` A2/A3/A5；`evidence/gap/gap_matrix.md` D-5/D-8 |
| P-2 | 导航 <br>`diesel_navigation@66c2e5a` | 引擎核心可独立测试，`nav_node` 能出 `cmd_vel` | ROS 适配只有 demo 级：只订 `map/odom/goal_pose`，不读 `pose_valid`、不读障碍物、不校验 frame/stamp、`has_pose_` 永不复位 | `evidence/arch/arch_findings.md` A11/A12；`evidence/interface/interface_matrix.md` R6/R8/R9 |
| P-3 | 接口 <br>`diesel_interfaces@9235f49` | 视觉 5 条 msg 冻结 v1.0.0，生成器可重生成且零差异 | **不是 ROS 包**（无 `package.xml`/`CMakeLists`）；决策契约、裁判消息、机间协议全空；`lower_link.yaml` `messages: []` | `evidence/interface/contract_findings.md` F-04；`evidence/build/logs/A0_import_repos.log`；`evidence/gap/release_gap.md` diesel_interfaces 节 |
| P-4 | 视觉后端 <br>`diesel_vision_backend@b97bed6` | 融合/新鲜度/直瞄（VB-4）已实现且有 gtest | **无 ROS 边界**（纯 C++ 库，还要独占 USB 直连电控）；时间对齐未实现、伺服环待做、弹道不做；MVS 枚举不到相机。**另与设计 §7.1/§7.2 冲突**：设计把「图像→检测→跟踪」定为软实时、要求进同一 component container + 零拷贝，后端却用「库调用 + 独占 USB 直连电控」绕开，且直连电控又违背同节「硬实时环直连 HAL」的归属（HAL 归 `diesel_platform`） | `evidence/arch/arch_findings.md` A10；`evidence/gap/gap_matrix.md` VB-4/VB-7/VB-8；`foray_docs/algorithm_structure.md` §7.1/§7.2 |
| P-5 | 装配根 <br>`diesel_robots@3311fe5` | 无（只有 5 份文档 / 10 个文件，全历史无 `package.xml`/`launch`/`yaml` 曾存在） | 装配 launch、共享参数、兵种参数、自测、CI | `evidence/build/logs/A0_import_repos.log`；`evidence/qa/verification_log.md` BA-06；`evidence/gap/gap_matrix.md` R-1..R-6 |

### 1.4 有据可查的明显偏差

| # | 偏差 | 证据（文件:行 @ SHA） | 基线 |
|---|------|---------------------|------|
| X-1 | **固件 SYSTEM_STATUS 死值**：`foray_mcu@1ab53a9` `app/pc_link/pc_link.cpp:85` 全仓唯一 `set_status(StatusContent{})` 传空结构 → `safety_state` 恒 0（`NO_SNAPSHOT`），platform 侧 `robolink_host_link.cpp:286-310` 只有 `safety_state==1` 才进/留 Active → `queue_control` 恒被挡 | `evidence/interface/contract_findings.md` F-11；`evidence/arch/arch_findings.md` A14 | 远端 |
| X-2 | **时钟域分叉**：协议要求 `WorldSnapshot.stamp` 是绝对 Unix 时间，后端 `WorldSnapshotData.stamp_s` 是单调秒；消费者直接当 stamp → 年龄 1.765e9 s → **STALE（实测必然踩中）** | `evidence/interface/contract_findings.md` F-06；`evidence/interface/logs/exp_vision_contract_consumer.log`（`backend_monotonic_stamp_adapted … got=STALE 超龄 1764999950 s`） | R |
| X-3 | **无地图仍发位姿**：无 `map_manifest` 时两节点报 ERROR，但 `/localization/state` 仍 49.993 Hz 发恒等位姿（`pose_valid=false / state=LOST`，只有 `/tf` 被闸门挡住） | `evidence/build/logs/A2_localization_sentry.log`；`evidence/qa/verification_log.md` BA-04；`evidence/qa/cross_conflicts.md` C-4 | R |
| X-4 | **兵种健康门控口径不一致**：`observability_ratio_threshold` 同时门控可观测性分析与 `unobservable_count` 赋值；`sentry.yaml=0.05` 生效，`infantry.yaml/heavy.yaml=0.0` → 强制置 0 → `max_unobservable_dofs` 永不触发 | `diesel_localization src/.../localization_node.cpp:628-661`、`health.cpp:182`；`evidence/qa/cross_conflicts.md` C-2 | R/D |
| X-5 | **视觉 IFF 缺失**：协议与后端均无 `enemy_confirmed`/阵营字段，`armor_id` 只是板号；决策侧 `enemy_confirmed` 无生产者（安全相关） | `evidence/arch/arch_findings.md` A9 | R |
| X-6 | **视觉契约与后端结构对不上**：协议 `TrackedTarget` 未知 `xyz_world` 填 **NaN**，后端 `SnapshotTrack` 无 id/class、缺省填 `Vector3d::Zero()`；`confidence` 两侧都**无范围检查**（源码依据 `fusion.cpp:24-62`） | `evidence/arch/arch_findings.md` A7；`evidence/interface/contract_findings.md` F-16 | R |
| X-7 | **仿真固件桥编号错位**：`sim_mcu_bridge.cpp:42` `MODE_AUTO_NAV=2`，固件真值 `VISION_TRACK=2 / AUTO_NAV=1` | `evidence/interface/contract_findings.md` F-08 | R |

### 1.5 实际不稳定 / 设计本身冲突 / 证据不足（单列，不与上面合并）

- **实际不稳定**：①仿真 `diesel_sim_livox` 缺 `livox_ros_driver2` 时 `colcon build` **rc=0 且 install 下无 `lib/`**，CI 看不出来，运行时才 `[Err] Failed to load system plugin [LivoxMid360System]`（`evidence/build/logs/D_launch_navsim.log:37`、`evidence/qa/verification_log.md` BA-07）；②`colcon test` 44 包 8 包失败但 `TEST_EXIT=0`，CI 至今不含 `colcon test`（`evidence/build/logs/A3_colcon_test.log:400-401`、`evidence/build/findings.json` BA-11）；③`accept.py ready` 失败路径抛 `RCLError` 而不是 `verdict=FAIL`（`evidence/build/logs/D_accept.log:13`，注意该日志是**修复前**留档，不能当 ready PASS 的出处）。
- **设计本身冲突**：`lower_link.yaml`（空表 + draft 版本）与 `robolink.md` 两份链路协议并存（§1.1 D-3）。
- **历史快照**：`integration.md` 旧 SHA 记录（§1.2 L-5）。
- **证据不足**：仿真 A2 精度数字 `samples=8336 max_xy_err=0.039` 找不到出处，且与 localization 仓 plan 的 M11 回执数字（0.085 / 0.101）来源不同，**不得混用**（`evidence/qa/cross_conflicts.md` C-12；`evidence/gap/cross_check.md` X-4）。

### 1.6 差距总量（`evidence/gap/gap_matrix.md`，171 行）

| 判定 | 条数 | 占比 |
|------|-----:|-----:|
| 已实现且有验证证据 | 48 | 28.1% |
| 已实现但未验证 | 18 | 10.5% |
| 部分实现 | 39 | 22.8% |
| 仅文档/未实现 | 52 | 30.4% |
| 文档滞后 | 10 | 5.8% |
| 已废弃或被替代 | 3 | 1.8% |
| 其他（R-8） | 1 | 0.6% |

---

## 2. 架构是否需调整（Q2）

### 2.1 现状依赖图（设计声明层，`.diesel-layer`）

```
                 X2  diesel_interfaces (9235f49)   ← 契约根，但不是 ROS 包
                      │
   L1  diesel_platform (6813659, 3 包)  ·  foray_mcu (1ab53a9, 固件)
                      │
   L2  (执行/底盘，foray_mcu_controller a2cfd16 自称 L2，无 CMake)
                      │
   L3  diesel_localization (ec3da24, 5 包)   diesel_vision_frontend (ac11181)
                      │
   L4  diesel_vision_backend (b97bed6)   diesel_navigation (66c2e5a)
                      │
   L5  diesel_decision (dev 63f3560 / .repos 490fde0)
                      │
   R   diesel_robots (3311fe5)  ← 装配根：仅文档，无 package.xml / launch / config
   META diesel_ws (6f6f884)     ← 元仓：.repos 20 pin（8 自研 + 上游），无整机 tag
        diesel_simulation (d5f2145, 5 包) ← 无自有 .repos，依赖外部 install
```

【证据】`evidence/gap/gap_matrix.md` §0 基线表；`evidence/gap/release_gap.md` 逐仓节；`evidence/arch/arch_findings.md` A1/A16/A17/A18。

### 2.2 运行数据流图（实际接线，箭头 = 已验证存在的连接）

```
 [仿真] ign gazebo ──/livox/lidar──► point_lio ──✗──► /aft_mapped_to_init（执行不到发布点）
    │                                      
    └─ /clock ─►（ROS 仿真时间）        [仿真 TF 中继] loam_interface + sensor_scan_generation
                                                   └─ odom→base_footprint（真实 TF 源 = ✗）

 [定位] diesel_localization ──/localization/state (50 Hz)──► ✗（零消费者）
                             ──map→odom TF──► ✗（仿真整轮无该变换；tf2_echo → Invalid frame ID "map"）
                             ◄── /odom（订阅本体里程计）

 [导航] nav_node ──► /cmd_vel ──► [仿真] Nav2 命名空间 /diesel/sentry ──► mcu_bridge（仿真）
                 └──► ✗ 实车无 RoboLink 主编排（平台侧 RoboLinkHostLink 全仓唯一实例在仿真 sim_mcu_bridge.cpp:261）

 [视觉] frontend ──进程内 Observation──► backend ──✗──► WorldSnapshot（无 ROS 生产者、无消费者）

 [决策] decision_node ──/decision/prototype_status (20 Hz)──► ✗（除自身外 0 消费者）
                     ◄── /decision/prototype_world（只有 mock 世界在发）
                     └── 进程内 DieselNavigationBackend（MockNavigation 同进程），与独立进程 nav_node 无任何接口
```

【证据】`evidence/interface/interface_matrix.md` R1–R24 总表与 §二；`evidence/build/logs/D_probe_final.log:320-325`（tf2_echo `Invalid frame ID "map"`）；`evidence/build/logs/D_launch_navsim_fixed.log:307,311`（livox/ready PASS 但 map→odom 缺）；`evidence/interface/contract_findings.md` F-05b。

### 2.3 总体判断

**需要调整，但不需要重构。** 分层本身的语义（X2 契约 → L1/L2 硬件 → L3 感知 → L4 算法 → L5 决策 → R 装配）在源码耦合上站得住：跨层依赖全部走 `diesel_interfaces`（`foray_mcu` 侧走 `foray_interfaces`），本报告范围内**没有发现跨层反向 include 或跨界调用**。真正缺的是「层之间没有装配件把它接起来」，以及「同一套声明在三条基线上给出了不同答案」。判断依据：

- 依赖方向：`.diesel-layer` 12 仓声明齐全，layer-gate 在 platform/simulation/decision 等仓存在（`evidence/gap/doc_drift.md` §3 G-14；`evidence/gap/cross_check.md` X-5 指出 navigation 与两个视觉仓**无 layer-gate 作业**）。
- 耦合实际：能跨仓直接编译进同一个进程的只有决策的 `DIESEL_NAV_SOURCE_DIR`（进程内编译导航源码），它绕过 layer-gate 且不在 CI（`evidence/gap/doc_drift.md` G-10；`evidence/gap/gap_matrix.md` D-11）。
- 装配实际：全组织 6 个 launch，全部落在 decision / localization_bringup / simulation 三仓，**装配根 `diesel_robots` 贡献 0 个**（`evidence/build/findings.json` BA-06）。

### 2.4 必要调整（按 BRIEF 要求的四类）

#### ① 装配缺口（P0，本轮必须先做）

| 项 | 最小改动 | 验收命令 | 证据 |
|----|---------|---------|------|
| 装配根落地 | `diesel_robots` 变成真有 `package.xml` + `launch/<robot>.launch.py` + `config/shared.yaml` + `config/<robot>.yaml` + 自测；先做「同一 launch 里跑 point_lio + localization + nav + decision」的最小整机 | `test -f diesel_robots/package.xml`；`ros2 launch diesel_robots sentry.launch.py`；`ros2 node list \| grep -E "diesel_(localization\|nav\|decision\|vision)"` 五类齐全 | `evidence/build/findings.json` BA-06；`evidence/arch/arch_findings.md` C-1 |
| 决策进仿真链 | 把 `diesel_decision_node` 加入 `diesel_simulation navigation_sim.launch.py`，决策的 `prototype_world` 改由 `localization/state` 喂 | `ros2 launch diesel_simulation navigation_sim.launch.py` 后 `ros2 node list \| grep decision`；`ros2 topic info /decision/prototype_status -v` 至少 1 个订阅者 | `evidence/arch/arch_findings.md` A2；`evidence/interface/interface_matrix.md` R15 |
| 实车 RoboLink 主编排 | 在 platform 或 robots 里补一个**非仿真**的 RoboLink 宿主桥（现唯一实例在 `sim_mcu_bridge.cpp:261`） | `grep -rn RoboLinkHostLink src/` 期望 ≥2 处且非仿真包；`ros2 launch diesel_robots sentry.launch.py link_device:=/dev/ttyACM0`；`ros2 topic echo /mcu_link/status --once` → `link_state=Active` | `evidence/interface/contract_findings.md` F-05b；`evidence/build/logs/A2_platform_driver_node_check.log` |

#### ② 版本治理（P0）

| 项 | 最小改动 | 验收命令 | 证据 |
|----|---------|---------|------|
| `.repos` 把 decision 推进到 dev 头 | 现 pin `490fde0`（纯文档，0 包）；dev 头 `63f3560` 才有代码 | `colcon list --base-paths src \| grep diesel_decision`（现为空） | `evidence/build/logs/A0_import_repos.log`；`evidence/qa/verification_log.md` BA-01 |
| 补 `diesel_simulation` 的 `.repos` | 现无自有 `.repos`，依赖外部 install 提供 `ros_gz_bringup`/`point_lio`/`nav2`/`livox_ros_driver2` | 干净机 `vcs import < .repos && colcon build` 后 `ls install/diesel_sim_livox/lib` 非空 | `evidence/arch/arch_findings.md` A18；`evidence/gap/gap_matrix.md` S-16；`evidence/qa/verification_log.md` BA-07 实测 D |
| BT.CPP ≥4 获取路径写成可执行物 | Humble 只带 `behaviortree_cpp_v3 3.8.7`，决策 CMake 只认 `behaviortree_cpp` 且要求 ≥4；补 4.11.1 前缀后实测可构建 | `colcon build --packages-select diesel_decision --cmake-args -DDIESEL_BUILD_ROS=ON` 一次成功（无手工 prefix） | `evidence/qa/qa_logs/ba03_build_ros_on.log`（失败）/ `ba03_build_ros_on_bt4.log`（成功）；`evidence/decision_humble_evidence.md` |
| 整机 tag + 集成 CI 真正跑 | `diesel_ws` 无整机 tag；`build-ros2` 恒跳过 | `git tag` 有 `v*` 整机 tag；CI 集成作业出现 `Summary: NN packages finished` | `evidence/gap/release_gap.md` diesel_ws 节；`evidence/work/ci_runs_diesel_ws.txt`；`evidence/gap/doc_drift.md` G-9 |

#### ③ 模块职责（P1）

- **视觉后端补 ROS 适配层**（或在 robots 里写桥）：发布契约 `WorldSnapshot`、把单调秒换成绝对时间、补 `id`/`frame_id`。现状 `package.xml` 不含 ROS 依赖（`evidence/interface/contract_findings.md` F-03/F-06）。
- **`/cmd_vel` 所有权与 `/map` 所有权定死**：决策侧无 namespace/remap，输出到根 `/cmd_vel`；Nav2 输出在 `/diesel/sentry/cmd_vel`，同名不同命名空间（`evidence/interface/contract_findings.md` F-09、D-5；`evidence/interface/interface_matrix.md` R10/R19）。
- **决策下行补消费路径**：云台/发射/底盘模式目前只有 `prototype_status`，0 消费者（`evidence/arch/arch_findings.md` A3）。
- **定位健康门控统一兵种口径**：把 `observability_ratio_threshold` 与 `unobservable_count` 赋值解耦，`infantry/heavy` 的 `0.0` 不能当"关闭"用（`evidence/qa/cross_conflicts.md` C-2；`localization_node.cpp:628-661`）。

#### ④ 结构调整（P2，非本轮）

- `foray_mcu_controller`（dev `c370447` 比 main `a2cfd16` 早一个月、267 个 C/C++ 文件、无 CMake/无 CI/1 行 README）**纳入或被替代**，需要一次明确决策（`evidence/gap/release_gap.md` foray_mcu_controller 节；`evidence/gap/cross_check.md` X-2）。
- `diesel_interfaces` 是否变成 ROS 包：现状 0 生成物，5 条视觉 msg 有 3 个字段写了枚举类型名，rosidl 不接受；实验里已临时改 `uint8` 才编过（`evidence/interface/repro.sh` §1 注释、`evidence/interface/contract_findings.md` F-04）。

### 2.5 兼容边界

- 保持 `diesel_*` 命名与 `.diesel-layer` 层级，**不在本轮引入新仓**（`evidence/arch/arch_findings.md` C-5）。
- 第三方保持 pin 上游 `SMBU-PolarBear-Robotics-Team`，补 `*-foray-fork` **或**显式写豁免记录（`evidence/arch/arch_findings.md` A17）。
- 契约先行：`diesel_interfaces` 的 `robolink.md` 与 `lower_link.yaml` 必须先收敛到**一份**，否则 platform 与 foray_mcu 各自的编解码实现都不能算"依契约"（`evidence/interface/contract_findings.md` F-04/F-17/D-4）。

### 2.6 迁移顺序

1. **契约收敛**（interfaces：链路协议二选一 + 决策/裁判消息冻结）→ 2. **版本治理**（`.repos` 推 decision、补 simulation `.repos`、BT 获取路径、整机 tag）→ 3. **装配根落地**（robots 出 launch，先把"无硬件可跑"的仿真整机打通）→ 4. **实车桥**（RoboLink 非仿真宿主 + 固件 status 修复）→ 5. **模块职责**（视觉 ROS 适配层、`/cmd_vel`/`/map` 所有权）→ 6. **结构调整**（mcu_controller 收纳）。

每一层都是下一层的前置：没有 3 就不能验收 4，没有 1 就不能验收 5。

### 2.7 回退条件

**任何一条装配路径若不能在一台干净机器 + 单一 `.repos` 来源下复现，就回退到「只声明包级可构建」，不宣称整机可装可跑。** 这条纪律现在就适用：`evidence/build/build_matrix.md` 场景 D 依赖 `ws_sentry/install` 里的 `livox_ros_driver2` overlay，`repro.sh` 因为先 `ros_env` 永远看不到跳过分支（`evidence/qa/cross_conflicts.md` C-11 G-2）。

---

## 3. 哨兵「完整模块」能走到哪一步（Q3）

### 3.1 构建装配矩阵（基线 R = `.repos`，宿主 Ubuntu 22.04 / ROS Humble / gcc 11.4.0 / cmake 3.22.1 / 24 核，工具链指纹 `evidence/build/logs/toolchain.txt`）

| 阶段 | 状态 | 关键数字 / 命令 | 日志 |
|------|------|----------------|------|
| 1 依赖可获取 | **通过** | `vcs import` 19/19 pin 命中（含私有 `mvs_sdk b55df46`）；`src/` 下 `package.xml` **45** 个 | `evidence/build/logs/A0_import_repos.log`、`evidence/build/logs/A1_pkglist_src.txt` |
| 2 干净构建+安装 | **通过** | `Summary: 44 packages finished [4min 11s]`，rc=0；前视真 ONNX（`libonnxruntime.so.1` NEEDED）、双驱动真 SDK（livox 301 符号） | `evidence/build/logs/A1_build_all.log` |
| 3 本仓测试 | **失败** | `colcon test` 8 包有失败但 `TEST_EXIT=0`；**自研真实 gtest 失败 2 例**（都在 `diesel_vision_backend`：`AimToUsbBytesAfterHandshake` HostLinkState 实际 4-byte `<02-00 00-00>` 期望 `<03>`；`CppUsbHandshakeObserveStartExpireRecoverStopWithoutFire` ready 实际 false），其余 644 项基本是上游 `livox_ros_driver2` cpplint 噪声 | `evidence/build/logs/A3_colcon_test.log:398-401`、`evidence/qa/verification_log.md` BA-11 |
| 4 整车装配启动 | **失败** | `diesel_robots@3311fe5` 无 `package.xml`/launch/源码 → 无仓库入口 | `evidence/qa/verification_log.md` BA-06 |
| 4a 单仓可启动（定位） | **通过** | `localization_bringup` 2 节点，`/localization/state` `average rate: 50.000`（带地图 fixture） | `evidence/build/logs/A2_localization_sentry_mapfixture.log:18` |
| 4b 单仓可启动（定位，无地图） | **通过（带高危）** | 仍 49.993 Hz 发包，`pose_valid=false / state=LOST`，只有 `/tf` 被闸门挡 | `evidence/build/logs/A2_localization_sentry.log`；`evidence/qa/verification_log.md` BA-04 |
| 4c 单仓可启动（决策） | **受阻待验证（装配）** | 默认 `DIESEL_BUILD_ROS=OFF` 只有 `libdiesel_decision_core.a`；`ON` 无 BT4 → CMake Error；补 BT 4.11.1 → `Summary: 2 packages finished [48.7s]`，三可执行齐，`ctest` 9/9 | `evidence/qa/qa_logs/ba02_build.log`、`ba03_build_ros_on.log`、`ba03_build_ros_on_bt4.log`；`evidence/decision_humble_evidence.md` |
| 4d 单仓可启动（platform） | **失败** | `grep rclcpp` 命中 0，install 里唯一可执行是 `diesel_net-helper` | `evidence/build/logs/A2_platform_driver_node_check.log` |
| 5 跨模块链路 | **失败** | 24 行数据流 **已接线且验过 0 行** | `evidence/interface/interface_matrix.md` §一 |
| 5a 仿真全栈启动 | **通过（仿真内）** | `livox verdict=PASS achieved_hz=9.94`、`ready=PASS`（bt_navigator/controller_server active）；RTF≈4.18–4.21（`/clock` 418–421 msg/s × 10 ms）；**但 map→odom 全程缺失** | `evidence/build/logs/D_launch_navsim_fixed.log:307,311`、`evidence/build/logs/D_probe_final.log:320-325` |
| 6 实机 | **未执行** | 硬件未到（`foray_mcu` plan「实车还要两周以上才到」）；Livox 实机已通过、Hikvision 取流通过但无留档、USB CDC 与 MCU 联调未做 | `evidence/build/findings.json` hardware_validation；`evidence/gap/release_gap.md` diesel_platform 节 |
| 7 可发布 | **失败** | 0 个仓达到「构建+测试+实机+契约+版本」五项全绿 | `evidence/gap/release_gap.md` 汇总 |

**包数 45 → 44 的加注**：差额唯一来源是 `polled_camera`（上游 `image_common@28775054` 自带被 git 跟踪的 `COLCON_IGNORE`，colcon 主动跳过），**不是本仓 `--packages-skip`**（`evidence/qa/cross_conflicts.md` C-5）。

**CI 旁证**：同一 `.repos` 的 CI（`Integration CI` run 47776246112 @ `c48309b`）绿，但它只构建 **43 包**——跳过 `diesel_vision_frontend`（无 ONNX）与全部驱动（`evidence/work/ci_runs_diesel_ws.txt`、`evidence/work/log_integration_47776246112.txt`）。**CI 绿 ≠ 44/44 通过**，两者不可合并。

### 3.2 三个集合的差集（BRIEF 要求：「manifest 全量 / 设计要求全模块 / 实际启动模块」）

| 集合 | 规模 | 明细 |
|------|-----:|------|
| A. `.repos` manifest 全量 | **44 包**（`src/` 45 个 `package.xml` − `polled_camera`） | 8 自研仓贡献 **11 包**（localization 5 / platform 3 / navigation 1 / vision_backend 1 / vision_frontend 1）；decision、robots、interfaces 贡献 **0** |
| B. 设计要求全模块 | **至少 5 类运行件**：定位、地图、Nav2、决策、视觉（前后端），加装配与桥 | 设计文档口径见 `diesel_robots` 上下游表与 `integration.md`（`evidence/gap/release_gap.md` diesel_robots 节） |
| C. 仿真内实际启动模块 | **22 个进程**：ign gazebo、ros_gz_bridge、point_lio、diesel_localization、diesel_map_server、robot_state_publisher、loam_interface、sensor_scan_generation + Nav2 12 节点（map_server / lifecycle_manager / bt_navigator / controller_server / planner_server / behavior_server / smoother_server / waypoint_follower / velocity_smoother / global_costmap / local_costmap）+ 静态 TF publisher，另有 mcu_bridge 由 sim launch 拉起 | `evidence/build/build_matrix.md` §2.4；`evidence/build/logs/D_launch_navsim_fixed.log` |
| **A − B** | decision（1 包）、vision_backend（1 包）、vision_frontend（1 包）、platform 3 包中的 ROS 侧 | 三仓在 manifest 内但无任何 launch |
| **B − C** | **决策、视觉（前后端）、platform（下位机链路）** | 全树 `grep diesel_decision\|decision_node` = 0（`evidence/arch/arch_findings.md` A2） |

**结论**：哨兵"全模块"在设计上和 manifest 上都齐，**实际启动的只有「定位 + 地图 + Nav2」+ 仿真底座**；决策与视觉从未在同一 launch 里与定位/导航同时运行。

**上游替代与自研是否同一 launch**：是。`navigation_sim.launch.py` 同时起上游 `point_lio`、`loam_interface`、`sensor_scan_generation`、Nav2 与自研 `diesel_localization`、`diesel_map_server`；但**自研 `diesel_navigation nav_node` 不在其中**，Nav2 替代了它（`evidence/interface/interface_matrix.md` R19；`evidence/build/build_matrix.md` 场景 D 节点清单）。

### 3.3 仿真能否承担「版本锁定验收路径」

**不能，当前只到「演示级」。** 三条理由：

1. 仿真仓无自有 `.repos`，依赖工作区 install 提供 ros_gz_bringup / point_lio / nav2 / livox_ros_driver2（`evidence/arch/arch_findings.md` A18）。
2. 关键真值链路本身不通过：仿真仓自身验收 A3 SUCCEEDED **未通过**（240 s 超时）、A10 双向停止门槛 **失败**（停桥后真值仍移动 0.157 m）、A12 里程计漂移 **FAIL**（XY 0.0531 > 0.05、yaw 1.345° > 0.5°）、A13 断言把 80 ms 写成 8 ms（`evidence/gap/gap_matrix.md` S-4 / S-9 / S-11 / S-12）。
3. 时间尺度不可直接对外：RTF ≈ 0.42（按 `/clock` 10 ms 步长），livox 8.17–8.32 Hz vs 10 Hz 名义（`evidence/qa/verification_log.md` BA-15）。

**可行的用法**：把仿真当作「装配回归 + 契约回归」的承载（决策进 launch、Action 全生命周期、断流/超时注入），不当作精度验收或版本锁定验收。

### 3.4 第一阻塞与后续独立阻塞（哨兵）

- **第一阻塞（全体共有）：装配根缺席** —— `diesel_robots@3311fe5` 无 `package.xml`/launch/config/源码。卡住"整车装配启动"及其后所有阶段。证据：`evidence/build/findings.json` `blocking_summary.first_blocker_overall = BA-06`。
- **后续独立阻塞（不依赖第一阻塞解决，各自独立卡住一个侧面）**：
  1. **决策不在任何 launch 且开工需 BT ≥4**（BA-02→BA-03）：`evidence/qa/qa_logs/ba03_build_ros_on.log`。
  2. **定位无地图恒等位姿 + 兵种门控口径不一致**（BA-04/BA-05；其中 BA-05 标题被 QA 推翻、成立部分只剩 infantry/heavy）：`evidence/qa/cross_conflicts.md` C-2/C-4。
  3. **platform 无 ROS 节点**（BA-09）：`evidence/build/logs/A2_platform_driver_node_check.log`。
  4. **仿真 `accept.py ready` 假阳性**（`last_state=OK` 但 map→odom 不存在，BA-10）：`evidence/build/logs/D_launch_navsim_fixed.log:311` 对比 `evidence/build/logs/D_probe_final.log:320`。
  5. **CI 绿 ≠ 可启动**（BA-01/BA-14）：CI 43 包 vs 本地 44 包。

---

## 4. 步兵 / 重装「部分模块」能走到哪一步（Q3 续）

### 4.1 构建装配矩阵（基线：干净工作区 `ws_infantry`，只放 interfaces 9235f49 / platform 403f408 / localization 7f4d81a 三仓，无 overlay）

| 阶段 | 步兵 infantry | 重装 heavy | 日志 |
|------|--------------|-----------|------|
| 依赖闭包 | **通过**：3 仓 → `colcon list` 8 包 | 同左（同一套 3 仓） | `evidence/build/logs/B_build_infantry.log` |
| 干净构建 | **通过**：`Summary: 8 packages finished [2min 10s]`，rc=0，`DRIVER_LIVOX=OFF / DRIVER_HIKVISION=OFF`（与 CI 默认一致） | **通过**：共用同一 8/8 构建 | `evidence/build/logs/B_build_infantry.log:89,91` |
| 本仓测试 | **未执行**（本场景只验构建与启动） | **未执行** | — |
| 参数层启动 | **通过**：2 节点，`/localization/state` `average rate: 50.008`；判据 `fov=360.0x180.0° voxel=0.10 min_source_points=0 max_unobservable_dofs=6 observability_ratio=0.000`；先验地图已加载；`/tf` **无输出** → 停 INITIALIZING | **通过（实验性）**：`average rate: 49.999`；`voxel=0.12 observability_ratio=0.000` | `evidence/build/logs/B_launch_infantry.log:7,17`、`evidence/build/logs/C_launch_heavy.log:7,17` |
| 整车装配启动 | **失败**：同样无 robots 装配根 | **失败**（更甚：缺兵种参数集与批准记录） | `evidence/build/findings.json` BA-06/BA-13 |
| 跨模块链路 | **受阻待验证**：无雷达、无里程计，链路未跑 | **受阻待验证**：缺配方 | `evidence/build/build_matrix.md` §3/§4 |
| 实机 | **未执行** | **未执行** | `evidence/build/findings.json` hardware_validation |
| 可发布 | **失败** | **失败** | `evidence/gap/release_gap.md` |

### 4.2 构建行为 vs 运行行为的区别（BRIEF 要求区分）

- **`--packages-select` / `--packages-up-to` 的静默裁剪**：`--packages-up-to diesel_localization_bringup` → 4 包（bringup/core/map/ros，**relocalization 不在**）；`--packages-up-to diesel_simulation_bringup` → **空集**；`--packages-select` 可能只装 1 个包。这是「装好了但实际少装」，不会报错。证据：`evidence/build/logs/BC_packages_up_to.txt`、`evidence/build/findings.json` BA-12。
- **CMake 裁剪**：platform 的两个驱动默认 `OFF`（`DIESEL_BUILD_DRIVER_HIKVISION / _LIVOX`），默认 CI 只跑 stub；步兵/重装的 8/8 构建同样是 **OFF**，所以"8/8 通过"**不含真驱动**。证据：`evidence/build/logs/B_build_infantry.log`、`evidence/gap/doc_drift.md` G-1。
- **装好但 launch 少启动**：步兵只起 2 个节点（map_server + localization_node），没有雷达、没有里程计、没有 TF 源 → 契约字段对（`pose_valid=false`）但链路不可用。重装同理。
- **干净环境移除排除项后是否有隐式依赖**：没有。`ws_infantry` 里只有 3 仓 8 包，能 8/8 通过（`evidence/build/logs/B_build_infantry.log`），说明步兵/重装的构建闭包是自足的；**问题不在构建闭包，而在装配与运行闭包**。

### 4.3 兵种差异（口径不一致是本轮必须说清的一条）

| 参数 | sentry.yaml | infantry.yaml | heavy.yaml | 评价 |
|------|------------|---------------|------------|------|
| `observability_ratio_threshold` | **0.05**（生效） | **0.0**（短路） | **0.0**（短路） | 兵种口径不一致，`max_unobservable_dofs` 对步兵/重装形同虚设（`evidence/qa/cross_conflicts.md` C-2） |
| `voxel` | 0.10 | 0.10 | **0.12** | 重装与步兵几乎相同（`evidence/build/findings.json` BA-13） |
| `min_source_points` / `max_unobservable_dofs` | 100 / 3 | 0 / 6 | 0 / 6 | 同上 |
| 自述状态 | — | 无「预留」措辞（头部只写「以外部里程计输入为主」，`pose_source: auto`） | `heavy.yaml` 头注释：「本配置为装甲兵种**预留**，不参与任何默认启动或验收；保留以免丢失既有标定值」 | 重装**自带「不参与验收」声明**，本轮 49.999 Hz 启动属**实验性**（`evidence/build/build_matrix.md` §4；`config/heavy.yaml:3-4@ec3da24`） |

### 4.4 第一阻塞与后续独立阻塞（步兵 / 重装）

- **第一阻塞**：同哨兵——装配根缺席（BA-06）。
- **后续独立阻塞**：①**重装缺兵种参数集与批准记录**（BA-13：navigation 只有 `shared/rmul_2027`，decision 只有 `decision.yaml`）；②**兵种健康门控 `0.0` 短路**（C-2）；③**缺 launch 级集成测试**（localization plan 原文自述，`evidence/gap/gap_matrix.md` L-11）；④**参数经 `RewrittenYaml(root_key=robot_namespace)` 加载，根键不匹配会静默丢整份参数**——哨兵仿真里 `observability_ratio=0.050` 生效属运气（`evidence/qa/verification_log.md` QA-N3）。

---

## 5. 模块通信接口矩阵与阻断整机的断链（Q4）

### 5.1 矩阵总览

完整 24 行见 `evidence/interface/interface_matrix.md`（483 行，每行含两端 `file:line@SHA`）。此处给分布与"接线状态"的机制性结论：

| 判定 | 行数 | 行号 |
|------|-----:|------|
| 已接线且验过 | **0** | — |
| 源码对齐待跑 | **5** | R13 R14 R16 R19 R20 |
| 需要适配 | **8** | R5 R6 R7 R10 R11 R12 R17 R18 |
| 尚未接线 | **11** | R1 R2 R3 R4 R8 R9 R15 R21 R22 R23 R24 |
| 证据不足 | **0** | — |
| 合计 | **24** | |

口径说明：R21（`/localization/map_meta`）初版判"源码对齐待跑"，本轮按词表改判 **尚未接线**（零消费者）。

### 5.2 接口"统一性"逐维判断

| 维度 | 判断 | 证据 |
|------|------|------|
| 消息注册/生成 | **不统一**：`diesel_interfaces` 不是 ROS 包，无 `package.xml`/`CMakeLists`；5 条视觉 msg 里 3 个字段写枚举类型名，rosidl 不接受（实验里改 `uint8` 才编过） | `evidence/interface/contract_findings.md` F-04；`evidence/interface/repro.sh` §1 |
| 话题名 / namespace / remap / QoS / 频率 | **不统一**：决策无 namespace → 根 `/cmd_vel`；Nav2 在 `/diesel/sentry/cmd_vel`；两处同名不同域；定位 `odom` 订阅 QoS 实测 best_effort depth 5 而 README 声明 sensor_data | `evidence/interface/contract_findings.md` F-09；`evidence/build/logs/B_launch_infantry.log:9` |
| 字段语义/枚举/单位/范围/无效表示 | **不统一**：RoboLink Mode 编号错位（仿真 `MODE_AUTO_NAV=2`，固件 `VISION_TRACK=2`）；TrackedTarget 未知填 NaN vs 后端填 Zero；`confidence` 双侧无范围检查 | `evidence/interface/contract_findings.md` F-08 / F-16；`evidence/arch/arch_findings.md` A7 |
| frame_id / TF | **不统一**：导航不校验 goal 的 `frame_id`（`frame_id:"odom"` 60/60 被接受）；决策把 odom 的 `frame_id` 强制当 `"map"`；`base_footprint` 与 `body` 帧无人发（仿真靠 `loam_interface`/`sensor_scan_generation`） | `evidence/interface/contract_findings.md` F-10 / F-09 / F-12；`evidence/interface/logs/nav_experiments_all.log` |
| 时间戳/时钟/单调时钟/仿真时间 | **不统一**：视觉后端用单调秒、协议要求绝对 Unix 时间 → 年龄 1.765e9 s → STALE；固件 arbiter 用**本地接收时刻**判新鲜 | `evidence/interface/contract_findings.md` F-06；`evidence/interface/interface_matrix.md` R16 |
| 超时/失联/降级/恢复 | **不统一**：决策侧位姿超龄 250 ms 即判失败并清零速度，导航侧 `has_pose_` 永不复位、无超时 | `evidence/interface/contract_findings.md` F-18；`evidence/interface/logs/nav_node_odom_stops.log` |
| 导航 Action 全生命周期 | **不成立**：决策只有进程内 `NavigationBackend`（六态 API 无终态语义、无 feedback、无 cancel 契约）；导航只有 `goal_pose` | `evidence/interface/interface_matrix.md` R8/R9 + §四 |
| RoboLink / lower_link 权威定义 | **未定**：两份候选稿并存；`lower_link.yaml` `messages: []`；platform `kHostCapabilities` 不含 gimbal-ish 能力位 | `evidence/interface/contract_findings.md` F-04 / F-14；`evidence/arch/arch_findings.md` A6 |
| mock / 回放 / 故障注入 | **部分具备**：本轮自建 `nav_pose_emitter.py`（6 种注入）、`nav_goal_producer.py`（7 阶段）、`run_cpp_vision_consumer`（16 例）、`run_backend_pipeline`（15 项）；仓库侧只有仿真 `accept.py`，且 `heavy.yaml` / 实车回放均无 | `evidence/interface/experiments/README.md`；`evidence/gap/gap_matrix.md` L-6（实车 bag 回放未做）、R-4（无硬件回放根未做） |

### 5.3 阻断整机的前 5 条断链（各带 owner 与验收命令）

**① F-01｜决策 → 导航无跨进程接口**（owner：decision 组 + navigation 组，interfaces 冻结契约）
现状：决策只有进程内 `DieselNavigationBackend`/`MockNavigation`；导航只有 `goal_pose → cmd_vel`，无 Action、无 feedback、无取消终态。两端都在同一进程才通，实际是两个进程。
验收命令：
```bash
ros2 interface show diesel_interfaces/action/NavigateToGoal          # goal: PoseStamped+target_uuid; result: outcome{SUCCEEDED,FAILED,CANCELED,REJECTED}+detail; feedback: 剩余距离/位姿/进度
ros2 action info /navigate_to_goal -t                                 # Action servers: 1
ros2 action send_goal /navigate_to_goal diesel_interfaces/action/NavigateToGoal "{...}" --feedback
ros2 action send_goal /navigate_to_goal ... --cancel-after 2          # outcome=CANCELED 且 500 ms 内 cmd_vel 全零
./evidence/interface/experiments/run_nav_experiments.sh                # 基线：healthy 18/60 非零
```
证据：`evidence/interface/contract_findings.md` F-01；`evidence/interface/interface_matrix.md` R8/R9、§四；`evidence/interface/logs/nav_experiments_all.log:50-57`（现基线）。

**② F-05b｜实车无 RoboLink 主编排**（owner：platform link 组 + 机器人集成组）
现状：`RoboLinkHostLink` 全仓**唯一实例在仿真** `sim_mcu_bridge.cpp:261`；platform `grep rclcpp` 命中 0；robots 无 `package.xml`/launch。
验收命令：
```bash
test -f diesel_robots/package.xml                                      # 现状 BLOCK
grep -rn "RoboLinkHostLink" src/                                       # 期望：platform 实现 + 一个非仿真 ROS 桥
ros2 launch diesel_robots sentry.launch.py link_device:=/dev/ttyACM0
ros2 node list | grep -E "robolink|localization|nav_node|decision|vision"   # 五类齐全
ros2 topic echo /mcu_link/status --once                                 # link_state=Active
```
证据：`evidence/interface/contract_findings.md` F-05b；`evidence/build/logs/A2_platform_driver_node_check.log`。

**③ F-11 + F-08｜上行死值 → 永不 Active（仿真绿灯 / 真车永红）**（owner：电控组 + platform link 组；仿真桥 owner = 仿真组）
现状：`pc_link.cpp:85` 唯一 `set_status(StatusContent{})` → `safety_state` 恒 0；platform `:308-315` 只在 `safety_state==1` 进/留 Active → `queue_control` 恒被挡；仿真桥 `firmware_confirms()` = `link_state==Active && last_rx_control_seq>0` **绕开同一字段**。
验收命令：
```bash
./evidence/interface/repro.sh --skip-nav --skip-build
grep -n "set_status" foray_mcu/app/pc_link/pc_link.cpp                 # 现状 :85 空结构
grep -n "kSafetyStateControlValid" diesel_platform -r                   # 现状 :44,:308-315
foray_mcu_host_sim --port /tmp/diesel_mcu & \
  robolink_bridge --device /tmp/diesel_mcu                             # 期望 HELLO_ACK → SYSTEM_STATUS safety_state=1 → ACTIVE
ros2 topic pub -r 50 /cmd_vel ...                                      # 之后 last_accepted_seq 递增、三字段随控制流变化
grep -n "firmware_confirms" diesel_simulation                          # 该旁路须删除或加 safety_state==1
```
证据：`evidence/interface/contract_findings.md` F-11 / F-08；`evidence/interface/interface_matrix.md` R12/A14。

**④ F-07 + F-12｜定位与导航/决策无契约、`map→odom` 零消费者**（owner：定位组 + 导航组 + 决策组）
现状：`localization/state` 有 `STATE_LOST`/`pose_valid` 但**零消费者**；`map→odom` 只发不订，仿真整轮无该变换（`tf2_echo map odom → Invalid frame ID "map"`）；导航只订 `odom`、决策用 odom 年龄 250 ms 当代理指标。
验收命令：
```bash
grep -rn "localization/state" diesel_navigation diesel_decision        # 现状：无命中
ros2 topic echo /diesel/sentry/localization/state --once               # pose_valid + state∈{OK,DEGRADED}
ros2 run tf2_ros tf2_echo map odom                                     # 现状 Invalid frame ID "map"
nav_pose_emitter.py --stop-after 12                                    # 期望 ≤250 ms 归零 + 一条定位失效上报
```
证据：`evidence/interface/contract_findings.md` F-07 / F-12 / F-18；`evidence/build/logs/D_probe_final.log:320-325`；`evidence/interface/logs/nav_node_odom_stops.log`。

**⑤ F-03｜视觉 `WorldSnapshot` 无 ROS 生产者**（owner：视觉组 + interfaces 组 + 决策组）
现状：`diesel_vision_backend` 的 `package.xml` 不含 ROS 依赖；`Observation.stamp` 单调秒、无 `frame_id`/`corners`/`yaw`；`SnapshotTrack` 无 `id`；决策的 `PrototypeWorld` 只能来自 mock 世界。
验收命令：
```bash
colcon build --packages-select diesel_interfaces && ros2 interface show diesel_interfaces/msg/WorldSnapshot
ros2 topic info /vision/tracked_targets -v                             # publisher 1 + 决策订阅
ros2 topic echo /vision/tracked_targets --once                         # stamp 为 Unix 绝对时间、frame_id="map"、id∈[0,254]、confidence∈[0,1]
./evidence/interface/experiments/run_cpp_vision_consumer.sh && ./evidence/interface/experiments/run_backend_pipeline.sh
```
证据：`evidence/interface/contract_findings.md` F-03 / F-04 / F-06；`evidence/interface/logs/exp_vision_contract_consumer.log`；`evidence/interface/logs/exp_backend_pipeline.log`。

**未进前 5 但同样阻断可发布**：F-04（interfaces 不是 ROS 包）、F-02（48/56 编码与浮点校验口径）、D-5（`/cmd_vel` 归属未定）——`evidence/interface/interface_matrix.md` §六 末段。

### 5.4 运行时能否"正确解释数据"——三条实测反例

| 反例 | 现象 | 证据 |
|------|------|------|
| 导航不校验 goal | `frame_id:"odom"` 60/60 被接受并出非零速度；`stamp=0` 48/60、`stamp=now-10s` 37/60 同样被跟踪（NaN 有守卫：0 条 NaN/Inf） | `evidence/interface/logs/nav_experiments_all.log:50-56`；`evidence/interface/contract_findings.md` F-10 |
| 导航不校验 odom 新鲜度 | 注入「停止发布 odom」后，`frame_wrong` 阶段 **60/60 仍非零**、`nan_yaw_pose` 58/60、`stamp_zero` 48/60、`stamp_backward` 37/60，`max_v 0.60 m/s`；断流约 **13 s 内无任何定位失效上报**，唯一一条 `err=5` 出现在约 17.7 s，且此前 120 条 `err=2` 已表明引擎在反复失败 | `evidence/interface/logs/emitter_odom_stops.log:1`、`evidence/interface/logs/nav_node_odom_stops.log:463`、`evidence/interface/logs/nav_experiments_all.log:1-8` |
| 视觉年龄解释 | 后端把单调秒当 Unix 时间 → 年龄 **1.765e9 s** → 消费者判 `STALE`（16 例里正常样本 PASS，唯独该例暴露真缺陷） | `evidence/interface/logs/exp_vision_contract_consumer.log:2` |

> 口径更正：旧证据里「41 s / 89 / 120 帧」不可复现，已作废；本报告一律引用 2026-12-08 13:17–13:24 由 `evidence/interface/repro.sh` 一次性重跑的日志（`evidence/interface/contract_findings.md` §8）。

---

## 6. 距完全体的差距与最短关键路径（Q5）

### 6.1 四里程碑定义与本轮最高已证实位置

| 里程碑 | 定义 | 本轮最高已证实 | 证据 |
|--------|------|---------------|------|
| **M1 可构建** | 单仓 + 整机都能在一台干净机器上从单一 `.repos` 构建出来 | **M1-a（包级）通过**：`.repos` 44/44；步兵/重装 8/8；仿真 5/5（需 livox overlay）。**M1-b（整机）未达成**：decision 不在 `.repos` 可达集内、仿真不在 `.repos`、BT ≥4 无获取路径 | `evidence/build/logs/A1_build_all.log`、`B_build_infantry.log`、`D_build_sim_standalone.log` |
| **M2 可启动** | 每个兵种一条 launch 能起整套必要节点 | **单仓级通过**（定位 bringup / 仿真全栈）；**兵种级未达成**（robots 无 launch） | `evidence/build/logs/A2_localization_sentry_mapfixture.log`、`D_launch_navsim_fixed.log` |
| **M3 可联通** | 端到端数据流接通并被正确解释（含超时/降级） | **0 条通过**；最好成绩是仿真内「定位→Nav2→仿真底盘」 | `evidence/interface/interface_matrix.md` §一 |
| **M4 可发布** | 构建+测试+实机+契约+版本五项全绿 | **0 个仓** | `evidence/gap/release_gap.md` 结论段 |

### 6.2 最短关键路径（8 步，强依赖顺序）

| 步 | 动作 | 前置 | 完成判据 | 保守工期 |
|---|------|------|---------|---------|
| 1 | `diesel_interfaces` 收敛链路协议（robolink.md vs lower_link.yaml）+ 冻结 Navigation Action / WorldSnapshot / 决策下行 | — | `ros2 interface show` 能列出 3 条新接口且 `repro.sh` 生成物零差异 | 3–5 天 |
| 2 | `diesel_robots` 出真装配根（package.xml + launch + config/shared.yaml + `<robot>.yaml` + 自测） | 1（至少帧名与话题名冻结） | `ros2 launch diesel_robots sentry.launch.py` 起定位+导航+决策 | 1 周 |
| 3 | `.repos` 治理：decision 推 dev 头、补 simulation `.repos`、BT ≥4 获取路径、整机 tag | 1 | 干净机一次 `vcs import + colcon build` 44 包绿 | 3–4 天 |
| 4 | 决策进仿真链并改用真实世界（`localization/state` 喂 `PrototypeWorld`） | 2, 3 | `ros2 node list \| grep decision` + `/decision/prototype_status` 有订阅者 | 3–5 天 |
| 5 | 导航适配层补 `pose_valid`/超时/帧校验（F-07/F-10/F-18）+ 决策改 Action client | 1 | `odom_stops` 场景 300 ms 内归零且上报；`tf2_echo map odom` 持续有效 | 1 周 |
| 6 | 视觉 ROS 适配层（发 `WorldSnapshot`，绝对时间 + id + frame_id） | 1 | `/vision/tracked_targets` 有发布者且 16 例契约测试全 PASS | 1–2 周 |
| 7 | RoboLink 非仿真宿主 + 固件 `set_status` 修复 + 仿真桥旁路删除 | 2, 3 | `host_sim` ↔ `virtual_cdc` 对拷 `safety_state 0→1`、`last_accepted_seq` 递增；真车桥 `link_state=Active` | 1–2 周 |
| 8 | 实机验证（雷达/相机/USB CDC/里程计/整车） | 2–7 且硬件到位 | 五类硬件留档 + 兵种验收 | 硬件到达后 2–3 周 |

**压缩结论**：1→5 决定「仿真整机可跑」，7 决定「真车可跑」，6 决定「决策有真实世界」。若 1/3/2 三条并行（现有 3 人组），**M2 兵种级约 2 周、M3 仿真级约 3 周、真车级要等硬件（官方口径 2 周以上到货）再加 2–3 周集成**。

### 6.3 P0 / P1 / P2 清单（受影响的兵种 / 负责角色 / 前置项 / 最小改动 / 验收命令）

#### P0（不做就无法宣称任何"整机"）

| # | 任务 | 受影响场景 | 负责角色 | 前置 | 最小改动 | 验收命令 |
|---|------|-----------|---------|------|---------|---------|
| P0-1 | 链路协议收敛 + 接口冻结（NavigateToGoal Action、WorldSnapshot、决策下行） | 三兵种 + 仿真 | interfaces 维护者 + 决策组 + 视觉组 | — | 只改 `diesel_interfaces` 的 `protocol/` 与 `msg/`，加 `package.xml` | 见 §5.3 ①⑤；`./evidence/interface/repro.sh` 生成物零差异 |
| P0-2 | `diesel_robots` 装配根落地 | 三兵种 | 机器人集成组 | P0-1（帧名/话题名） | 新增 launch + config + 自测，不改下游仓 | `ros2 launch diesel_robots <robot>.launch.py`；`ros2 node list` 五类齐全 |
| P0-3 | `.repos` 治理 + BT ≥4 获取路径 + 整机 tag | 三兵种 + CI | ws 维护者 | — | `.repos` 改 2 行 + 补 `simulation` 段 + `scripts/get_bt4.sh` | 干净机 `colcon build` 44/44；`git tag` 有整机版本号 |
| P0-4 | 决策进 launch 且吃真实世界 | 哨兵 + 仿真 | 决策组 | P0-1, P0-2 | `navigation_sim.launch.py` 加 1 个节点 + 1 个 remap | `ros2 node list \| grep decision`；`/decision/prototype_status` 有订阅者 |
| P0-5 | 定位健康与导航守卫（`pose_valid` 放行、位姿超时、goal 帧校验、`has_pose_` 复位） | 三兵种 | 定位组 + 导航组 | P0-1 | 导航侧改 3 处（`on_odom` 记时间、`on_timer` 加超时、goal 校验），定位侧把 `observability` 与 `count` 解耦 | `odom_stops` 300 ms 内归零 + 上报；`tf2_echo map odom` 持续有效；`frame_wrong` 阶段 0 非零 |
| P0-6 | 固件 `SYSTEM_STATUS` 修复 + 仿真桥删旁路 | 三兵种（实车） | 电控组 + platform link 组 | — | 固件 1 处 `set_status` 填真实值；仿真桥加 `safety_state==1` 判据 | 见 §5.3 ③ 的 `host_sim` ↔ `virtual_cdc` 对拷断言 |
| P0-7 | RoboLink 非仿真宿主 | 三兵种（实车） | platform link 组 + 集成组 | P0-2, P0-6 | platform 新增 1 个 ROS 节点 + launch，不改编解码 | `ros2 launch diesel_robots sentry.launch.py link_device:=/dev/ttyACM0` 后 `link_state=Active` |

#### P1（影响"可验证"，不影响"能跑"）

| # | 任务 | 受影响 | 负责 | 最小改动 | 验收 |
|---|------|-------|------|---------|------|
| P1-1 | 视觉 ROS 适配层 + 时间戳改绝对时间 + `id`/`frame_id` | 哨兵 | 视觉组 | 后端加 1 个 publisher 适配层 | §5.3 ⑤；16 例契约全 PASS |
| P1-2 | `diesel_vision_backend` 2 例真实 gtest 失败修复 | 哨兵 | 视觉组 | HostLink 握手/反馈 2 处 | `ctest` 0 failures |
| P1-3 | `colcon test` 断言进 CI（`TEST_EXIT != 0` 当失败）+ 上游 lint 噪声隔离 | 三兵种 | CI 维护者 | `do_test` 加断言 + `ament_lint_auto` 白名单 | CI 中 `TEST_EXIT=0` 且 `packages had test failures` 为空 |
| P1-4 | 兵种参数集（navigation/decision 的 infantry/heavy 配方 + 批准记录） | 步兵/重装 | 算法组 + 集成组 | 新增 4 个 yaml | `--params-file` 加载后 `ros2 param get` 读到兵种值 |
| P1-5 | `observability_ratio_threshold=0.0` 口径修正 | 步兵/重装 | 定位组 | 2 行 yaml + 1 处门控 | `ros2 param get` 后门控生效，`infantry/heavy` 与 sentry 行为一致 |
| P1-6 | `repro.sh` 补 `a-launch-nomap` / `d-build-clean` / dev decision overlay 三个场景 | 全部复跑 | 构建组 | 3 个场景函数 | `repro.sh all` 覆盖 G-1/G-2/G-3 缺口（`evidence/qa/cross_conflicts.md` C-11） |

#### P2（可延后）

| # | 任务 | 说明 | 证据 |
|---|------|------|------|
| P2-1 | `foray_mcu_controller` 纳入或被替代 | 267 个 C/C++ 文件、无 CMake/无 CI、dev 落后 main 一个月 | `evidence/gap/release_gap.md` |
| P2-2 | `diesel_interfaces` 是否成为 ROS 包 | 现状 0 生成物；改为 ROS 包可一劳永逸解决 R13/R14 | `evidence/interface/contract_findings.md` F-04 |
| P2-3 | 仿真栈的 `.repos` 锁定 + 替代 RTF 标定 | 让仿真承担「装配回归」而非精度验收 | `evidence/arch/arch_findings.md` A18 |
| P2-4 | 命名门禁与旧名清理（5 仓 rc=1、23 处 README 旧名、7/15 guard） | 与功能无关但阻断"可发布"判定 | `evidence/gap/doc_drift.md` |

### 6.4 Q5 补两条环境事实（最小复现路径的环境可见性缺口）

1. **`work/dec_humble/install/setup.bash` 不生效**（`ros2 pkg prefix diesel_decision` → `Package not found`）。所以「另一个终端只看到 `/rosout`」的**确定性原因是 overlay 没装上**，不是 DDS 发现抖动；手工拼 `AMENT_PREFIX_PATH`/`LD_LIBRARY_PATH`/`PYTHONPATH` 后同一 shell 内 `ros2 topic hz` 读到 **19.996 / 20.002 Hz**（`evidence/qa/qa_logs/dec_node_rerun.log`）。
2. **`work/dec_humble` 的 `colcon test` 现状不可跑**（`install/behaviortree_cpp` 已被移走），只能用 `ctest --test-dir build/diesel_decision`（9/9）。这类「装好了但 setup 不生效」「测试跑不起来」的环境问题，必须写进 M1-可复现的验收项，否则"可复现"只是纸面。

### 6.5 「可复现 / 可验证 / 可发布」三档现状一句话

- **可复现**：**部分**——`evidence/build/repro.sh` 与 `evidence/interface/repro.sh` 能在本机重跑，但有 5 处已知不可复跑缺口（G-1..G-5，含私有 `mvs_sdk` 需 token）与 2 处环境可见性缺口（§6.4）。
- **可验证**：**部分**——单元/契约级验证强（视觉 16 例 + 后端 15 项 + 导航 6 场景 × 7 阶段 + 决策 9/17 测试），**集成级验证缺失**（无 launch 级集成测试、CI 不含 `colcon test`、仿真验收 A3/A10/A12 自述未过）。
- **可发布**：**不成立**——0 个仓五项全绿；三条横向阻塞：契约未冻结、无整机 tag 且集成 CI 恒跳过、实机验证在 localization/vision/decision 三仓几乎为零（`evidence/gap/release_gap.md`）。

---

## 附录 A：基线清单（逐 pin + SHA）

### A.1 基线 D（dev 头，`work/dev_head/`）

| 仓 | dev 头 SHA | 说明 |
|----|-----------|------|
| diesel_interfaces | `9235f493cc8e57fc42c2fc5ae8ba37a83b28bdb2` | 与 `.repos` 一致 |
| diesel_platform | `6813659` | `.repos` 为 `403f4081ec5a3a60b29d584df850cd68824ca98e`（只差 hikvision 竞态） |
| diesel_localization | `ec3da245e0e129b566ba43bf430cdea88eb616b3` | `.repos` 为 `7f4d81ac268ef4f6a11e1681a426fe09b32f8a9d`（只差 CMakeLists/测试） |
| diesel_vision_frontend | `ac11181` | 与 `.repos` 一致 |
| diesel_vision_backend | `b97bed6` | 与 `.repos` 一致 |
| diesel_navigation | `66c2e5a25b8998a2f961fa9389a8605ee6a146fa` | 与 `.repos` 一致 |
| **diesel_decision** | **`63f3560eff9f87bd5e27481127b21eb12f2cb017`** | **`.repos` 锁在 `490fde0604bad367d23d590cc27e897907a9b250`（纯文档 0 包）** |
| diesel_robots | `3311fe5d11bad7489dc646c24426430300c75d3b` | 与 `.repos` 一致；无构建件 |
| diesel_simulation | `d5f2145946386876687a56890ba4244e4b7c0942` | **不在 `.repos`** |
| diesel_ws | `6f6f88456366c4886116c67a76dd988b0985ebda` | 元仓 |
| foray_mcu（远端 dev） | `1ab53a9` | 固件 |
| foray_mcu_controller（远端） | dev `c370447` / main `a2cfd16` | 分支漂移 |
| foray_docs | `133ed74`（main） | 设计文档 |

### A.2 基线 R（`.repos` 锁定，`work/ws_sentry/`，`vcs import` 19/19 命中）

| pin | SHA | 来源 |
|-----|-----|------|
| diesel_interfaces | `9235f49` | `.repos` |
| diesel_platform | `403f408` | `.repos` |
| diesel_localization | `7f4d81a` | `.repos` |
| diesel_vision_frontend | `ac11181` | `.repos` |
| diesel_vision_backend | `b97bed6` | `.repos` |
| diesel_navigation | `66c2e5a` | `.repos` |
| diesel_decision | `490fde0`（**纯文档**） | `.repos` |
| diesel_robots | `3311fe5`（**无构建件**） | `.repos` |
| pb2025_sentry_nav | `5f645d60e8cb88440f0bb44fc63209f136a95a49` | 上游 |
| pb2025_robot_description | `a0541dd` | 上游 |
| rmoss_core / rmoss_gazebo / rmoss_gz_resources / rmoss_interfaces | `8209ec5` / `7443ff0` / `b5c759f` / `424f50c` | 上游 |
| sdformat_tools | `47c2d1a` | 上游 |
| image_common | `28775054b0f85565f2a0213d2ab8a965e848dc5b` | 上游，自带 `polled_camera` 的 `COLCON_IGNORE` |
| livox_sdk2 | `f5d9375`（v1.3.1） | 上游 SDK |
| mvs_sdk | `b55df46`（V4.8.0.3，**私有**） | 需 token |
| small_gicp | `fa0cfc9` | 上游 |

> 包数：`src/` 下 `package.xml` **45** 个，`colcon list` **44** 个（差额 = `polled_camera`，见 §3.1 加注）。

### A.3 基线 P（PR#8 / 集成候选）

| 项 | 值 |
|----|-----|
| PR#8 head | `c48309ba47cdb37a0ba7e0ef07de7a566fbdc39a` |
| CI runs | 47776246112（Integration CI）/ 47776246119（CI），均 `completed/success`（`evidence/work/ci_runs_diesel_ws.txt`） |
| CI 构建包数 | **43**（跳过 `diesel_vision_frontend`），≠ 本地 44 —— **两条基线不合并为"通过"** |
| `.repos` | 与 dev 逐字节一致（`evidence/qa/verification_log.md` BA-01） |

### A.4 三条基线的差异与"不合并"规则

| 差异 | 影响 | 规则 |
|------|------|------|
| decision：dev `63f3560` ↔ `.repos` `490fde0` | 决策"可构建/可冒烟"只在基线 D 成立 | 报任何决策结论必须标基线 D |
| platform/localization：dev 头 ≠ `.repos` pin | 源码级结论有 3 处漂移（只影响驱动竞态与 CMake/测试） | 接口结论以 `.repos` 为准，并注明 dev 头差异无关接口 |
| CI 43 包 vs 本地 44 包 | "CI 绿"不等于"44/44 通过" | 永不合并为"通过" |

---

## 附录 B：验证命令日志索引

权威索引：`evidence/qa/evidence_index.json`（95 条，`path` / `nature` / `generatedBy` / `sha256` / `bytes`；由 `evidence/qa/rebuild_index.py` 于 2026-12-08 13:29 重建，含 `evidence/work/` 两条 CI 证据；唯 `evidence_index.json` 自身条目为自引用哈希）。下列为按场景的阅读路径。

### B.1 工具链与导入

| 日志 | 内容 | 生成命令 |
|------|------|---------|
| `evidence/build/logs/toolchain.txt` | OS/内核/gcc/CMake/colcon/ROS/`ros-humble` 343 包/ignition 6.18.0 | `bash evidence/build/repro.sh toolchain` |
| `evidence/build/logs/A0_import_repos.log` | `.repos` 19/19 pin 命中、8 自研仓逐仓导入、私有 mvs_sdk OK | `bash evidence/build/repro.sh import`（需 `GH_TOKEN`） |
| `evidence/build/logs/A1_pkglist_src.txt` | `colcon list --base-paths src` 44 包清单 | 同上（内部） |
| `evidence/build/logs/BC_packages_up_to.txt` | `--packages-up-to` / `--packages-select` 的实际闭包 | 手工（`evidence/build/repro.sh` 头部索引） |

### B.2 构建与测试

| 日志 | 内容 |
|------|------|
| `evidence/build/logs/A1_build_all.log` | 场景 A 全量 44/44、`Summary: 44 packages finished [4min 11s]` |
| `evidence/build/logs/A3_colcon_test.log` | `colcon test` 44 包、8 包失败、`TEST_EXIT=0` |
| `evidence/build/logs/A2_decision_overlay_build.log` | 决策 dev 头 overlay 默认开关（无 ROS 节点） |
| `evidence/build/logs/A2_decision_overlay_build_ros_on.log` | `-DDIESEL_BUILD_ROS=ON` 无 BT4 → `CMake Error at CMakeLists.txt:86` |
| `evidence/qa/qa_logs/ba02_build.log` | dev 头主仓构建（`libdiesel_decision_core.a` only） |
| `evidence/qa/qa_logs/ba03_build_ros_on.log` / `ba03_build_ros_on_bt4.log` | 无 BT4 失败 / 补 4.11.1 成功 |
| `evidence/qa/qa_logs/ba03_ctest_env_matrix.log` | ctest 在 3 种 `LD_LIBRARY_PATH` 下的结果矩阵 |
| `evidence/qa/qa_logs/ba03_ctest_dec_humble.log` | 早期 ctest 尾部（过程痕迹） |
| `evidence/build/logs/B_build_infantry.log` | 步兵/重装共用 8/8、`2min 10s` |
| `evidence/build/logs/D_build_sim_standalone.log` | 仿真 5/5、`6.69 s`，livox 插件被跳过（CMakeCache `NOTFOUND`） |
| `evidence/build/logs/D_build_sim_livox_fixed2.log` | 补 overlay 后重建 `1 package finished [30.5s]`、lib 产出 |
| `evidence/qa/qa_logs/ba07_fatal_stderr.log` | 改 `FATAL_ERROR` 变体 rc=1（可观测性证据） |
| `evidence/qa/qa_logs/ba11b.log` | `diesel_vision_backend` 111 tests / 4 failures；2 例真实 gtest 明细 |
| `evidence/dec_humble_build.log` | 决策 `Summary: 2 packages finished [48.7s]` |

### B.3 启动与运行

| 日志 | 内容 |
|------|------|
| `evidence/build/logs/A2_localization_sentry_mapfixture.log` | 带地图 fixture：2 节点 + `/localization/state` 50.000 Hz |
| `evidence/build/logs/A2_localization_sentry.log` | 无地图：两张 ERROR + 仍 49.993 Hz |
| `evidence/qa/qa_logs/ba04_hz.log` / `ba04_echo_head.txt` / `ba04_tf.log` / `ba04_launch.log` | 无地图独立复核（hz / 前三帧 / `/tf` 0 字节 / launch 输出） |
| `evidence/build/logs/A2_platform_driver_node_check.log` | platform `grep rclcpp` 命中 0 |
| `evidence/build/logs/B_launch_infantry.log` | 步兵：判据打印 + 50.008/49.998 Hz + `/tf` 空 |
| `evidence/build/logs/C_launch_heavy.log` | 重装：voxel 0.12 + 49.999 Hz |
| `evidence/build/logs/D_launch_navsim.log` | 修复前：`[Err] Failed to load system plugin [LivoxMid360System]` |
| `evidence/build/logs/D_launch_navsim_fixed.log` | 修复后：`livox verdict=PASS achieved_hz=9.94`、`ready=PASS` |
| `evidence/build/logs/D_accept.log` | **修复前** accept.py 留档（ready 段仅 `RCLError`），**不是** ready PASS 出处 |
| `evidence/build/logs/D_probe_final.log` | `/clock` 418–421 msg/s、`/livox/lidar` 8.17–8.32 Hz、`tf2_echo map odom` → `Invalid frame ID "map"` |
| `evidence/build/logs/D_topiclist.log` | 话题/QoS/发布者矩阵、`controller_server` 等 `base_footprint→odom` 超时 |
| `evidence/qa/qa_logs/dec_node_rerun.log` | 决策两轮 19.996 / 20.002 Hz、echo 首帧 `skill=Hold reason=InvalidWorld` |

### B.4 接口与运行链路实验（`evidence/interface/repro.sh`，2026-12-08 13:17–13:24 一次性重跑，exit 0）

| 日志 | 内容 |
|------|------|
| `evidence/interface/logs/gen_vision_regen.log` / `gen_vision_diff.log` / `gen_lower_link_regen.log` | 契约重生成零差异（`VISION_SYNC_OK`/`LOWERLINK_SYNC_OK`） |
| `evidence/interface/logs/build_iface_msgs.log` | 最小 rosidl 包构建（3 个枚举字段临时改 `uint8`） |
| `evidence/interface/logs/exp_vision_contract_consumer.log` | 视觉契约 16 例（`backend_monotonic_stamp_adapted … STALE 超龄 1764999950 s`） |
| `evidence/interface/logs/exp_backend_pipeline.log` | 后端管道 15 项（新鲜度/时钟/未标定/置信度） |
| `evidence/interface/logs/nav_experiments_all.log` | 导航 6 场景 × 7 目标阶段（`odom_stops` 60/60、58/60、48/60、37/60） |
| `evidence/interface/logs/nav_node_*.log`（6 个） | `nav_node` 自身日志（含 `odom_stops` 的 120×`err=2` + 1×`err=5`） |
| `evidence/interface/logs/nav_probe_*.log`（6 个） | 对应场景的话题探针 |
| `evidence/interface/logs/emitter_*.log`（6 个） | 故障注入发射端日志（`emitter_odom_stops.log:1` 注入点） |
| `evidence/interface/logs/exp_decision_build.log` | 决策可构建性判定（`repro.sh` 内） |

### B.5 已知不可复跑缺口（来自 `evidence/qa/cross_conflicts.md` C-11）

| 缺口 | 说明 |
|------|------|
| G-1 | `do_a_launch` 固定带 `map_manifest` fixture，无 `no-map` 变体 → BA-04 不能靠 `repro.sh` 复跑 |
| G-2 | `do_d_build` / `do_d_fix` 先 `ros_env`（含 `ws_sentry/install`）→ BA-07 跳过分支不可见 |
| G-3 | 无 dev decision overlay 场景（A2 决策构建/ROS=ON 在 `work/exp_a2_decision_overlay.sh` 与手工日志） |
| G-4 | `do_test` 只跑 `colcon test`，不跑失败断言（`TEST_EXIT=0` 与 8 包失败并存） |
| G-5 | `do_import` 依赖 `GH_TOKEN` 与私有 `mvs_sdk`，无 token 不可复跑 |

---

## 附录 C：待验证事项

### C.1 现场待确认（需真机 / 真固件 / 真硬件才能定论）

| # | 事项 | 为什么必须现场 | 影响面 | 建议的最小验证 |
|---|------|--------------|--------|---------------|
| C-1 | USB CDC 帧往返与 `HELLO_ACK` 时序 | 需 `foray_mcu` 固件 + 真实串口；本轮只有 `host_sim` 侧对拷的可能 | 决定 P0-7 是否能一次通过 | `foray_mcu_host_sim` ↔ `virtual_cdc`，抓 500 帧 hello/ack 时延分布 |
| C-2 | arbiter 对速率/摩擦/弹链字段的拒收口径（F-02c） | 固件 `read_subsystem` 对**全部**字段要求 finite，platform 只对 5 个字段校验；真实数据里哪些字段会出 NaN 未知 | 决定控制指令会不会被固件整帧丢弃 | 用真实云台/摩擦轮标定数据录一段 payload，离线跑 `messages.cpp:301` 校验 |
| C-3 | 相机 / 雷达真实帧率与时间戳源 | 需 Hikvision MVS 与 Livox 实机；本轮 frontend 用真 ONNX 但无相机 | 决定视觉新鲜度与 SLAM 前置 | 实机 `ros2 topic hz` + 抓 10 s 时间戳差 |
| C-4 | 实车 `base_footprint → body` 是否有人发 | 需 URDF/整车；本轮仿真靠 `loam_interface`/`sensor_scan_generation` | 决定 Nav2 与定位 TF 链 | 实车 `ros2 run tf2_tools view_frames` |
| C-5 | 实车里程计精度与 `localization/state` 一致性 | 需实车 | 决定 M3 真车级 | 录 bag 后离线回放（当前 `M5c` 未做） |

### C.2 证据不足 / 需补证

| # | 事项 | 现状 | 补证方式 |
|---|------|------|---------|
| C-6 | 仿真 A2 精度 `samples=8336 max_xy_err=0.039` | 找不到出处，且与 localization plan M11 的口径（0.085/0.101）不同 | 重跑仿真 A2 并留日志 + SHA；在此之前一律按"证据不足"引用 |
| C-7 | `diesel_simulation` 是否需要独立 `.repos` | A18 只证明"依赖外部 install" | 在干净机不 source `ws_sentry` 的情况下 `colcon build` 一次 |
| C-8 | 决策 `colcon test` 可重跑性 | `install/behaviortree_cpp` 被移走，只能 `ctest` | 在 `work/dec_humble` 内完整重装后 `colcon test` |
| C-9 | `D_accept.log` 与 `D_launch_navsim_fixed.log` 的 ready 判定 | 前者为修复前留档，不能当 PASS 出处 | 用 `repro.sh d-launch` 重跑一次并只引用新日志 |
| C-10 | 45 vs 44 的加注是否被所有下游引用 | 本轮已加注；`build_matrix.md` §3.1 仍写"45 个 package.xml" | 在各文档统一加注 |

### C.3 需要一次明确决策（不是缺证据，而是缺决定）

| # | 决策项 | 选项 | 现状 |
|---|-------|------|------|
| C-11 | 链路协议二选一 | `robolink.md`（下位机）+ 弃 `lower_link.yaml` / 反过来 / 合并 | 两份候选稿并存（`evidence/arch/arch_findings.md` A6） |
| C-12 | `/cmd_vel` 所有权 | 决策直发 / Nav2 直发 / robots 里做仲裁 | 未定（D-5） |
| C-13 | `diesel_interfaces` 是否成 ROS 包 | 是（改 `rosidl`）/ 否（继续生成器） | 现状 0 生成物、3 个字段需改 `uint8` |
| C-14 | `foray_mcu_controller` 去留 | 纳入 / 替代 / 废弃 | dev 落后 main 一个月、无 CMake/CI |
| C-15 | 重装是否本轮纳入验收 | 纳入 / 保持"预留" | `heavy.yaml` 自述"不参与任何默认启动或验收" |
| C-16 | **决策节点发布频率与设计出入**：设计只要求 L5-b 子层 10–50 Hz 产 ActionMask、L5 整体在非实时域（100 ms–1 s，`algorithm_structure.md` §7.1），而实现 `decision_node.cpp:418-422` 固定 50 ms 定时器 → **20 Hz** 连续发布完整 `Decision`。属"有据可查的偏差"里偏工程口径的一条（不影响安全，但意味着一帧世界被反复决策、且没有频率开关） | 保持 20 Hz 并写进配置 / 收到新世界再算（事件驱动）/ 加 `decision_rate_hz` 参数 | 现状硬编码；建议 P1 做成参数，默认跟世界更新频率走 |

### C.4 建议在下一轮审计前完成的"可验证性"打底

1. `repro.sh` 补 `a-launch-nomap` / `d-build-clean` / dev decision overlay 三场景（P1-6）。
2. `colcon test` 退出码断言进 CI（P1-3），把"8 包失败但 exit 0"这类实际不稳定消除。
3. 决策 overlay 的 `install/setup.bash` 修复并纳入复跑手册（§6.4）。
4. 仿真 `accept.py` 的 `ready` 判定把 `map→odom` 存在性纳入断言（当前 `last_state=OK` 但 map→odom 缺失属假阳性）。

---

*本报告所有结论均可由附录 B 中的日志与附录 A 中的 SHA 复现；证据文件均为审计目录下的只读产物，未改动任何既有 checkout。*