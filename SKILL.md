---
name: git-hooks-setup
description: Installs and manages git hooks for pre-commit, pre-push, and commit-msg validation
version: 0.1.0
license: Apache-2.0
---

# git-hooks-setup

Sets up git hooks for a project — pre-commit (lint/format), pre-push (tests), and commit-msg (conventional commit validation). Hooks are stored in the repo and symlinked into `.git/hooks/`.

## Purpose

Git hooks are powerful but annoying to set up. This tool installs common hooks with sensible defaults, stores them in `.githooks/` so they're version-controlled, and configures git to use them.

## Instructions

When a user wants to set up git hooks:

1. Run `./scripts/run.sh init` in a git repository to create `.githooks/` with default hooks
2. Run `./scripts/run.sh install` to configure git to use `.githooks/`
3. Run `./scripts/run.sh list` to see installed hooks
4. Run `./scripts/run.sh add <hook-type>` to add a specific hook
5. Hooks can be customized by editing files in `.githooks/`

## Inputs

- `init`: Create `.githooks/` directory with default hooks
- `install`: Configure git to use `.githooks/` as the hooks path
- `list`: Show installed hooks and their status
- `add <type>`: Add a specific hook (pre-commit, pre-push, commit-msg)
- `--help`: Show usage

## Outputs

Hook files in `.githooks/` and git config updated to use them.

## Constraints

- Must be run inside a git repository
- Requires git 2.9+ (for `core.hooksPath` support)
