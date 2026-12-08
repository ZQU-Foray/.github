# 证据可重跑性核对日志（T-qa / qa-checker）

- 核对日期：2026-12-08 13:09 — 13:20（Asia/Shanghai）
- 核对对象：`evidence/build/findings.json`（16 条，其中 **high 7 条：BA-01…BA-07**）
- 方式：在**独立工作区**（`/home/ryanz/Projects/.dsh-tmp/qa_verify/*`）按 findings 的 `minimal_next_check` 原样/等价重跑，只读他人证据；`work/` 下他人工作区只做只读查询，未改动任何文件
- 工具链：`/opt/ros/humble`（Humble）+ colcon + cmake 3.22.1 + g++ 11.4.0 + Python 3.10.12
- 纪律：`bash repro.sh` 与 `colcon build` 的默认日志都落在仓里/`$WORK` 里，核对时一律先 `source /opt/ros/humble/setup.bash`，并把 colcon 日志重定向到本核对自己的目录（`COLCON_LOG_PATH`、`--build-base/--install-base`）

## 结论总表（验收项 1：每条 high 均有重跑结论）

| ID | 级 | 重跑结论 | 一句话 |
|----|----|----------|--------|
| BA-01 | high | ✅ **重跑成功**（结论成立） | 按 `.repos` pin 导出 11 个包，`diesel_decision`/`diesel_robots` 均 0 命中；「src/ 下 45 个 package.xml → 44 个被 colcon 识别」也已复核，差额 = `polled_camera`（上游自带 `COLCON_IGNORE`，见 V-01-3 / cross_conflicts C-5） |
| BA-02 | high | ✅ **重跑成功**（结论成立） | 默认开关构建 RC=0，install 里只有 `libdiesel_decision_core.a`，无节点可执行 |
| BA-03 | high | ⚠️ **报错可重跑，但结论被夸大** | v3-only 宿主上 `CMake Error at CMakeLists.txt:86` 逐字复现；但补一个 BT.CPP 4.11.1 前缀后同一工作区即可构建成功 → 「在任何机器都构建不出来的硬阻塞」不成立 |
| BA-04 | high | ⚠️ **可重跑，机制成立、表述不成立** | 无地图时 `/localization/state` 50.0 Hz 连续发包属实，但消息里 `pose_valid=false`、`state=3(LOST)`、`confidence=0`、`reason="map unavailable…"` → 「把 (0,0,0) 当作合法位姿」不成立 |
| BA-05 | high | ❌ **结论不成立** | 前提「三个兵种 yaml 都是 0.0」为假：`sentry.yaml` 是 `0.05`（min_source_points=100 / max_unobservable_dofs=3 生效）；「OK 与退化告警并存」在源码语义下自洽（3 ≤ 3） |
| BA-06 | high | ✅ **重跑成功**（结论成立） | 全历史仅 10 个文件、无任何 `*.launch.py`/`package.xml`/`*.yaml` 曾存在（浅克隆，历史深度受限；全历史扫描与「导出 pin 后 0 个 package.xml」一致） |
| BA-07 | high | ✅ **重跑成功**（结论成立，已按原命令执行） | 不 source `ws_sentry` 时 `colcon build` **RC=0** 且 install 下确实没有 `lib/`；但「问题不可见」只部分成立——编译期 STATUS 行存在（见 V-07-2） |

代价（成本留痕）：BA-01（含 import 失败尝试）≈6 分钟；BA-02/BA-03 ≈2 分钟；BA-04 25 s；BA-05 纯静态 ≈1 分钟；BA-06 ≈3 秒；BA-07 ≈5 分钟；BA-11（vision_backend）2 秒；仿真 bringup pytest 4 秒。全程未占用 ROS 域冲突端口（每次自选未用的 `ROS_DOMAIN_ID`）。

---

## BA-01 ｜ `.repos` pin 的 diesel_decision 490fde0 是纯文档仓

**findings 给的最小验证命令**：在 ws_sentry 跑 `colcon list --base-paths src | awk '{print $1}'` 后 grep `diesel_decision`；再对 cand_pr8 复现同一命令。

**我实际执行的**：

```bash
# 1) 按 .repos 的 8 个自研 pin 逐仓导出到各自子目录（关键：不能叠在同一目录）
W=work/dev_head/diesel_ws; S=/home/ryanz/Projects/.dsh-tmp/qa_verify/ba01/src
for r in diesel_interfaces:9235f49 diesel_platform:403f408 diesel_vision_frontend:ac11181 \
         diesel_vision_backend:b97bed6 diesel_localization:7f4d81a diesel_navigation:66c2e5a \
         diesel_decision:490fde0 diesel_robots:3311fe5; do
  n=${r%%:*}; s=${r##*:}; mkdir -p $S/$n; git -C $W/$n archive $s | tar -x -C $S/$n; done
source /opt/ros/humble/setup.bash && colcon list --base-paths $S | awk '{print $1}' | sort
# 2) cand_pr8（work/cand_pr8 @c48309b）—— 其 .repos 与 dev 完全相同
git -C work/cand_pr8 ls-tree --name-only HEAD
```

