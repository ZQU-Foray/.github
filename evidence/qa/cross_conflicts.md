# 证据冲突与裁定（gap / build / arch / BRIEF 交叉核对）

- 核对范围：`evidence/gap/{gap_matrix.md,cross_check.md,release_gap.md,doc_drift.md}` × `evidence/build/{findings.json,build_matrix.md,logs/}` × `evidence/architecture*`（若有）× `report/BRIEF.md`「主审已复现并确认的关键事实」
- 裁定原则：(1) **可执行证据优先于文档陈述**；(2) 同一事实两方结论不同时，先分清「同一对象」还是「不同基线/不同口径」；(3) 只有我能**亲手重跑**或**逐字读到源码/日志**的才判「已裁定」，否则判「待复跑」；(4) 只读他人证据，不改动。

---

## C-1 ｜ 决策层构建：BRIEF/build 说「BT.CPP v4 需自建即可构建」，findings BA-03 说「任何机器都构建不出来」

| 方 | 陈述 | 出处 |
|----|------|------|
| 架构/BRIEF | 「开 DIESEL_BUILD_ROS=ON 需 BT.CPP v4」 | `report/BRIEF.md` 关键事实第 4 条 |
| 主审亲验 | Humble 下补 BT.CPP **4.11.1** → `Summary: 2 packages finished [48.7s]`，产出 `diesel_decision_node`，`/decision/prototype_status` 5 Hz 有值 | `evidence/decision_humble_evidence.md` |
| findings BA-03 | `CMakeLists.txt:86` `Could not find … "behaviortree_cpp"` | `evidence/build/logs/A2_decision_overlay_build_ros_on.log` |
| build_matrix §4.4 + `blocking_summary` | 「**在任何机器上都构建不出来的硬阻塞**（本机唯一路径是自建 v4，未做）」 | `build_matrix.md`、`findings.json` |

**我的复核**：v3-only 宿主上报错逐字复现；随后用 `work/dec_humble/prefix/bt4`（4.11.1）+ `-DCMAKE_PREFIX_PATH` 在**同一份 63f3560 源码**上构建 → `rc=0`，三个可执行全部产出，`ctest 8/8`。详见 `verification_log.md` BA-03。

**裁定：findings/BA-03 的「硬阻塞」定性不成立，BRIEF 与主审陈述为准。**
理由：报错只说明「没装 v4」，不说明「装了也构建不出」。真正的缺陷是**依赖获取路径缺失**——`.repos` 的 8 个自研 pin 与 rosdep 都不提供 BT.CPP 4，`package.xml:22` 的 `<depend>behaviortree_cpp</depend>` 不带 `>=4` 版本约束（rosdep key `behaviortree_cpp` 在 Humble 解析到 v3 的包名 `behaviortree_cpp_v3`），因此「按仓库给的方式」必然失败，但「补一个前缀即可」。
建议表述：**「决策节点在 Humble 下可构建，前置条件是手工提供 BT.CPP ≥ 4；仓库自身不给这个依赖的获取路径」**——判定词用「受阻待验证（装配）」，不用「失败（不可能）」。

---

## C-2 ｜ `max_unobservable_dofs` 是否失效：BA-05「三兵种 yaml 全是 0.0」 vs 文件实际 `sentry.yaml=0.05`

| 方 | 陈述 | 出处 |
|----|------|------|
| findings BA-05 | 「三个兵种 yaml 都是 0.0 → max_unobservable_dofs 恒无效」 | `findings.json` findings[4] |
| build_matrix §2.1 | 「无地图恒等位姿 + observability_ratio_threshold=0.0（**sentry.yaml 生效 ratio=0.05**，infantry/heavy 未生效）」 | `build_matrix.md` |
| BRIEF 关键事实第 5 条 | 同 build_matrix | `report/BRIEF.md` |

**我的复核**（逐字读文件，四处副本一致）：`sentry.yaml:40 = 0.05`、`:44 min_source_points: 100`、`:48 max_unobservable_dofs: 3`；`infantry.yaml:40 = 0.0`、`:41 = 0`、`:42 = 6`；`heavy.yaml:43 = 0.0`、`:44 = 0`、`:45 = 6`。运行日志 `A2_localization_sentry.log` 打印 `observability_ratio=0.050 / min_source_points=100 / max_unobservable_dofs=3`。

