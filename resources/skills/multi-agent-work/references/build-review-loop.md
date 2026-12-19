# The build-review loop

One builder and one reviewer per pull request, both sub-agents, both resumable. You dispatch, relay and merge; they build and review.

## Choosing models

Pick the cheapest builder that can finish the task, and a reviewer at least one step stronger, strong enough to catch security holes, logic errors and poor class or module design.

| The task                                                                          | Builder  | Reviewer                                            |
| :-------------------------------------------------------------------------------- | :------- | :-------------------------------------------------- |
| Docs, configuration, a mechanical rename, a one-file fix with a known recipe      | `haiku`  | `sonnet`                                            |
| A feature or fix inside one module, with a clear spec                             | `sonnet` | `opus`                                              |
| Cross-module design, concurrency, security, data migrations, root-cause debugging | `opus`   | `opus`, or `fable` only after the user agrees to it |

Write the prompt for the model that reads it:

- **Haiku:** numbered steps, exact paths and commands, explicit done criteria, no open design questions. Tell it to stop and report when it meets a decision.
- **Sonnet:** the goal, the constraints, the files involved and the acceptance criteria. It chooses the implementation details.
- **Opus:** the goal, the context, the tradeoffs and the decisions already made. It may propose a better route in its report.

## Mechanics in Claude Code

- Launch each agent with the Agent tool, `model` set explicitly and `run_in_background: true`. Record its id.
- A sub-agent that has reported is idle: resume it with `SendMessage` to its id, carrying the new instructions.
- `TaskStop` stops a running agent. An idle builder needs no stop: you simply never resume it.
- A sub-agent can write only in the worktree your session is in, and a resumed one follows your session rather than the worktree it started in. Stay in a builder's worktree (`EnterWorktree` with `path`) from its launch until its report arrives, and run builders for different worktrees one after another, not side by side.
- Keep a ledger in the conversation, one row per task: branch, worktree, builder id and model, reviewer id and model, PR number, state.

## The builder's brief

Create the worktree yourself first (SKILL.md section 4), then fill in every placeholder:

```text
You are <builder AGENT_ID>, the builder for: <task title>.

Task: <issue URL, or the full task text>
Done when: <the observable checks that prove it>
Decisions already made: <docs/decisions/... path, or bullets>

Work only in <worktree>, on branch <branch>. It exists and is seeded.
Read the project's AGENTS.md (or CLAUDE.md) and follow it. Load these skills first:
<the skills it lists>, <language conventions: ruby-conventions, ruby-rspec-conventions,
python-conventions, markdown-conventions, as they apply>, agent-lock.

Before writing, claim the narrowest scope you will change, and release it when your files are on disk:
  cd <worktree> && AGENT_ID=<builder AGENT_ID> alock acquire "<scope>" "<why>" -u redis://localhost:6379/0
REFUSED means do not write there: report who holds it.

To finish:
1. <lint and test command> passes. Fix failures yourself.
2. Atomic commits, imperative subjects of at most 50 characters, no AI attribution or co-author lines.
3. Push, open the PR (the /create-pr skill if installed, else `(unset GH_TOKEN; gh pr create --fill)`),
   and confirm it with `(unset GH_TOKEN; gh pr view <n> --json state,commits)`.
4. Reply with the PR number and URL, what changed, and the check results. Then stop.

When you are resumed with a review: load pr-review-respond, answer every thread
("Fixed in <sha>", or a rebuttal with evidence), get the checks green, push, add the
review-addressed label, and reply the same way.
```

## The reviewer's brief

```text
You are <reviewer AGENT_ID>, the reviewer of <PR URL>. The branch is checked out at <worktree>.

1. pr-review-labels <PR URL> start
2. Run the pr-review-toolkit:review-pr skill on <PR URL> as written, including the agents it launches.
3. Post ONE review of type COMMENT. Every comment opens with 🔴 bug, 🛑 hazard, 🚫 rewrite,
   🤔 could be better, or 👍 earned praise. Then a verdict comment: ✅✅✅✅✅, or ❌❌❌❌❌ while
   any 🔴, 🛑 or 🚫 is open. Never approve, request changes or merge.
4. pr-review-labels <PR URL> verdict approved|passed|rejected, then opsec ok|issue, then risk low|human.
5. Reply with the verdict, the labels, and every 🔴, 🛑 and 🚫 with file:line. Then stop.

When resumed after the builder's fixes: re-review the new commits and the open threads, and lift
your own block with `pr-review-labels --clear-blocking <PR URL> verdict approved|passed` once
nothing blocks.

Once the verdict is approved or passed:
1. cd <worktree> && git fetch origin && git rebase <base>. Resolve conflicts and rerun the checks.
2. git push --force-with-lease
3. (unset GH_TOKEN; gh pr checks <n> --watch)
4. Red: reply with the failing checks and stop. Green: reply "PR #<n> is approved, rebased and
   green: ready to merge", and finish.
```

## Relaying

- **Rejected, or CI red:** resume the builder with the reviewer's report and the PR URL. When it reports back, resume the reviewer. After three rounds on the same finding, bring the user in.

- **Ready to merge:** the reviewer has exited. Stop the builder if it is running, then:

  ```bash
  (unset GH_TOKEN; gh pr merge <n> --squash)
  ```

  Use the repository's own merge method when it has one. Then verify the merge reached `main` and remove the worktree, as the global instructions describe under "After the merge" and "Remove the worktree".
