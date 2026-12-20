# agent-sync

[![Ruby](https://github.com/kigster/agent-sync/actions/workflows/main.yml/badge.svg)](https://github.com/kigster/agent-sync/actions/workflows/main.yml) ![Coverage](docs/badges/coverage_badge.svg)

`agent-sync` builds and maintains the agentic environment on a development machine from your personal profile: a private git repository holding one configuration file, your own instructions and context, and any skills and plugins you write yourself. From it, agent-sync installs the coding agents (Claude, Codex, Pi, Grok, Cursor and others), the executables they rely on, and the skills and plugins they load, from any number of git repositories. Clone the profile on every machine you work on and run `install`: each machine gets the same agents, skills, plugins, instructions and context, and anything you added to `~/.agents` by hand stays where it is.

It is for the person who sets up the machine. Coding agents never run it; they read what it installed.

It belongs to a set of three gems:

- **agent-sync** (this one) installs and syncs the agents, skills and plugins.
- **[openlanes](https://github.com/kigster/openlanes)** drives a team of specialist agents over a project's `.plans/` folder, from spec to reviewed pull request. It never merges.
- **[agent-lock](https://github.com/kigster/agent-lock)** gives agents advisory file locks (`alock`), so several can work in one checkout without overwriting each other.

## Latest Release: Backwards Compatibility

> [!WARNING]
>
> <details>
> <summary><h4>Breaking changes between 3.1.0 → 4.0.0</h4></summary>
>
> **Breaking changes between 3.1.0 → 4.0.0**
>
> - Every command reads a personal profile at `${XDG_CONFIG_HOME:-~/.config}/agent-sync/profile` (or `--profile DIR`). Without one, `install` stops before it changes anything and points you at `agent-sync generate`.
> - The old configuration locations (`~/.local/config/openlanes-configuration.yml`, `~/.openlanes-configuration.yml`, `~/.local/share/agent-sync/configuration.yml`) are no longer read. When only one of those exists, `install` stops and prints the steps to move it into a profile. It never moves or edits the old file.
> - `agent-sync config install` is gone; `agent-sync generate` creates a profile instead.
> - The gem no longer ships anybody's personal instructions or context. `~/.agents/AGENTS.md` is the gem's generic text followed by the profile's `config/AGENTS.md`, and `~/.agents/context` comes from the profile's `context/`.
> - An existing `~/.agents/AGENTS.md` from 3.x is reported and left alone. `install --overwrite` saves it aside with a dated name and installs the composed file; from then on `install` keeps it up to date with the profile.
> - The gem's own skills install only when the profile lists a source with `bundled: true`.
> - `install` no longer runs `gem install openlanes agent-lock`, and `--no-gems` is gone. List them under `executables:` in the profile to keep them.
> - `--refetch` fetches each source again into a scratch directory and swaps it in only when the fetch succeeds. It no longer deletes `.sources` first, and it no longer takes over a directory in `skills/` or `plugins/` that agent-sync did not make.
> - `~/.agents/skills`, `plugins` and `context` are updated item by item. An item agent-sync copied and nobody edited follows its source, and `install` deletes it when the profile drops its source or filters the skill out. An item it did not copy, or one edited since, is left alone; `--overwrite` saves it under `~/.agents/.backups/` first, and `refresh` never replaces it. An item already there that is identical to its source is adopted as agent-sync's own, so dropping that source later removes it.
> - A `manifest.json` that is not one agent-sync wrote now stops the run instead of being replaced.
> - Source names must match `[A-Za-z0-9_][A-Za-z0-9._-]*`, and `path:` must be relative, without `.` or `..` parts.
>
> </details>

## Install

```bash
gem install agent-sync          # Ruby 4.0 or newer

agent-sync generate             # create your profile; asks which flow at a terminal
agent-sync config edit          # edit its configuration in $EDITOR; it is validated when you save
agent-sync install --dry-run    # see what it would do
agent-sync install              # do it
```

On another machine, clone your profile instead of generating one:

```bash
git clone git@github.com:you/my-agent-profile ~/.config/agent-sync/profile
agent-sync install
```

`nsync` is the same executable as `agent-sync`.

> [!WARNING]
> `install` runs the installers your configuration lists, often `curl … | sh`. Read the file before you run it. agent-sync never deletes anything it did not copy without saving it first, but the installers may.

## Commands

| Command                             | What it does                                                                                                  |
| :---------------------------------- | :------------------------------------------------------------------------------------------------------------ |
| `agent-sync generate`               | Create a personal profile, a git repository holding the configuration `install` reads                         |
| `agent-sync install`                | Install the agents and executables, assemble skills and plugins, copy into `~/.agents`, link into `~/.claude` |
| `agent-sync refresh`                | Pull every source, update the skills and plugins in `~/.agents`, relink. Runs no installers                   |
| `agent-sync list`                   | Show every source, how it is narrowed, and what it installed                                                  |
| `agent-sync agents [VERB] [NAME…]`  | `list` (default) what is here, `install` what is missing, or `update` with each entry's `update:` line        |
| `agent-sync executables [VERB] […]` | The same, for the `executables:` block                                                                        |
| `agent-sync config edit`            | Open the profile's configuration in `$EDITOR`, then validate it                                               |
| `agent-sync config validate [FILE]` | Check the profile's configuration (or FILE) against the JSON schema and the installer's own checks            |
| `agent-sync examples`               | Print the example configuration                                                                               |
| `agent-sync version`                | Print the version                                                                                             |
| `agent-sync completion bash\|zsh`   | Print a shell completion script                                                                               |

Every command that writes takes `-n` / `--dry-run`, and every command takes `--profile DIR`, `-v` (full backtrace on failure) and `--help`.

For shell completion, add one line to your shell's startup file:

```bash
eval "$(agent-sync completion zsh)"    # ~/.zshrc, after compinit
eval "$(agent-sync completion bash)"   # ~/.bashrc
```

### Generating a profile

```bash
agent-sync generate                       # at a terminal: pick curated, custom or minimal
agent-sync generate --flow curated        # the example configuration as it ships
agent-sync generate --flow custom         # asks about each source and the executables
agent-sync generate --flow minimal        # nothing selected; add what you want later
agent-sync generate --answers answers.yml # answers from a file, or a whole configuration to use as it is
agent-sync generate --directory ~/src/me  # somewhere else; pass --profile ~/src/me to every command after
agent-sync generate -y                    # take each default instead of asking, for a run with no terminal
agent-sync generate -n                    # ask and check everything, write nothing
```

`generate` never writes over anything: it refuses a destination that exists unless it is an empty directory. It creates the directory private to you (mode 0700), runs `git init`, and makes no commit. It copies none of the gem's skills; those install through the profile's `bundled: true` source.

A profile holds:

| Path                        | What it is                                                                        |
| :-------------------------- | :-------------------------------------------------------------------------------- |
| `.nsync.yml`                | The marker that says the directory is a profile                                   |
| `config/configuration.yml`  | What `install` installs; [CONFIGURATION.md](CONFIGURATION.md) documents every key |
| `config/AGENTS.md`          | Your own instructions, appended to the gem's generic ones                         |
| `context/`                  | Files every agent may read, installed at `~/.agents/context`                      |
| `src/skills`, `src/plugins` | Skills and plugin bundles you write yourself, installed with `local:` sources     |

Commit it and push it to a private repository. Machines stay in step by pulling the profile and running `install`; agent-sync keeps no other shared state. `install` warns when `config/configuration.yml` has uncommitted changes, and installs the working copy.

### Agents and executables

```bash
agent-sync agents                     # which agents are here, and how to install the rest
agent-sync agents install claude      # install one that is missing
agent-sync agents install --reinstall # run the installers even for agents already here
agent-sync agents update              # run every agent's update: line
agent-sync executables update bt -n   # what bt's update: line would run
```

### `install` flags

```bash
agent-sync install                  # copy what is new, update what agent-sync copied and nobody edited
agent-sync install --overwrite      # also replace edited copies, saved under ~/.agents/.backups first (AGENTS.md beside itself)
agent-sync install --refetch        # fetch every source again, swapping each in only when its fetch succeeds
agent-sync install --no-sources     # skip assembling; copy what is already assembled
agent-sync install --no-setup       # copy into ~/.agents, but do not link into ~/.claude
agent-sync install --no-executables # run no agent, executable or source installer
```

### Choosing what to install

`--[no-]skills`, `--[no-]plugins` and `--[no-]agents-md` pick the parts of a run:

| Flags                        | Installs                                       |
| :--------------------------- | :--------------------------------------------- |
| none                         | everything                                     |
| `--x`, one or more           | only those parts, and only the steps they need |
| `--no-x`, one or more        | everything except those parts                  |
| `--x` together with `--no-y` | nothing: a usage error, exit 2                 |

```bash
agent-sync install --agents-md          # only ~/.agents/AGENTS.md and its links: no sources or installers
agent-sync install --skills --plugins   # only skills and plugins
agent-sync install --no-skills          # everything but skills
agent-sync install --agents-md -n       # show every link it would make
```

`--no-skills` used to be accepted and ignored; it now leaves skills out.

## Configuration

The configuration is the profile's `config/configuration.yml`, at `${XDG_CONFIG_HOME:-~/.config}/agent-sync/profile` unless `--profile` names another. It has three lists: `agents:` (the coding agents and their install lines), `executables:` (everything else that should be on `PATH`) and `sources:` (where skills and plugins come from: a repository, a command, a framework, the gem's own skills with `bundled: true`, or the profile's `src/` with `local:`). Sources can be narrowed with regular expressions and limited to particular agents.

```yaml
sources:
  - name: ruby-marketplace
    type: skills
    repo: https://github.com/hoblin/claude-ruby-marketplace
    path: plugins
    include_skills: /\A(rspec|activerecord)\z/
    agents: [claude]
```

[CONFIGURATION.md](CONFIGURATION.md) documents every key. [`resources/configuration.example.yml`](resources/configuration.example.yml) is what a curated profile starts with.

## What install does

1. **Installs** every missing entry under `agents:` and `executables:`.
1. **Assembles** every source into `~/.local/share/agent-sync`: clones or pulls it into `.sources/<name>` (or runs its command there), then builds `skills/` and `plugins/`. A `bundled` or `local` source is read in place, from the gem or the profile. A fetch runs in a scratch directory and replaces the previous checkout only once it succeeds.
1. **Copies** that into `~/.agents`, with `AGENTS.md` (the gem's generic text, then the profile's), the profile's context files and helper scripts (`pr-review-labels`, `setup-worktree`, `create-branch-name`, `create-worktree` into `~/.agents/bin`). Every symlink is resolved, so `~/.agents` holds real files and depends on nothing else. Each item goes in on its own: one agent-sync copied and nobody edited since is brought up to date with its source, and so is an `AGENTS.md` still exactly as an earlier `install` wrote it. Anything else, a skill you made by hand or a copy you edited, is left alone and reported; `--overwrite` saves it under `~/.agents/.backups/` and installs the source's copy. An edited `AGENTS.md` is the exception: it is saved beside itself, as `AGENTS.md.backup.on.<date>`.
1. **Links** every agent's global instructions file to `~/.agents/AGENTS.md` (see [Instructions](#instructions)), and `~/.agents` into `~/.claude`: every folder is linked whole, or item by item when `~/.claude` already has a real folder of that name. A real file or directory in `~/.claude` is never replaced; it is reported as a conflict and skipped.

Tightening a filter or removing a source takes skills back as well as adding them: the next run removes what it installed before and no longer installs, from the work directory and from `~/.agents`, and the link step sweeps the dangling links out of `~/.claude/skills`. A copy you edited in `~/.agents` after agent-sync made it is reported and left alone, and so is anything agent-sync did not put there.

Add `~/.agents/bin` to your `PATH`; `install` reminds you when it is missing.

`create-worktree` cuts a new worktree under the primary checkout's `.worktrees/`, from the latest `origin` default branch, and prints only its path: `cd "$(create-worktree fix login bug)"`. It names the branch with `create-branch-name`, adds `.worktrees/` to `.gitignore` when missing (and tells you to commit that), seeds the worktree with `setup-worktree`, and runs `direnv allow`. `-n` previews, `--base REF` and `--branch NAME` override the defaults, `--no-setup` skips the seeding.

### Instructions

`~/.agents/AGENTS.md` is the gem's generic `AGENTS.md` followed by the profile's `config/AGENTS.md`. A profile section whose heading matches a generic one replaces it, and `install` says which. Every agent reads the file through a relative symlink:

| Link                                  | Read by                                                                                    |
| :------------------------------------ | :----------------------------------------------------------------------------------------- |
| `~/AGENTS.md`                         | the agents.md convention                                                                   |
| `~/.claude/CLAUDE.md`                 | Claude Code                                                                                |
| `$CODEX_HOME/AGENTS.md` (`~/.codex`)  | Codex                                                                                      |
| `~/.config/AGENTS.md`                 | Amp, which ignores `XDG_CONFIG_HOME`                                                       |
| `$XDG_CONFIG_HOME/opencode/AGENTS.md` | opencode                                                                                   |
| `$XDG_CONFIG_HOME/agents/AGENTS.md`   | the proposed global path, [agents.md #91](https://github.com/agentsmd/agents.md/issues/91) |
| `~/.agents/config/AGENTS.md`          | anything that still reads the old location                                                 |

Missing parent directories are created. A real file where a link goes is moved aside first, as `<name>.backup.on.<YYYY-MM-DD>`; earlier backups are never touched.

Upgrading from a release that kept the file at `~/.agents/config/AGENTS.md`: `install` (or `install --agents-md`) moves it to `~/.agents/AGENTS.md` and makes the old path a link. An edited copy is never lost: if it differs from what is already at `~/.agents/AGENTS.md`, it stays where it is and is reported, until `--overwrite` saves it aside with a dated name. `--overwrite` likewise saves an edited `~/.agents/AGENTS.md` aside before installing the shipped one.

## What the gem ships

| Path                                  | What it is                                                                          |
| :------------------------------------ | :---------------------------------------------------------------------------------- |
| `resources/config/AGENTS.md`          | Generic instructions for every agent, the first half of `~/.agents/AGENTS.md`       |
| `resources/profile/`                  | The template `generate` copies into a new profile                                   |
| `resources/skills/`                   | Skills written for this setup, installed by a `bundled: true` source                |
| `resources/bin/`                      | `setup-worktree`, `create-branch-name` and `create-worktree`                        |
| `exe/pr-review-labels`                | Applies emoji-review verdict labels to a GitHub pull request; standard library only |
| `resources/configuration.example.yml` | The example configuration, with its schema beside it                                |

`AGENTS.md`, `context/` and `~/.agents/bin` are portable: any agent that reads a file and runs a command can use them. Skills are Anthropic's format and are installed for Claude.

## Developing

```bash
git clone https://github.com/kigster/agent-sync && cd agent-sync
bundle install
just test           # the suite, in-process, about 25 seconds
just lint           # rubocop
exe/agent-sync -h   # the CLI from the checkout
```

Point `HOME`, `XDG_CONFIG_HOME`, `CODEX_HOME`, `AGENT_SYNC_ROOT`, `AGENTS_DIR` and `CLAUDE_DIR` at scratch directories to try it without touching your own. [AGENTS.md](AGENTS.md) describes the architecture and conventions.

______________________________________________________________________

© 2026 Konstantin Gredeskoul, MIT License
