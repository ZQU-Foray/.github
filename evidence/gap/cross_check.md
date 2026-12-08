# 需与其他工作流交叉确认的结论

由「实现差距」工作流提出，**尚未在本工作流内验证完毕**，需与构建、接口、CI 等工作流的结论对照后定稿。每条都标了本工作流已掌握的证据位与尚缺的验证。

---

## X-1 整机可构建性：`diesel_ws` 的「一键构建」没有 CI 证据，且 pin 与 dev 头不一致

**本工作流证据**
- `diesel_ws/plan.md#L22-23` 自述：`build-ros2` 作业不执行 `vcs import`，`src/` 被 `.gitignore`，CI 检出后无 package.xml ⇒ **作业恒跳过**。
- `.repos` 20 条 pin 中 8 个自研仓，**无 `diesel_simulation`**（`plan.md#L336` I8 未做）。
- 三处 pin ≠ dev 头：platform `403f408` vs `6813659`、decision `490fde0` vs `63f3560`、localization `7f4d81a` vs `ec3da24`。
- 本地 `colcon_build.sh` 38 包通过，但**跳过 `rmoss_cam`/`rmoss_gz_cam`**（宿主无 sudo 缺 camera_info_manager）。

**需构建工作流确认**
1. 用**当前 `.repos` 的 8 个 pin** 做一次干净 `vcs import` + 全量 `colcon build` 是否通过（本工作流未执行构建）。
2. `diesel_platform` 仓根即 colcon 空间根（包在 `src/` 下）——在 `diesel_ws` 的 `src/` 里以 `src/diesel_platform` 形式被 import 时，`colcon` 能否发现其 `src/*/package.xml`（`--base-paths` 行为）。
3. 两个 skip（`rmoss_cam`/`rmoss_gz_cam`）是否是环境限制而非代码缺陷。

**为什么重要**：`diesel_ws` 是唯一声称「一套 pin 构建出可上车系统」的仓，这条不成立则 release_gap.md 里 11 个仓的「构建通过」互相之间没有整机层证据。

---

## X-2 X2 契约的真实落地范围：`diesel_interfaces` 无 package.xml，但 vision 又需要 ROS 消息

**本工作流证据**
- `diesel_interfaces` 无 package.xml / CMakeLists，`decision.md#L78-79` 明确 Rejected「本批同时建 ROS 2 package」。
- 但 `generated/msg/` 有 5 个 `.msg`，`ci.yml#L231-237` 只用 `g++ -I generated` 编译两个 C++ 断言测试——**这些 .msg 从未被任何 rosidl 生成过**。
- `diesel_localization` 把 4 个自有消息放在 `diesel_localization_ros/msg/`，`plan.md:470-479` 自述「`diesel_interfaces` 的 0.2.0 消息尚未落地，首版消息暂放本仓」。
- `diesel_vision_backend` 声明 `<depend>diesel_platform_core</depend>`，但产出 WorldSnapshot 走的是 C++ struct（`include/.../world_snapshot.hpp`），**不是 ROS 消息**。
- `diesel_vision_frontend/package.xml` 未声明 onnxruntime/eigen。

**需接口工作流确认**
1. 视觉前后端契约的**运行时形态**到底是「C++ struct 直接链接」还是「ROS 话题」——两份文件给了两种说法（`vision.yaml` 只定义字段语义，`vision.yaml#L1-10` 自述「不定义话题名、QoS、发送周期」）。
2. `generated/msg/*.msg` 现在有没有下游消费方？若无，属「生成了但未接线」，release_gap 里应记为接口层的空转。
3. localization 的 4 个消息是否需要迁回 X2（`plan.md` 已把「0.2.0 消息未落地」列为已知缺口）。

**为什么重要**：这是 decision / vision_backend / robots 三仓「契约冻结」项全部 `✗` 或 `△` 的根因，也是 `diesel_robots` 无法开工的直接原因。

---

## X-3 决策链的跨仓耦合方式：`DIESEL_NAV_SOURCE_DIR` 直接编译导航源码

**本工作流证据**
- `diesel_decision/CMakeLists.txt#L6` `set(DIESEL_NAV_SOURCE_DIR "" CACHE PATH ...)`；`#L46-57` 若该变量存在，**直接把 `diesel_navigation/src/{grid_map,costmap,astar_planner,pursuit_controller,nav_engine,params,regions}.cpp` 编进决策仓**（源码级耦合，`find_package` 未用）。
- `#L67-69` 生成 `diesel_nav_backend_test`（第 9 组 CTest）；README.md:74、86 自述「本机 Ubuntu 手动实跑」，**不在任何 CI 作业**。
- navigation 侧 `.diesel-layer` 是 L4、diesel_decision 是 L5 —— 计划允许 L5 依赖 L4，但**源码内联绕过了依赖方向审计**（platform 的 layer-gate 只扫 include 与 find_package，扫不到「直接编 .cpp」）。
- 反之 navigation 的 `plan.md` 仍把「拆出 diesel_robots 装配根」列为 `[ ]`。

**需构建 / 接口工作流确认**
1. 这种「源码内联」在 `diesel_ws` 的 colcon 构建里是否会导致同一份 nav 代码被编两次（一次作为 `diesel_navigation` 库、一次进 `diesel_decision` 的 target），进而 ABI/ODR 冲突或 `.so` 重复导出。
2. layer-gate 是否需要扩展到「禁止跨仓直接 add_executable 上游源码」。
3. 若 `diesel_navigation` 已发布为 ROS 包，决策仓是否应改为 `find_package(diesel_navigation)`。

