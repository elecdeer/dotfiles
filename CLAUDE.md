# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Overview

This is a [mise dotfiles](https://mise.jdx.dev/dotfiles.html)-managed dotfiles repository that uses a two-tier package management system: mise for CLI tools and runtime environments, and sheldon for zsh plugins. The configuration emphasizes performance optimization and modular architecture.

`home/` 以下の実体ファイルを `~/` 配下へ symlink（テンプレート要のものは `template` モードでレンダリング）配置する。配置マッピングは repo 直下の `mise.toml` の `[dotfiles]` にある。

> [!IMPORTANT]
> symlink は `home/` 以下の実体を指すため、リポジトリは安定したパスに置くこと（移動すると全リンクが壊れる）。

## Common Commands

### Package Management
```bash
# Install all mise-managed tools
mise install

# Add new tool or runtime to mise
# Edit home/config/mise/config.toml (= ~/.config/mise/config.toml), then:
mise install

# Update all tools
mise upgrade

# List installed tools
mise list

# Regenerate sheldon plugin cache (if manual regeneration needed)
sheldon lock --update
```

### Dotfiles Management
`mise dotfiles` はリポジトリ直下（`mise.toml` のある場所）で実行する。
```bash
# Check what would be applied (templates are rendered for comparison)
mise dotfiles status

# Apply dotfiles changes (--force to replace existing non-symlink files)
mise dotfiles apply
```

### Development Setup
```bash
# Full installation (macOS)
xcode-select --install
curl https://mise.run | sh          # install mise
git clone <repo> ~/.dotfiles && cd ~/.dotfiles
mise dotfiles apply                 # place dotfiles (creates ~/.config/mise/config.toml symlink)
mise install                        # install tools
mise run setup-agents-skills        # ~/.agents/skills -> ~/.claude/skills
mise run skills-sync                # [skills] の外部 Claude Code skills を ~/.claude/skills へ symlink
mise run gh-extensions-install      # gh extension（gh-stack 等）をインストール（要 gh auth login）
mise bootstrap macos defaults apply # (macOS) mise.toml の defaults（ウインドウ配置の ⌃⌥⌘ ショートカット等）を適用
mise bootstrap packages apply       # (optional) system packages

# Full installation (Linux)
# Same as above without xcode-select
```

## Architecture

### Template System
- テンプレートは mise の [Tera エンジン](https://mise.jdx.dev/templates.html)。`template` モードのファイルのみ対象。
- `templates/sheldon-plugins.toml.tera` - Plugin configuration。OS 分岐は `{% if os() == "macos" %}`（値は `macos`/`linux`）、リポジトリパス参照は `{{ vars.repo_root }}`（`mise.toml` の `[vars]` で `config_root` から渡す）。
- `home/zshrc` はテンプレート構文を含まない素のファイル。

### Package Management Layers
1. **mise** (`home/config/mise/config.toml`) - CLI tools and runtimes (bat, fd, ripgrep, fzf, gh, Node.js, Deno, Bun 等)
2. **sheldon** (`templates/sheldon-plugins.toml.tera`) - Zsh plugins with deferred loading
3. **mise [skills]** (`home/config/mise/config.toml` の `[skills]`) - 外部 Claude Code skills（GitHub リポジトリのみ対応、experimental）。`mise install` で取得し `mise skills sync -g`（`mise run skills-sync`）で `~/.claude/skills/` へ symlink する。自作 skill は `skills/` 配下に置き、`mise.toml` の `[dotfiles]` で `~/.claude/skills` へ symlink-each 配置する。GitHub リポジトリ以外（gist 等）の外部 skill はライセンスを確認して `skills/` へコピーする。

### Custom Plugins
Located in `hanger/plugins/`（`[dotfiles]` に載せず、テンプレートから `{{ vars.repo_root }}/hanger/plugins/...` として絶対パス参照する）:
- `abbr-fast-syntax-highlighting` - Custom syntax highlighting for abbreviations
- `ohmyzsh-git-fn` - Git function integration
- `on-demand-completion` - Lazy-loaded completion system

### Configuration Structure
- Shell layers: `home/zshenv` → `home/zprofile` → `home/zshrc`
- Git configuration with 1Password SSH signing
- Git abbreviations in `home/config/zsh-abbr/user-abbreviations`
- Rex の設定は `home/config/rex/init.lua`（キー割り当てとアクションのみ。外観・フォント・Quick Terminal は init.lua に書けずアプリの Settings で持つ）。ポップアップから呼ぶスクリプトは `home/local/bin/*rex*` にあり、表示の切り替えにはアプリ側で Remote Control を有効にする必要がある
- Karabiner-Elements の設定は `home/karabiner/`（`~/.config/karabiner` をディレクトリごと symlink。ファイル単位の symlink だと変更検知されないため `home/config` 配下には置かない）
- Performance optimizations: deferred plugin loading, intelligent completion caching

## File Layout Convention
- `home/` 以下の相対パスが `~/` 配下へマップされる（`home/zshrc` → `~/.zshrc`、`home/config/**` → `~/.config/**`）。
- ディレクトリは `symlink-each` で個別 symlink 化し、他ツールが生成するファイルを壊さない。
- 実行権限は symlink 先（リポジトリ内ファイル）の +x がそのまま使われる。
- Configuration は `home/config/` 以下に XDG Base Directory 準拠で整理。
