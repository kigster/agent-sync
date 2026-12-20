# Decisions on the pr-review-cycle skill

The `pr-review-cycle` skill (`resources/skills/pr-review-cycle/`) is the single source for how an implementer and a reviewer work one pull request: each role's steps, their order, the emoji review, and which labels each role sets or removes. The owner settled the cycle on 2026-12-20; the reply rules date from 2026-10-05.

## Scope and layout

- A plain skill, invoked as `/pr-review-cycle`. It has no alias under its former name, `pr-review-respond`.
- `SKILL.md` holds what both roles share: the cycle, the emoji table and the label table. Each role's steps live in `references/implementer.md` and `references/reviewer.md`.
- The `multi-agent-work` skill keeps dispatch: models, caps, worktrees, locks, who launches whom and how to relay. Its briefs point at the role references instead of repeating them.
- A local plugin (`/pr-review:respond`) was rejected: this repo has no plugin build path.

## Roles

- The implementer builds in its own worktree, claims files with `alock`, fixes spec-first, opens the PR, and answers every review thread. It never merges and never removes a reviewer's label.
- The reviewer posts one review of type `COMMENT` in the emoji style and a verdict comment (`✅✅✅✅✅` or `❌❌❌❌❌` with the blocking items), and sets the verdict, opsec and risk labels through `pr-review-labels`.
- A verdict may be posted while checks are pending; the merge waits for green, and a check that turns red goes back to the implementer.
- Who merges: a Claude Code reviewer the dispatcher spawned goes on from `approved` or `passed` in the same run. For any other reviewer (Codex, Copilot, CodeRabbit, another tool), the dispatcher merges. The implementer never merges.
- The merger rebases onto the default branch, pushes only the PR branch with `--force-with-lease=<branch>:<sha>` against the tip it fetched (a rejected lease: fetch, `reset --keep` to the new tip, start over), waits for green CI, merges, and verifies that every file the branch changed reached the default branch as the branch had it.
- `human-should-merge-this` marks applications running in production and risky Ruby gem PRs: deploys, migrations, public gem API or release changes, security, stored data. The merger judges the risk: clearly contained (small, tested, revertible), it merges and says why in its report; otherwise it stops at green and the dispatcher asks the owner whether to merge.
- The dispatcher dispatches and relays, merges for a reviewer that is not a Claude Code sub-agent, routes findings back to the same implementer, resumes the same reviewer, and removes the worktree once the merge is verified. After three rounds on one finding, the human decides.

## Labels

- The reviewer owns every `pr-review-labels` label. Only the reviewer who set `review-rejected` or `review-opsec-issue` lifts it, with `--clear-blocking`.
- The implementer adds `review-addressed` (`#A2FF02`) once every thread is answered and every fix pushed, whatever the verdict, and `conflicts-resolved` (`#008B75`) after resolving conflicts, creating either when missing.
- The reviewer takes `review-addressed` off when it starts a re-review, so the label always describes the latest round.

## Which pull requests the implementer answers

- Open pull requests in the current repository authored by the current `gh` user (`gh pr list --author @me`). Agents push as that user, so this covers agent PRs and hand-made ones alike.
- Rejected: filtering by the `kig/` branch prefix (misses `openlanes run` worktree branches); every open PR (would push to other people's branches).
- `pr-reviews pending <n>` reports a merged or closed PR as `merged` or `closed`. The agent answers nothing there and pushes nothing: a merged branch accepts pushes in silence. Round 2 of the first evals found #229 merged mid-run and still reported as live.

## Waiting for reviews

- Poll every 60 seconds. A first review, a reviewer's reply to a rebuttal, or a fresh review after a push is new activity, and each resets a 5-minute idle clock. The agent stops after 5 quiet minutes, or 30 minutes in total.
- A sub-agent in the cycle skips the wait: the dispatcher resumes it when the reviewer reports.

## Where fixes are made

- In a worktree at `<primary>/.worktrees/<branch without its first prefix>`, made with `~/.agents/bin/create-worktree` (`--branch <branch> --base origin/<branch>` for an existing PR branch). When a local branch of that name already exists, `git worktree add` and `setup-worktree` make the same worktree.
- A worktree that already has the PR's branch is reused after an `alock` claim; a refused claim means the agent skips that PR and reports it.
- Rejected: a throwaway worktree per PR (fails when another worktree holds the branch); the current checkout (collides with concurrent agents).

## Replies

- Fixed: "Fixed in `<sha>`" plus one line on what changed, then resolve the thread.
- Rebutted: the evidence (a spec, test or measurement), the code unchanged, and the thread left open for the reviewer or the human.
- A question needing no code change: answered, left open.
- Review summaries and conversation comments: one PR-level reply quoting each point with its verdict.
- A review body or comment matching `/Review limit reached/`, `/Review skipped/` or `/insufficient remaining quota/` (Copilot) is a bot notice, not a review: it needs no answer and does not mark a PR reviewed. CodeRabbit's walkthrough is a review. The filter is `notice` in `scripts/pr-reviews`.

## Evidence

- Fixes are proven by the project's tests and linters only. A worktree seeded by `setup-worktree` carries the developer's real `.env`, so a reset, migrate, seed, import or drop recipe hits real local data. In the first eval round, a run without the skill tested PR #226's production guard with `just db-reset` and dropped schema `atlas` in the local `atlas_development`.
- A verdict that turns on runtime behaviour (evaluated, called, reachable, untrusted) cites the line that does it, or the search that found none, and the fix is sized to it. In round 1 on #227, the run with the skill guarded table `domain` bounds that `taxreturn/src` never evaluates.
