# Decisions on public distribution

The gem ships its owner's personal preferences and context today. These decisions split that material into a private profile so the gem can be published for anyone. The work is tracked in [#45](https://github.com/kigster/agent-sync/issues/45) and its sub-issues.

## Status

- Planned, not started. The work begins when the owner schedules it.
- No rename and no release until the owner holds the new gem name and the built gem is verified free of personal content.

## Name and history

- The gem is republished under a new name. The preferred name is `dot`, which is not yet acquired; until it is, the gem keeps the name `agent-sync`.
- The republished gem starts from a cleaned git history that carries no personal content.
- The `agent-sync` repository's history and its released versions are never rewritten or yanked without the owner's explicit approval.

## Profile

- A personal profile is a private git repository. `agent-sync generate` creates it, at `${XDG_CONFIG_HOME:-$HOME/.config}/agent-sync/profile/` by default, or in a directory the user names.
- Layout: `README.md`, `.gitignore`, a profile marker, `config/configuration.yml`, `config/AGENTS.md` (personal additions to the global instructions), `context/`, `src/skills/`, `src/plugins/`, and an optional `justfile`.
- `generate` offers three Inquirex flows: curated defaults, custom choices, and minimal. A file of answers drives it without a TTY. It needs no LLM.
- `generate` never overwrites an existing profile without being told to, and `-n` writes nothing.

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
- The profile's configuration decides everything installed, including the gem's bundled skills and the profile's private ones.
- The installed `~/.agents/AGENTS.md` is the generic instructions plus the profile's additions. On a conflict the profile's text wins, with a warning.
- A legacy-only setup is refused even with `-y`. There is no automatic migration and no fallback, and the legacy files are left as they are.
- Every refusal happens before any side effect.
- The existing copy, link, backup and conflict rules stay as they are.

## Order of work

1. [#51](https://github.com/kigster/agent-sync/issues/51): move owner-specific resources into the private profile, then gate the packaged gem on containing none.
1. [#54](https://github.com/kigster/agent-sync/issues/54): `generate`.
1. [#49](https://github.com/kigster/agent-sync/issues/49): profile discovery and legacy refusal.
1. [#53](https://github.com/kigster/agent-sync/issues/53): the profile controls bundled and private resources.
1. [#59](https://github.com/kigster/agent-sync/issues/59): the profile controls executable installs.
1. [#58](https://github.com/kigster/agent-sync/issues/58): constrain paths and destructive operations to owned roots.
1. [#55](https://github.com/kigster/agent-sync/issues/55): prune sources the profile removed.

Deferred: the configuration console (#47), a curated skills catalog (#50), LLM-assisted recommendations (#48), a lockfile (#52) and example profiles (#46).