**裁定：findings BA-05 的标题与 `impact` 不成立，build_matrix / BRIEF 为准。**
理由：0.05 是「首次修复后」的取值，findings 把它当成了 0.0。保存下来的成立部分：**infantry / heavy 两兵种仍被 `0.0` 短路**（`localization_node.cpp:628` 的 `observability_enabled` 为假 → `:655-656` 把 `unobservable_count` 强制置 0 → `health.cpp:182` 的 `max_unobservable_dofs` 永不触发），且三份 yaml 注释与取值口径不一致（哨兵注释写「0.05 对应约 3 个方向」，infantry/heavy 注释仍写「6 等于 kDofCount」）。

---

## C-3 ｜ BA-05 的「反例」不成立：`OK` 与「3/6 不可观」并存是源码定义下的正确结果

| 方 | 陈述 | 出处 |
|----|------|------|
| findings BA-05 evidence[0] | 「仿真中 28 次『配准退化: 3/6 个方向不可观』，同时 `accept.py ready` 报 `last_state=OK`」→ 暗示加固无效 | `findings.json` |
| localization 源码 | `health.cpp:182` `observable_ok = unobservable_count <= max_unobservable_dofs` | `localization_node.cpp` / `health.cpp` |

**我的复核**：`D_launch_navsim_fixed.log` 中该告警实为 **36 条**（不是 28 条），分布 `{4:1, 3:35}`；全部早于 `=== accept.py ready ===`（第 310 行），ready 窗口内的 17 条全部是 `3/6`。`max_unobservable_dofs = 3` 下 **3 ≤ 3 属合格**；`health.hpp:45 degraded_hold_sec{0.0}`（yaml 未覆盖）= 0 → 单帧不合格即降级，因此「有告警但不降级」是设计使然，而不是门禁失效。

**裁定：该证据不构成 BA-05 的反例。** 若要在仿真里证明门禁有效，正确做法是让 `unobservable_count ≥ 4`（例如把 `max_unobservable_dofs` 调到 2，或换更退化的几何），而不是引用 3/6。

---

## C-4 ｜ 无地图时的位姿：BA-04/BRIEF「50 Hz 恒等位姿」 vs 我实测 `pose_valid=false / state=LOST`

| 方 | 陈述 | 出处 |
|----|------|------|
| findings BA-04 / BRIEF 第 5 条 | 无地图时「仍 50 Hz 发恒等位姿」，「把 (0,0,0) 当合法位姿」 | `findings.json`、`report/BRIEF.md` |
| 我的重跑 | 50 Hz 属实；但 `pose_valid: false`、`state: 3 (LOST)`、`confidence: 0.0`、`reason: map unavailable…`，`/tf` 无输出 | `verification_log.md` BA-04 |

**裁定：现象成立、因果/风险表述不成立。** 正确表述：**「无地图时 `/localization/state` 仍以 50 Hz 连续发布，但契约字段（pose_valid=false / state=LOST）正确；风险在于下游若忽略 `pose_valid` 而只取 `pose`，会把占位值当真值。」** 该表述与 `conversion.cpp:135-154` 的 `to_msg_state()` 一致。与 gap L-18（`map→odom` 打戳恒 0）不冲突：那是**有地图**时的另一条缺陷。

---

## C-5 ｜ `.repos` 里 decision/robots 的形态：四处一致，「45 vs 44」已定位到具体包

| 方 | 陈述 | 裁定 |
|----|------|------|
| gap L-11 / D-6 / §14 base-2 / R-1..R-9 | `.repos` pin `diesel_decision=490fde0` 纯文档；`diesel_robots=3311fe5` 无入口、无 yaml | **与 build 一致**。复核：`work/ws_sentry/src/diesel_decision` = `490fde0`，树里只有 `AGENTS.md CODEOWNERS decision.md plan.md README.md tree.md`，无 `package.xml` |
| findings BA-01 `minimal_next_check` | 「在 ws_sentry 跑 `colcon list` 后 grep」 | **方法本身可用**（ws_sentry 里确实是 490fde0），但**结论不稳**：`work/dev_head/diesel_ws` 这份源码里 `diesel_decision` 是 dev `63f3560`（有 `CMakeLists.txt`）——findings 写的报错 `could not locate locally-installed package diesel_decision` 只对 ws_sentry 成立，在同一命令下对 dev_head 不成立 |
| build_matrix §3.1/§3.2 | 「src/ 下 `package.xml` 数：45 → 44 个被 colcon 识别」 | **已复核并定位** |

