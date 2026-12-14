# Source Control in VS Code

VS Code does not implement git. Its Source Control view is a front
end to the `git` executable installed on the machine, the same one
the terminal uses. Every commit made from the editor runs `git
commit`, with the user's git configuration, the repository's hooks,
and the signing setup the framework configures.

That is the most important fact on this page, because it means the
framework's git setup applies in the editor without any VS Code
configuration, and it explains the one way the editor and the
terminal can disagree: they run the same git in different
environments.

## The same git, configured once

VS Code finds `git` on the PATH, or at the location given by the
machine-scoped `git.path` setting. Because it runs the real
executable, everything in the framework's
[git configuration](../../../git/configuration.md) applies:

- **Identity by directory.** The `includeIf` rules that select the
  work or personal identity from the repository's location select it
  for commits made in VS Code too.
- **Signing.** The framework sets `commit.gpgsign = true` with
  [SSH signing](../../../git/configuration.md#commit-signing-with-ssh-keys),
  so editor commits are signed without further configuration.
  VS Code's own `git.enableCommitSigning` (off by default) adds `-S`
  to its commits and is redundant under the framework.
- **Hooks.** A commit from the Source Control view runs the
  repository's hooks, including the framework's
  [lefthook](../../../git/tool-enforced-practices.md#pre-commit-hooks-via-lefthook)
  checks. The *Commit (No Verify)* command, which skips them, appears
  only when `git.allowNoVerifyCommit` is enabled. It is off by
  default, and the framework recommends leaving it off: the hooks are
  the contract.
- **Line endings and attributes.** `.gitattributes` and
  `core.autocrlf` behave the same, because git applies them.

The one part of the git configuration VS Code does not use is the
pager. The framework's delta configuration formats diffs in the
terminal; the editor draws its own diff views.

## When the editor and the terminal disagree

A commit that succeeds in the terminal and fails from the Source
Control view, or the reverse, is almost always an environment
difference. Hooks run as children of VS Code, with
[VS Code's environment](index.md#where-the-environment-comes-from),
not the integrated terminal's.

- **A hook cannot find a tool.** The hook calls a linter that mise
  provides, and VS Code's environment lacks the shims. Launched from
  the desktop, VS Code resolves the login shell's environment once at
  startup, which normally includes them; a change to the shell
  configuration since VS Code started is not picked up until it is
  fully restarted.
- **A hook needs a direnv variable.** VS Code launched from the
  desktop never has direnv's per-project variables. A hook that
  depends on one fails only in the editor. Launching with `code .`
  from the project directory fixes it; a hook that does not depend on
  project environment variables is better still.
- **Signing fails.** SSH signing needs `SSH_AUTH_SOCK`. The
  framework's `~/.profile` exports it for the agent, and the resolved
  login shell environment carries it into VS Code. A signing failure
  in the editor alone means VS Code started before the agent was
  available. Confirm the agent is running, then quit and restart
  VS Code fully.

The Output panel's **Git** channel shows every git command VS Code
ran and its full output, including hook output. It is the first
place to look when a commit from the editor fails.

## Staging and committing

The Source Control view (++ctrl+shift+g++) lists changed files.
Clicking a file opens a diff against the index.

**Partial staging is where the editor is strongest.** Selecting lines
in the diff and running **Stage Selected Ranges** (from the context
menu or the Command Palette) stages exactly those lines. Building a
focused commit out of a messy working tree is faster here than with
`git add -p`, and the result is visible as it is built.

**Smart Commit.** When nothing is staged and the commit button is
pressed, VS Code asks whether to stage and commit everything.
`git.enableSmartCommit` (off by default) skips the question. The
framework recommends leaving it off. Committing everything by
default is how unrelated changes and stray debugging edits end up in
the same commit.

**Commit messages.** Pressing commit with an empty message opens a
full editor for the message (`git.useEditorAsCommitInput`, on by
default), which is the right place to write a subject and a body.
`git.inputValidation` is off by default; turned on, it warns when the
subject exceeds 50 characters and other lines exceed 72
(`git.inputValidationSubjectLength` and `git.inputValidationLength`),
which are the same limits as the framework's
[commit message conventions](../../../handbook/git-conventions.md#commit-messages).
It is a reasonable user setting.

**After committing.** `git.postCommitCommand` defaults to `none`.
Setting it to `push` or `sync` pushes every commit immediately, which
removes the chance to amend, squash, or reorder before sharing. The
framework recommends the default.

**Protected branches.** `git.branchProtection` lists branches that
VS Code should not commit to directly. It is empty by default; with
it set, VS Code prompts before a commit to a listed branch. It is a
local guard and does not replace the server-side branch protection
described in [Tool-Enforced Practices](../../../git/tool-enforced-practices.md#branch-protection-via-gh-cli).

## History and blame

- **Blame in the status bar** (`git.blame.statusBarItem.enabled`, on
  by default) shows the commit that last changed the current line.
- **Blame in the editor** (`git.blame.editorDecoration.enabled`, off
  by default) shows it at the end of each line, in the style of
  GitLens. Useful when reading unfamiliar code, distracting when
  writing; it suits a toggle or a profile rather than a permanent
  setting.
- **The Timeline view**, in the Explorer, lists the commits that
  touched the current file, each opening a diff.

## Merge conflicts

Conflicted files appear under **Merge Changes**. In the editor, each
conflict shows inline actions to accept the current change, the
incoming change, or both.

For anything beyond a trivial conflict, the **merge editor** is
clearer: a three-way view with the two sides above and the result
below. Right-click a conflicted file and choose **Open in Merge
Editor**, or set `git.mergeEditor` to open it automatically for
conflicted files (off by default).

The framework sets git's `merge.conflictStyle` to `zdiff3`, which
includes the common ancestor in conflict markers. The ancestor is
what turns "two versions" into "what each side changed", in the
editor as in the terminal.

## Where the editor wins, and where the terminal does

The framework's position, from the
[editor positions](../../../tools/editors.md#source-control-integration):

| The editor is better for | The terminal is better for |
|--------------------------|----------------------------|
| Staging selected lines into a focused commit | Interactive rebase, fixups, and history surgery |
| Reading a diff while editing | Bulk branch operations |
| Three-way merge conflict resolution | `git bisect` and anything scripted |
| Blame while reading code | Anything that must be repeatable or shared as a command |
| Reviewing pull requests inline, through an extension | Recovering from mistakes (`git reflog`) |

Neither replaces the other. An engineer who can only use the Source
Control view cannot recover from the situations it gets them into,
and one who refuses it does partial staging and conflict resolution
the slow way.

## Code hosts and pull requests

Pull request review, issue lists, and checks come from the code
host's extension: **GitHub Pull Requests and Issues**
(`GitHub.vscode-pull-request-github`) for GitHub, and the code host's
own extension for GitLab, Bitbucket, or Azure DevOps. These are
exactly the extensions the [tenant-first profile scheme](profiles.md#why-tenant-comes-first)
separates: the work code host's extension in work profiles, the
personal account's in personal profiles.

## Recommended user settings

Everything on this page is a user-level choice; none of it belongs in
a project's `.vscode/settings.json`.

```jsonc
// User settings
"git.inputValidation": true,             // warn on subjects over 50, lines over 72
"git.branchProtection": ["main", "master"],
"git.enableSmartCommit": false,          // the default, stated for clarity
"git.allowNoVerifyCommit": false,        // the default: hooks always run
"git.postCommitCommand": "none"          // the default: push deliberately
```

The next page, Devcontainers, covers what changes when the editor's
backend, and git with it, runs inside a container.
