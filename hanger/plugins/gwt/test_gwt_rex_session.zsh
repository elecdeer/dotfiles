#!/usr/bin/env zsh

set -eu
set -o pipefail

SCRIPT_DIR=${0:A:h}
REPO_ROOT=$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel)
SESSION_SCRIPT="$REPO_ROOT/home/local/bin/gwt-rex-session"

tmpdir=$(mktemp -d "${TMPDIR:-/tmp}/gwt-rex-session-test.XXXXXX")
trap 'rm -rf "$tmpdir"' EXIT
mkdir -p "$tmpdir/home"
export HOME="$tmpdir/home"
# 実行環境のグローバルgit設定(署名鍵など)が$XDG_CONFIG_HOME経由で漏れ込むのを防ぐ
export XDG_CONFIG_HOME="$tmpdir/home/.config"

stub_bin="$tmpdir/bin"
stub_plugin_dir="$tmpdir/gwt-plugin"
mkdir -p "$stub_bin" "$stub_plugin_dir"

cat <<'STUB' > "$stub_bin/rex"
#!/usr/bin/env zsh
print -r -- "$*" >> "$REX_LOG"
case "$1 ${2:-} ${3:-}" in
  "api call session.list") print -r -- "$REX_SESSIONS" ;;
  "api call session.create") print '{"session_id":"session:new"}' ;;
  "do session.select "*) [[ "${REX_SELECT_FAIL:-}" != "1" ]] ;;
  "split -b "*) ;;
  *) exit 1 ;;
esac
STUB

# gwt-select はfzfを介した対話選択なので、選択結果を直接返すスタブに置き換える
cat <<'STUB' > "$stub_plugin_dir/gwt-select"
#!/usr/bin/env zsh
[[ -z "$GWT_SELECT_RESULT" ]] && exit 1
print -r -- "$GWT_SELECT_RESULT"
STUB

cat <<'STUB' > "$stub_plugin_dir/gwt-create"
#!/usr/bin/env zsh
printf '%s\tok\tmain\n' "$GWT_CREATE_PATH"
STUB
chmod +x "$stub_bin/rex" "$stub_plugin_dir/gwt-select" "$stub_plugin_dir/gwt-create"

export PATH="$stub_bin:$PATH"
export REX_BIN_PATH="$stub_bin/rex"
export REX_LOG="$tmpdir/rex.log"
export REX_SESSIONS='{"sessions":[]}'
export GWT_PLUGIN_DIR="$stub_plugin_dir"

# session.create に渡したJSONを取り出す
created_request() {
  sed -n 's/^api call session.create //p' "$REX_LOG"
}

assert_not_logged() {
  if grep -Fq -- "$1" "$REX_LOG"; then
    print -u2 "unexpected rex call: $1"
    exit 1
  fi
}

repo="$tmpdir/repo-alpha"
git init --initial-branch=main "$repo" >/dev/null

# 既存worktreeは「リポジトリ名/worktree名」の2ペインのセッションで開く
: > "$REX_LOG"
export GWT_SELECT_RESULT=$'feature-x\t/worktrees/feature x'
"$SESSION_SCRIPT" "$repo"
created_request | jq -e '
  .label == "repo-alpha/feature-x"
  and (.initial_windows[0].layout.split
    | .direction == "horizontal"
      and ([.before, .after] | all(.block.options.cwd == "/worktrees/feature x")))' >/dev/null
grep -Fxq "do session.select session_id=session:new" "$REX_LOG"

# 未作成のworktreeは1ペインで開き、gwt-enter に作成と分割を任せる
: > "$REX_LOG"
export GWT_SELECT_RESULT=$'feature-y\t__BASE__:main'
"$SESSION_SCRIPT" "$repo"
created_request | jq -e --arg cwd "$repo" '
  .initial_windows[0].layout.block.options
  | .cwd == $cwd
    and (.initial_input | contains("gwt-enter feature-y __BASE__:main") and endswith("\r"))' >/dev/null

# 別リポジトリに同名worktreeのセッションがあっても取り違えない
: > "$REX_LOG"
export GWT_SELECT_RESULT=$'feature-x\t/worktrees/feature-x'
export REX_SESSIONS='{"sessions":[{"label":"repo-beta/feature-x","session_id":"session:beta"}]}'
"$SESSION_SCRIPT" "$repo"
grep -Fxq "do session.select session_id=session:new" "$REX_LOG"

# 同名のセッションがあれば作成せずに切り替える
: > "$REX_LOG"
export REX_SESSIONS='{"sessions":[{"label":"repo-alpha/feature-x","session_id":"session:alpha"}]}'
"$SESSION_SCRIPT" "$repo"
grep -Fxq "do session.select session_id=session:alpha" "$REX_LOG"
assert_not_logged "session.create"

# 表示の切り替えに失敗したら、原因の候補を示して終了コード3を返す
exit_status=0
message=$(REX_SELECT_FAIL=1 "$SESSION_SCRIPT" "$repo" 2>&1) || exit_status=$?
[[ "$exit_status" == "3" ]]
[[ "$message" == *"Remote Control"* ]]

# キャンセル時は何もせず正常終了する
: > "$REX_LOG"
export GWT_SELECT_RESULT=""
"$SESSION_SCRIPT" "$repo"
[[ ! -s "$REX_LOG" ]]

# gwt-enter はRex内では自分のペインの右を分割する
: > "$REX_LOG"
export GWT_CREATE_PATH="$repo"
(
  export HERDR_ENV=""
  export REX_BLOCK="block:self"
  source "$SCRIPT_DIR/gwt-enter" feature-y "__BASE__:main"
)
grep -Fxq "split -b block:self --split=right --ratio 50 --focus=false -c $repo" "$REX_LOG"

print "test_gwt_rex_session: ok"