**裁定：结论成立，「45 vs 44」差额已查清——是 `polled_camera`，因上游 `image_common@2877505` 自带 `COLCON_IGNORE`（被 git 跟踪、随 checkout 落到工作区）而被 colcon 跳过。**
复核命令：`find work/ws_sentry/src -name package.xml | wc -l` = 45；`colcon list --base-paths src | wc -l` = 44；按 `<name>` 匹配差集 = `image_common/polled_camera`；`git -C work/ws_sentry/src/image_common ls-files polled_camera/COLCON_IGNORE` 有输出（tracked，不是审计者手加）。
**建议**：build_matrix 的「45 → 44」补一句「排除 `polled_camera`（上游自带 `COLCON_IGNORE`）」，否则读者会以为是本仓库在某处 `--packages-skip`。

---

## C-6 ｜ 决策节点测试口径：「17 tests」对不上「9 tests」，且 dec_humble 的 colcon test 已不可重跑

| 方 | 陈述 | 出处 |
|----|------|------|
| 主审 decision_humble_evidence | 「`Summary: 17 tests, 0 errors, 5 failures`（加载 `libbehaviortree_cpp.so` 失败）→ 加 LD_LIBRARY_PATH 后 `17 tests, 0 errors, 0 failures`」 | `evidence/dec_humble_*.log` |
| gap D-1/D-2 | plan M1 段 `colcon build` + ctest **9/9** | `gap_matrix.md` |
| 我的实测 | `work/dec_humble/build/diesel_decision` `ctest -N` = **9**；直接 `ctest` → **9/9 Passed**（含 `diesel_hysteresis_test`，去掉 LD_LIBRARY_PATH 也通过）；`colcon test` 现报 `Failed to find … install/behaviortree_cpp/share/behaviortree_cpp/package.sh` | 本轮 |

**裁定：分母 9 与 17 不矛盾，但主审那段不能按原文重现。**
- 9 是 `work/dec_humble/build/diesel_decision` 这一个构建目录的 ctest 数；17 需要 `DIESEL_BUILD_SKILLS/ROS` 全开（skills 层 6 个 `add_test`，`CMakeLists.txt:108-127`）才会出现。
- 我实测的 A/B（`qa_logs/ba03_ctest_env_matrix.log`）：`env -u LD_LIBRARY_PATH` → **44%，5 个失败**（正好是主审说的 5 个），加回 `LD_LIBRARY_PATH` → **9/9 全过**。**结构与数量对上**；**对不上的是报错库名**（我这 5 个失败是 `libament_index_cpp.so => not found`，主审记的是 `libbehaviortree_cpp.so`）。
- `colcon test` 现在跑不起来：`Failed to find …/install/behaviortree_cpp/share/behaviortree_cpp/package.sh`；而 `colcon test-result` 仍报 `9 tests, 0 errors, 0 failures`（陈旧 `LastTest.log`，12:22，内容为空，不能当证据）。
**建议**：给 `decision_humble_evidence.md` 追加一条补充证据，测试段改成**不依赖 `install/` 前置**的 `ctest --test-dir build/diesel_decision`，并注明总数随 `DIESEL_BUILD_SKILLS` 在 9/17 之间变化。

---

## C-7 ｜ 仿真 livox：「静默跳过」vs 「有 STATUS 行、构建成功」

| 方 | 陈述 | 出处 |
|----|------|------|
| findings BA-07 | 「gz 插件缺依赖时静默跳过（Finished、rc=0，雷达不出数）」 | `findings.json` |
| 我的复核 | rc=0、无 `lib/` 属实；但编译输出**有** `-- 未找到 livox_ros_driver2，跳过 diesel_sim_livox 的 gz 插件（整链仿真环境才需要）`（`work/ws_sim/log/build_2026-12-08_12-24-45/diesel_sim_livox/stdout.log:24`），改 `FATAL_ERROR` 后 rc=1 | 本轮 |

**裁定：「静默」用词不准，机制成立。** 正确描述：**构建成功、CI 全绿，运行时才以 `[Err] Failed to load system plugin [LivoxMid360System]` 暴露**（`D_launch_navsim.log`），且依赖来自 `--base-paths` 之外的 overlay（`work/ws_sentry/install/livox_ros_driver2`）。
**附带**：`repro.sh` 的 `do_d_build` / `do_d_fix` 先 `ros_env`（source `ws_sentry/install`）再构建 → **照 repro.sh 永远看不到跳过分支**；findings 的「干净会话」前提没有脚本化。

---

## C-8 ｜ `.repos` 基线的可复现性：build「44/44 rc=0」 vs 本地脚本「38 包通过」 vs gap X-1「待确认」