**实测**：

- `.repos` 注释原文：`diesel_decision` = 490fde0「L5 决策层文档仓」、`diesel_robots` = 3311fe5「R 装配根文档仓」，另有「以下两仓 dev 上 0 个 package.xml（纯文档仓）」。
- `colcon list` 结果 **11 个包**：`diesel_localization_{bringup,core,map,relocalization,ros}`、`diesel_navigation`、`diesel_platform_{core,driver_hikvision,driver_livox}`、`diesel_vision_backend`、`diesel_vision_frontend`；`grep diesel_decision` = **0 命中**，`grep diesel_robots` = **0 命中**。
- `package.xml` 落点计数：decision 0、robots 0、interfaces 0、navigation 1、vision_backend 1、vision_frontend 1、localization/src 5、platform/src 3（合计 11）。
- `work/cand_pr8` 根目录**没有 `src/`**（只有 AGENTS.md、CODEOWNERS、decision.md、plan.md、README.md、scripts、third_party、tree.md、VERSIONS.md），且其 `.repos` 与 dev 字节级一致（decision 490fde0 / robots 3311fe5）→ 「对 cand_pr8 复现同一命令」必须先 `vcs import`；等价结论即上面这份 pin 导出树。

**可重跑性判级**：✅ 重跑成功，结论成立。

**核对中发现的证据瑕疵（不影响结论，但影响引用）**：

1. **V-01-1** 直接对 `work/dev_head/diesel_decision`（HEAD = dev 63f3560）导出会得到 `diesel_decision` 这个包——必须先 `git archive 490fde0`。findings 的 `minimal_next_check` 没写这一步，照抄会得到相反结论。
2. **V-01-2** 若把 8 个仓顺序解到同一目录（后者的顶层文件覆盖前者），`colcon list` 只会出 1 个包（`diesel_navigation`）。必须每仓一个子目录。
3. **V-01-3** findings/`build_matrix.md` §3.1 称「`src/` 下 `package.xml` 数：45」。本次按 pin 导出只有 **11** 个；45 来自 `A0_import_repos.log`（含 pb2025/rmoss 等 34 个上游包），该日志不做 sha 校验、也不列出被 colcon 忽略的那个包的路径，**45 与 44 之差无法在本人核对中定位**。
4. **V-01-4** `work/ws_sentry/src` 里那个「纯文档」的 `diesel_decision` 实为 **dev 63f3560**（含 `CMakeLists.txt`/`src/`），与 .repos pin 不是同一个提交；引用「ws_sentry 里决策仓是纯文档」会误导。worktree 交付了 12 个自研仓，比 .repos 的 8 个多出 decision/robots/simulation/ws。

---

## BA-02 ｜ dev 63f3560 默认不构建可执行，launch 指向不存在文件

**findings 命令（等价执行）**：

```bash
source /opt/ros/humble/setup.bash
colcon build --base-paths work/dev_head/diesel_decision \
  --symlink-install --build-base …/ba02/build --install-base …/ba02/install \
  --cmake-args -DCMAKE_BUILD_TYPE=Release
```

**实测（`ba02/ba02_build.log`）**：`rc=0`、`Summary: 1 package finished [3.51s]`；`install/diesel_decision/` 内只有：

```
lib/libdiesel_decision_core.a
include/diesel/{decision.hpp, navigation.hpp, skill_executor.hpp, …}
share/diesel_decision/behavior_trees/sentry_main.xml
```

**无** `diesel_decision_node` / `diesel_mock_world` / `diesel_patrol_demo`。旁证：`work/overlay_a2_devhead/install/diesel_decision/lib/` 同样只有 `libdiesel_decision_core.a`（38144 B）。

源码对位：`CMakeLists.txt:4` `option(DIESEL_BUILD_SKILLS "Build skill layer examples" OFF)`、`:5` `option(DIESEL_BUILD_ROS "Build ROS 2 runtime" OFF)`、`:7-8` `if(DIESEL_BUILD_ROS) set(DIESEL_BUILD_SKILLS ON)`。

**判级**：✅ 重跑成功，结论成立。（唯一小瑕疵：findings 写的原命令带 `-DDIESEL_BUILD_ROS=ON`，那是 BA-03 的输入；BA-02 本身要求默认开关。）

---

## BA-03 ｜ 开 `DIESEL_BUILD_ROS=ON` 强依赖 behaviortree_cpp v4

**findings 命令（等价执行）**：`grep -rn 'behaviortree' diesel_decision/CMakeLists.txt diesel_decision/package.xml`，然后在干净工作区 `colcon build … --cmake-args -DDIESEL_BUILD_ROS=ON`。

**实测 1（版本约束，源码）**：

