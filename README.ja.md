# gh-webhook-testing

[English](README.md)

2 つの Claude Code セッションで、簡易的な開発フローを回すデモです。開発セッションが issue と PR を作り、監視セッションが [`gh webhook forward`](https://docs.github.com/ja/enterprise-cloud@latest/webhooks/testing-and-troubleshooting-webhooks/using-the-github-cli-to-forward-webhooks-for-testing) でそのイベントを受け取って、issue のトリアージと PR のレビューを返します。

次の動画は、デモを 1 回実行した様子です。待ち時間は省いています。この回はレビューの指摘が 0 件だったので、次の「流れ」にある再レビューは起きず、開発セッションがそのまま PR をマージしています。

![左の開発セッションが issue #7 と PR #8 を作ってマージし、右の監視セッションが issue をトリアージして PR をレビューする様子](demo.gif)

## 流れ

```mermaid
sequenceDiagram
    participant Dev as 開発セッション
    participant GH as GitHub
    participant Watch as 監視セッション<br/>（github-watch）

    Dev->>GH: issue を作る
    GH->>Watch: issue opened
    Watch->>GH: ラベルとトリアージのコメント（issue-triage）
    Dev->>GH: コメントを読んで実装し、PR を作る
    GH->>Watch: pr opened
    Watch->>GH: レビューのコメント（pr-review）
    Dev->>GH: 指摘を直して push する
    GH->>Watch: pr synchronize（コミットの追加）
    Watch->>GH: 再レビューのコメント（pr-review）
    Dev->>GH: マージする
    GH->>Watch: pr closed (merged)
    Note over Watch: マージされたことをユーザーに伝える
```

監視セッションでは、Monitor ツールが `watch.sh` を実行します。Monitor はコマンドの出力を 1 行ずつセッションに通知するので（[ツールリファレンス: Monitor ツール](https://code.claude.com/docs/ja/tools-reference#monitor-tool)）、イベント 1 件が通知 1 件になります。通知を受けたセッションは、イベントの種類に応じて issue-triage か pr-review を使います。

## ファイル

| パス | 内容 |
|---|---|
| `.claude/skills/github-watch/watch.sh` | `gh webhook forward` で issue と PR のイベントを受け取り、1 件 1 行の JSON にして出力する |
| `.claude/skills/github-watch/SKILL.md` | Monitor で `watch.sh` を起動し、届いたイベントを issue-triage か pr-review に回す |
| `.claude/skills/issue-triage/SKILL.md` | issue に種別のラベルを付け、着手できるかを判定してコメントする |
| `.claude/skills/pr-review/SKILL.md` | PR の差分を、関連する issue の要件と照らしてレビューし、コメントする |

イベントを受け取る処理は、`github-watch` の 1 か所にまとめています。1 つのリポジトリで `gh webhook forward` を使えるのは一度に 1 人だけなので（上記の GitHub Docs）、トリアージとレビューがそれぞれイベントを購読すると衝突するためです。

## 前提

- `gh` にログインしていて、対象リポジトリの管理者権限があること
- `gh extension install cli/gh-webhook` を実行済みで、`jq` があること
- 対象リポジトリで、ほかに `gh webhook forward` が動いていないこと

## デモの手順

1. ターミナルを 2 つ開き、どちらもこのリポジトリで `claude` を起動する。
2. 監視セッションで `/github-watch` を実行する。`Forwarding Webhook events from GitHub...` が届き、監視を始めたと報告されるまで待つ。
3. 開発セッションで、次のように頼む。
   1. 「〜を追加する issue を作って」
   2. 「issue #N のトリアージのコメントを読んで、ブランチを作って実装し、PR を作って」
   3. 「PR のレビューのコメントを読んで、指摘があれば直して push して。なければマージして」

   push するたびに再レビューされるので、PR がマージされるまで 3 の依頼を繰り返す。
4. 監視セッションに届く通知と、issue と PR に付くコメントを見る。コメントが付かない issue や PR があれば、監視セッションで `/issue-triage N` か `/pr-review N` を実行する。
5. 終わったら、監視セッションで「監視を止めて」と頼む。

## 制約

- 監視は Monitor の期限で、最長 30 分で止まります（[ツールリファレンス: Monitor ツール](https://code.claude.com/docs/ja/tools-reference#monitor-tool)）。続けるときは `github-watch` が起動し直しますが、その数秒の間のイベントは届きません。届かなかったイベントは、`/issue-triage N` か `/pr-review N` を手で実行して処理します。
- webhook の転送は、テストと開発のための機能です。運用環境での利用はサポートされていません（上記の GitHub Docs）。
- 2 つのセッションが同じ GitHub アカウントを使う場合、自分の PR は承認できません。pr-review は、判定をコメントの本文に書きます。