| 方 | 陈述 | 口径 | 是否冲突 |
|----|------|------|----------|
| build_matrix §2.1 / §3.2 | 干净 workspace **44/44 rc=0 253 s** | `.repos` 的 8 自研 pin + 34 上游，`--base-paths src`，两驱动 ON | — |
| ws `colcon_build.sh`（gap W-1/X-1 引） | 「38 包通过」 | `--packages-skip rmoss_cam rmoss_gz_cam` 等，**另一套工作区/参数** | 不冲突（数字不同源） |
| gap X-1 | 「待用 .repos 8 个自研 pin 干净 import + 全量 build 确认」 | 提 issue 时 build 工作流尚未跑 | **已被 build 侧回答**（若两者基线 sha 一致） |

**裁定：不构成冲突；X-1 中「colcon 能否发现 `src/*/package.xml`」「两个 skip 是否只是环境限制」已由 build 侧实测回答**（`--base-paths src` 发现 44 个；`--packages-skip` 是 rosdep/环境缺件导致，`BC_packages_up_to.txt` 给了包级闭包）。
**仍需注意**：`src/` 里另有 1 个 `package.xml` 未被 colcon 识别（45 vs 44），须补路径，否则「44/44」的可复现性有 1 个未知量。

---

## C-9 ｜ 入兵种/重装「能不能起」：gap L-11「部分实现（无 launch 级集成测试）」 vs build「infantry/heavy bringup 已实测启动」

| 方 | 陈述 | 出处 |
|----|------|------|
| gap L-11 | 兵种 launch 可分别启动 = **部分实现（无 launch 级集成测试）** | `gap_matrix.md` |
| build_matrix §2.2/§2.3 | infantry 8/8 构建 + 实起 2 节点 50.008 Hz；heavy 同 49.999 Hz | `build_matrix.md`、`B_launch_infantry.log`、`C_launch_heavy.log` |
| findings BA-13 | heavy「只有参数层，不参与任何默认启动或验收」 | `findings.json` |

**裁定：不构成真冲突，是「能力」与「纪律」两件事**：build 证明**参数层可以在实验工作区里手动起**（本地化 bringup + heavy.yaml），gap 说的是**仓库没有兵种级 launch / 没有集成测试**，findings 补的是**heavy 无批准记录**。三者可合并表述：**「三兵种只有参数文件，没有兵种级装配入口与集成测试；步兵可用实验脚本起，重装仅验证到参数层」**。

---

## C-10 ｜ `D_accept.log` 的 PASS/FAIL 归属：build_matrix「ready PASS」 vs 该日志只有 traceback

| 方 | 陈述 | 出处 |
|----|------|------|
| findings BA-10 / build_matrix §2.1 | 「`accept.py ready` 报 `last_state=OK`（假阳性）」 | `findings.json`、`build_matrix.md` |
| `evidence/build/logs/D_accept.log` | 全文仅 16 行：`accept.py ready` 区段是一段 `rclpy … RCLError: failed to shutdown` traceback，`accept.py livox` 是 `verdict=FAIL`；**没有任何 `ready=PASS` 行** | 我逐行读过 |

**裁定：`D_accept.log` 不能支持「ready PASS」。** 该日志是**修复前**（livox 插件缺失那轮）的留档，正好是 BA-07/BA-16 的证据。「ready=PASS / last_state=OK」的真正出处是 `D_launch_navsim_fixed.log`（修复后那轮）。
**建议**：`findings.json` BA-10 的 evidence 指向 `D_launch_navsim_fixed.log` 而非 `D_accept.log`；并保留 `D_accept.log` 作为「accept.py 自身会把失败吞成 traceback」的证据（对应 BA-16）。

---

## C-11 ｜ 可复跑性缺口：`repro.sh` 只覆盖「已修复 + 带地图」这条正向路径

| 缺口 | 说明 | 对应发现 |
|------|------|----------|
| G-1 | `do_a_launch` **固定**带 `map_manifest`（实验 fixture），`repro.sh` 无 `no-map` 变体 → BA-04 不能靠 `repro.sh` 复跑 | BA-04 |
| G-2 | `do_d_build` / `do_d_fix` 先 `ros_env`（含 `ws_sentry/install`），依赖已就位 → BA-07 的「跳过」分支不可见 | BA-07 |
| G-3 | 无 dev decision overlay 场景（A2 决策构建/ROS=ON 全在 `work/exp_a2_decision_overlay.sh` 与手工日志里） | BA-02 / BA-03 |
| G-4 | `do_test` 只跑 `colcon test`，**不跑** `grep -c test failures` 的断言（`TEST_EXIT=0` 与「8 包失败」并存） | BA-11 |
| G-5 | `do_import` 依赖 `GH_TOKEN` 与私有仓 `mvs_sdk`，无 token 环境不可复跑 | BA-01 |

