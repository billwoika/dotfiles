# Worktrees and Parallel Work

A clone has one working tree, so it has one branch checked out at a
time. That is fine until two things need attention at once: a
reviewer asks for a look at their branch while a feature is half
written, a production fix is needed now, or a test suite takes
twenty minutes and occupies the checkout the whole time.

The usual answers are to stash the work, or to commit it as "WIP"
and switch. Both work, and both disturb the thing that was in
progress. A **worktree** avoids the disturbance: it is a second
working directory attached to the same repository, with a different
branch checked out.

This page covers what a worktree shares and what it does not, the
layout the framework recommends, what a new worktree is missing, and
when a stash or a second clone is the better choice. Output is from
Git 2.56.1.

## What a worktree is

In [How Git Works](index.md), a repository is a store of objects, a
set of refs, and one `HEAD`, index, and working tree. A linked
worktree adds a second set of the last three and shares everything
else.

| Shared by all worktrees | Separate for each worktree |
|-------------------------|----------------------------|
| The object store | The files on disk |
| Branches, tags, and remote-tracking branches | `HEAD` (which branch is checked out) |
| Repository configuration and remotes | The index (what is staged) |
| Hooks | An in-progress merge, rebase, or bisect |
| The stash | `ORIG_HEAD` and the `HEAD` reflog |

A commit made in one worktree is immediately visible in the others,
because there is only one store. A `git fetch` in any of them
updates the remote-tracking branches for all. Nothing is pushed,
pulled, or copied between them.

On disk, the linked worktree has a `.git` **file** rather than a
directory. It points into the main repository, which keeps the
worktree's private state under `.git/worktrees/`:

```console
$ cat ../orders.worktrees/fix-tax/.git
gitdir: /home/ada/development/work/repos/orders/.git/worktrees/fix-tax
```

## Creating and using one

```sh
# A new branch, started from master, in its own directory
git worktree add ../orders.worktrees/fix-tax -b fix-tax master

# An existing branch
git worktree add ../orders.worktrees/review-pr review-pr

# No branch at all: a detached checkout for looking at an old release
git worktree add --detach ../orders.worktrees/v2.4 v2.4.0
```

```console
$ git worktree list
/home/ada/development/work/repos/orders                     1f545fc [discounts]
/home/ada/development/work/repos/orders.worktrees/fix-tax   a3e30a0 [fix-tax]
/home/ada/development/work/repos/orders.worktrees/review-pr a3e30a0 [review-pr]
```

From there the directory behaves like any checkout: `cd` into it,
open it in an editor, commit, push.

One rule is enforced: **a branch can be checked out in only one
worktree.**

```console
$ git switch discounts
fatal: 'discounts' is already used by worktree at '/home/ada/development/work/repos/orders'
```

Two working trees on the same branch would each move it under the
other. To look at the same commit in a second place, use
`--detach`.

### Where to put them

The framework recommends a sibling directory named after the
repository:

```text
~/development/work/repos/
├── orders/                  # the main checkout
└── orders.worktrees/
    ├── fix-tax/
    └── review-pr/
```

- **Outside the main checkout.** A worktree nested inside the
  repository is seen by editors, file watchers, and search tools as
  part of the project, and every result appears twice.
- **Beside it.** The worktrees for a repository are found by looking
  next to it, and they sort together.
- **One directory to delete.** When `orders.worktrees/` is empty,
  remove it.

