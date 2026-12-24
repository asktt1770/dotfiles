# Dotfiles Repository

asktt1770's personal dotfiles managed via **Nix Flake** (nix-darwin + home-manager).

Forked from [ryoppippi/dotfiles](https://github.com/ryoppippi/dotfiles) and customised for asktt1770's setup. User/machine-specific values are kept in the untracked-upstream `personal.nix` so that syncing upstream stays conflict-free.

## Core Commands

```bash
git add <changed paths> && just switch  # Apply changes
just update                            # Update dependencies
just build                             # Test build
```

`just --list` shows every recipe. Each wraps `nix run .#<app>` with a GitHub token from `gh`; call `nix run .#<app>` directly only where `just` is not installed yet.

Nix flakes only see tracked, staged files, so `git add` is required before
`switch`. Stage the paths you changed — never `git add -A`, `git add .`, or
`git add -u`. That staging is a build prerequisite, not a commit plan.

Local changes to `nix/modules/home/programs/codex/default.nix` may contain private repository names; review them before staging or publishing.

## Layout Notes

- `personal.nix` is the single source of truth for everything fork-specific: username, GitHub ID, extra Homebrew casks, the full masApps list. `nix/flake/constants.nix` reads the username from it and `nix/modules/darwin/personal.nix` applies the rest, so no upstream-tracked file needs editing to personalise this checkout.
- T3 Code is configured wholly by the fork-only `nix/modules/darwin/programs/t3code/`: upstream keeps its T3 Code module in a private overlay this fork does not have.
- To customise something, prefer `personal.nix` or a fork-only module over editing an upstream-tracked file: every such edit can conflict on the next upstream sync.
- `flake.nix` holds only inputs; the outputs live in `nix/flake/` as flake-parts modules (`constants.nix`, `hosts/`, `apps/`, `formatter.nix`).
- `agents/AGENTS.md` is the single global instruction file for every agent; its sections live in `agents/shared/`. Claude Code reads it as `~/.config/claude/CLAUDE.md` (user-scope memory is only read under that name) and resolves the `@` imports; Codex gets the same file with the fragments concatenated at switch time. Skills live in `agents/skills/`. Use the `edit-skills` skill before editing any of them.
- The root `CLAUDE.md` is a symlink to this file. Upstream dropped its copy and relies on the built-in [`agents-md`](https://github.com/anthropics/claude-code/tree/main/mods/agents-md) plugin to load `AGENTS.md` as project instructions; the symlink keeps the instructions loading here without depending on that plugin being enabled.
- `claude/agents/` and `claude/output-styles/` are out-of-store symlinks in every Claude profile directory (`~/.config/claude`, `~/.config/claude-personal-0`, `~/.config/claude-personal-1`), so edits there apply without a switch. This fork signs in to `~/.config/claude` only.
- `.claude/` is fork-only: the worktree-enforcing and upstream-write-blocking hooks, their tests, and `settings.json` that wires them up.
- `docs/` is fork-only Japanese personal notes (cheatsheet, maintenance guide). The CI security scan excludes it — see `.github/workflows/nix-build.yaml`.
- Git and Ghostty are declarative under `nix/modules/home/programs/`; Fish and Neovim keep plain config in `fish/` and `nvim/`.
- Per-directory notes live in each directory's `README.md` (`nix/`, `fish/`, `nvim/`, `karabiner/`); read the relevant one before editing there.

## Command Privacy and Secret Handling

- Before running any command, make sure the command text, shell history, process list, terminal output, tool invocation log, and coding-agent transcript will not contain raw secrets.
- Never put raw secrets, tokens, API keys, passwords, private keys, session cookies, or credential-bearing environment variable values directly in command strings.
- Use command substitution, existing credential helpers, or existing variable references instead, such as `$(gh auth token)`, `$(ghtkn get)`, or `$GITHUB_TOKEN`, so terminal history and agent transcripts do not contain the secret value.
- Do not echo, print, log, summarise, commit, or paste secret values. If a raw secret is accidentally exposed, rotate or revoke it; deleting shell history is not sufficient.

## Scripting Language Choice

- **Nushell** — the default for any new script. Use the `nushell` skill.
- **Bun Shell or Python** — needs libraries.
- **Bash** — the environment is not ours: Nix build phases, `writeShellApplication`, bootstrap, git hooks.
- **Fish** — interactive config only (`fish/functions/`, abbreviations, completions), never a new script.

## Git Workflow

- **Main branch**: `main`
- This is a personal dotfiles repo — **committing and pushing directly to `main` is fine**. This is an explicit exception to the global commit skill's main-branch rule. Do NOT open a pull request unless explicitly asked.
- Use **Conventional Commits** with UK English spelling
- Commits are signed with a Secure Enclave-backed SSH key (`nix-secure-enclave-key`)

## GitHub Actions: Bot Workflows Are Disabled

Every `Bot: *` workflow is **disabled via the GitHub API**, not via the workflow
files. Nothing in `.github/workflows/` reflects this, so check with
`gh workflow list --all` before assuming they run.

| Workflow                     | State               |
| ---------------------------- | ------------------- |
| `update-flake-frequent.yaml` | `disabled_manually` |
| `update-flake.yaml`          | `disabled_manually` |
| `auto-rebase.yaml`           | `disabled_manually` |
| `update-overlays.yaml`       | `disabled_manually` |
| `update-skill-sources.yaml`  | `disabled_manually` |
| `update-nvim-plugins.yaml`   | `disabled_manually` |

They inherit upstream's `RYOPPIPPI_NIX_UPDATER_APP_*` secrets, which this fork
does not have, so every scheduled run failed — `update-flake-*` at startup
(their reusable workflow marks the secrets `required: true`) and the rest at the
`setup-git-bot` step. Disabling them GitHub-side rather than editing the YAML
keeps the `.github/` diff against upstream minimal, so upstream syncs stay
conflict-free.

Dependency freshness is covered by periodic upstream merges (upstream's own bots
keep `flake.lock` current) plus `nix run .#update` / `nix run .#update-ai-tools`
on demand. Only `gh-graph` is fork-only and therefore never updated by upstream.

Reviving them needs three things: a GitHub App with its secrets set on this
fork, `gh workflow enable`, and a fix for the hardcoded
`darwinConfigurations.ryoppippi` build target in `update-overlays.yaml` —
`nix/flake/hosts/darwin.nix` defines `darwinConfigurations.${username}`, whose
value comes from `personal.nix`.

Note that upstream renaming or adding a workflow file resurfaces it as a new,
active workflow — re-check `gh workflow list --all` after a large sync.

## GitHub Actions: Upstream Sync

`upstream-sync.yaml` and `.github/scripts/upstream-sync.nu` are fork-only.
Every Monday they merge `upstream/main` into `main` on a
`chore/upstream-sync-YYYY-MM-DD` branch and open a PR. Conflicts go to a
restricted Claude Code session first; only when it fails do they become an
issue titled "Upstream sync has conflicts", resolved locally. The PR or issue
lists the upstream changes to review first, the conflicts Claude resolved, and
the upstream files this fork edits directly (`personal.nix` candidates).

- Claude gets only file read and edit tools confined to the checkout, no
  project settings or hooks, and no GitHub token. The script rejects its result
  if it touched any file outside the conflicts, left a marker, or wrote out its
  own token.
- An open sync PR holding only the bot's merge commit is closed and replaced by
  a fresh one; a sync PR with any other commit makes the run skip.
- Secrets live in the `upstream-sync` environment, which admits only `main`:
  `UPSTREAM_SYNC_TOKEN`, a fine-grained PAT scoped to this repository with
  Contents, Pull requests, Issues and Workflows write, and
  `CLAUDE_CODE_OAUTH_TOKEN` from `claude setup-token`. When either expires, the
  run fails.
- Merge sync PRs with a merge commit, never squash or rebase.

## Worktree Workflow

When starting actual implementation work (not consultation or research), work
inside a dedicated git worktree — never edit files directly on `main`.

- **Start of work**: use the `EnterWorktree` tool to create a worktree + branch
  (it branches from the latest `origin/main`). Do this _before_ making any
  edits, so nothing lands on `main` by accident.
- **Consultation / research only**: stay on `main`; no worktree needed.
- **Parallel task found mid-work**: capture it as a GitHub issue
  (`gh issue create`) from the current session — do not start coding it on the
  current branch. Handle it in a separate worktree/session.
- **Building**: the flake only sees git-tracked files, so stage the paths you
  changed before `nix run .#build` / `nix flake check`. The
  `Git tree ... is dirty` warning is expected, not an error.
- **Applying** (`nix run .#switch`): the user runs this (needs sudo) inside the
  worktree directory. Only one branch's config can be live at a time.
- **Finishing**: push → PR → CI → review → squash merge with
  `gh pr merge --squash --admin`: main requires an approval that only the
  admin may bypass, so a workflow cannot merge a PR on its own. Call
  `ExitWorktree` only when the user asks.

## System Info

- **Platform**: aarch64-darwin (Apple Silicon)
- **Shell**: Fish
- **Editor**: Neovim
