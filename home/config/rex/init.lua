-- Rex の設定。変更後は `rex config reload` で反映する。
-- 外観・フォント・Quick Terminal は init.lua に書けず（rex.set は resume ルール専用）、アプリの Settings で設定する。
-- Rex の既定と同じ割り当て（cmd+t, cmd+d, cmd+w, cmd+[ など）は書かない。

local TERMINAL = "com.superlogical.terminal"
local SHELL = TERMINAL .. ".shell"

-- ================================
-- ヘルパー
-- ================================

--- API 呼び出しの失敗をアクションの失敗として表示させる。
local function check(result, err)
  if err ~= nil then error(err, 0) end
  return result
end

--- ペインの作業ディレクトリを返す。
-- pwd メソッドはシェルが OSC 7 を送らないと空になるため、前面プロセスの cwd を使う。
local function pane_cwd(block_id)
  if block_id == nil then return os.getenv("HOME") end
  local process = rex.block.call(TERMINAL, "process", { block_id = block_id })
  local foreground = process and process.foreground
  return foreground and foreground.cwd or os.getenv("HOME")
end

--- コマンドを浮動ペインで開く。コマンドが終わると閉じる。
local function open_popup(ctx, argv)
  local command = { "env" }
  -- 複数の Rex アプリがつながっていても、キーを押したアプリの表示を切り替える
  if ctx.client_id ~= nil then
    table.insert(command, "REX_CLIENT=" .. ctx.client_id)
  end
  table.insert(command, "rex-popup")
  for _, arg in ipairs(argv) do table.insert(command, arg) end

  check(rex.session.new_layer{
    bounds = { 0.1, 0.1, 0.8, 0.8 },
    focus = true,
    layout = rex.layout.block{
      flavor = SHELL,
      options = { command = command, cwd = pane_cwd(ctx.block_id) },
    },
  })
end

--- キーに文字列の送信を割り当てる（Ghostty の keybind = ...=text: 相当）。
local function bind_text(key, data)
  rex.bind(key, function(ctx)
    local _, err = rex.block.call(TERMINAL, "write", { block_id = ctx.block_id, data = data })
    return err == nil
  end)
end

-- ================================
-- アクション
-- ================================

rex.action{
  name = "open_repository",
  title = "Open Repository Session…",
  run = function(ctx) open_popup(ctx, { "fzf-ghq-rex-session" }) end,
}

rex.action{
  name = "open_worktree",
  title = "Open Worktree Session…",
  run = function(ctx) open_popup(ctx, { "gwt-rex-session" }) end,
}

rex.action{
  name = "edit_scrollback",
  title = "Edit Scrollback",
  run = function(ctx)
    if ctx.block_id == nil then error("no focused pane", 0) end
    open_popup(ctx, { "rex-edit-scrollback", ctx.block_id })
  end,
}

rex.action{
  name = "new_session_2pane",
  title = "New 2-Pane Session",
  run = function(ctx)
    -- rex.session には create / list がないため rex.call で呼ぶ
    local shell = rex.layout.block{ flavor = SHELL, options = { cwd = pane_cwd(ctx.block_id) } }
    local created = check(rex.call("session.create", {
      initial_windows = { { layout = rex.layout.horizontal(0.5, shell, shell) } },
    }))
    rex.client.queue("session.select", { session_id = created.session_id })
  end,
}

rex.action{
  name = "goto_session",
  title = "Go to Session by Number",
  args = { index = "integer" },
  run = function(_, args)
    local listed = check(rex.call("session.list"))
    local session = (listed.sessions or {})[args.index]
    if session == nil then return end
    rex.client.queue("session.select", { session_id = session.session_id })
  end,
}

-- ================================
-- キー割り当て
-- ================================

-- セッション（herdr の workspace）
rex.bind("cmd+alt+left", "session.previous")
rex.bind("cmd+alt+right", "session.next")
for i = 1, 9 do
  rex.bind("cmd+shift+[Digit" .. i .. "]", "goto_session", { index = i })
end
rex.bind("ctrl+q", "open_worktree")
rex.bind("ctrl+shift+q", "open_repository")

-- タブ。既定の cmd+shift+w はウインドウを閉じる
rex.bind("cmd+shift+w", "client.tab.close")

-- prefix (ctrl+b)
rex.bind("ctrl+b>ctrl+b", "pane.send_key", { key = "ctrl+b" })
rex.bind("ctrl+b>shift+/", "client.palette.toggle")
rex.bind("ctrl+b>s", "client.settings")
rex.bind("ctrl+b>shift+r", "client.config.reload")
rex.bind("ctrl+b>w", "session.switch")
rex.bind("ctrl+b>g", "pane.go_to")
rex.bind("ctrl+b>shift+n", "new_session_2pane")
rex.bind("ctrl+b>shift+g", "open_worktree")
rex.bind("ctrl+b>shift+w", "session.rename")
rex.bind("ctrl+b>shift+d", "session.close")
rex.bind("ctrl+b>shift+t", "client.tab.rename")
rex.bind("ctrl+b>shift+p", "pane.rename")
rex.bind("ctrl+b>e", "edit_scrollback")
rex.bind("ctrl+b>z", "pane.zoom")
rex.bind("ctrl+b>b", "client.sidebar.toggle")

-- リサイズモード
rex.mode("resize", { exclusive = true })
rex.bind("ctrl+b>r", "client.mode.enter", { name = "resize" })
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/escape", "client.mode.exit")
for direction, keys in pairs({
  left = { "left", "h" },
  down = { "down", "j" },
  up = { "up", "k" },
  right = { "right", "l" },
}) do
  for _, key in ipairs(keys) do
    rex.bind("resize/" .. key, "pane.resize", { direction = direction })
  end
end

-- 文字列の送信
bind_text("shift+enter", "\27\r") -- Claude Code の改行
bind_text("alt+[IntlYen]", "\\") -- JIS 配列の option+¥
-- zshrc の bindkey（単語移動）に合わせる。Rex の既定は別のキーを送る
bind_text("alt+left", "\27[1;3D")
bind_text("alt+right", "\27[1;3C")

-- どのアプリからでも Rex を表示し、前面にあれば隠す。
-- 物理キー名は US 配列のもので、JIS では ctrl+@ にあたる。このアクションは他のアプリが前面でも効く。
rex.bind("ctrl+[BracketLeft]", "client.visibility.toggle")
