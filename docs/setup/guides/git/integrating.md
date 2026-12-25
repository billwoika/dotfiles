# Integrating Changes

Two branches hold different commits, and one history has to end up
containing both. Git has four ways to do that: fast-forward, merge
commit, rebase, and squash. They usually produce the same files. They
produce very different histories, and teams argue about them for
that reason.

This page explains what each one does to the commit graph described
in [How Git Works](index.md), then covers cherry-picking, conflicts,
and pushing a branch after its history changed. Which method a team
should standardize on is a policy question; the framework's answer
is in the handbook under
[Rebase or merge?](../../../handbook/git-conventions.md#rebase-or-merge)

The examples use a `discounts` branch with two commits, created from
`master`. All output is from Git 2.56.1 with the framework's
[git configuration](../../../git/configuration.md#main-config).

## Two starting positions

Everything depends on whether the target branch moved after the
feature branch was created.

```mermaid
flowchart RL
    subgraph diverged["Diverged: master gained a commit"]
        direction RL
        e2["52cf334<br/>Add percentage"] --> e1["d55e639<br/>Add Discount"] --> eb["455ac0d<br/>Add readme"]
        em["ec62b15<br/>Add Shipment"] --> eb
    end
    subgraph ahead["Not diverged: master has not moved"]
        direction RL
        d2["52cf334<br/>Add percentage"] --> d1["d55e639<br/>Add Discount"] --> b["455ac0d<br/>Add readme"]
    end
```

In the first case, `master`'s commit is an ancestor of `discounts`.
In the second, each branch has a commit the other lacks, and their
most recent shared commit (`455ac0d`) is the **merge base**.
`git merge-base master discounts` prints it.

## Fast-forward

When the target has not moved, there is nothing to combine. Git
moves the `master` pointer forward to the feature branch's tip.

```console
$ git switch master
$ git merge discounts
Updating 455ac0d..52cf334
Fast-forward
 discount.rb | 2 ++
 1 file changed, 2 insertions(+)
$ git log --oneline --graph
* 52cf334 Add percentage
* d55e639 Add Discount
* 455ac0d Add readme
* d700b04 Add Order
```

No commit is created and no hash changes. Afterward, history shows
no sign that a branch existed.

A fast-forward is only possible in the not-diverged case.
`git merge --ff-only` makes that explicit: it fast-forwards or
refuses, and never creates a merge commit by surprise.

```console
$ git merge --ff-only discounts
fatal: Not possible to fast-forward, aborting.
```

## Merge commits

When the branches have diverged, `git merge` creates a **merge
commit**: a commit with two parents, whose snapshot combines both
sides.

```console
$ git merge discounts
$ git log --oneline --graph
*   5af655e Merge branch 'discounts'
|\
| * 52cf334 Add percentage
| * d55e639 Add Discount
* | ec62b15 Add Shipment
|/
* 455ac0d Add readme
* d700b04 Add Order
```

Git builds the combined snapshot with a **three-way merge**. For
each file it compares three versions: the merge base, `master`'s,
and `discounts`'s. A region changed on only one side takes that
side's change. A region changed differently on both sides is a
[conflict](#conflicts).

Properties worth knowing:

- **Nothing is rewritten.** Both branches' commits keep their
  hashes. Merging is safe on branches other people share.
- **The branch stays visible.** The graph records that these two
  commits were developed together and when they landed.
- **The first parent is the mainline.** A merge commit's first
  parent is the branch that was checked out. `git log --first-parent`
  follows only those, which gives one line per merged feature:

    ```console
    $ git log --oneline --first-parent
    5af655e Merge branch 'discounts'
    ec62b15 Add Shipment
    455ac0d Add readme
    d700b04 Add Order
    ```

- **One commit undoes the feature.** `git revert -m 1 5af655e`
  reverses everything the merge brought in.

`git merge --no-ff` creates a merge commit even when a fast-forward
was possible. Teams that want every feature to appear as a merge on
the mainline use it, and it is what a code host's "create a merge
commit" button does.

The cost is a graph that grows sideways. With many concurrent
branches, and especially with `master` merged back into feature
branches to keep them current, the default `git log` becomes hard to
read.

## Rebase

Rebasing takes the commits that are on the feature branch and not on
the target, and **replays** them one at a time on top of the
target's tip.

```console
$ git switch discounts
$ git rebase master
Successfully rebased and updated refs/heads/discounts.
$ git log --oneline --graph --all
* b27c19f Add percentage
* 1475c4a Add Discount
* ec62b15 Add Shipment
* 455ac0d Add readme
* d700b04 Add Order
```

The two commits were `d55e639` and `52cf334`. They are now `1475c4a`
and `b27c19f`. Same changes, same messages, same author and author
date, but a different parent, and so a different commit (see
[History is part of the name](index.md#names-are-hashes-of-content)).
The originals are still in the store; `ORIG_HEAD` and the reflog
point at them.

```mermaid
flowchart RL
    n2["b27c19f<br/>Add percentage"] --> n1["1475c4a<br/>Add Discount"] --> m["ec62b15<br/>Add Shipment"] --> b["455ac0d<br/>Add readme"]
    o2["52cf334<br/>(original)"] --> o1["d55e639<br/>(original)"] --> b
    discounts(["discounts"]) -.-> n2
    master(["master"]) -.-> m
    style o1 stroke-dasharray: 5 5
    style o2 stroke-dasharray: 5 5
```

After a rebase the branches are no longer diverged, so `master` can
fast-forward to `discounts`. The result is a straight line, as if
the feature had been written after `Add Shipment`.

What that buys and costs:

- **A linear history.** `git log` reads top to bottom, and
  `git bisect` walks a single line.
- **Each commit is tested against the current target.** After a
  rebase, the feature's commits sit on top of everything already
  merged, and CI runs against that combination before it lands.
- **The original context is gone.** History no longer shows what the
  feature was actually developed against, or that its commits formed
  a unit.
- **Hashes change.** Anyone who has the old commits now has a
  different history from the rebased branch.

That last point is the one rule of rebasing: **rebase only commits
that nobody else has built on.** A personal feature branch
qualifies, even after it is pushed, as long as nobody else commits
to it. `master`, release branches, and a feature branch two people
share do not.

### Rebasing on pull

`git pull` has the same choice to make on a smaller scale. When a
local branch has unpushed commits and the remote branch has new
ones, the two have diverged. The default `git pull` merges them,
which leaves a "Merge branch 'master' of ..." commit that records
nothing except the moment of the pull.

The framework sets `pull.rebase = true`, so `git pull` replays the
local, unpushed commits on top of what was fetched instead. Those
commits exist nowhere else, so the one rule holds. With
`rebase.autoStash = true`, uncommitted changes are stashed before
the rebase and restored after it.

### Stacked branches

When one branch is built on another (`part2` on top of `part1`),
rebasing the upper branch would normally leave the lower branch's
pointer on the old commits. The framework sets
`rebase.updateRefs = true`, which moves every branch pointer found
along the way:

```console
$ git switch part2
$ git rebase master
Successfully rebased and updated refs/heads/part2.
Updated the following refs with --update-refs:
	refs/heads/part1
```

## Squash

A squash combines all of a branch's changes into **one new commit**
on the target.

```console
$ git switch master
$ git merge --squash discounts
Squash commit -- not updating HEAD
$ git commit -m 'Add discounts'
$ git log --oneline --graph --all
* b27c19f Add percentage
* 1475c4a Add Discount
| * 2a8058b Add discounts
|/
* ec62b15 Add Shipment
```

`git merge --squash` computes the same combined result a merge
would, stages it, and stops. The commit made from it has **one**
parent. Nothing links it to the feature branch, whose commits are
left behind.

- **One commit per feature on the mainline.** Work-in-progress
  commits, fixups, and "address review feedback" never reach it.
- **One commit to revert.**
- **The detail is discarded.** A branch of five careful, separately
  reviewable commits becomes one large commit. `git bisect` can
  identify the feature, not the step within it.
- **Git does not know the branch was merged.** Because no parent
  link exists, `git branch -d discounts` refuses with "not fully
  merged", and `git branch --merged` does not list it. Branches
  merged by squash are deleted with `-D`, or by the code host when
  the pull request closes.
- **Branches built on a squashed branch conflict.** A branch stacked
  on `discounts` still carries the original commits, which now
  duplicate the squashed one. It has to be rebased with those
  commits dropped.

## The four compared

| | Fast-forward | Merge commit | Rebase, then fast-forward | Squash |
|--|--------------|--------------|---------------------------|--------|
| Possible when diverged | No | Yes | Yes | Yes |
| New commits on the target | None | One merge commit | One per original commit | One |
| Original hashes kept | Yes | Yes | No | No |
| History shape | Linear | Graph with branches | Linear | Linear |
| Feature visible as a unit | No | Yes | No | Yes, as one commit |
| Individual commits kept | Yes | Yes | Yes | No |
| Undo the whole feature | Revert each commit | `git revert -m 1` | Revert each commit | Revert one commit |
| Safe on shared branches | Yes | Yes | No | Yes, on the target |

Code hosts offer the last three as merge buttons on a pull request,
under slightly different names, and can restrict which are allowed.
The framework's reference
[branch protection](../../../git/tool-enforced-practices.md#branch-protection-via-gh-cli)
requires linear history, which permits rebase and squash and rejects
merge commits. The trade is stated above: a readable mainline in
exchange for the record of how branches actually related. A team
that values that record should allow merge commits and read history
with `--first-parent`.

## Cherry-pick

`git cherry-pick <commit>` copies one commit onto the current
branch: it applies that commit's change and creates a new commit
with the same message.

```console
$ git switch release
$ git cherry-pick -x 2a8058b
$ git log -1 --format='%h %s%n%b'
4e65a3c Add discounts
(cherry picked from commit 2a8058b0872f7544def573db5b33cd9a026350c9)
```

The copy has a different parent and a different hash. Git records no
relationship between the two unless `-x` writes one into the
message, so use `-x` whenever the source commit is on a permanent
branch.

Cherry-picking is the tool for **backports**: a fix lands on
`master` and is copied to a release branch that cannot take
everything else on `master`. It is a poor way to move work between
long-lived branches in general, because the same change then exists
as unrelated commits, and a later merge of those branches may
conflict with itself.

## Conflicts

A conflict means both sides changed the same region of a file since
the merge base, in different ways. Git stops and asks. Nothing is
damaged; the operation is paused halfway.

Here `rounding` changed a line that `master` also changed:

```console
$ git merge master
Auto-merging order.rb
CONFLICT (content): Merge conflict in order.rb
Automatic merge failed; fix conflicts and then commit the result.
```

```ruby
  def total
<<<<<<< HEAD
    (subtotal * (1 + TAX_RATE)).round(2)
||||||| e5019cc
    subtotal * (1 + TAX_RATE)
=======
    subtotal * (1 + tax_rate)
>>>>>>> master
  end
```

There are three sections because the framework sets
`merge.conflictStyle = zdiff3`. The middle one is the merge base.
With it, the conflict reads as two edits to one original line: one
side added `.round(2)`, the other replaced `TAX_RATE` with
`tax_rate`. The resolution is to apply both:

```ruby
  def total
    (subtotal * (1 + tax_rate)).round(2)
  end
```

Git's default style omits the base and shows only the two results,
which leaves the reader to reconstruct what each side intended.

To finish:

1. Edit each conflicted file to its intended content and remove the
   markers.
2. Run the tests. A file can merge cleanly and still be wrong, for
   example when one side renamed a method the other side calls.
3. `git add` each resolved file.
4. `git merge --continue` (or `git rebase --continue`).

`git merge --abort` and `git rebase --abort` return everything to
the state before the operation started. Aborting is always
available and costs nothing.

Both editors present the three versions side by side, which is
easier than markers for anything large. See the
[VS Code](../vscode/source-control.md#merge-conflicts) and
[JetBrains](../jetbrains/source-control.md#history-blame-and-merges)
pages.

### "Ours" and "theirs" swap during a rebase

In a merge, `HEAD` (the top section, "ours") is the branch that was
checked out, and the bottom section ("theirs") is the branch being
merged in.

A rebase replays the feature's commits onto the target, so during a
rebase `HEAD` is the **target** plus whatever has been replayed so
far, and the bottom section is the feature commit being applied:

```ruby
<<<<<<< HEAD
    subtotal * (1 + tax_rate)
||||||| parent of b096c05 (Round order total)
    subtotal * (1 + TAX_RATE)
=======
    (subtotal * (1 + TAX_RATE)).round(2)
>>>>>>> b096c05 (Round order total)
```

The labels say which is which. Read them rather than assuming the
top section is "my work", because during a rebase it is not.

A rebase can also stop more than once, since each replayed commit
can conflict separately. A merge stops once.

### Recorded resolutions

The framework enables `rerere` ("reuse recorded resolution"). Git
remembers how each conflict was resolved, and when the identical
conflict appears again it applies the same resolution and stages
the file:

```console
$ git rebase master
CONFLICT (content): Merge conflict in order.rb
Staged 'order.rb' using previous resolution.
```

Git still stops, so the result can be checked before
`git rebase --continue`. This matters most for a branch that is
rebased repeatedly while it waits for review.

### Fewer conflicts

Conflicts grow with the time a branch spends apart from its target.
The reliable ways to have fewer are organizational: short-lived
branches, small pull requests, rebasing onto the target daily while
a branch is open, and not reformatting files in the same change that
edits them.

## Pushing after history changed

A rebased or amended branch that was already pushed no longer
contains the remote's commits, so a plain push is refused:

```console
$ git push
 ! [rejected]        rounding -> rounding (non-fast-forward)
hint: Updates were rejected because the tip of your current branch is behind
hint: its remote counterpart. If you want to integrate the remote changes,
hint: use 'git pull' before pushing again.
```

The hint is wrong for this case. Pulling would rebase the new
commits onto the old ones or merge the two copies together. The
remote branch has to be **replaced**, which is a force push.

`git push --force` replaces it unconditionally, including any commit
a teammate pushed in the meantime. The safe form is:

```sh
git push --force-with-lease --force-if-includes
```

- **`--force-with-lease`**: replace the remote branch only if it is
  still where this clone's remote-tracking branch says it is. If
  someone else pushed, the push is refused:

    ```console
    $ git push --force-with-lease
     ! [rejected]        rounding -> rounding (stale info)
    ```

- **`--force-if-includes`**: additionally require that the
  remote-tracking branch's tip was actually integrated into the
  local branch. This closes a gap: an editor that fetches in the
  background updates the remote-tracking branch, which would
  otherwise satisfy the lease without the new commits ever having
  been looked at.

The framework aliases the pair as `git pushf`. Plain `--force` has
no remaining use on a branch anyone else can push to.

Force-pushing is for personal branches. Protected branches refuse it
at the code host, which is the enforcement behind "do not rebase
`master`".

The next page, [Rewriting and Recovering](rewriting.md), covers the
commands that change commits on purpose, and how to get back what
they replaced.
