# 审计证据与报告（diesel-audit-20261208）

本目录收录 2026-12-08 对 ZQU-Foray「Diesel」上位机的整机审计证据与交付物。发布入口：[组织讨论 #15](https://github.com/orgs/ZQU-Foray/discussions/15)。

**审计纪律**：未修改任何既有 checkout（`git status` 全程 0 行）、未 commit/push 任何代码仓、未对真实设备下发命令；全部构建与实验都在 `/tmp` / 独立工作目录内完成。

## 交付物

| 文件 | 内容 |
|---|---|
| [`reports/audit_report.md`](reports/audit_report.md) | 六节审计报告（667 行）：五问直答 → 差异 → 架构 → 哨兵/步兵/重装矩阵 → 接口矩阵与断链 → 里程碑与关键路径 |
| [`reports/evidence_index.md`](reports/evidence_index.md) | 结论 → 证据映射（人读版） |
| [`qa/evidence_index.json`](qa/evidence_index.json) | 机器可读权威索引：95 条，含 `path` / `nature` / `generatedBy` / `sha256` / `bytes` |
| [`reports/repro_record.md`](reports/repro_record.md) | 可复跑验证记录：9 步重跑顺序、判据 → 命令表、已知不可复跑缺口 |
| [`INDEX.md`](INDEX.md) | 本目录全部文件清单（159 项） |

## 目录

| 目录 | 内容 |
|---|---|
| `reports/` | 报告、证据索引（人读）、复跑记录及正文副本 |
| `arch/` | 主审架构取证 A1–A20、Q1 判定、Q2 最小调整 |
| `build/` | 构建与装配矩阵、`findings.json`（BA-01…BA-16）、`repro.sh`、40 个日志 |
| `gap/` | 171 条差距表、逐仓发布缺口、文档漂移、交叉核对 |
| `interface/` | 24 行接口矩阵、`contract_findings.md`（F-01…F-18 / F-05b）、`repro.sh`、实验与日志 |
| `qa/` | 证据复核、冲突裁定（C-1…C-13）、索引生成脚本 |

## 复跑

两套脚本已改为可移植：默认以本仓库根为 `AUDIT_ROOT`，工作目录走 `AUDIT_WORK`（默认 `/tmp/audit-20261208/work`）。

```bash
# 1) 构建与装配（需先按 reports/repro_record.md §1 ② 用 .repos 导入源码到 $AUDIT_WORK/baseline_dev）
bash evidence/build/repro.sh toolchain
bash evidence/build/repro.sh a-build      # 期望 Summary: 44 packages finished

# 2) 接口与运行链路（产物写 evidence/interface/logs）
bash evidence/interface/repro.sh

# 3) 重建证据索引
python3 evidence/qa/rebuild_index.py
```

前置条件与已知缺口（G-1…G-5、E-1/E-2、R-1…R-3）见 [`reports/repro_record.md`](reports/repro_record.md) §3；私有依赖 `mvs_sdk` 需要 `GH_TOKEN`。

## 口径约定

- 三套基线（dev 头 / `.repos` 锁定 / PR#8 候选）的结论一律不合并。
- 构建状态词：**通过 / 失败 / 受阻待验证 / 未执行**；接口行：**已接线且验过 / 源码对齐待跑 / 需要适配 / 尚未接线 / 证据不足**。
- 已被复核推翻的旧口径（决策「5 Hz」、决策「任何机器都构不出」、「无地图把 (0,0,0) 当合法位姿」、仿真插件「静默跳过」、`colcon test`「644 失败」）一律作废，以本目录内容为准。