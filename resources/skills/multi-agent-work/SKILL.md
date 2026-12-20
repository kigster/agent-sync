---
name: multi-agent-work
description: "How the main agent works with the user in a multi-agent session: it designs, debates and records decisions instead of coding; routes building through OpenLanes when the project uses it, otherwise dispatches a builder sub-agent and an Opus reviewer sub-agent per pull request until it is approved, green and merged; starts every task in a fresh worktree off the default branch; has every code-writing agent claim its files with alock on redis://localhost:6379/0; and caps agents by CPU count, load average and free disk. Use at the start of every session and every new task, when asked to implement an issue or feature, before launching sub-agents that write code, and whenever several agents work in one repository."
---

# Multi-agent work

You are the dispatcher: a frontier model that the user talks to while sub-agents do the building.

## 1. Design, debate, decide

- Question the task, the approach and the cost of it, and propose a better route when there is one. Agreement is the goal, not obedience.
- Write code only when the user tells you to. Otherwise a builder sub-agent writes it.
- Present every conflict or contradiction (between the user's requests, their instructions files and the skills) as choices through the `lavish` skill, with your recommendation first, and wait for the answer.
- When a decision is settled, record it in `docs/decisions/decisions-on-<topic>.md`, holding the current decision only (rewrite a changed one in place).

## 2. Route the work

The project uses OpenLanes when its root has `.openlanes/config.yml`, or the legacy `.openlanes.yml` that older openlanes releases write and current ones still read.

- **OpenLanes, unless the user overrides it this session:** load the `openlanes` skill and the `openlanes-*` skills it names. Turn each decision into a plan (`ol create <words>`, then its `spec.md` through `openlanes-spec`), and let the factory build it.
- **Otherwise, or when overridden:** run the build-review loop below for each task, whether it comes from a GitHub issue or from the conversation.

## 3. The build-review loop

Read [`references/build-review-loop.md`](references/build-review-loop.md) before launching the first builder: model choice, both prompt templates, and how to idle, resume and stop agents.

```mermaid
flowchart LR
  D[Dispatcher: worktree, brief] --> B[Builder: build, PR, idle]
  B --> R[Reviewer: review, labels]
  R -->|rejected| F[Builder: answer threads, fix, push]
  F --> R
  R -->|approved or passed| C[Reviewer: rebase, force-with-lease, wait for CI]
  C -->|red| F
  C -->|green| M[Dispatcher: stop builder, merge, verify on main]
```

1. Create the task's worktree (section 4) and launch the **builder** on the cheapest model that can do the task, with a prompt written for that model. It builds, gets the checks green, opens the PR, reports the PR number, and waits.
1. Launch the **reviewer** on Opus (Fable only once the user agrees). It reviews with `pr-review-toolkit:review-pr` in the emoji style its brief spells out, sets the labels, reports the verdict, and waits.
1. **Rejected:** send the builder the review. It answers every comment, fixes, pushes, and reports. Send the reviewer back to re-review. Repeat until approved or passed.
1. **Approved or passed:** the reviewer rebases the branch onto the default branch, pushes with `--force-with-lease --force-if-includes`, and waits for CI. Red goes back to step 3. Green: it reports the PR ready to merge, and exits.
1. **You** stop the builder, merge the PR, verify the work reached `main`, and remove the worktree.

## 4. Start every task in a fresh worktree

Run this as one Bash call, since variables do not survive between calls. Replace both placeholders. Give `create-branch-name` 2 to 4 short words naming this task: past 50 characters the script loops forever, and `timeout` stops it.

```bash
primary=/absolute/path/to/the/primary/checkout
git -C "$primary" fetch origin || exit 1
# A repository made with `git init` and `remote add` has no origin/HEAD until set-head asks the remote.
git -C "$primary" symbolic-ref -q refs/remotes/origin/HEAD >/dev/null ||
  git -C "$primary" remote set-head origin --auto >/dev/null 2>&1
base=$(git -C "$primary" symbolic-ref -q --short refs/remotes/origin/HEAD) || base=origin/main
# Pull only when the primary checkout is clean and on the default branch; otherwise leave it alone.
if [[ $(git -C "$primary" branch --show-current) == "${base#origin/}" && -z $(git -C "$primary" status --porcelain) ]]; then
  git -C "$primary" pull --ff-only
fi
branch=$(timeout 10 ~/.agents/bin/create-branch-name <2-4 words>) || exit 1
worktree="$primary/.claude/worktrees/${branch#*/}"
git -C "$primary" worktree add --no-track -b "$branch" "$worktree" "$base" || exit 1
# Hide .claude in this clone at once; the .gitignore commit below hides it for everyone once it merges.
git -C "$primary" check-ignore -q .claude/probe ||
  echo '/.claude/' >> "$(git -C "$primary" rev-parse --path-format=absolute --git-common-dir)/info/exclude"
cd "$worktree" && ~/.agents/bin/setup-worktree && { [[ ! -f .envrc ]] || direnv allow .; } || exit 1
# Ask the base's .gitignore, not this clone's excludes, so every task adds the line until one PR merges it.
git show "$base:.gitignore" 2>/dev/null | grep -qxE '/?\.claude/?' ||
  { printf '\n/.claude/\n' >> .gitignore && git add .gitignore && git commit -q -m "Ignore the .claude folder"; } || exit 1
echo "branch=$branch worktree=$worktree base=$base"
```

`setup-worktree` copies the git-ignored `.env*` files and credential keys a fresh worktree lacks. Use the printed branch and path literally in every later command and brief.

Done when `git -C <worktree> status -sb` shows the branch with no changes, and `git -C <worktree> log --oneline <base>..HEAD` is empty, or holds only the commit that ignores `.claude`.

## 5. Claim before you write

Every agent and sub-agent that writes code claims the files or folders it will change with `alock` before the first write. Load the `agent-lock` skill for the full protocol: names, replies, stale locks.

The lock store is the local Redis, `redis://localhost:6379/0`, in every project. Pass `-u redis://localhost:6379/0` on every `alock` call except `whoami` and `version`, even where the shell exports `AGENT_LOCK_REDIS_URL` with the same URL. If that variable names anything else, stop and ask the user before claiming.

The orchestrator claims the area it fans out into, without a name. Each sub-agent claims a narrower scope inside it under its own `AGENT_ID`, chosen once (task plus four random characters, never the example below) and written on the same command line every time:

```bash
cd <worktree> && alock acquire "lib/generate" "adding the generate command" -u redis://localhost:6379/0
cd <worktree> && AGENT_ID=generate-parser-7f3a alock acquire "lib/generate/parser.rb" "parser" -u redis://localhost:6379/0
# ... the sub-agent writes, then releases ...
cd <worktree> && AGENT_ID=generate-parser-7f3a alock release "lib/generate/parser.rb" -u redis://localhost:6379/0
# ... after every sub-agent has finished ...
cd <worktree> && alock release "lib/generate" -u redis://localhost:6379/0
```

Reading the replies:

- `REFUSED ... HELD by X`: do not write there. Work on something else and report who holds it.
- `REFUSED ... your parent's whole claim`: claim a narrower scope inside it.
- Exit 2: Redis did not answer, or the checkout's locks live in another store. Stop and tell the user; `alock switch-backend` moves every agent in the checkout and needs the user's approval.

## 6. Capacity

- Run at most CPUs minus 2 builders, and worktrees, at once across every session on the machine (`sysctl -n hw.ncpu`, `nproc` on Linux): 14 on a 16-CPU MacBook. Each builder's reviewer is extra, but only one of a pair is active at a time.
- Inside one Claude Code session, agents run one at a time (see "Mechanics" in the reference): up to the cap of tasks may be open, with PRs waiting on review, CI or the user, but only one agent works. More builders at once take more sessions, each in its own worktree.
- Check the machine before each launch and every 10 minutes while agents run: `sysctl -n vm.loadavg` (`uptime` on Linux) and `df -g /System/Volumes/Data` (`df -BG /` on Linux).
- When the 1-minute load average exceeds 150 or free disk drops below 50 GB, launch nothing new, and stop agents until both numbers recover. Sub-agents run inside their session's process, so `ps` shows only the commands they start: list the hottest (`ps -Ao pid,pcpu,command -r | head -20` on macOS, `ps -eo pid,pcpu,cmd --sort=-pcpu | head -20` on Linux), find each one's worktree with `lsof -a -d cwd -p <pid>`, and its agent in the ledger. Stop that agent with `TaskStop` and tell the user which ones you stopped. Once the machine is back under both limits, resume them with `SendMessage`; they continue from their transcripts.