```
CMakeLists.txt:86  find_package(behaviortree_cpp REQUIRED)
CMakeLists.txt:87  if(DEFINED behaviortree_cpp_VERSION AND behaviortree_cpp_VERSION VERSION_LESS 4)
CMakeLists.txt:88    message(FATAL_ERROR "Skill execution requires BehaviorTree.CPP 4")
CMakeLists.txt:92-101 候选导入目标 behaviortree_cpp::behaviortree_cpp / BT::behaviortree_cpp / behaviortree_cpp
package.xml:22     <depend>behaviortree_cpp</depend>          # ← 无版本号，rosdep 表达不了 ≥4
```

**实测 2（v3-only 宿主，`ba02/ba03_build_ros_on.log`）**：`rc=1`，逐字复现

```
CMake Error at CMakeLists.txt:86 (find_package):
  Could not find a package configuration file provided by "behaviortree_cpp"
Failed   <<< diesel_decision [3.45s, exited with code 1]
```

宿主：`ros-humble-behaviortree-cpp-v3 3.8.7-1jammy`，`/opt/ros/humble/include` 只有 `behaviortree_cpp_v3`（v3 的 CMake 包名是 `behaviortree_cpp_v3`，`find_package(behaviortree_cpp)` 找不到它）。

**实测 3（反例，关键）**：`work/dec_humble/prefix/bt4`（BT.CPP **4.11.1**，含 `share/behaviortree_cpp/cmake/behaviortree_cppConfig.cmake`）仍在。同一份 63f3560 源码：

```bash
colcon build --base-paths dev_head/diesel_decision \
  --cmake-args -DCMAKE_BUILD_TYPE=Release -DDIESEL_BUILD_ROS=ON \
  -DCMAKE_PREFIX_PATH=$W/dec_humble/prefix/bt4 …
```

→ `rc=0`、`Summary: 1 package finished [27.2s]`，产出 `install_ros_bt4/diesel_decision/lib/diesel_decision/{diesel_decision_node,diesel_mock_world,diesel_patrol_demo}`；随后 `ctest`（需 `LD_LIBRARY_PATH=…/prefix/bt4/lib`，测试二进制 NEEDED `libbehaviortree_cpp.so` 且无 RPATH）**8/8 通过**。

**判级**：⚠️ 报错行可重跑；结论「dev 决策层在标准 Humble 环境无法按仓库给的方式构建」成立；但 findings 的定性 **「在任何机器上都构建不出来的硬阻塞」不成立**（build_matrix §4.4 与 blocking_summary 用了这个定性）。正确表述：**缺少依赖获取路径**（`.repos`/rosdep 都不提供 BT.CPP 4，`package.xml` 也不带版本），不是「构建不可能」。

**附带发现（主审测试段的复现）**：`decision_humble_evidence.md` 的测试段讲的是「首次 `17 tests, 0 errors, 5 failures`（`error while loading shared libraries: libbehaviortree_cpp.so`）→ 加 `LD_LIBRARY_PATH` 后 `17/0/0`」。在 `work/dec_humble/build/diesel_decision` 上按两种环境直接 `ctest`（`qa_logs/ba03_ctest_env_matrix.log`）：

```
情形 A：env -u LD_LIBRARY_PATH          → 44% tests passed, 5 tests failed out of 9
        失败集 = diesel_patrol_test / diesel_failure_recovery_test / diesel_all_skills_test
                / diesel_opening_capture_test / diesel_central_zone_test   （正好 5 个）
        根因（我实测）：这 5 个二进制 NEEDED libdiesel_decision_skills.so，
        后者 NEEDED libament_index_cpp.so 且自身 RUNPATH 里没有 ROS 库目录
        → 去掉 LD_LIBRARY_PATH 后 `libament_index_cpp.so => not found`（不是主审记的 libbehaviortree_cpp.so）
情形 B：LD_LIBRARY_PATH=<source humble 后的原生值>  → 100% tests passed, 0 failed out of 9
```

即主审「5 failures → 加 LD_LIBRARY_PATH 后全过」的**结构与数量都复现**，但**报错库名与总数对不上**：我这边是 `libament_index_cpp.so`、分母是 9（`ctest -N` = 9），主审记的是 `libbehaviortree_cpp.so`、分母 17。17 需要 `DIESEL_BUILD_SKILLS/ROS` 全开才会出现 skills 的 6 个 `add_test`（`CMakeLists.txt:108-127`），构建方式不同即可解释分母差异；库名差异我无法复现（可能与主审当时的 `LD_LIBRARY_PATH` 初值有关）。

**另有一条硬问题：该工作区的 `colcon test` 现在跑不起来**（`install/behaviortree_cpp` 被移走）：

```
colcon test --packages-select diesel_decision
→ ERROR:colcon.colcon_cmake.task.cmake.test:Failed to find the following files:
      - …/install/behaviortree_cpp/share/behaviortree_cpp/package.sh
      Check that the following packages have been built: - behaviortree_cpp
  Failed <<< diesel_decision [0.01s, exited with code 1]
```

