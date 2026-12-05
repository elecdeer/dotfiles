# dotfiles

[mise](https://mise.jdx.dev/) の [dotfiles 機能](https://mise.jdx.dev/dotfiles.html) で管理する dotfiles 設定。

- `home/` 以下の実体ファイルを `~/` 配下へ **symlink** で配置する（テンプレートが必要なものだけ `template` モード）。
- 配置マッピングとブートストラップ設定はリポジトリ直下の `mise.toml`（`[dotfiles]` / `[bootstrap.packages]`）に定義。
- CLI ツール・ランタイムの一覧は `home/config/mise/config.toml`（= `~/.config/mise/config.toml`）の `[tools]`。

> [!NOTE]
> symlink は `home/` 以下の実体を指すため、**リポジトリを安定したパスへ置くこと**（移動すると全リンクが壊れる）。

## インストール

```zsh
# 1. (macOS) Xcode Command Line Tools
xcode-select --install

# 2. mise を導入（https://mise.jdx.dev/getting-started.html）
curl https://mise.run | sh

# 3. リポジトリを取得（安定パス。gdn 標準構造 ~/dev/github.com/elecdeer/dotfiles へ）
gdn repo clone elecdeer/dotfiles          # gdn 未導入なら git clone <url> <安定パス>
cd "$(gdn repo root)/github.com/elecdeer/dotfiles"

# 4. dotfiles を配置（~/.config/mise/config.toml の symlink もここで作られる）
#    既存の実ファイルを置き換える場合は --force を付ける
mise dotfiles apply

# 5. CLI ツール・ランタイムを導入（tools 設定が配置された後に実行）
mise install

# 6. ~/.agents/skills -> ~/.claude/skills の symlink を作成
mise run setup-agents-skills

# 7. [skills] で宣言した Claude Code skills を ~/.claude/skills へ symlink（自作 skill は手順 4 で配置済み）
mise run skills-sync

# 8. （macOS）ウインドウ配置に ⌃⌥⌘ 系ショートカットを割り当て（Karabiner で英数ホールド + F 全体 / ←→ 左右半分 / ↑↓ 上下のディスプレイへ移動 / C 中央 / R 前のサイズ）
mise bootstrap macos defaults apply   # mise.toml の [[bootstrap.macos.defaults_entries]]

# 9. （必要時）system パッケージを導入
mise bootstrap packages apply
```

## 使用方法

### dotfiles 管理

`mise dotfiles` はリポジトリ直下（`mise.toml` のある場所）で実行する。

```bash
# 差分の確認（テンプレートはレンダリングされて比較される）
mise dotfiles status

# 配置の適用（既存の実ファイルを置き換える場合は --force）
mise dotfiles apply
```

- 新しいファイルを管理下に置くときは `home/` 以下に実体を追加し、`mise.toml` の `[dotfiles]` にマッピングを追記する。
- `~/.config/sheldon/plugins.toml` はテンプレート（`templates/sheldon-plugins.toml.tera`）。OS 分岐は `os()`、リポジトリパス参照は `{{ vars.repo_root }}` を使う。

### remote の変更を取り込む

```bash
# 1. 最新化（home/ 以下の既存ファイルは symlink なので、これだけで反映される）
git pull

# 2. [dotfiles] へのファイル追加やテンプレートの変更があった場合
mise dotfiles apply

# 3. home/config/mise/config.toml のツールが変わった場合
mise install

# 4. 外部 skill を最新化する場合、または [skills] を変えた場合
mise run skills-update
```

- zsh プラグインの変更は、新しいシェルを開くと `sheldon source` が lock を更新して反映する（手動なら `sheldon lock --update`）。

### パッケージ管理

#### mise（CLI ツール・ランタイム）

```bash
# 全ツールのインストール
mise install

# 新しいツールやランタイムの追加（~/.config/mise/config.toml に追記される）
mise use -g <tool-name>

# インストール済みツール一覧
mise list
```

##### ツールのアップデート手順

```bash
# 1. 全ツールを最新バージョンにアップデート
mise upgrade

# 2. 更新された設定は home/config/mise/config.toml の symlink 経由でリポジトリに反映済み
# 3. 変更をコミット
git commit
```

#### mise bootstrap packages（system パッケージ）

system ライブラリ等が必要な場合は `mise.toml` の `[bootstrap.packages]` に
`"brew:xxx"` / `"apt:xxx"` 形式で追記し、`mise bootstrap packages apply` で導入する。

## Claude Code skills について

外部 skill と自作 skill を別の仕組みで `~/.claude/skills/` へ symlink する。

- 外部 skill: `home/config/mise/config.toml` の `[skills]`（mise の declared skills。experimental）で宣言する。
  `mise install` で取得し、`mise skills sync -g` で取得先を指す symlink を張る。
- 自作 skill: リポジトリの `skills/<name>/` を `mise.toml` の `[dotfiles]` で symlink-each 配置する。
  編集は push せずにそのまま反映される。
- mise は自分の張った symlink 以外に触れないため、両者は同じディレクトリに共存できる。

### skills の更新

```zsh
mise run skills-update   # [skills] の ref の最新 commit を取得し ~/.claude/skills へ再 link
```

### 新しい外部 skill を追加する

`home/config/mise/config.toml` に `[skills.<name>]` を追記し、`mise run skills-sync` を実行する。
`path` は省略すると `skills/<name>`、`ref` は省略するとデフォルトブランチになる。

```toml
[skills.web-design-guidelines]
source = "github:vercel-labs/agent-skills"
```

gist など GitHub リポジトリ以外の skill は `[skills]` で扱えないため、ライセンスを確認した上で `skills/` へコピーする
（`skills/japanese-tech-writing` は Unlicense の gist から取り込んだもの）。

### 自作 skill を追加する

`skills/<name>/SKILL.md` を作成し、`mise dotfiles apply` を実行する。
