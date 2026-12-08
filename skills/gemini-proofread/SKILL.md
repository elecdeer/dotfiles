---
name: gemini-proofread
description: Gemini API の無料枠（既定モデル gemini-4-hydrogen）で日本語の文章を添削し、japanese-tech-writing の規範に沿った指摘一覧を得る。Claude は指摘を精査して採否を付けて提示し、ユーザーが採用したものだけをファイルに反映する。「Gemini で添削して」「Gemini にレビューさせて」「Gemini に校正させて」「セカンドオピニオンで文章を見て」と言われたときに使う。
---

# Gemini で文章を添削する

Gemini API を curl で呼び出し、日本語の文章を `japanese-tech-writing` の規範に沿って添削させる。Gemini の指摘はそのまま採用せず、Claude が精査してから提示する。

## 前提

- AI Studio で発行した無料枠の API キーが 1Password に保存されていること。参照先の既定は `op://Personal/proofread-skill/credential` で、環境変数 `GEMINI_PROOFREAD_OP_REF` で変えられる。
- `op`、`curl`、`jq` が使えること。
- `op read` で 1Password の承認を求められることがある。応答待ちで止まって見えても、すぐに失敗と判断しない。

Gemini CLI は使わない。Gemini CLI の Google ログインによる無料枠は廃止され（Antigravity へ移行）、CLI の無料 API キー枠は Flash モデルに限られるため。

## Bundled Scripts

- **proofread.sh** - 規範と行番号付きの対象文章からリクエストを組み立てて Gemini API に送り、指摘一覧（Markdown）を標準出力に出す。

```bash
# ファイルを添削する
<SKILL_DIR>/scripts/proofread.sh path/to/draft.md

# 標準入力から渡す
cat draft.md | <SKILL_DIR>/scripts/proofread.sh

# 重視する観点を足す
<SKILL_DIR>/scripts/proofread.sh --focus "冗長な表現を重点的に" path/to/draft.md

# モデルを変える（環境変数 GEMINI_PROOFREAD_MODEL でも指定できる）
<SKILL_DIR>/scripts/proofread.sh --model gemini-3.5-flash path/to/draft.md

# API を呼ばずにリクエスト JSON だけ確認する
<SKILL_DIR>/scripts/proofread.sh --dry-run path/to/draft.md
```

混雑（503）やレート制限（429）のときは、間隔を空けて最大 3 回まで再試行する。それでも失敗したら `gemini-3.5-flash`（環境変数 `GEMINI_PROOFREAD_FALLBACK_MODEL` で変更可、空文字で無効）に切り替えて呼び直し、切り替えたことを stderr に出す。切り替えが起きたら、どのモデルの指摘かをユーザーに伝える。

再試行の待ち時間を含めると数分かかることがあるので、Bash の timeout は 600000 ms にする。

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

- 1Password から API キーを読めない: 参照先が違うか、1Password がロックされている。エラー文を示してユーザーに確認する。
- 切り替え先でも 503 / 429 で失敗した: 無料枠の上限か混雑。時間を置くか、`--model` で別のモデルを試すかをユーザーに尋ねる。
- モデルが見つからない（404）、無料枠で使えない: エラー文を示し、別のモデルを使うかをユーザーに尋ねる。
- 本文がない（`finishReason` が `SAFETY` など）: 理由を示してユーザーに判断を仰ぐ。
