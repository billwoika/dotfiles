# How Git Works

Git is usually learned as a list of commands: `add`, `commit`,
`push`, `pull`, and a handful of incantations for when those fail.
The list works until something unexpected happens, and then it stops
working all at once, because the commands were memorized without the
model underneath them.

The model is small. A git repository is a **store of snapshots** and
a set of **named pointers** into it. Every command either adds
snapshots to the store or moves a pointer. Once that is clear,
rebasing, resetting, detached HEAD, and "your branch has diverged"
stop being incidents and become predictable.

This page builds that model from a real repository. The pages after
it use the model to explain integrating changes, rewriting and
recovering history, worktrees, branching strategies, code hosts, and
running one. The output on this page was produced with Git 2.56.1.

## A repository is a directory

Everything git knows about a project is in the `.git` directory at
its root. There is no server process and no hidden state elsewhere.

```sh
git init orders
cd orders
ls .git
```

```text
config  description  HEAD  hooks  info  objects  refs
```

Three of these matter for the model:

- **`objects/`**: the store. Every version of every file, every
  directory listing, and every commit.
- **`refs/`**: the named pointers. Branches and tags.
- **`HEAD`**: a pointer to the current branch.

The rest of this page is about those three, plus one file that
appears after the first `git add`: `index`.

## Objects: the store of snapshots

A commit is not a diff. It is a complete snapshot of the project,
built from three kinds of object.

```sh
mkdir lib
printf 'class Order\n  def total = items.sum(&:price)\nend\n' > lib/order.rb
printf '# Orders\n' > README.md
git add .
git commit -m 'Add Order model'
```

That commit created five objects. `git cat-file -p` prints any
object, starting here from the commit:

```console
$ git cat-file -p HEAD
tree 858cadfaab2608fde8f7901cc78d29b4b404387d
author Ada Example <ada@example.com> 1798124400 -0500
committer Ada Example <ada@example.com> 1798124400 -0500

Add Order model

$ git cat-file -p 858cadf
100644 blob 3ded947fd7a5ec1ea2c3e173d9746a9aa489270c	README.md
040000 tree d5b200758214c64cac8fca89c96cc7eb07b69cc2	lib

$ git cat-file -p d5b2007
100644 blob fc2edc8acd0a2a82453008ea38d580b171d26be0	order.rb

$ git cat-file -p fc2edc8
class Order
  def total = items.sum(&:price)
end
```

- **Blob**: the contents of one file. No name, no permissions, only
  bytes.
- **Tree**: one directory. A list of names, each pointing at a blob
  or at another tree, with a file mode.
- **Commit**: one snapshot. It points at the tree for the project
  root and records the author, the committer, the message, and the
  **parent** commit or commits.

```mermaid
flowchart LR
    c1["commit 512b023<br/>Add Order model"] --> t1["tree 858cadf<br/>(project root)"]
    t1 -->|README.md| b1["blob 3ded947"]
    t1 -->|lib| t2["tree d5b2007"]
    t2 -->|order.rb| b2["blob fc2edc8"]
```