而 `colcon test-result` 仍会读出一份 `9 tests, 0 errors, 0 failures`（`Testing/Temporary/LastTest.log` 时间戳 12:22、内容为空）——**陈旧结果，不能当本轮证据**。结论：**决策测试只能以 `ctest --test-dir build/diesel_decision` 复跑**，不能以 `colcon test` 复跑。

**一处如实留痕的异常**：在隔离「到底哪个环境因子决定通过」时，`LD_LIBRARY_PATH` 设成「去掉 `opt/rviz_ogre_vendor/lib` 的 BASE_LD」的那组实验出现过一次 9/9 全过，与情形 A 的 5 失败矛盾，重跑亦然；我未能完全隔离该因子（`env -u` / 原生值 / 仅加 BT4 三条路径稳定可复现，其它组合不稳定）。因此本页只采信 A/B 两条稳定结果，不下「决定性变量是什么」的强结论。

---

## BA-04 ｜ 定位无地图时仍 50 Hz 发位姿

**findings 命令**（`localization.launch.py config_name:=sentry.yaml` 不带 `map_manifest` + `topic hz` + `topic echo --once`），我在 `work/ws_sentry` 上等价重跑（`ROS_DOMAIN_ID=187`，`timeout -s INT 25`）：

**实测（`ba04_launch.log` / `ba04_hz.log` / `ba04_echo.log` / `ba04_tf.log`）**：

```
[ERROR] [diesel_map_server]: map_manifest 未设置，地图服务不可用
[ERROR] [diesel_localization]: map_manifest 未设置，定位节点无法启动地图配准
/localization/state   average rate: 49.996   average rate: 49.998
/tf                   无输出（0 行）
```

`ros2 topic echo /localization/state` 首帧：

```yaml
pose: {position: {x: 0.0, y: 0.0, z: 0.0}, orientation: {w: 1.0}}
pose_valid: false
confidence: 0.0
state: 3                      # STATE_LOST
source: 0
reason: 'map unavailable: map_manifest 未设置'
covariance 对角 1000.0
```

源码对位：`localization_node.cpp:306-314 mark_map_unavailable()` → `health_.enter_lost(...)`；`:698-785 publish_state()` 在 `!has_map_` 时**每拍重新** `enter_lost`（保证不会停在 INITIALIZING）；`conversion.cpp:135-154 to_msg_state()` 令 `pose_valid = (state==kOk||kDegraded)`；`publish_tf()` `:788-815` 只放行 OK/DEGRADED（故 `/tf` 空）。

**判级**：⚠️ 重跑成功（现象一致），但**结论表述需修正**：

- 成立：无地图时**没有降频、没有停流**，缺陷态以 50 Hz 持续对外发布 `/localization/state`。
- 不成立：findings/BA-04 影响面写的「把 50 Hz 的 (0,0,0) 当作合法位姿播出去」——消息契约层面 `pose_valid=false` 已显式标记，`pose` 字段此时是占位值而非「合法位姿」。
- 证据来源问题：旧证据 `A2_probe.log` 只有 43 行、`tail` 停在 `covariance:` 就 EOF（`timeout` 打断 echo），所以「只看到 x/y/z/w」是采样残缺，不是消息里没有 `pose_valid`。BRIEF 第 5 条「无地图恒等位姿」沿用了这个表述，建议改为「pose_valid=false 但 50 Hz 流不停、契约字段正确」。

---

## BA-05 ｜ `observability_ratio_threshold` 同时门控分析与结果，max_unobservable_dofs 恒无效

**findings 命令**：把 `sentry.yaml` 的 `observability_ratio_threshold` 从 0.0 改成 0.05，仿真重跑 `accept.py ready --deadline 300`，看 `last_state` 是否 OK→DEGRADED。

**实测 1（配置，前提就是错的）**：

```
dev_head/diesel_localization/src/diesel_localization_bringup/config/sentry.yaml:40   observability_ratio_threshold: 0.05
  :44 min_source_points: 100   :48 max_unobservable_dofs: 3
infantry.yaml:40 = 0.0   :41 min_source_points: 0   :42 max_unobservable_dofs: 6
heavy.yaml:43    = 0.0   :44 min_source_points: 0   :45 max_unobservable_dofs: 6
```

四处副本（`dev_head` / `baseline_dev` / `ws_sentry/src` / `ws_infantry/src`）完全一致。→ **「三个兵种 yaml 都是 0.0」为假**：哨兵早已是 0.05，其 `min_source_points=100`、`max_unobservable_dofs=3` 是生效的；受该 bug 影响的只有 infantry / heavy。

**实测 2（运行日志佐证，`grep -H 有效判据 evidence/build/logs/*.log`）**：

```
A2_localization_sentry.log / A2_localization_sentry_mapfixture.log:
  有效判据: fov=30.0x180.0° voxel=0.10m min_source_points=100 max_unobservable_dofs=3 observability_ratio=0.050
B_launch_infantry.log / C_launch_heavy.log:
  有效判据: fov=360.0x180.0° voxel=0.10m min_source_points=0 max_unobservable_dofs=6 observability_ratio=0.000
```

