---
name: gemini-proofread
description: Antigravity CLI（agy）の無料プランで Gemini（既定モデル gemini-4-hydrogen-medium）に日本語の文章を添削させ、japanese-tech-writing の規範に沿った指摘一覧を得る。Claude は指摘を精査して採否を付けて提示し、ユーザーが採用したものだけをファイルに反映する。「Gemini で添削して」「Gemini にレビューさせて」「Gemini に校正させて」「セカンドオピニオンで文章を見て」と言われたときに使う。
---

# Gemini で文章を添削する

Antigravity CLI（`agy`）を非対話モードで呼び出し、日本語の文章を `japanese-tech-writing` の規範に沿って Gemini に添削させる。Gemini の指摘はそのまま採用せず、Claude が精査してから提示する。

## 前提

- `agy` コマンド（mise の `agy`）が入っていること。
- この端末で、個人の Google アカウントで `agy` にログイン済みであること。資格情報は端末ごとに OS のキーチェーンに保存され、他の端末には同期されない。文章を外部に送りたくない端末（仕事用 PC など）では `agy` にログインしないことで、この skill を使えなくしている。

Gemini CLI と Gemini API の無料 API キーは使わない。Gemini CLI の Google ログインによる無料枠は廃止され（Antigravity へ移行）、Gemini API の無料枠は混雑で 503 になりやすいため。

## Bundled Scripts

- **proofread.sh** - 規範と行番号付きの対象文章からプロンプトを組み立てて `agy -p` に渡し、指摘一覧（Markdown）を標準出力に出す。`agy` のツールはすべて deny にし、空の一時ディレクトリで実行する。

```bash
# ファイルを添削する
<SKILL_DIR>/scripts/proofread.sh path/to/draft.md

# 標準入力から渡す
cat draft.md | <SKILL_DIR>/scripts/proofread.sh

# 重視する観点を足す
<SKILL_DIR>/scripts/proofread.sh --focus "冗長な表現を重点的に" path/to/draft.md

# モデルを変える（環境変数 GEMINI_PROOFREAD_MODEL でも指定できる。一覧は agy models）
<SKILL_DIR>/scripts/proofread.sh --model gemini-4-hydrogen-high path/to/draft.md

# Gemini に送らずにプロンプトだけ確認する
<SKILL_DIR>/scripts/proofread.sh --dry-run path/to/draft.md
```

応答には数十秒かかる。未ログインの端末では認証待ちで最大 60 秒ほど止まるので、Bash の timeout は 300000 ms にする。

## Workflow

1. **対象を決める**: ユーザーが指定したファイル、または会話中の文章を対象にする。会話中の文章は標準入力で渡す。長い原稿は章や節ごとに分けて渡す。
2. **Gemini に添削させる**: `proofread.sh` を実行する。ユーザーが観点を指定したら `--focus` に渡す。
3. **指摘を精査する**: 各指摘について、Claude 自身が原文と `japanese-tech-writing` の規範を照らして判定する。
   - **採用**: 規範に照らして妥当で、修正案も意味を変えていない。
   - **修正して採用**: 指摘は妥当だが修正案に問題がある（意味が変わる、別の規範に反するなど）。Claude の修正案を添える。
   - **不採用**: 誤読、規範の拡大解釈、好みの問題、引用が原文と一致しないもの。理由を一言添える。
4. **提示する**: 指摘ごとに行番号・原文・問題・修正案・判定を並べる。不採用はまとめて末尾に置く。
5. **反映する**: ユーザーが採用を決めた指摘だけを Edit でファイルに反映する。ユーザーの確認なしに反映しない。

## エラー時

- 「この端末では agy にログインしていないため、gemini-proofread は使えません」（exit 3）: 文章を外部に送らない端末である可能性が高い。Claude はログイン URL を開いたり、ログインを勧めたりしてはならない。この端末では Gemini での添削を使えないことだけを伝え、必要なら Claude 自身が `japanese-tech-writing` に沿って添削するかを尋ねる。
- クォータ超過: 無料プランの割り当ては週単位。残量は `agy usage` で確認できる。時間を置くかをユーザーに尋ねる。
- モデルが見つからない: `agy models` で使えるモデルを確認し、別のモデルを使うかをユーザーに尋ねる。
