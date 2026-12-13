# Source Control in JetBrains IDEs

A JetBrains IDE runs the same `git` executable as the terminal, so the
framework's [git configuration](../../../git/configuration.md) applies
to every commit made from it. On top of git, though, the IDE keeps
some state of its own: changelists, shelves, Local History, commit
checks. Those are where the IDE and the terminal can drift apart, and
most of this page is about keeping them in step.

The structure follows [Source Control in VS Code](../vscode/source-control.md),
so the two can be compared section by section. The facts are taken
from JetBrains' documentation for the 2026.3 releases.

## The same git, configured once

**Settings | Version Control | Git | Path to Git executable** names
the `git` the IDE runs; by default it is detected from the `PATH`.
Because the IDE runs the real executable, the framework's
configuration carries over:

- **Identity by directory.** The `includeIf` rules that select the
  work or personal identity from the
  [repository's location](../../../git/configuration.md#profile-files)
  select it for IDE commits too.
- **Pull, fetch, and merge behavior** set in git's configuration
  (`fetch.prune`, `merge.conflictStyle = zdiff3`, `rebase.updateRefs`)
  apply to the git commands the IDE runs.
- **Hooks.** "If there are Git hooks stored in `.git/hooks`, they are
  executed automatically during commit operations." Because git runs
  them, a `core.hooksPath` setting is honored the same way, and the
  framework's
  [lefthook](../../../git/tool-enforced-practices.md#pre-commit-hooks-via-lefthook)
  checks run on IDE commits.
- **Line endings and attributes.** `.gitattributes` and `core.autocrlf`
  behave the same, because git applies them.

Two IDE controls can skip the hooks: a **Run Git hooks** checkbox in
each commit's options, and **Do not run Git commit hooks** under
**Settings | Advanced Settings | Version Control. Git**, which disables
them for the whole IDE. The framework's position is the same as for
VS Code's *Commit (No Verify)*: leave both alone. The hooks are the
contract, and a commit that skips them is a commit CI will reject
later.

### Signing

The framework signs every commit with
[SSH keys](../../../git/configuration.md#commit-signing-with-ssh-keys)
through `commit.gpgsign = true` and `gpg.format = ssh` in git's
configuration. JetBrains' documentation covers only GPG signing,
through the **Configure GPG Key** button on the Git settings page.
SSH signing still works from the IDE, because git performs the
signing according to its own configuration; the IDE neither shows nor
controls it.

Under the framework, leave **Configure GPG Key** unused. It sets up
GPG, which the framework does not use. JetBrains' issue tracker has
reports of SSH signing failing from the IDE when the IDE cannot reach
the SSH agent or prompt for a key's passphrase, which is the
environment problem in the next section.

## When the IDE and the terminal disagree

A commit that succeeds in the terminal and fails from the IDE, or the
reverse, is almost always an environment difference. Hooks and signing
run as children of the IDE, with
[the IDE's environment](index.md#where-the-environment-comes-from),
not the integrated terminal's.

- **A hook cannot find a tool.** The hook calls a linter that mise
  provides. An IDE launched from the desktop has the login shell's
  environment captured once from the home directory, which normally
  includes mise's shims, but not anything that changed since the IDE
  started.
- **A hook needs a project variable.** Variables from the project's
  `mise.toml` `[env]` block or `.envrc` are not in the environment of
  an IDE launched from the desktop. A hook that depends on one fails
  only in the IDE. Launching with `pycharm .` or `rubymine .` from the
  project directory fixes it; a hook that does not depend on project
  variables is better still.
- **Signing fails.** SSH signing needs `SSH_AUTH_SOCK`. A failure in
  the IDE alone usually means the IDE started before the agent was
  available. Confirm the agent is running, then quit and restart the
  IDE fully.

The **Console** tab of the Version Control tool window appears when
the IDE runs version control commands, and shows each git command and
its output, including hook output. It is the first place to look when
a commit from the IDE fails.

## Changelists and the staging area

This is the largest difference between JetBrains IDEs and every other
git client, and the framework takes a position on it.

By default, a JetBrains IDE does not use git's staging area (the
index). It tracks pending work in **changelists**: named groups of
changes, kept by the IDE, where "modified files are staged
automatically". Selecting files, chunks, or individual lines in the
Commit tool window decides what goes into a commit, and unselected
changes stay in their changelist for later. Changelists can hold
different chunks of the same file, and one can be made **active** so
that new edits land in it.

The alternative is **Settings | Version Control | Git | Enable staging
area**, which makes the Commit tool window work with git's index
directly: files and chunks are staged and unstaged, staged chunks show
a hollow marker in the editor gutter, and **Compare HEAD, Staged and
Local Versions** opens a three-way view for staging part of a line.

The framework recommends **enabling the staging area**. The reason is
the one that runs through this whole page: the IDE and the terminal
should agree. With the staging area on, `git add -p` in the terminal
and a staged chunk in the IDE are the same operation on the same
index, `git status` and the Commit tool window show the same thing,
and work can move between the two at any point. Changelists are state
that exists only inside the IDE; the terminal cannot see them, and a
partial `git add` made outside the IDE does not fit the changelist
model.

Changelists remain a sound choice for an engineer who does all of
their git work inside the IDE. They are better than the index at one
thing: keeping several unrelated pieces of work separate in one
working tree for a long time.

Before switching, commit or stash pending work. JetBrains'
documentation is inconsistent about what happens to existing
changelists when the staging area is enabled: the commit guide says
they are saved, and the settings reference says they are deleted.

## Commit checks

The Commit tool window's options (the gear beside the commit button)
include **Commit Checks**, actions the IDE performs on the files before
committing them:

- **Code-changing checks:** Reformat code, Rearrange code, Optimize
  imports, and Cleanup (applying quick-fixes from an inspection
  profile).
- **Advisory checks:** Analyze code (runs an inspection profile on the
  modified files), Check TODO, and **Run Configuration**, which runs a
  chosen run configuration, typically tests, as a check.

The advisory checks can be set to **Run advanced checks after a commit
is done**, in which case the commit goes through even if they fail.

The framework's position follows from
[Actions on Save](settings.md#actions-on-save): **turn the
code-changing checks off**. A reformat applied by the IDE at commit
time puts changes into the commit that the engineer never reviewed,
made by a formatter that is not the project's. The pre-commit hook
runs the project's formatter and linter at the project's versions, and
it is the authority. The advisory checks are a personal choice:
Analyze code and Check TODO change nothing and can catch something,
at the cost of a slower commit.

## Shelf, stash, and Local History

The IDE offers three ways to set work aside, and only one of them is
git's.

- **Stash** is git's own. "Stashes are generated by Git, and can be
  applied from within PyCharm, or outside it." A stash made in the IDE
  appears in `git stash list`, and the reverse.
- **Shelf** is the IDE's. "Patches with shelved changes are generated
  by PyCharm and are also applied through the IDE." Shelves can hold a
  selection of changes rather than all of them, and are stored in
  `.idea/shelf/`, which is [never committed](settings.md#what-to-commit-from-idea).
- **Local History** is not a way to set work aside but a safety net.
  The IDE records the project's state as files change, including
  changes made outside the IDE, and can restore a deleted file or an
  earlier version of one even when nothing was committed. It keeps 5
  working days by default and is cleared when a new IDE version is
  installed; JetBrains is explicit that it "is not a replacement for
  proper version control".

The framework prefers **stash** for the same reason as the staging
area: it is visible from the terminal and survives a change of
editor. The update setting **Clean working tree using** (Stash or
Shelve), used when the IDE updates a branch with local changes, should
be set to Stash for the same reason. Local History is worth knowing
about precisely because it is the one recovery tool that works when
git has nothing.

## History, blame, and merges

This is where the IDE is clearly better than the terminal, and where
the framework recommends using it.

- **The Log tab** of the Git tool window shows every branch and commit,
  with filters by branch, author, path, and text, and a commit details
  pane that includes the signature status. Its context menu covers
  operations that are awkward from the command line: an interactive
  rebase started from a selected commit, **Reset Current Branch to
  Here**, **Drop Commits**, and **Push All up to Here**.
- **Annotations**, from the editor gutter's context menu, are git
  blame inline, and from an annotation the commit that introduced a line is
  one click away.
- **The merge tool** shows the local and incoming versions on either
  side of an editable result. **Apply All Non-Conflicting Changes**
  merges everything that does not conflict in one action, and
  **Resolve simple conflicts** handles changes to different parts of
  the same line, which are left for explicit review rather than
  applied with the rest.
  It is also available to git from the terminal through the launcher's
  `merge` command, described in
  [How JetBrains IDEs Work](index.md#the-command-line).

As in VS Code, the terminal stays the tool for anything outside these:
`git bisect`, scripted history queries, and operations that should be
exactly reproducible in a runbook.

## Settings worth changing

On **Settings | Version Control | Git**:

| Setting | Recommendation | Why |
|---------|----------------|-----|
| Enable staging area | On | [The IDE and the terminal share one index](#changelists-and-the-staging-area) |
| Update method | Rebase | Matches the framework's `pull.rebase = true`; the IDE's update method is its own setting |
| Clean working tree using | Stash | Visible from the terminal, unlike a shelf |
| Protected branches | The default branch, at least | Blocks force-pushing to them from the IDE; stored in `.idea/vcs.xml`, so it is shared with the team |
| Fetch remote changes automatically | Personal choice | Fetches every 20 minutes in the background; fetching never changes local branches |
| Configure GPG Key | Leave unused | The framework [signs with SSH through git](#signing) |

**Load branch protection rules from GitHub** keeps the protected list
in sync with the repository's rules on GitHub, which is preferable to
maintaining two lists by hand.

## Code hosts and pull requests

The bundled GitHub and GitLab plugins add pull request and merge
request review, and require an account per host in the IDE's
settings. Those accounts are IDE-level, shared by every project the
IDE opens, which is part of the
[shared-configuration limitation](applications.md#work-and-personal-without-profiles)
of the JetBrains model: a work account added for work repositories is
present when personal repositories are open.

Pushing and pulling do not depend on these accounts. The IDE runs git,
and git uses the repository's remote and the framework's SSH
configuration, so the work and personal SSH identities route the same
way they do in the terminal. The accounts matter only for the review
features, and an engineer who keeps the tenants strictly apart can
leave them unconfigured and review pull requests in the browser or
with `gh`.

## Where the framework draws the line

- **The IDE runs the framework's git**, so identity, signing, and
  hooks need no IDE configuration; leave the hook and GPG controls
  alone.
- **Staging area on**, so the IDE and the terminal see the same index.
- **Stash, not shelf**, for work set aside.
- **Code-changing commit checks off**; the hook formats and lints.
- **Use the IDE for history, blame, and merges**, where it is better
  than the terminal.
- **Launch from a terminal** when a hook or signing fails only in the
  IDE, and check the Console tab first.