A fourth kind, the **annotated tag**, is covered under
[Refs](#refs-the-named-pointers).

### Names are hashes of content

Each object's name is a hash of its contents. Nothing assigns the
name; it is computed. Three consequences follow, and most of git's
behavior depends on them.

**Identical content is stored once.** Copying `README.md` to
`COPY.md` and staging it adds no new blob. Both names point at the
same object:

```console
$ cp README.md COPY.md && git add COPY.md
$ git ls-files --stage
100644 3ded947fd7a5ec1ea2c3e173d9746a9aa489270c 0	COPY.md
100644 3ded947fd7a5ec1ea2c3e173d9746a9aa489270c 0	README.md
100644 fc2edc8acd0a2a82453008ea38d580b171d26be0 0	lib/order.rb
```

The same holds across commits. A commit that changes one file in a
project of ten thousand creates one new blob, new trees for the
directories on the path to that file, and one commit. Everything
else is shared with the previous snapshot. That is how "a full
snapshot per commit" stays cheap.

**Objects never change.** Changing a single byte produces a
different hash, which is a different object. No git command edits a
commit. Commands that appear to (`commit --amend`, `rebase`) create
new commits and move a pointer to them. The old ones are still in
the store.

**History is part of the name.** A commit's content includes its
parent's hash:

```console
$ git commit -m 'Copy readme'
$ git cat-file -p HEAD
tree 90169006ccd193737b100d352688f0333b7de6be
parent 512b0232fba9f86774ae123119c0156e9c99132f
author Ada Example <ada@example.com> 1798124400 -0500
committer Ada Example <ada@example.com> 1798124400 -0500

Copy readme
```

So a commit hash identifies the snapshot **and everything before
it**. Two repositories that hold the same commit hash hold identical
history up to that point. The same change applied on top of a
different parent is a different commit with a different hash, which
is why a rebased branch no longer matches the copy that was pushed
earlier.

The hash is SHA-1 by default. Git also supports SHA-256
(`git init --object-format=sha256`), but its documentation states
that "there is no interoperability between SHA-256 repositories and
SHA-1 repositories". The framework leaves the default alone.

### History is a graph

Commits point at their parents, so history is a graph that is walked
backwards. A normal commit has one parent. A merge commit has two or
more. The first commit has none.

Git never stores "the commits on this branch". A branch names one
commit, and its history is whatever is **reachable** from there by
following parent pointers. `git log` does that walk.

## Refs: the named pointers

Nobody types forty-character hashes. A **ref** is a name for one.

```console
$ cat .git/refs/heads/master
512b0232fba9f86774ae123119c0156e9c99132f
```

That file is the entire branch: one line holding the hash of one
commit. Creating a branch writes a file like it. Committing on a
branch writes the new commit's hash into it. Deleting a branch
deletes the file and nothing else; the commits remain in the store.

This is why branches in git are cheap enough to create for a
ten-minute task, and why "merging a branch" and "deleting a branch"
are unrelated operations.

| Ref | Location | Moves when |
|-----|----------|------------|
| Branch | `refs/heads/<name>` | A commit, merge, rebase, or reset happens on it |
| Remote-tracking branch | `refs/remotes/<remote>/<name>` | `git fetch` or `git push` talks to that remote |
| Tag | `refs/tags/<name>` | Never, by convention |

A **lightweight tag** is a ref pointing straight at a commit. An
**annotated tag** (`git tag -a`) is a ref pointing at a tag object,
which carries its own author, date, message, and signature, and
points at the commit in turn. Releases use annotated tags; the
framework's [git configuration](../../../git/configuration.md) signs
them.

Garbage collection moves refs from individual files into a single
`.git/packed-refs` file, so a branch's file may not be there. Reading ref files directly is fine
for learning; scripts should ask git (`git rev-parse master`,
`git for-each-ref`).

### HEAD

`HEAD` records what is checked out. Normally it points at a branch,
not at a commit:

```console
$ cat .git/HEAD
ref: refs/heads/master
```

A new commit takes whatever `HEAD` resolves to as its parent, and
then the branch `HEAD` names is moved to the new commit. That
two-step is all "being on a branch" means.

```mermaid
flowchart RL
    c2["875fcaa<br/>Copy readme"] --> c1["512b023<br/>Add Order model"]
    master(["master"]) -.-> c2
    feature(["feature"]) -.-> c2
    head(["HEAD"]) -.-> master
```

Checking out a commit directly, rather than a branch, writes the
hash itself into `HEAD`:

```console
$ git switch --detach HEAD~1
$ cat .git/HEAD
512b0232fba9f86774ae123119c0156e9c99132f
```

This is **detached HEAD**. Nothing is broken. Commits made here work
normally, but no branch moves to follow them, so switching away
leaves them with no name. They can still be recovered (see
[Nothing is deleted right away](#nothing-is-deleted-right-away)),
and `git switch -c <name>` before leaving gives them a branch. The
state is routine during a rebase, a bisect, and when inspecting an
old release.

## The index: the next commit, in draft

Between the files on disk and the store sits the **index**, also
called the staging area. It is a file, `.git/index`, holding a
complete list of paths and blob hashes: the exact tree the next
commit will record. `git ls-files --stage`, used above, prints it.

That gives three versions of the project at any moment:

| | What it is | Shown by |
|--|-----------|----------|
| **HEAD** | The last commit's snapshot | `git show`, `git log` |
| **Index** | The proposed next snapshot | `git diff --staged` (index against HEAD) |
| **Working tree** | The files on disk | `git diff` (working tree against index) |

`git status` is those two comparisons side by side. In the short
form the framework aliases to `git s`, the first column is the index
against HEAD and the second is the working tree against the index:

```console
$ echo x >> README.md
$ git status -sb
## master
 M README.md
$ git add README.md
$ git status -sb
## master
M  README.md
```

Everyday commands are copies between the three:

| Command | Copies |
|---------|--------|
| `git add <path>` | Working tree to index. The blob is written to the store at this point. |
| `git commit` | Index to a new commit. HEAD's branch moves to it. |
| `git restore --staged <path>` | HEAD to index. Unstages; the file on disk is untouched. |
| `git restore <path>` | Index to working tree. **Discards the uncommitted change on disk.** |
| `git switch <branch>` | The branch's commit to index and working tree. HEAD moves. |

The index is what makes a commit a deliberate selection rather than
"everything that happens to be on disk". `git add -p` stages
individual hunks, so one afternoon's edits can become two coherent
commits. The editors expose the same thing graphically; see the
[VS Code](../vscode/source-control.md#staging-and-committing) and
[JetBrains](../jetbrains/source-control.md#changelists-and-the-staging-area)
source control pages.

`git restore <path>` is one of the few commands in git that destroys
work beyond recovery, because a change that was never staged was
never written to the store. A change that was staged, even once and
even if later unstaged, exists as a blob.

## Remotes: other copies of the store

`git clone` copies a repository's objects and gives the source a
name, `origin`. Every clone is a complete repository with full
history. A code host such as GitHub or Gitea holds one more copy,
with access control and a web interface around it. Git itself treats
that copy as one remote among any number.

A clone keeps two sets of branches:

```console
$ git for-each-ref
875fcaaf32f5b8fe03cfccc44193e4cf39591bd5 commit	refs/heads/master
875fcaaf32f5b8fe03cfccc44193e4cf39591bd5 commit	refs/remotes/origin/HEAD
875fcaaf32f5b8fe03cfccc44193e4cf39591bd5 commit	refs/remotes/origin/feature
875fcaaf32f5b8fe03cfccc44193e4cf39591bd5 commit	refs/remotes/origin/master
```

`refs/heads/master` is the local branch. `refs/remotes/origin/master`
is a **remote-tracking branch**: a record of where `master` was on
`origin` **the last time this clone talked to it**. It is a cached
value, and nothing updates it in the background.

That detail explains a common surprise. After a teammate pushes,
`git status` still reports the branch as up to date, because it
compares two local refs and never contacts the remote:

```console
$ git status -sb
## master...origin/master
$ git fetch
From origin
   875fcaa..5c3872a  master     -> origin/master
$ git status -sb
## master...origin/master [behind 1]
```

The operations that cross the boundary:

- **`git fetch`**: downloads objects the remote has and this clone
  lacks, then moves the remote-tracking branches. Local branches,
  the index, and the working tree are untouched. Fetching is always
  safe.
- **`git push`**: uploads objects and asks the remote to move its
  branch. The remote refuses unless the new commit has the old one
  in its history, so that nobody's commits are dropped. That refusal
  is the "non-fast-forward" rejection.
- **`git pull`**: `git fetch`, followed by integrating the fetched
  branch into the current one. How it integrates is a setting. The
  framework sets `pull.rebase = true`;
  [Rebasing on pull](integrating.md#rebasing-on-pull) explains the
  choice.

A local branch's **upstream** is the remote-tracking branch it is
compared against and pulls from. Cloning sets it for the default
branch, and the framework's `push.autoSetupRemote = true` sets it on
the first push of a new branch. `git branch -vv` shows each branch's
upstream and how far the two have moved apart.

The framework also sets `fetch.prune = true`, so remote-tracking
branches whose branch was deleted on the remote are removed at the
next fetch. Without it, they accumulate. The full list of defaults
is on the [Configuration](../../../git/configuration.md#main-config)
page.

## Nothing is deleted right away

Moving or deleting a ref never removes objects. A commit that no ref
can reach any more is **unreachable**, and it stays in the store
until garbage collection removes it.

Two grace periods apply by default:

- **The reflog.** Git keeps a log, per ref and for `HEAD`, of every
  value the ref has held. Entries are kept for 90 days, or 30 days
  when the commit is no longer reachable from the ref's current
  value. A commit the reflog mentions counts as reachable.
- **Pruning.** `git gc` removes unreachable objects only once they
  are more than two weeks old.

Git runs `git gc --auto` by itself after some commands. It also
compresses the store: objects start as one file each under
`.git/objects/`, and garbage collection combines them into
**packfiles**, where similar objects are stored as deltas against
each other. Snapshots are the model; deltas are a storage
optimization underneath it.

The practical meaning is that committed work is very hard to lose. A
bad rebase, a reset to the wrong commit, a deleted branch: in each
case the commits are still present, and the reflog has their hashes.
[Rewriting and Recovering](rewriting.md#the-reflog) has the
techniques; the handbook's
[Recovering from mistakes](../../../handbook/git-conventions.md#recovering-from-mistakes)
has the short version.

The grace periods are local. A reflog is never pushed or cloned, so
a fresh clone cannot recover what another clone discarded.

## What the model explains

| Surprise | Explanation |
|----------|-------------|
| "Amending changed the commit hash." | Objects never change. Amending writes a new commit and moves the branch to it. |
| "After rebasing, the push was rejected." | The rebased commits have new parents, so new hashes. The remote's branch is not in their history. |
| "Deleting the branch did not delete the work." | A branch is a one-line file. The commits are in the store. |
| "`git status` said up to date, and it was not." | It compares against the remote-tracking branch, a cached value. `git fetch` refreshes it. |
| "A branch from an hour ago shows a teammate's commits." | A branch has no start. Its history is everything reachable from its tip, including the commits it was created on top of. |
| "Detached HEAD." | `HEAD` holds a commit hash instead of a branch name. New commits will have no branch until one is created. |
| "The same fix has different hashes on two branches." | A commit's name includes its parent. Same change, different parent, different commit. |
| "`git restore` lost the change." | It was never staged, so it was never in the store. |

## In this section

The pages that follow are being published one at a time.

- **[Integrating Changes](integrating.md)**: fast-forwards, merge
  commits, rebasing, squashing, cherry-picking, and resolving
  conflicts.
- **[Rewriting and Recovering](rewriting.md)**: amending, fixups,
  interactive rebase, reset, revert, and the reflog.
- **[Worktrees and Parallel Work](worktrees.md)**: several checkouts
  of one repository, and when a stash or a second clone fits better.
- **[Branching Strategies](branching-strategies.md)**: trunk-based development,
  GitHub flow, GitLab flow, Git flow, and release branches compared,
  and the framework's default.
- **[Pull Requests and Code Hosts](code-hosts.md)**: what a pull
  request is, and how GitHub, GitLab, Bitbucket, and Gitea differ.
- **[Running a Code Host](running-a-code-host.md)**: Gitea on a home
  network, set up securely, as a way to learn what administering an
  organization on any host involves.
- **Development and Testing Environments** (forthcoming): preview
  and staging environments, and how they map to branches.

The framework's own git settings are documented under
[Git](../../../git/index.md): [Configuration](../../../git/configuration.md)
and [Tool-Enforced Practices](../../../git/tool-enforced-practices.md).