**实测 3（源码语义，说明「OK 与退化告警并存」不算矛盾）**：

```
localization_node.cpp:628  const bool observability_enabled = observability_ratio_threshold_ > 0.0 && !relocalizing
                                                             && map_index_ != nullptr && map_normals_ != nullptr
                                                             && result.inlier_ratio > 0.0;
localization_node.cpp:655-656  condition_number / unobservable_count 在关闭时置 0
diesel_localization_core/src/health.cpp:182  quality.observable_ok = sample.unobservable_count <= config.max_unobservable_dofs;
health.cpp:184-185  good = residual_ok && inter_ok && inlier_ok && points_ok && observable_ok
health.hpp:45  double degraded_hold_sec{0.0}     # yaml 未覆盖 → 0，单帧不合格即降级
```

`D_launch_navsim_fixed.log` 中 36 条 `配准退化: N/6 个方向不可观`，分布 **{4:1, 3:35}**；全部出现在 `=== accept.py ready ===` 行（第 310 行）之前，ready 窗口内 17 条全是 `3/6`；ready 结果为 `ready=PASS … last_state=OK state_reason="warmup complete"`。按 `health.cpp:182`，**3 ≤ max_unobservable_dofs(3) 属于合格**，所以这个组合在源码定义下自洽。

**实测 4（findings 引用的「sentry.yaml 注释自承 L5」对不上当前文件）**：`sentry.yaml:38-40` 的注释是「用比例而非固定 DOF 数，避免 30° 视场下『点数少 → 不可观』的误判；0.05 对应约 3 个方向。」找不到「6 等于 kDofCount…（审计 L5）」字样。

**判级**：❌ **结论不成立**。可保留的正确部分：infantry/heavy 仍沿用 `0.0`（分析被短路、`unobservable_count` 被强制 0、max_unobservable_dofs 无效）+ 三者注释口径不一致；哨兵侧的「加固无效」论断不成立。

**附带发现（值得写进报告）**：`D_launch_navsim_fixed.log` 第 15 行打印 `valid: observability_ratio=0.050`，而仿真的参数来源是 `localization_sim.launch.py:128-147`——它加载 `diesel_localization_bringup/config/sentry.yaml`、把 `fov_horizontal_deg` 覆写为 360、节点放 `/diesel/sentry` 命名空间，靠 `RewrittenYaml(root_key=robot_namespace)` 才匹配顶层键（源码注释自述根键不匹配会**静默丢掉整份参数**并退回 `min_source_points=0 / max_unobservable_dofs=6`）。这说明「仿真里哨兵参数是否真的生效」是一条脆弱链，建议作为「需要适配」项登记。

---

## BA-06 ｜ diesel_robots 3311fe5 无任何装配入口

**findings 命令**：`git -C diesel_robots log --oneline --all | head -20` + `ls-tree` 全历史。

**实测**：

```
3311fe5 Merge pull request #2 from ZQU-Foray/docs/vision-front-backend-links   (唯一提交；浅克隆，分支表为空)
全历史路径（10 个）：AGENTS.md CODEOWNERS decision.md .diesel-layer .gitattributes .github/workflows/ci.yml
                     .gitignore plan.md README.md tree.md
git log --all --diff-filter=DR --name-status  → 空（不存在被删除的 launch/package.xml）
colcon list → 0 包
```

**判级**：✅ 重跑成功，结论成立。**限制**：`git rev-list --count HEAD`=1，是浅克隆，历史深度之外的早期文件无法排除；findings 说的「ls 11 个 md」实为 **10 个文件、其中 6 个 .md**。

---

## BA-07 ｜ diesel_sim_livox 缺依赖时静默跳过

**findings 命令**：干净会话（不 source `ws_sentry`）`colcon build --packages-select diesel_sim_livox` 后 `ls install/diesel_sim_livox/lib`；再把 `message(STATUS)` 改 `FATAL_ERROR` 验证可观测性。

**实测 A（原命令，`ba07/`）**：

```
source /opt/ros/humble/setup.bash; cd work/ws_sim
colcon build --packages-select diesel_sim_livox --build-base …/ba07/build --install-base …/ba07/install
→ Finished <<< diesel_sim_livox [3.95s]   Summary: 1 package finished   rc=0
→ ls …/ba07/install/diesel_sim_livox/lib → 不存在
→ CMakeCache.txt:620  livox_ros_driver2_DIR:PATH=livox_ros_driver2_DIR-NOTFOUND
```

**实测 B（可观测性，副本内置 FATAL_ERROR，未改任何他人文件）**：1 处 `message(STATUS` → `message(FATAL_ERROR)` 后同一命令 → `Failed <<< diesel_sim_livox [2.81s, exited with code 1]`、stderr `CMake Error at CMakeLists.txt:41 (message): 未找到 livox_ros_driver2，跳过 …`。