**裁定：这些是「证据可复跑性缺口」，不是事实错误。** 建议在 `repro.sh` 头部列出「已知不可复跑的子项」，或补 `a-launch-nomap` / `d-build-clean` 两个场景。

---

## C-12 ｜ 仿真基线的数字口径：`a2 samples=8336 max_xy_err=0.039 verdict=PASS` 找不到出处

| 方 | 陈述 | 出处 |
|----|------|------|
| gap L-7 | 引用 `a2 samples=8336 max_xy_err=0.039 max_yaw=0.154 verdict=PASS` | `gap_matrix.md` |
| gap S-3 | A2 通过（最大 XY 0.085/0.101 m、偏航 0.481°/0.707°） | 同上 |
| build 侧 | 仿真日志里没有 `samples=8336 / max_xy_err=0.039` 这两个数 | 我在 `D_*.log` 里未命中 |

**裁定：两套 A2 数字（0.039 / 0.085 / 0.101）来源不同（本地化仓 plan 的 M11 回执 vs 仿真仓 A2），**在 build 侧无法交叉验证**——按「证据不足」处理，报告里若引用须注明出处文件与提交，不能混用。这也正是 gap `cross_check.md` X-4 提出的口径冲突，build 侧没有解决它。

---

## C-13 ｜ 决策冒烟速率：「5 Hz」 vs 同文件内的「19.998 Hz」 vs 我实测的 20 Hz

| 方 | 陈述 | 出处 |
|----|------|------|
| BRIEF 关键事实第 4 条 / decision_humble_evidence §3 | `/decision/prototype_status` **5 Hz** 有值 | `report/BRIEF.md`、`evidence/decision_humble_evidence.md` |
| 同一文件 §3 | 「同一 shell 内 `ros2 topic hz` 正常读到 **19.998 Hz**」 | 同上 |
| 我的两轮实测 | `19.996` / `20.002` Hz（period 50 ms），`echo` 首帧 `skill=Hold / reason=InvalidWorld` | `evidence/qa/qa_logs/dec_node_rerun.log` |
| 留档日志 | `dec_humble_launch.log` / `dec_humble_launch2.log` / `dec_node_only.log` **无任何 hz/rate 行** | `grep -n 'Hz\|rate' evidence/dec_humble_*.log` 无命中 |

**裁定：5 Hz 不成立，实为 20 Hz。** 这是「同一份证据自相矛盾 + 留档日志不自证 + 复核实测一致为 20 Hz」的三重指向，报告正文与 `decision_humble_evidence.md` 都应改为 20 Hz。
**附带**：`work/dec_humble/install/setup.bash` 不生效（`Package not found`），主审把「另一终端 topic list 只有 /rosout」归因于 DDS 发现抖动，实测确定性原因是 overlay 没装上——建议双因并列，不要把可修的环境问题写成不可控的网络问题。

## 汇总：裁定结果一览

| ID | 性质 | 裁定 | 影响报告哪节 |
|----|------|------|--------------|
| C-1 | **实质冲突** | 以 BRIEF/主审为准，BA-03「硬阻塞」改述 | Q2/Q3 装配结论 |
| C-2 | **实质冲突** | 以 build_matrix 为准，BA-05 标题改述 | Q1 实现/设计出入 |
| C-3 | 方法论错误 | BA-05 的 3/6 证据不成立 | Q1 |
| C-4 | **表述冲突** | 现象留、因果改 | Q1/Q5 安全侧 |
| C-5 | 部分方法有洞 | 结论留；45/44 已定位到 `polled_camera` | Q3 |
| C-6 | 口径差异 + 不可重跑 | 分母 9 vs 17 不矛盾；`colcon test` 不可重跑，须换 `ctest`；报错库名对不上 | Q5 可验证 |
| C-7 | 用词不准 | 机制留、改「静默」 | Q5 |
| C-8 | 不冲突 | 已由 build 侧回答 X-1 | Q5 |
| C-9 | 不冲突 | 能力 vs 纪律，合并表述 | Q3 |
| C-10 | 证据错配 | `D_accept.log` 不是 ready PASS 的出处 | Q4/Q5 |
| C-11 | 可复跑性缺口 | 5 条 G-1..G-5 | 附录 B |
| C-12 | 不可交叉验证 | 按「证据不足」 | Q3/Q5 |
| C-13 | **实质冲突** | 5 Hz → 20 Hz（实测 19.996–20.002） | Q3/Q5 |

**没有发现任何「gap 判定与 build 实测结论正面矛盾」的条目**——所有正面矛盾都出现在 `findings.json` 的 BA-03/04/05 与 BRIEF/build_matrix 之间，以及 findings 自身 evidence 与日志文件之间。