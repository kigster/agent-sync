---
name: multi-agent-work
description: "How every new piece of work starts and how agents share a repository: pull main in the primary checkout, branch with create-branch-name into a new worktree, and have every agent that writes code claim its files with alock on the local Redis. Use at the start of any new feature, fix or task, before launching sub-agents that write code, and whenever several agents work in one repository."
---

# Multi-agent work

Two rules, for every project: new work starts in its own worktree off a fresh `main`, and nothing writes a file it has not claimed.

## 1. Start new work in a fresh worktree

1. Update `main` in the primary checkout, the repository folder itself, not a worktree:

   ```bash
   git -C <primary> switch main && git -C <primary> pull --ff-only
   ```

   If the primary checkout is on another branch or has uncommitted changes, leave it as it is: run `git -C <primary> fetch origin` and use `origin/main` as the base in step 3.

1. Name the branch from a few words about the work. The script prints the name on STDOUT:

   ```bash
   branch=$(~/.agents/bin/create-branch-name add new command generate)   # kig/add-new-command-generate
   ```

1. Create the worktree on that branch, inside the primary checkout:

   ```bash
   git -C <primary> worktree add ".claude/worktrees/${branch#*/}" -b "$branch" main
   ```

1. Seed it before running anything there, since a fresh worktree lacks every git-ignored file:

   ```bash
   cd <primary>/.claude/worktrees/${branch#*/} && ~/.agents/bin/setup-worktree && direnv allow .
   ```

Done when `git status` in the worktree shows `$branch`, clean, at the commit `main` points to.

## 2. Claim before you write

Every agent and sub-agent that writes code claims the files or folders it will change with `alock`, before the first write. Load the `agent-lock` skill for the full protocol: names, replies, stale locks.

The lock store is the local Redis, `redis://localhost:6379/0`, in every project:

- If `AGENT_LOCK_REDIS_URL` is set, it names the store already. Pass no flag.
- Otherwise pass `-u redis://localhost:6379/0` on every `alock` call that reads or writes locks: `acquire`, `release`, `release-all`, `check`, `list`, `mine`, `note`, `resume`, `break`.
- If Redis does not answer (`alock` exits 2, or `redis-cli -u redis://localhost:6379/0 ping` prints no `PONG`), stop and tell the human. A lock in a different store guards nothing.

The orchestrator claims the area it fans out into, without a name:

```bash
cd <worktree> && alock acquire "lib/generate" "adding the generate command" -u redis://localhost:6379/0
```

Each sub-agent claims its own narrower scope inside it, under its own name, on the same command line every time:

```bash
cd <worktree> && AGENT_ID=generate-parser-7f3a alock acquire "lib/generate/parser.rb" "parser" -u redis://localhost:6379/0
# ... write ...
cd <worktree> && AGENT_ID=generate-parser-7f3a alock release "lib/generate/parser.rb" -u redis://localhost:6379/0
```

A `REFUSED` reply means do not write there: work on something else and report who holds it.

## Briefing a sub-agent that writes code

Its prompt names:

- its `AGENT_ID`, distinct from every sibling's;
- the worktree path it works in;
- the scope it may claim;
- the `-u redis://localhost:6379/0` flag, unless `AGENT_LOCK_REDIS_URL` is set;
- that it claims before writing and releases when its files are on disk.