**实测 C（对「静默」定性的反证）**：原样 `message(STATUS)` 时编译输出里**是有**这行的——`work/ws_sim/log/build_2026-12-08_12-24-45/diesel_sim_livox/stdout.log:24: -- 未找到 livox_ros_driver2，跳过 diesel_sim_livox 的 gz 插件（整链仿真环境才需要）`。

**实测 D（谁提供了 livox_ros_driver2）**：`work/ws_sim/build/diesel_sim_livox/CMakeCache.txt:1283 livox_ros_driver2_DIR = work/ws_sentry/install/livox_ros_driver2/share/livox_ros_driver2/cmake`；产物 `NEEDED liblivox_ros_driver2__rosidl_typesupport_cpp.so`。即「修复后仿真能跑」依赖一个 **`--base-paths src` 之外的 overlay**；`repro.sh` 的 `do_d_build`/`do_d_fix` 都是**先 `ros_env`（source 了 ws_sentry）再构建**，所以照 repro.sh 跑永远看不到这个跳过分支。

**判级**：✅ 重跑成功（RC=0 且无库这一核心事实稳定复现）。**需修正的定性两点**：(1) 不是「完全静默」，编译期有 STATUS 行，是**构建成功、CI 全绿、运行时才炸**（`[Err] Failed to load system plugin [LivoxMid360System]` + `livox frames=0 verdict=FAIL`）；(2) 依赖获取路径不完整（`repro.sh` 缺「不 source 上游」的干净会话变体）。

---

## medium/low 抽查（非验收要求，抽样 3 条）

### BA-11 ｜ colcon test 644 failures 但退出码 0 —— ✅ 重跑成功（且现象仍在）

```bash
cd work/ws_sentry && colcon test --packages-select diesel_vision_backend   # COLCON_TEST_RC=0
Finished <<< diesel_vision_backend [1.50s]  [ with test failures ]
Summary: 111 tests, 0 errors, 4 failures, 0 skipped
```

`colcon test-result --verbose` 明细逐字复现 findings 两例：

```
test_native_control_loop.cpp:94:  Value of: control.feedback().ready   Actual: false   Expected: true
test_control_frame_adapter.cpp:171: link.step(2) Which is: 4-byte object <02-00 00-00>
                                    HostLinkState::Active  Which is: 4-byte object <03-00 00-00>
```

我另用 Python 统计 `build/*/test_results/*/*.gtest.xml` 的 `<failure>` 总数：**全仓真实 gtest 失败 = 2 个**（都在 `diesel_vision_backend`）。→ findings 的「644 failures」压倒性来自上游 lint（`livox_ros_driver2` cpplint 501 项中 500 失败），引用时应把「2 个真功能失败 + 大量上游 lint」分开写；`build_matrix.md` §7 已是这个口径，`findings.json` 的 BA-11 标题容易误读。

另：`A3_colcon_test.log`（401 行）只覆盖 3 个包 `100% tests passed`、末尾是 `8 packages had test failures` + `TEST_EXIT=0`，与「2432 tests / 644 failures」来源于**另一套结果文件**，两者不可直接对照。

### BA-10 ｜ 仿真 point_lio 不发 `/aft_mapped_to_init` —— 🟡 部分成立，因果表述需修正

- `/aft_mapped_to_init` **确实有发布者**：`pb2025_sentry_nav/point_lio/src/laserMapping.cpp:390` `create_publisher<nav_msgs::msg::Odometry>("aft_mapped_to_init", 20)`，由 `publish_odometry()` 无条件发布；`tf_send_en` 时还发 `camera_init → aft_mapped`。`D_topiclist.log` 的 `ros2 topic list` 也列出了 `/aft_mapped_to_init`。
- 真正的失败：`publish_odometry` 在一次都没执行到。point_lio 日志停在 `first imu time: 0.170000` / `lidar_type: 1`（avia/Livox 预处理路径），之后到 SIGINT 无任何输出 ⇒ 帧从未凑齐（`sync_packages` 未满足）或预处理后点云为空。
- 后果一致：`/odometry` 无输出、`tf2_echo map odom` → `Invalid frame ID "map"`、`controller_server` 反复 `Timed out waiting for transform from base_footprint to odom`（`D_topiclist.log:244-249`）。
- → 结论「map→odom 全程缺失、导航无法运行」成立；但「point_lio 不发该话题」不对，应表述为「point_lio 执行不到发布点」。

### BA-15 ｜ RTF≈0.42 —— ✅ 可由日志重算

`D_probe_final.log`：`/clock` `average rate: 418.393 / 421.468`；`/livox/lidar` `8.165 / 8.320`；`/localization/state` `49.992 / 49.994`。gs 时钟按 10 ms 步长计 ⇒ RTF ≈ 4.18/4.21；livox 8.17–8.32 Hz 对比 10 Hz 名义 ≈ 0.82，两口径不一样，引用时要说明用的哪个。

---

## 本轮新增观察（不属于既有 high，但建议登记）

