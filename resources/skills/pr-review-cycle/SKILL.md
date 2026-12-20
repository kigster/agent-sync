---
name: pr-review-cycle
description: "How an implementer and a reviewer take one pull request from opened to merged: each role's steps in order, the emoji review, and which labels each role sets or removes. Use when asked to review a PR, to respond to, address or handle review comments or PR feedback (from humans or bots such as Copilot and CodeRabbit), when acting as a pull request's reviewer or implementer, when setting, lifting or reading review labels (review-rejected, review-addressed, review-approved), when rebasing and merging an approved PR, or when your pull requests are being reviewed while you work."
---

# The pull request review cycle

One pull request, two roles, each its own agent:

- **Implementer**: builds the change, opens the PR, answers every review thread and fixes what the review proves wrong. It merges nothing and leaves every label the reviewer set.
- **Reviewer**: reviews, posts the emoji review and the verdict, sets the verdict, opsec and risk labels, and once nothing blocks, rebases, waits for green CI, merges and verifies the merge.

A **dispatcher** (the session that launched both, or the user) relays between them: findings go back to the same implementer, and the same reviewer re-reviews. Which agents to launch, on which models and in which worktrees, is the `multi-agent-work` skill.

Find your role and read its reference before your first step:

- **Implementer**, or anyone answering review comments on their own pull requests: [`references/implementer.md`](references/implementer.md)
- **Reviewer**: [`references/reviewer.md`](references/reviewer.md)

## The cycle

```mermaid
flowchart LR
  I[Implementer: build, push, open PR] --> R[Reviewer: start, emoji review, labels]
  R -->|rejected| F[Implementer: answer every thread, fix, push, review-addressed]
  F --> R
  R -->|approved or passed| M[Reviewer: rebase, push with lease, green CI, merge, verify]
  M -->|red CI| F
```

1. **Implementer** opens the PR, reports its URL and waits.
1. **Reviewer** marks the review started, posts one review and a verdict comment, sets the labels, reports and waits.
1. **Rejected:** the dispatcher sends the review to the same implementer. It answers every thread, fixes, pushes, adds `review-addressed` and reports. The dispatcher resumes the same reviewer, which re-reviews and lifts its own block once nothing blocks. After three rounds on one finding, the human decides.
1. **Approved or passed:** the reviewer rebases onto the default branch, pushes with a lease, waits for CI, merges, verifies the merge and reports. Red CI goes back to step 3. A PR labelled `human-should-merge-this` stops before the merge: the reviewer reports it ready for the human.

Done when the reviewer reports the merge verified on the default branch, or the PR ready for a human to merge.

## Emoji review

Every review comment, and every line of the review summary, opens with its emoji.

| Emoji | Meaning                                                                           | Blocks merge |
| ----- | --------------------------------------------------------------------------------- | ------------ |
| 🔴    | Bug: wrong behaviour, a crash, red CI, a failing or missing test for changed code | yes          |
| 🛑    | Hazard: a security hole, data loss, an unrequested breaking change                | yes          |
| 🚫    | Wrong approach: needs a rewrite                                                   | yes          |
| 🤔    | Could be better: naming, a simpler way, an edge case that is not a bug            | no           |
| 👍    | Genuinely good code, earned rather than added for balance                         | no           |

The verdict comment is `✅✅✅✅✅` when nothing blocks, or `❌❌❌❌❌` while any 🔴, 🛑 or 🚫 is open, then one line of why and the blocking items.

## Labels

The reviewer sets its labels with `~/.agents/bin/pr-review-labels` (`--help` for usage). Each call creates a missing label with its colour, removes the other labels of its group, and refuses with exit 3 to remove a blocking label unless `--clear-blocking` says the reviewer who set it is lifting it. The implementer sets its two labels with `gh`.

| Label                     | Colour    | Meaning                                                             | Set by                       | Removed by                                                                      |
| ------------------------- | --------- | ------------------------------------------------------------------- | ---------------------------- | ------------------------------------------------------------------------------- |
| `review-in-progress`      | `#FFBE20` | Review started, no verdict yet                                      | Reviewer: `start`            | The reviewer's verdict call                                                     |
| `review-approved`         | `#0e8a16` | Nothing blocks, CI green; follows SOLID, fully tested, well written | Reviewer: `verdict approved` | The reviewer's next `start` or verdict                                          |
| `review-passed`           | `#E8E890` | Nothing blocks, CI green, has 🤔 points                             | Reviewer: `verdict passed`   | The reviewer's next `start` or verdict                                          |
| `review-rejected`         | `#b60205` | A 🔴, 🛑 or 🚫 is open                                              | Reviewer: `verdict rejected` | Only the reviewer who set it: `--clear-blocking <url> verdict approved\|passed` |
| `review-opsec-ok`         | `#0e8a16` | No exploitable hole, no leaked secret                               | Reviewer: `opsec ok`         | The reviewer's next opsec call                                                  |
| `review-opsec-issue`      | `#FF9050` | A hole or a secret must be fixed                                    | Reviewer: `opsec issue`      | Only the reviewer who set it: `--clear-blocking <url> opsec ok`                 |
| `low-risk-ai-mergeable`   | `#c2e0c6` | Merging is very unlikely to break production                        | Reviewer: `risk low`         | The reviewer's next risk call                                                   |
| `human-should-merge-this` | `#c2e0c6` | High blast radius: a human merges it                                | Reviewer: `risk human`       | The reviewer's next risk call                                                   |
| `review-addressed`        | `#A2FF02` | Every thread answered, every blocking point fixed and pushed        | Implementer                  | The reviewer, when it starts the re-review                                      |
| `conflicts-resolved`      | `#008B75` | Conflicts with the base were resolved on the branch                 | Whoever resolved them        | Nobody                                                                          |

- `review-rejected`, `review-opsec-issue` and the older `do not merge` block a merge. Risk labels never do.
- Every label belongs to the agent that set it. A tool that replaces a PR's whole label set reads it first and writes back the full set.
