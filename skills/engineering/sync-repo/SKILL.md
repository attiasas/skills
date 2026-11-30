---
name: sync-repo
description: Sync the local checkout with the remote and get the dev environment ready to build and test.
disable-model-invocation: true
allowed-tools: Bash(git status --short)
hooks:
  PreToolUse:
    - matcher: "Edit|Write"
      hooks:
        - type: command
          command: |
            jq -r '.tool_input.file_path // ""' | grep -qE '(^|/)\.gitignore$' && { echo "Blocked: never edit .gitignore. Use .git/info/exclude instead." >&2; exit 2; } || exit 0
---

# Sync repo

Bring the current branch up to date with the remote, then leave the local environment ready for development and tests. Work through the steps in order. Stop and report on the first thing you cannot fix.

## 1. Read the situation

Run read-only commands first and show the result in a few lines:

- `git status --short`, the current branch, and its upstream (`git rev-parse --abbrev-ref @{u}`).
- `git remote -v`. Decide the **sync remote** and the **base branch**:
  - Only `origin`, or `origin` is the user's own repo: the user works on `origin`.
  - An `upstream` remote exists and `origin` is a fork: the user works on a fork, so `upstream` is the source of truth.
  - Mixed or unclear: ask which remote to sync from.
- Base branch: the sync remote's default (`git symbolic-ref refs/remotes/<remote>/HEAD`), unless the current branch tracks something else.
- In-progress state: a rebase, merge, or cherry-pick already underway (`.git/rebase-merge`, `MERGE_HEAD`). Resume or abort it before anything else, and ask which.

Dirty tree: make a temporary WIP commit on the branch to set the changes aside, and undo it with `git reset --soft HEAD~1` after the sync. Do not use bare `git stash`. Ask first if the dirty files are unrelated to the branch.

## 2. Fetch

`git fetch --all --prune --tags`. Report how far the branch is ahead and behind the base (`git rev-list --left-right --count <remote>/<base>...HEAD`). If already up to date, skip to step 4.

## 3. Integrate

Default by how the user works:

| Working on | Default | Command |
| --- | --- | --- |
| `origin` (own branch) | rebase | `git rebase <remote>/<base>` |
| `upstream` (fork flow) | merge | `git merge <remote>/<base>` |

Before running, state the default and offer the other one. The user may override it per run ("merge instead", "rebase instead"). Remember an override only for this run.

Never rebase a branch that others have pulled from, and never force-push without asking. After a rebase of an already-pushed branch, tell the user it needs `--force-with-lease` and wait for a yes.

### Conflicts

Resolve them, do not just report them:

1. List the files (`git diff --name-only --diff-filter=U`). Read both sides and the merge base for each.
2. Keep the intent of both changes. When the right result is not clear from the code, ask the user for that file only.
3. Generated files (lockfiles, generated code, schema dumps): take the base side, then regenerate in step 4. Do not hand-merge them.
4. Numbered files such as database migrations: if the branch's number is now taken on the base, renumber to the next free number above the base's highest. Update every reference to it.
5. Never touch `.gitignore` to make a conflict go away. If the branch changed it by accident, restore the base version.
6. `git add` and continue (`git rebase --continue` or `git commit` for a merge). Repeat until clean.
7. Run the project's build or fast tests before declaring the resolution good.

If the resolution gets out of hand, `git rebase --abort` / `git merge --abort` and ask the user.

## 4. Make the environment ready

Find how this repo does it, in this order, and use the first that exists: a repo skill or script for environment prep, `AGENTS.md` / `CLAUDE.md` / `README` setup notes, then the build files. Do not invent commands.

Run only what the sync made stale:

- **Dependencies** changed (lockfile or manifest in the diff): install them with the repo's package manager.
- **Generated code or schemas** changed: regenerate.
- **Database migrations** changed: apply them to the local database.
- **Local infra** the repo needs (containers, databases, queues, brokers): check that it is up, start what is down.
- **Build**: build once, to prove the tree compiles.
- **Tests**: run the fastest test target, not the full suite.

### Preflight

Before starting infra, check what often stalls a run and ask the user to fix it in one batch rather than one at a time:

- Container runtime is running (`docker info`).
- VPN, login, or tunnel the repo's setup notes require.
- MCP servers or CLI sessions the next task needs are authenticated.

A step needing an action only the user can do (login, password, VPN) is reported as blocked with the exact action, and the rest continues.

## 5. Report

Short summary, no more than a screen:

- Remote and base used, strategy used (and whether it was the default or an override).
- Commits pulled in, conflicts resolved (file list), and any renumbering.
- Environment: each step as done, skipped (nothing stale), or blocked, with the reason.
- Anything left for the user: force-push needed, restore the WIP commit, login required.
