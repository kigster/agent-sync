# Decisions on public distribution

These decisions split the owner's personal preferences and context out of the gem into a private profile, so the gem can be published for anyone. The work is tracked in [#45](https://github.com/kigster/agent-sync/issues/45) and its sub-issues.

## Status

- Built under the `agent-sync` name, as a breaking change declared in the README for 4.0.0. Not released.
- No rename and no release until the owner holds the new gem name and the built gem is verified free of personal content.

## Name and history

- The gem is republished under a new name. The preferred name is `dot`, which is not yet acquired; until it is, the gem keeps the name `agent-sync`.
- The republished gem starts from a cleaned git history that carries no personal content.
- The `agent-sync` repository's history and its released versions are never rewritten or yanked without the owner's explicit approval.

## Profile

- A personal profile is a private git repository. `agent-sync generate` creates it, at `${XDG_CONFIG_HOME:-$HOME/.config}/agent-sync/profile/` by default, or in a directory the user names.
- Layout: `README.md`, `.gitignore`, a profile marker (`.nsync.yml`), `config/configuration.yml`, `config/AGENTS.md` (personal additions to the global instructions), `context/`, `src/skills/`, `src/plugins/`, and an optional `justfile`.
- `src/skills/` and `src/plugins/` hold only what the owner adds. A profile never holds copies of the gem's bundled skills; those reach a machine through a `bundled: true` source, which the configuration includes, narrows or leaves out.
- `generate` scaffolds `src/skills/` and `src/plugins/` empty and copies no bundled skill.
- `generate` offers three Inquirex flows: curated defaults, custom choices, and minimal. Its questions come from the sources in `configuration.example.yml`. A file of answers, or a whole configuration, drives it without a TTY. It needs no LLM.
- `generate` never writes over an existing profile: it refuses anything but an empty directory. `-n` writes nothing.

## Keeping machines in sync

- The profile's git remote is the only shared state. A machine syncs by pulling the private profile repository and running `install`.
- There is no shared state store: no Redis, no database, no service.

## What the gem keeps

- The provisioning engine, the generic global instructions, and reusable skills.
- Neutral examples and templates that contain no real personal details.
- Everything individual moves to the profile: context, preferences, the customized configuration, and private skills and plugins.

## Install

```mermaid
flowchart TD
  P{"valid profile?"} -- yes --> D{"configuration modified locally?"}
  D -- yes --> W["warn in yellow, then install"]
  D -- no --> I[install]
  W --> I
  P -- no --> L{"legacy configuration?"}
  L -- yes --> R["refuse, print manual migration steps"]
  L -- no --> G["refuse, point at generate"]
```

- `install` resolves the profile from any working directory and installs from its working tree, with no confirmation.
- The profile's configuration decides everything installed, including the gem's bundled skills, the profile's private ones, and every executable.
- Sources are bundled (the gem's skills), remote (git or a command) or local (a path under the profile's `src/`). All of them install as before: real files in `~/.agents`, then links into `~/.claude` and every agent's instructions file.
- The installed `~/.agents/AGENTS.md` is the generic instructions plus the profile's additions. A profile section whose heading matches a generic one replaces it, with a warning.
- A legacy-only setup is refused even with `-y`. There is no automatic migration and no fallback, and the legacy files are left as they are.
- Every refusal happens before any side effect.
- The existing copy, link, backup and conflict rules stay as they are, with one exception: an `AGENTS.md` still exactly as an earlier `install` wrote it is updated when the profile's half changes.

## Order of work

1. [#51](https://github.com/kigster/agent-sync/issues/51): move owner-specific resources into the private profile, then gate the packaged gem on containing none.
1. [#54](https://github.com/kigster/agent-sync/issues/54): `generate`.
1. [#49](https://github.com/kigster/agent-sync/issues/49): profile discovery and legacy refusal.
1. [#53](https://github.com/kigster/agent-sync/issues/53): the profile controls bundled and private resources.
1. [#59](https://github.com/kigster/agent-sync/issues/59): the profile controls executable installs.
1. [#58](https://github.com/kigster/agent-sync/issues/58): constrain paths and destructive operations to owned roots.
1. [#55](https://github.com/kigster/agent-sync/issues/55): prune sources the profile removed.
1. [#60](https://github.com/kigster/agent-sync/issues/60): publish a fetch only once it succeeds.

Deferred: the configuration console (#47), a curated skills catalog (#50), LLM-assisted recommendations (#48), a lockfile (#52) and example profiles (#46).
