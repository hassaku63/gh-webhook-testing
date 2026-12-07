# gh-webhook-testing

[日本語版](README.ja.md)

A demo of a small development loop run by two Claude Code sessions. The developer session opens issues and pull requests. The watcher session receives those events with [`gh webhook forward`](https://docs.github.com/en/webhooks/testing-and-troubleshooting-webhooks/using-the-github-cli-to-forward-webhooks-for-testing), then answers each issue with a triage comment and each pull request with a review.

The recording below shows one run of the demo, with idle time cut. The review in this run had no findings, so the pull request was merged without a second review. The sessions were told to write in Japanese; only the captions above them are in English.

![The developer session on the left opens issue #7 and pull request #8 and merges it. The watcher session on the right triages the issue and reviews the pull request.](demo.en.gif)

## Flow

```mermaid
sequenceDiagram
    participant Dev as Developer session
    participant GH as GitHub
    participant Watch as Watcher session<br/>(github-watch)

    Dev->>GH: Open an issue
    GH->>Watch: issue opened
    Watch->>GH: Label and triage comment (issue-triage)
    Dev->>GH: Read the comment, implement, open a pull request
    GH->>Watch: pr opened
    Watch->>GH: Review comment (pr-review)
    Dev->>GH: Fix the findings and push
    GH->>Watch: pr synchronize (new commits pushed)
    Watch->>GH: Second review comment (pr-review)
    Dev->>GH: Merge
    GH->>Watch: pr closed (merged)
    Note over Watch: Reports the merge to the user
```

In the watcher session, the Monitor tool runs `watch.sh`. Monitor turns each line a command prints into a notification for the session ([Tools reference: Monitor tool](https://code.claude.com/docs/en/tools-reference#monitor-tool)), so each event arrives as one notification. The session then uses issue-triage or pr-review, depending on the event.

## Files

| Path | Purpose |
|---|---|
| `.claude/skills/github-watch/watch.sh` | Receives issue and pull request events with `gh webhook forward` and prints each as one line of JSON |
| `.claude/skills/github-watch/SKILL.md` | Starts `watch.sh` under Monitor and hands each event to issue-triage or pr-review |
| `.claude/skills/issue-triage/SKILL.md` | Labels an issue by type, decides whether work can start, and comments with the result |
| `.claude/skills/pr-review/SKILL.md` | Reviews a pull request's diff against the issue it closes and comments with the result |

Only `github-watch` subscribes to events. GitHub allows one person at a time to forward webhooks for a repository (see the GitHub Docs page above), so separate subscriptions for triage and review would collide.

## Requirements

- `gh` is logged in with admin access to the repository.
- The `cli/gh-webhook` extension is installed (`gh extension install cli/gh-webhook`), and `jq` is available.
- No other `gh webhook forward` is running for the repository.

## Running the demo

1. Open two terminals and start `claude` in this repository in both.
2. In the watcher session, run `/github-watch`. Wait until it reports that the watch has started.
3. In the developer session, ask in turn:
   1. "Open an issue to add ..."
   2. "Read the triage comment on issue #N, implement it on a new branch, and open a pull request."
   3. "Read the review comment on the pull request. Fix any findings and push; if there are none, merge it."

   Each push triggers a new review, so repeat request 3 until the pull request is merged.
4. Watch the notifications in the watcher session and the comments on the issue and the pull request. If an issue or pull request gets no comment, run `/issue-triage N` or `/pr-review N` in the watcher session.
5. When you are done, ask the watcher session to stop watching.

## Limits

- Monitor stops each watch at a deadline of 30 minutes at most ([Tools reference: Monitor tool](https://code.claude.com/docs/en/tools-reference#monitor-tool)). `github-watch` starts it again, but events during the few seconds of the restart are not delivered. To handle a missed event, run `/issue-triage N` or `/pr-review N` by hand.
- Webhook forwarding is meant for testing and development only; GitHub does not support it for production use (see the GitHub Docs page above).
- When both sessions use the same GitHub account, the watcher cannot approve the pull request, which belongs to that account. pr-review writes its decision in the comment body instead.