Git identity is not a reason to pick the location. The framework
selects the identity with
[`includeIf "gitdir:..."`](../../../git/configuration.md#profile-files),
and a linked worktree's git directory is inside the main
repository's `.git`. A worktree therefore uses the main checkout's
identity wherever its files are. Keeping it under the same tenant
directory is for the engineer's benefit, not git's.

The alternative layout, a bare clone with every branch as a
subdirectory, treats all branches symmetrically. It also changes how
every repository is cloned and confuses tools that expect the
repository at the top of the project directory. The framework does
not use it.

## What a new worktree is missing

`git worktree add` checks out **tracked files**. Everything else the
main checkout accumulated is absent:

- **Ignored configuration**: `.env`, `config/master.key`, local
  overrides.
- **Dependencies**: `node_modules/`, `.venv/`, `vendor/bundle/`.
- **Build output and caches**.
- **Untracked editor state**: workspace files, the untracked parts
  of `.idea/`.

So a fresh worktree cannot run the tests until it is set up, the
same as a fresh clone. A project built the way
[Bootstrapping a Project](../bootstrapping.md#2-misetoml) describes
needs one command, `mise run setup`, plus copying any secrets file
that the project keeps out of git. A project whose setup is a wiki
page makes worktrees expensive, which is one more argument for the
setup task.

Three details checked against the framework's tools:

- **mise** (2026.12.3): a `mise.toml` trusted in the main checkout
  is trusted in its linked worktrees. No second `mise trust`.
- **direnv** (2.38.2): an `.envrc` allowed in the main checkout is
  **not** allowed in a worktree. Run `direnv allow` in each one.
- **Hooks**: shared. Hooks installed by `lefthook install` in the
  main checkout run in every worktree.

### Things worktrees still share outside git

Separate directories do not make separate environments.

- **Ports.** Two development servers from two worktrees both want
  port 3000. Give the second a different port.
- **The development database.** Both worktrees point at the same
  local database unless configured otherwise. A migration run from
  one branch changes the schema under the other. For a quick review
  this rarely matters; for a branch with migrations, use a separate
  database name.
- **Containers and volumes.** Compose derives its project name from
  the directory name, so two worktrees named after their branches
  get separate stacks, but fixed host ports still collide.

## Cleaning up

A worktree is removed with git, not with `rm`:

```console
$ git worktree remove ../orders.worktrees/fix-tax
fatal: '../orders.worktrees/fix-tax' contains modified or untracked files, use --force to delete it
```

The refusal protects uncommitted work. Check, then pass `--force`.
Removing a worktree does not delete its branch; that is a separate
`git branch -d`, and a branch cannot be deleted while a worktree has
it checked out.

If the directory was deleted by hand, git still lists the worktree,
marked `prunable`. `git worktree prune` clears the record, and
garbage collection does the same after three months.

`git worktree list` is worth running occasionally. Forgotten
worktrees hold their branches checked out and their dependencies on
disk.

## Worktree, stash, or second clone

| | Good for | Cost |
|--|----------|------|
| **`git stash`** | An interruption measured in minutes: switch, fix, switch back, `git stash pop` | Stashes are easy to forget and carry no branch name. Untracked files need `-u`. |
| **A WIP commit** | Parking work on its own branch for hours or days | Must be undone (`git reset --soft HEAD~1`) or squashed later, and must not reach review |
| **A worktree** | Two branches needed at the same time, or one checkout tied up by a long task | Setup per worktree, disk for dependencies |
| **A second clone** | Complete isolation, including configuration and hooks | A second copy of history, fetched separately. Branches and stashes are not shared. |

The framework sets `rebase.autoStash = true`, so pulling with
uncommitted changes stashes and restores them automatically. That
covers the most common reason engineers stash by hand.

Cases where a worktree earns its setup cost:

- **Reviewing a pull request by running it**, without disturbing a
  feature in progress.
- **A hotfix** from the release branch while a feature branch has a
  half-finished migration applied.
- **Long tasks**: a full test run, a build, or a `git bisect` in one
  worktree while work continues in another.
- **Comparing behavior**: the old release and the new branch,
  running side by side on different ports.
- **Several changes in flight at once**, each on its own branch in
  its own directory, including work delegated to an automated
  coding tool that needs a checkout of its own.

For a ten-minute interruption, a worktree is more ceremony than the
problem deserves. Stash, or commit and switch.

## In the editors

Each worktree is a separate directory, so each editor treats it as a
separate project.

- **VS Code**: open the worktree as a folder, in its own window.
  Workspace settings come from the worktree's own tracked `.vscode/`
  files, so they match the branch.
- **JetBrains**: open the worktree as its own project. The tracked
  parts of `.idea/` come with the checkout; the untracked parts,
  such as the interpreter selection, do not, and the project is indexed again from the start. See
  [Applications](../jetbrains/applications.md).

In both, the git identity, signing, and hooks are the same as in
the main checkout, for the reason given
[above](#where-to-put-them).

The next page, [Branching Strategies](branching-strategies.md), moves from one
engineer's repository to a team's: how branches are named, how long
they live, and how they reach production.