**为什么重要**：这决定了「接口冻结」是否需要先冻结 `diesel_navigation` 的 C++ API（目前 `plan.md` 明说「本仓接口未冻结」），也决定了 decision 的 CI 能否覆盖 nav 适配器。

---

## X-4 「实机验证」口径：simulation 的 FAIL/PASS 与 plan 勾选状态的矛盾，需要构建+仿真侧给统一口径

**本工作流证据**
- `diesel_simulation/plan.md` 2026-11 完成度审计表自述：**A0–A7 只有 6/8 有回执，A3/A6 无 PASS 回执**；`plan.md:335` I10 未解。
- 2026-12 复测段：A12 **FAIL**（yaw 1.345° > 0.5°）、A3 约 240 s 超时、A10 双向停止未过（真值仍动 0.157 m）、A15 全 `NOT_MEASURED`；且 **A13 的判定把 80 ms 下限写成了 8 ms**，`61.80 ms` 的偏移仍被判通过。
- 同时 `diesel_localization` 的 M11 段有一条 `a2 samples=8336 max_xy_err=0.039 max_yaw=0.154 lost=0 verdict=PASS`——**同一个 a2 指标，两个仓给的结论方向不同**（localization 侧 PASS vs simulation 侧 A12 FAIL）。
- `diesel_ws/plan.md` 的「ready=PASS lidar_s=0.10 localization_s=0.94」也被当作有效回执引用。

**需构建 / 仿真工作流确认**
1. a2（里程计漂移）的**唯一权威口径**：`max_xy_err ≤0.05 m && yaw ≤0.5°` 是谁定义的（simulation README §1 需求表 A12 vs localization plan M11），两仓是否跑了不同场景。
2. A13 的判定代码里 8 ms/80 ms 的口径错误是否已被修复（这直接影响「非重复扫描」这一条是否真的通过）。
3. `plan.md` 里 `[x]` 与「无 PASS 回执」并存的条目（A0–A7 的 6/8 有回执，但 plan 多处以 `[x]` 记录）该怎么统一——建议审计报告统一按「有 PASS 回执」计。

**为什么重要**：第 6 节「距可发布还差多远」里，仿真侧的证据是被引用最频繁的一类；口径不统一会让「已通过」的结论不可复现。

---

## X-5 命名门禁与 CI 模板的分歧：同一套组织模板在不同仓给出了不同的门禁强度

**本工作流证据**（`bash diesel_ws/scripts/check_naming.sh <repo>` 实测，2026-12-08）
- 通过（rc=0）：interfaces、navigation、simulation、robots、ws。
- 失败（rc=1）：platform（含**活代码引用** `foray_interfaces` 与黄金向量溯源）、localization（历史叙述）、vision_frontend（decision 历史留痕 + README 下游表旧名）、vision_backend（README/plan 旧名 + **7/15 头文件 `FORAY_AUTO_AIM_*` guard**）、decision（README 23 处 + plan/tree）。
- `diesel_ws/plan.md#L28` 却断言「2026-11-12 实跑：11 个上位机仓全部『白名单外无旧命名残留』」。
- CI 模板强度不一致：platform 锁 `clang-format==18.1.8` 并排除 `generated/`；interfaces/navigation/simulation/vision 两仓/decision 均 `apt-get install -y clang-format`（**未锁版本**）；`diesel_navigation` 与 vision 两仓**无 layer-gate 作业**，而 platform/simulation/ws 有。
- `foray_mcu` 的合规件仍是 `.foray-layer`，上位机统一为 `.diesel-layer`；`foray_mcu` 的 CI 自己改写为 8 个作业（无 build-ros2），与上位机模板分叉。

**需 CI / 工程规范工作流确认**
1. `check_naming.sh` 的白名单是否应纳入 `foray_interfaces`（作为「历史契约仓名」）——若不纳入，platform 的黄金向量溯源将**永远**判失败，这是设计意图还是遗漏。
2. clang-format 版本是否应统一锁 18.1.8（platform 的 `ci.yml#L102-107` 已在校验版本号，其余仓没有）。
3. `diesel_navigation`、`diesel_vision_frontend`、`diesel_vision_backend` 是否应补 layer-gate 作业（三者都有 `.diesel-layer` 但无人校验）。
4. `.foray-layer` → `.diesel-layer` 的改名是否覆盖 `foray_mcu`（改名文档 `foray_docs/diesel_naming_migration.md` 只覆盖上位机 12 个克隆，未提 MCU 仓）。

**为什么重要**：审计报告第 1 节「实现与原设计出入」里所有「旧名残留」条目，其严重度取决于「门禁是否本该拦住」；这条确认后，残留就分成「门禁失效（严重）」和「门禁按设计放行（不严重）」两类。

---

## 附：本工作流未覆盖、建议主审另派的范围

- `cand_pr8/`（PR#8 工作区）只做了文件清单比对，未逐条核验其 `plan.md` 与 `VERSIONS.md` 的差异。
- `baseline_dev/diesel_decision`（`490fde0`）确认无 package.xml/CMakeLists/src，属纯文档版；其 `plan.md` 与 dev 头的差异仅是 M1 段整段新增（`plan.md#L3-184`），已在 gap_matrix D-1 中体现。
- `foray_mcu` 的 4398 行 `decision.md` 只做了抽样（G1–G4 相关条目），未做全量 Decision/Validation 抽取。