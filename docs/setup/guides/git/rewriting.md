# Rewriting and Recovering

Git has a family of commands that appear to change history: amend,
interactive rebase, reset. None of them edits a commit, because
commits cannot be edited (see
[Objects never change](index.md#names-are-hashes-of-content)). Each
one writes **new** commits and moves a branch pointer to them. The
old commits stay in the store, and git keeps a log of where every
pointer used to be.

Two things follow, and they are the whole page:

1. Rewriting is safe on commits nobody else has. On commits others
   have built on, it creates two versions of history that someone
   has to reconcile.
2. Almost any rewrite can be undone, because the previous commits
   are still there and the reflog knows their hashes.

The output below is from Git 2.56.1 with the framework's
[git configuration](../../../git/configuration.md#main-config).

## Amending the last commit

`git commit --amend` replaces the most recent commit with a new one
that includes whatever is currently staged, and optionally a new
message.

```console
$ git log --oneline -1
386e0f3 Add discount expiry
$ echo '# doc' >> discount.rb && git add discount.rb
$ git commit --amend --no-edit
$ git log --oneline -1
7d30cfe Add discount expiry
```

The hash changed, so this is a different commit. `386e0f3` still
exists; the branch no longer points at it.

The framework aliases `git commit --amend --no-edit` as `git amend`,
for the common case of adding a forgotten file or fixing a typo
without touching the message. To change only the message, run
`git commit --amend` with nothing staged.

Amend freely before pushing. After pushing, amending a commit on a
personal branch means a
[force push](integrating.md#pushing-after-history-changed).
Amending a commit on a shared branch is rewriting shared history and
is not done.

## Fixups and interactive rebase

Amend reaches only the last commit. For anything further back, the
tool is an interactive rebase, and the convenient way in is a
**fixup commit**.

Suppose a branch has three commits and review finds a missing
validation that belongs in the first. Make the change, then commit
it as a fixup of that commit:

```console
$ git add discount_validation.rb
$ git commit --fixup=1f03bcb
$ git log --oneline
f393a93 fixup! Add Discount model
5d3d80c Add discount expiry
e857b04 Apply discount to order total
1f03bcb Add Discount model
4d158a4 Add Order
```

A fixup commit is an ordinary commit whose message starts with
`fixup!` followed by the target's subject. Nothing has been
rewritten yet. It can be pushed as it is, so a reviewer sees exactly
what changed since the last review.

`git rebase -i master` then opens the branch's commits as an
editable list, called the **todo list**. Because the framework sets
`rebase.autoSquash = true`, the fixup is already moved under its
target and marked:

```text
pick 1f03bcb # Add Discount model
fixup f393a93 # fixup! Add Discount model
pick e857b04 # Apply discount to order total
pick 5d3d80c # Add discount expiry
```

Saving the list runs it from top to bottom:

```console
$ git log --oneline
cc1b0f9 Add discount expiry
9837a4c Apply discount to order total
12ecf29 Add Discount model
4d158a4 Add Order
```

The validation is now part of `Add Discount model`, and every commit
from that point on has a new hash.

The todo list is a small program, and editing it is how every other
history edit is done:

| Command | Effect |
|---------|--------|
| `pick` | Keep the commit as it is |
| `reword` | Keep the change, edit the message |
| `edit` | Stop after this commit so it can be amended or split |
| `squash` | Combine into the previous commit, merging the messages |
| `fixup` | Combine into the previous commit, discarding this message |
| `drop` | Remove the commit |
| (reorder lines) | Reorder the commits |

A rebase that goes wrong partway is abandoned with
`git rebase --abort`, which restores the branch exactly.

The purpose is a branch whose commits each do one thing and each
pass the tests, which is what makes a pull request reviewable commit
by commit and what makes `git bisect` useful later. Whether a team
wants that, or squashes every pull request into one commit and
ignores the branch's internal history, is a
[convention](../../../handbook/git-conventions.md#rebase-or-merge).
When everything is squashed on merge, tidying the branch first is
wasted effort.

## Reset

`git reset <commit>` moves the **current branch** to another commit.
The three modes differ in what happens to the index and the working
tree, the [three versions](index.md#the-index-the-next-commit-in-draft)
of the project.

| Mode | Branch | Index | Working tree | The undone commit's changes end up |
|------|--------|-------|--------------|------------------------------------|
| `--soft` | Moves | Unchanged | Unchanged | Staged |
| `--mixed` (default) | Moves | Reset to the commit | Unchanged | In the working tree, unstaged |
| `--hard` | Moves | Reset to the commit | Reset to the commit | Nowhere. They are discarded. |

```console
$ git reset --soft HEAD~1 && git status -sb
## discounts
M  order.rb
$ git reset --mixed HEAD~1 && git status -sb
## discounts
 M order.rb
$ git reset --hard HEAD~1 && git status -sb
## discounts
```

Typical uses:

- **Undo the last commit and keep the work**: `git reset --soft HEAD~1`.
  The framework aliases this as `git uncommit`.
- **Turn the last three commits into one**: `git reset --soft HEAD~3`,
  then commit.
- **Discard everything and match the remote**:
  `git reset --hard origin/master`.

`--hard` is the dangerous one. The commits it moves away from are
recoverable. The **uncommitted** changes it overwrites in the
working tree are not, unless they had been staged at some point.

## Revert

`git revert <commit>` does not rewrite anything. It adds a new
commit that applies the opposite change.

```console
$ git revert --no-edit 9837a4c
$ git log --oneline -3
f427b3a Revert "Apply discount to order total"
cc1b0f9 Add discount expiry
9837a4c Apply discount to order total
```

History only grows, so revert is the undo for anything already on a
shared branch. Reverting a merge commit needs `-m 1` to say which
parent is the mainline (see
[Merge commits](integrating.md#merge-commits)).

One trap: after a feature is reverted, merging the same branch again
does nothing, because git sees those commits as already in history.
To bring the feature back, revert the revert.

## Choosing the undo

| Situation | Command |
|-----------|---------|
| Wrong message or forgotten file in the last, unpushed commit | `git commit --amend` |
| A fix that belongs in an earlier commit on a personal branch | `git commit --fixup=<commit>`, then `git rebase -i` |
| Undo the last commit, keep the changes | `git reset --soft HEAD~1` |
| Unstage a file | `git restore --staged <path>` |
| Discard uncommitted changes to a file | `git restore <path>` (not recoverable) |
| Undo a commit that is already on a shared branch | `git revert <commit>` |
| Get one file as it was in another commit | `git restore --source=<commit> -- <path>` |
| Undo a rebase, merge, or reset that just happened | `git reset --hard ORIG_HEAD` |
| Anything older | The reflog, below |

## The reflog

Every time a ref moves, git appends a line to that ref's log:
the old value, the new value, and what moved it. `git reflog` shows
the log for `HEAD`:

```console
$ git reflog -4
12ecf29 HEAD@{0}: reset: moving to HEAD~2
cc1b0f9 HEAD@{1}: reset: moving to HEAD~1
f427b3a HEAD@{2}: revert: Revert "Apply discount to order total"
cc1b0f9 HEAD@{3}: reset: moving to HEAD
```

Each branch has its own, shown with `git reflog <branch>`, which is
shorter and easier to read because it omits checkouts.

Reflog entries are usable anywhere a commit is expected:

- **`HEAD@{2}`**: where `HEAD` was two moves ago.
- **`discounts@{1}`**: where the `discounts` branch was before its
  last move.
- **`master@{5.minutes.ago}`**, **`master@{yesterday}`**: where the
  branch was at that time.
- **`ORIG_HEAD`**: set by rebase, merge, and reset to the commit the
  branch was on before the operation. It is overwritten by the next
  such operation, so it serves only for "undo what just happened".

Entries are kept for 90 days, or 30 days once the commit is no
longer reachable from the branch. The reflog is local to one clone.
It is not pushed, and a fresh clone starts with an empty one.

### Recovery recipes

**A reset went too far.** The commits are one reflog entry back.

```console
$ git reset --hard HEAD~2          # meant HEAD~1
$ git reset --hard 'discounts@{1}'
```

**A rebase produced a mess.** If nothing else has run since,
`git reset --hard ORIG_HEAD`. Otherwise find the entry from before
the rebase started in `git reflog discounts` and reset to it. The
rebased commits are discarded and the originals are back.

**A branch was deleted.** Git prints the hash when it deletes:

```console
$ git branch -D discounts
Deleted branch discounts (was cc1b0f9).
$ git branch discounts cc1b0f9
```

If the terminal output is gone, the branch's own reflog was deleted
with it, but `HEAD`'s reflog still records leaving it. The entry just
below a `moving from discounts` line holds the branch's last commit:

```console
$ git reflog -2
22cc419 HEAD@{0}: checkout: moving from discounts to master
cc1b0f9 HEAD@{1}: reset: moving to ORIG_HEAD
```

**A stash was dropped.** A stash is a commit, and dropping it
prints the hash. `git stash apply <hash>` restores it. Without the
hash, `git fsck --lost-found` lists commits that nothing points at:

```console
$ git stash drop
Dropped refs/stash@{0} (82138f1590e88fa235255689f62f999f53c9b7b6)
$ git fsck --lost-found
dangling commit 82138f1590e88fa235255689f62f999f53c9b7b6
$ git stash apply 82138f1
```

**An amended or fixed-up commit is wanted back.** Its hash is in
the reflog, labelled `commit (amend)` or `rebase`. Inspect it with
`git show <hash>`, then take the whole commit (`git reset --hard`),
or one file from it (`git restore --source=<hash> -- <path>`).

Before any operation that feels risky, `git branch backup` creates a
second pointer to the current commit. It costs nothing, and it turns
recovery into `git reset --hard backup`.

## What cannot be recovered

The safety net covers what reached the store. It does not cover:

- **Changes never staged or committed.** `git restore <path>`,
  `git reset --hard`, and `git switch --discard-changes` overwrite
  the working tree. Git has no copy. An editor's local history
  might; see the
  [JetBrains](../jetbrains/source-control.md#shelf-stash-and-local-history)
  page.
- **Untracked files removed by `git clean`.** They were never in
  git.
- **Commits past the grace periods.** Once the reflog entry has
  expired and garbage collection has run, the objects are deleted.
- **Another clone's discarded work.** Reflogs do not travel.
- **Anything that was pushed and needed to stay secret.** Rewriting
  history does not withdraw a credential that reached a remote.
  Every clone and fork has it, and code hosts keep unreachable
  commits for some time. Rotate the credential first; the handbook's
  [Recovering from mistakes](../../../handbook/git-conventions.md#recovering-from-mistakes)
  covers the rest.

The handbook's rule applies to all of this: after a mistake, the
second command is the one that does the damage. Stop, read
`git reflog`, and make one deliberate move.

The next page, [Worktrees and Parallel Work](worktrees.md), covers
working on several branches at once without stashing.
