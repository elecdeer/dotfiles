#!/bin/bash
# WorktreeCreate / WorktreeRemove フック
# git-gardener (gdn) に委譲する

set -euo pipefail

INPUT=$(cat)
HOOK_EVENT=$(printf '%s' "$INPUT" | jq -r '.hook_event_name')

case "$HOOK_EVENT" in
WorktreeCreate)
  WT_NAME=$(printf '%s' "$INPUT" | jq -r '.name')

  # ローカルの main は未 push のコミットや古い状態を含みうるため、
  # 新規ブランチは origin のデフォルトブランチから切る。
  # origin が無い・fetch できない場合でも worktree 作成自体は止めない。
  BASE_ARGS=()
  BRANCH_EXISTED=false
  if git show-ref --verify --quiet "refs/heads/$WT_NAME"; then
    BRANCH_EXISTED=true
  elif git remote get-url origin >/dev/null 2>&1; then
    BASE_REF=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null) || BASE_REF="origin/main"
    git fetch --quiet origin "${BASE_REF#origin/}" >&2 || echo "warning: git fetch origin ${BASE_REF#origin/} failed" >&2
    if git rev-parse --verify --quiet "refs/remotes/$BASE_REF^{commit}" >/dev/null; then
      BASE_ARGS=(--base "$BASE_REF")
    fi
  fi

  # gdn wt switch はworktreeの絶対パスのみをstdoutに出力する
  # /bin/bash 3.2 では set -u 下で空配列の "${arr[@]}" が unbound 扱いになるため +展開で回避する
  WT_ABS_PATH=$(gdn wt switch ${BASE_ARGS[@]+"${BASE_ARGS[@]}"} "$WT_NAME")

  if [ -z "$WT_ABS_PATH" ]; then
    echo "Failed to create worktree: gdn returned no path" >&2
    exit 1
  fi

  # リモート追跡ブランチを起点にすると upstream が origin/main に設定され、
  # push.autoSetupRemote が効かず git push が拒否されるため外す
  if [ "$BRANCH_EXISTED" = false ] && [ ${#BASE_ARGS[@]} -gt 0 ]; then
    git -C "$WT_ABS_PATH" branch --unset-upstream >/dev/null 2>&1 || true
  fi

  echo "$WT_ABS_PATH"
  ;;
WorktreeRemove)
  WT_PATH=$(printf '%s' "$INPUT" | jq -r '.worktree_path')
  # gdn wt delete はブランチ名を受け取るため、パスからブランチ名を逆引きする
  WT_BRANCH=$(git -C "$WT_PATH" rev-parse --abbrev-ref HEAD 2>/dev/null) || true
  if [ -n "$WT_BRANCH" ] && [ "$WT_BRANCH" != "HEAD" ]; then
    gdn wt delete "$WT_BRANCH" || true
  else
    # detached HEAD の場合は git worktree remove で直接削除
    git -C "$(dirname "$WT_PATH")" worktree remove --force "$WT_PATH" || true
  fi
  ;;
esac
