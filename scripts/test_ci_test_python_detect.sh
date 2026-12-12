#!/usr/bin/env bash
# 回归用例：ci-test-python.yml 里「检测是否存在 Python 测试」这一步的判定口径。
#
# 为什么要有这个脚本：这一步是本仓最容易「静默误红」的地方。GitHub Actions 的 bash 默认带
# -eo pipefail，任何一处「grep 没匹配到 → 退出码 1」都会让整步 exit 1，把「语言不适用、
# 应当跳过」判成 ##[error]。这种缺陷只在 CI 上暴露，本地不跑就等于没验证。
#
# 做法：从 yml 里把 detect 步骤的 run 脚本原文抽出来，在临时仓里按 10 种仓库形态执行，
# 断言退出码与 found 输出。用例覆盖三类语义：
#   零 .py 仓（git 路径 / find 路径 / 非 ASCII 路径）→ 跳过、绿；
#   有 .py 但无测试 → require-tests=true 红、false 跳过；
#   有 *test_*.py → found=true，进入 pytest。
#
# 用法：bash scripts/test_ci_test_python_detect.sh
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
wf="$repo_root/.github/workflows/ci-test-python.yml"
[ -f "$wf" ] || { echo "找不到 $wf" >&2; exit 2; }

work=$(mktemp -d "${TMPDIR:-/tmp}/detect-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
# 临时目录万一落在某个 git 仓内（TMPDIR 指到工作区），「非 git 工作区」用例会被父仓认走，
# 测的就不是 find 兜底路径了。钉住发现边界，保证每条用例的 git 可见性符合预期。
export GIT_CEILING_DIRECTORIES="$work"

# 抽出 detect 步骤的 run: | 块（缩进 10 空格的正文，去掉缩进）。
raw="$work/detect.raw.sh"
awk '
  /^      - name: 检测是否存在 Python 测试$/ { instep = 1; next }
  instep && /^        run: \|$/            { body = 1; next }
  body && /^          / { sub(/^          /, ""); print; next }
  body                    { exit }
' "$wf" > "$raw"
[ -s "$raw" ] || { echo "没能从 $wf 抽出 detect 脚本（格式变了？）" >&2; exit 2; }

fail=0
ncase=0

# new_repo <目录> <git|nogit>
new_repo() {
  mkdir -p "$1"
  if [ "$2" = git ]; then
    git -C "$1" init -q
  fi
}

# finish_index <目录>：有 git 的仓把工作区写进索引（detect 用 git ls-files 读索引）
finish_index() {
  if [ -d "$1/.git" ]; then
    git -C "$1" add -A
  fi
}

# check <用例名> <目录> <require-tests> <期望退出码> <期望 found 输出|none> [期望出现的文字]
check() {
  local name=$1 dir=$2 req=$3 want_rc=$4 want_found=$5 want_text=${6-}
  local out="$work/out.$ncase" log="$work/log.$ncase" script="$work/detect.$ncase.sh" rc=0
  ncase=$((ncase + 1))

  # yml 里的 ${{ inputs.require-tests }} 在本地跑要替换成字面量
  printf '%s' "${raw_script//"$placeholder"/$req}" > "$script"

  : > "$out"
  ( cd "$dir" && GITHUB_OUTPUT="$out" bash -eo pipefail "$script" ) > "$log" 2>&1 || rc=$?

  local got_found=none
  if grep -q '^found=' "$out"; then
    got_found=$(sed -n 's/^found=//p' "$out" | tail -1)
  fi

  local problems=()
  [ "$rc" -eq "$want_rc" ] || problems+=("退出码=$rc（期望 $want_rc）")
  [ "$got_found" = "$want_found" ] || problems+=("found=$got_found（期望 $want_found）")
  if [ -n "$want_text" ] && ! grep -qF -- "$want_text" "$log"; then
    problems+=("输出缺少「$want_text」")
  fi

  if [ ${#problems[@]} -eq 0 ]; then
    printf 'PASS  %-34s exit=%s found=%s\n' "$name" "$rc" "$got_found"
  else
    fail=$((fail + 1))
    printf 'FAIL  %-34s %s\n' "$name" "${problems[*]}"
    echo '  --- 脚本输出 ---'
    sed 's/^/  | /' "$log"
  fi
}

raw_script=$(cat "$raw")
# GitHub 表达式在本地跑没有求值器，只能替换成字面量
placeholder='${{ inputs.require-tests }}'

# 1. 零 .py 仓（git 路径）：本仓 bug 的最小复现——这里过去会 exit 1。
d="$work/c1"; new_repo "$d" git
printf '# 纯 C++ 仓\n' > "$d/README.md"
finish_index "$d"
check '零 .py 仓（git）→ 跳过' "$d" true 0 false '没有 Python 代码'

# 2. 只有 docs/ 与 .github/ 下的 .py：不算产品代码，同样跳过。
d="$work/c2"; new_repo "$d" git
printf '# 纯 C++ 仓\n' > "$d/README.md"
mkdir -p "$d/docs" "$d/.github"
printf 'print(1)\n' > "$d/docs/snippet.py"
printf 'print(2)\n' > "$d/.github/helper.py"
finish_index "$d"
check '仅 docs/.github 的 .py → 跳过' "$d" true 0 false '没有 Python 代码'

# 3. 有 .py、零测试、require-tests=true：必须红（门禁不能因为容错而失效）。
d="$work/c3"; new_repo "$d" git
mkdir -p "$d/src"
printf 'x = 1\n' > "$d/src/app.py"
finish_index "$d"
check '有 .py 无测试 + require=true → 红' "$d" true 1 none '却没有任何测试'

# 4. 同样的仓，require-tests=false：跳过，绿。
d="$work/c4"; new_repo "$d" git
mkdir -p "$d/src"
printf 'x = 1\n' > "$d/src/app.py"
finish_index "$d"
check '有 .py 无测试 + require=false → 跳过' "$d" false 0 false 'require-tests=false'

# 5. 有 *test_*.py：found=true，后续 pytest 步骤才会跑。
d="$work/c5"; new_repo "$d" git
mkdir -p "$d/src"
printf 'x = 1\n' > "$d/src/app.py"
printf 'def test_ok():\n    assert True\n' > "$d/src/test_app.py"
finish_index "$d"
check '有测试 → found=true' "$d" true 0 true '探测到 1 个 Python 测试'

# 6. 非 git 工作区（ros:humble 容器 dubious ownership 场景）：走 find 兜底，空目录同样不能红。
d="$work/c6"; new_repo "$d" nogit
printf '# 纯 C++ 仓\n' > "$d/README.md"
check '零 .py 仓（find 兜底）→ 跳过' "$d" true 0 false '没有 Python 代码'

# 7. 非 git 工作区里确实有 .py 却没测试：find 兜底同样要红，不能因为丢了 git 就放行。
d="$work/c7"; new_repo "$d" nogit
mkdir -p "$d/src"
printf 'x = 1\n' > "$d/src/app.py"
check '有 .py 无测试（find 兜底）→ 红' "$d" true 1 none '却没有任何测试'

# 8. 非 ASCII 路径的文档脚本：git 默认把路径转义成 "docs/\344\270\255..."，按目录排除的正则
#    匹配不上就会数成「有 Python 代码」。这条用例钉住 core.quotepath=false。
d="$work/c8"; new_repo "$d" git
printf '# 纯 C++ 仓\n' > "$d/README.md"
mkdir -p "$d/docs"
printf 'print(1)\n' > "$d/docs/中文说明.py"
finish_index "$d"
check '仅 docs/中文.py（git）→ 跳过' "$d" true 0 false '没有 Python 代码'

# 9. 非 ASCII 路径下的真代码仍然要被数到，不能被 quotepath 反过来放过。
d="$work/c9"; new_repo "$d" git
mkdir -p "$d/src/模块"
printf 'x = 1\n' > "$d/src/模块/app.py"
finish_index "$d"
check '有 中文路径 .py 无测试 → 红' "$d" true 1 none '却没有任何测试'

# 10. 同一形态走 find 兜底：find 输出的是原始 UTF-8，两条路径必须给出相同判定。
d="$work/c10"; new_repo "$d" nogit
printf '# 纯 C++ 仓\n' > "$d/README.md"
mkdir -p "$d/docs"
printf 'print(1)\n' > "$d/docs/中文说明.py"
check '仅 docs/中文.py（find 兜底）→ 跳过' "$d" true 0 false '没有 Python 代码'

echo
if [ "$fail" -ne 0 ]; then
  echo "$fail/$ncase 个用例失败" >&2
  exit 1
fi
echo "$ncase/$ncase 个用例通过"