| 编号 | 现象 | 证据 | 建议判定词 |
|------|------|------|-----------|
| QA-N1 | `repro.sh` 有两处会让复跑者误判：(a) `do_d_build/do_d_fix` 先 `ros_env`（含 `ws_sentry/install`）→ BA-07 的跳过分支永远看不到；(b) `a-launch` 固定带 `map_manifest` 指向实验 fixture，**BA-04 需另写命令且 `repro.sh` 不输出 `pose_valid`/`state` 字段** | `evidence/qa/cross_conflicts.md` C-11；`grep -n 'ros_env' evidence/build/repro.sh:283-285` | 受阻待验证（可复跑性缺口） |
| QA-N2 | `dec_humble` 的 `colcon test` 目前跑不起来（缺 `install/behaviortree_cpp`），主审「17 tests」只能靠 `ctest` 复现 | 本页 BA-03「附带发现」 | 已实现但未验证 |
| QA-N3 | 仿真参数经 `RewrittenYaml(root_key=robot_namespace)` 加载，根键不匹配会**静默丢整份参数**；哨兵仿真的 `observability_ratio=0.050` 能生效属于运气 | `localization_sim.launch.py:128-147` + `D_launch_navsim_fixed.log:15` | 需要适配（脆弱耦合） |
| QA-N5 | **决策层 `/decision/prototype_status` 实测 20 Hz，非 5 Hz**；`decision_humble_evidence.md` 里「5Hz」与「19.998 Hz」自相矛盾 | `evidence/qa/qa_logs/dec_node_rerun.log`（两轮 19.996 / 20.002 Hz） | 已实现但未验证（数值须更正） |
| QA-N6 | `work/dec_humble/install/setup.bash` **不生效**（`ros2 pkg prefix diesel_decision` → `Package not found`），必须手工拼 `AMENT_PREFIX_PATH`/`LD_LIBRARY_PATH`/`PYTHONPATH`；主审记的「另一终端只看得到 /rosout」更可能是环境装配问题而非 DDS 抖动 | 本页 X-1 | 可复跑性缺口 |
| QA-N4 | 决策仓存在但 `diesel_simulation_bringup/test/test_doc_trace_pytest.py::test_repository_docs_match_code` 在 `diesel_simulation` 上**实跑失败**（`decision.md 决策编号不连续，缺 D42…D59`） | 本轮 `python3 -m pytest -q test` → `1 failed, 44 passed` | 已实现但未验证（基线已知缺口，gap S-22 已登记） |

### X-1 ｜ 决策层「5 Hz」——**实测 20 Hz，与证据表述不符**
复核命令（`evidence/qa/qa_logs/dec_node_rerun.log`，独立两轮）：
```
source /opt/ros/humble/setup.bash
R=work/dec_humble
export LD_LIBRARY_PATH=$R/prefix/bt4/lib:$R/install/diesel_decision/lib:$LD_LIBRARY_PATH
export AMENT_PREFIX_PATH=$R/install/diesel_decision:$R/install/diesel_navigation:$AMENT_PREFIX_PATH
export PYTHONPATH=$R/install/diesel_decision/local/lib/python3.10/dist-packages:$PYTHONPATH
ros2 run diesel_decision diesel_decision_node &
ros2 topic hz /decision/prototype_status      # → 19.996 / 20.002 Hz
ros2 topic echo --once /decision/prototype_status
```
- 两轮结果一致：`average rate: 19.996`（min 0.034 / max 0.066）与 `20.002`（min/max 0.050）；`echo` 首帧 `skill: Hold / effective_skill: Hold / reason: InvalidWorld / dispatch_reason: InvalidWorld / skill_failures: 0`。
- 对照主审证据：`decision_humble_evidence.md` §3 标题写「示例（5Hz）」，同段又写「同一 shell 内 `ros2 topic hz` 正常读到 **19.998 Hz**」——**同一份文件里 5 与 20 并存**；`dec_humble_launch*.log`/`dec_node_only.log` 里没有任何 hz/rate 行，留档日志无法自证。
- **裁定：5 Hz 不成立，实测 20 Hz（50 ms 周期）。** 建议 `decision_humble_evidence.md` 与报告正文统一改为 20 Hz，并附上观测命令。

### X-2 ｜ 「补 BT.CPP v4 后冒烟」——**节点可起，但 `install/setup.bash` 不可用**
- 构建段可复跑：`Summary: 2 packages finished [48.7s]`，三个可执行（`diesel_decision_node`/`diesel_mock_world`/`diesel_patrol_demo`）均在。
- 运行段：直接 `source install/setup.bash` 后 `ros2 pkg prefix diesel_decision` → `Package not found`；`ros2 run` 报 `package 'diesel_decision' not found, searching: [/opt/ros/humble]`。手工设 `AMENT_PREFIX_PATH` 后才能起节点；再补 `install/diesel_decision/lib` 到 `LD_LIBRARY_PATH`（否则 `libdiesel_decision__rosidl_typesupport_fastrtps_cpp.so` 找不到）类型支持才正常。
- 结论：**冒烟结论成立（节点起、话题发、字段有值），但复跑路径不稳**；`decision_humble_evidence.md` §3 把「另一终端 topic list 只有 /rosout」归因为「DDS 发现抖动（本机多网卡）」，与我看到的「overlay 未装上」这一确定性原因不完全一致，建议改为「环境装配 + 可能的发现抖动」双因并行。

