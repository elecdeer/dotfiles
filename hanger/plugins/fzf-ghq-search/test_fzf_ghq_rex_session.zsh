#!/usr/bin/env zsh

set -eu
set -o pipefail

SCRIPT_DIR=${0:A:h}
REPO_ROOT=$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel)
SESSION_SCRIPT="$REPO_ROOT/home/local/bin/fzf-ghq-rex-session"

tmpdir=$(mktemp -d "${TMPDIR:-/tmp}/fzf-ghq-rex-test.XXXXXX")
trap 'rm -rf "$tmpdir"' EXIT
stub_bin="$tmpdir/bin"
mkdir -p "$stub_bin"

cat <<'STUB' > "$stub_bin/gdn"
#!/usr/bin/env zsh
case "$1 $2" in
  "repo root") print -r -- "/ghq" ;;
  "repo list") printf 'github.com/owner/repo\t100\t1 minute ago\n' ;;
  "repo clone") [[ "${GDN_CLONE_FAIL:-}" == "1" ]] && exit 1; print -r -- "/ghq/cloned/$3" ;;
  *) exit 1 ;;
esac
STUB
cat <<'STUB' > "$stub_bin/fzf"
#!/usr/bin/env zsh
cat >/dev/null
[[ -z "$FZF_RESULT" ]] && exit 130
print -r -- "$FZF_RESULT"
STUB
cat <<'STUB' > "$stub_bin/rex"
#!/usr/bin/env zsh
print -r -- "$*" >> "$REX_LOG"
case "$1 ${2:-} ${3:-}" in
  "api call session.list") print '{"sessions":[]}' ;;
  "api call session.create") print '{"session_id":"session:new"}' ;;
  "do session.select "*) ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$stub_bin"/*

export PATH="$stub_bin:$PATH"
export REX_BIN_PATH="$stub_bin/rex"
export REX_LOG="$tmpdir/rex.log"

# 期待するラベルとcwdでセッションを作り、表示を切り替えたことを確かめる
assert_opened() {
  sed -n 's/^api call session.create //p' "$REX_LOG" \
    | jq -e --arg label "$1" --arg cwd "$2" \
        '.label == $label and .initial_windows[0].layout.split.before.block.options.cwd == $cwd' >/dev/null
  grep -Fxq "do session.select session_id=session:new" "$REX_LOG"
}

# 取得済みのリポジトリを開く
: > "$REX_LOG"
export FZF_RESULT=$'100\tgithub.com/owner/repo\towner/repo\t1 minute ago'
"$SESSION_SCRIPT"
assert_opened "repo" "/ghq/github.com/owner/repo"

# 未取得のリポジトリはcloneしてから開く
: > "$REX_LOG"
export FZF_RESULT=$'0\t__GDN_CLONE__:new-repo\t* clone\tclone'
"$SESSION_SCRIPT"
assert_opened "new-repo" "/ghq/cloned/new-repo"

# cloneに失敗したらセッションを作らず失敗する
: > "$REX_LOG"
if GDN_CLONE_FAIL=1 "$SESSION_SCRIPT"; then
  print -u2 "clone failure unexpectedly succeeded"
  exit 1
fi
[[ ! -s "$REX_LOG" ]]

# キャンセル時は何もせず正常終了する
export FZF_RESULT=""
"$SESSION_SCRIPT"
[[ ! -s "$REX_LOG" ]]

print "test_fzf_ghq_rex_session: ok"