## 复核建议（交给主审）

1. `findings.json` 的 **BA-03 / BA-04 / BA-05 三条 high 需要改述**（见上）；BA-07 的「静默」改为「构建成功但运行时才失败」。
2. BRIEF「主审已复现并确认的关键事实」第 5 条与 findings BA-05 互相矛盾，二者至少改一处——事实是 `sentry.yaml=0.05`、`infantry/heavy=0.0`。
3. `build_matrix.md` §3.1 的「45 个 package.xml」建议补上被忽略包的路径与 sha，否则无法复核。
4. 建议把 `repro.sh` 的 d-build/d-fix 拆成「干净会话」与「带上游 overlay」两个变体，并给 `a-launch` 增一个 `no-map` 变体。
5. `decision_humble_evidence.md` 与 BRIEF 的「5 Hz」应改为「20 Hz」（实测 19.996–20.002 Hz），并修正 `install/setup.bash` 不可用这一环境说明。
6. `build_matrix.md` §3.1 的「45 → 44」建议注明「排除 `polled_camera`（上游 `image_common` 自带 `COLCON_IGNORE`）」。

---

## 附：核对用的可复跑命令（自包含）

```bash
AU=/home/ryanz/Projects/audit-20261208; V=/home/ryanz/Projects/.dsh-tmp/qa_verify; mkdir -p $V
source /opt/ros/humble/setup.bash

# BA-01
S=$V/ba01/src; mkdir -p $S
for r in diesel_interfaces:9235f49 diesel_platform:403f408 diesel_vision_frontend:ac11181 \
         diesel_vision_backend:b97bed6 diesel_localization:7f4d81a diesel_navigation:66c2e5a \
         diesel_decision:490fde0 diesel_robots:3311fe5; do
  n=${r%%:*}; s=${r##*:}; mkdir -p $S/$n; git -C $AU/work/dev_head/diesel_ws/$n archive $s | tar -x -C $S/$n; done
colcon list --base-paths $S | awk '{print $1}' | sort        # 期望 11 包，无 diesel_decision / diesel_robots

# BA-02 / BA-03
colcon build --base-paths $AU/work/dev_head/diesel_decision --symlink-install \
  --build-base $V/ba02/build --install-base $V/ba02/install --cmake-args -DCMAKE_BUILD_TYPE=Release   # rc=0，无节点
colcon build --base-paths $AU/work/dev_head/diesel_decision --symlink-install \
  --build-base $V/ba02/build_ros/build --install-base $V/ba02/build_ros/install \
  --cmake-args -DDIESEL_BUILD_ROS=ON                                        # CMake Error at CMakeLists.txt:86
colcon build --base-paths $AU/work/dev_head/diesel_decision --symlink-install \
  --build-base $V/ba02/build_ros_bt4/build --install-base $V/ba02/build_ros_bt4/install \
  --cmake-args -DDIESEL_BUILD_ROS=ON -DCMAKE_PREFIX_PATH=$AU/work/dec_humble/prefix/bt4   # rc=0，三个可执行
LD_LIBRARY_PATH=$AU/work/dec_humble/prefix/bt4/lib ctest \
  --test-dir $V/ba02/build_ros_bt4/build/diesel_decision                          # 8/8

# BA-04
export ROS_DOMAIN_ID=187 LD_LIBRARY_PATH=/home/ryanz/Projects/.dsh-tmp/onnxruntime/lib:$LD_LIBRARY_PATH
source $AU/work/ws_sentry/install/setup.bash
timeout -s INT 25 ros2 launch diesel_localization_bringup localization.launch.py config_name:=sentry.yaml &
sleep 6; ros2 topic hz /localization/state; ros2 topic echo --once /localization/state   # pose_valid: false, state: 3

# BA-05
grep -n 'observability_ratio_threshold\|min_source_points\|max_unobservable_dofs' \
  $AU/work/dev_head/diesel_localization/src/diesel_localization_bringup/config/{sentry,infantry,heavy}.yaml

# BA-06
git -C $AU/work/dev_head/diesel_robots log --oneline --all; git -C $AU/work/dev_head/diesel_robots ls-tree -r --name-only HEAD

# BA-07
cd $AU/work/ws_sim && colcon build --packages-select diesel_sim_livox \
  --build-base $V/ba07/build --install-base $V/ba07/install; ls $V/ba07/install/diesel_sim_livox/lib

# BA-11
cd $AU/work/ws_sentry && colcon test --packages-select diesel_vision_backend; \
  colcon test-result --test-result-base build/diesel_vision_backend --verbose | grep -A3 'cpp:9[4]\|cpp:171'
```