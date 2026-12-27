# Pull Requests and Code Hosts

Git has no pull requests. It has commits, branches, and remotes, as
[How Git Works](index.md) describes, and nothing in it knows what a
review or an approval is. Those belong to the **code host**: GitHub,
GitLab, Bitbucket, Gitea, and others. A code host is a git remote
with a web application around it that adds identity, permissions,
review, automation, and a button that performs the merge.

The four hosts on this page do the same job with different words
and different defaults. An engineer who understands the job can move
between them in an afternoon. This page describes the job first,
then compares how each host does it.

The comparison is by feature and vocabulary, taken from each
vendor's documentation in December 2026. It covers the hosted
services GitHub, GitLab, and Bitbucket Cloud, and self-hosted Gitea
28. Several features are limited to paid plans on the hosted
services; the tables say what exists, not what each plan includes.

## What a pull request is

A pull request is a record on the host that says: "merge this branch
into that one". Everything else hangs off that record.

```mermaid
flowchart LR
    push["Push a branch"] --> open["Open the request<br/>(often as a draft)"]
    open --> checks["Checks run<br/>on every push"]
    open --> review["Review:<br/>comments, approvals"]
    checks --> gate{"Rules satisfied?"}
    review --> gate
    gate -- "no" --> update["Push more commits"] --> checks
    gate -- "yes" --> merge["Merge<br/>(method chosen here)"]
    merge --> delete["Delete the branch"]
```

- **Source and target.** A branch to merge and a branch to merge it
  into. The host shows the difference between them and recomputes it
  on every push.
- **Conversation.** Comments on the request and on individual lines,
  suggested changes, and the review verdicts: approve, request
  changes, or comment.
- **Checks.** Results reported against the head commit by CI and
  other tools.
- **Rules.** The target branch's protection settings decide what
  must be true before the merge button works.
- **The merge.** The host performs one of the operations from
  [Integrating Changes](integrating.md): a merge commit, a rebase, or
  a squash. Which ones are offered is a repository setting.

The request is tied to the **branch**, not to a set of commits.
Pushing to the branch updates the request, including a
[force push](integrating.md#pushing-after-history-changed) after a
rebase. Whether to rebase a branch that is under review is a team
convention: it gives a cleaner result and makes "what changed since
the last review" harder to see. Fixup commits during review,
squashed before merge, serve both needs (see
[Fixups and interactive rebase](rewriting.md#fixups-and-interactive-rebase)).

What makes a pull request good, how large it should be, and how to
review one are covered in the handbook:
[Pull requests](../../../handbook/git-conventions.md#pull-requests)
and [Code Review](../../../handbook/code-review.md).

### Branches or forks

There are two ways to get a branch in front of reviewers.

- **Shared repository.** Everyone on the team can push branches to
  the same repository and opens requests between branches. Simple,
  and the normal model inside a company.
- **Fork.** A contributor without write access copies the repository
  to their own account, pushes there, and opens a request from the
  fork to the original. This is the open source model. It costs
  extra setup (a second remote, conventionally `upstream`) and
  restricts what CI can safely do, since the code comes from someone
  untrusted.

### Getting a request's code locally

GitHub, GitLab, and Gitea publish each request's head as a git ref,
so it can be fetched without adding the author's fork as a remote:

```sh
# GitHub and Gitea
git fetch origin pull/42/head:review-42

# GitLab
git fetch origin merge-requests/42/head:review-42
```

The hosts' command-line tools wrap this: `gh pr checkout 42`,
`glab mr checkout 42`. Combined with a
[worktree](worktrees.md), a request can be run and tested without
touching work in progress:

```sh
git fetch origin pull/42/head:review-42
git worktree add ../orders.worktrees/review-42 review-42
```

Bitbucket Cloud's documentation describes no such ref; there, fetch
the source branch by name.

## The enforcement layer

Conventions hold when the host enforces them. Every host can
protect a branch, and the same handful of rules matters on each:

- **No direct pushes.** Changes reach the branch only through a
  request.
- **Required approvals.** A minimum number of reviewers, optionally
  dismissed when new commits arrive.
- **Required checks.** CI must pass on the head commit.
- **No force pushes and no deletion.**
- **Restricted merge methods**, for teams that want linear history.
- **Signed commits**, where the team signs.
- **Rules apply to administrators too.** A protection that the
  repository's owner can bypass in a hurry protects very little.

The framework scripts these for GitHub in
[Tool-Enforced Practices](../../../git/tool-enforced-practices.md#branch-protection-via-gh-cli).
The point of scripting is that protection is configuration, and
configuration that exists only as clicks in a settings page is
neither reviewed nor reproducible.

## The same job, four vocabularies

| | GitHub | GitLab | Bitbucket Cloud | Gitea |
|--|--------|--------|-----------------|-------|
| The request | Pull request | Merge request | Pull request | Pull request |
| Not ready for review | Draft | Draft | Draft | Work in progress (`WIP:` title prefix) |
| Top of the hierarchy | Organization (under an enterprise account) | Group, with subgroups | Workspace | Organization |
| Holds the code | Repository | Project | Repository, grouped into projects | Repository |
| Groups of people | Teams | Group membership | Groups | Teams |
| Repository roles | Read, Triage, Moderate, Write, Maintain, Admin | Guest, Planner, Reporter, Developer, Maintainer, Owner, and others | Read, Write, Admin | Read, Write, Admin, with per-unit team permissions |
| Branch protection | Branch protection rules; rulesets | Protected branches (branch rules), approval rules, push rules | Branch restrictions: branch permissions and merge checks | Branch protection rules |
| Code owners file | `CODEOWNERS` in `.github/`, the root, or `docs/` | `CODEOWNERS` in the root, `docs/`, or `.gitlab/` | `.bitbucket/CODEOWNERS` | `CODEOWNERS` in the root, `docs/`, or `.gitea/` |
| Built-in CI | GitHub Actions | GitLab CI/CD | Bitbucket Pipelines | Gitea Actions |
| CI configuration | `.github/workflows/` | `.gitlab-ci.yml` | `bitbucket-pipelines.yml` | `.gitea/workflows/` |
| Self-hosted CI worker | Self-hosted runner | GitLab Runner | Runner | Gitea Runner |
| Queued merging | Merge queue | Merge trains | Merge queues | None in version 28 |
| Merge when checks pass | Auto-merge | Auto-merge | Automatic merge when builds pass | Auto merge when all checks succeed |
| Request head as a git ref | `refs/pull/N/head` | `refs/merge-requests/N/head` | Not documented | `refs/pull/N/head` |
| Official command-line tool | `gh` | `glab` | None found | `gt` |
| Vendor's self-hosted edition | GitHub Enterprise Server | GitLab Self-Managed | Bitbucket Data Center | Gitea itself |

Three of these words cause most of the confusion when moving
between hosts:

- **"Project"** is the repository in GitLab and a folder of
  repositories in Bitbucket.
- **"Merge request"** and "pull request" are the same thing. GitLab
  named it for what the maintainer does, GitHub for what the
  contributor asks.
- **"Runner"** is the machine that executes CI jobs on all four.
  Hosted services provide them; a self-hosted instance needs at
  least one, which the next page sets up.

Gitea's command-line tool changed recently. `gt` is the current
official client, and the older `tea` is archived. Its CI worker was
likewise renamed from `act_runner` to Gitea Runner; older tutorials
use the old names.

## Merge methods by host

The four operations from
[Integrating Changes](integrating.md#the-four-compared) appear on
each host under different labels.

| Git operation | GitHub | GitLab | Bitbucket Cloud | Gitea |
|---------------|--------|--------|-----------------|-------|
| Merge commit (`--no-ff`) | Create a merge commit | Merge commit | Merge commit | Create merge commit |
| Fast-forward only | Not offered | Fast-forward merge | Fast forward | Fast-forward only |
| Rebase, then fast-forward | Rebase and merge | Fast-forward merge, after rebasing | Rebase, fast-forward | Rebase, then fast-forward |
| Rebase, then merge commit | Not offered | Merge commit with semi-linear history | Rebase, merge | Rebase, then create merge commit |
| Squash | Squash and merge | A separate setting, combined with the method | Squash; Squash, fast-forward only | Create squash commit |

Differences worth knowing before relying on one:

- **GitLab treats squash as a separate switch.** A project has one
  merge method and, independently, a squash setting: do not allow,
  allow, encourage, or require. Squash combined with the merge
  commit method produces two commits, the squashed one and a merge
  commit.
- **GitLab's semi-linear method** creates a merge commit for every
  request and only allows the merge when a fast-forward would have
  been possible. History reads linearly along the first parent and
  each feature stays visible as a unit, which is the one compromise
  between the two camps on the
  [Rebase or merge?](../../../handbook/git-conventions.md#rebase-or-merge)
  question.
- **GitHub's "Rebase and merge" always rewrites.** Its documentation
  says it "always updates the committer information and creates new
  commit SHAs", so commits land without the author's signature
  verification even when a fast-forward was possible.
- **Bitbucket Cloud lets a repository set the default strategy.**
  Its documentation describes no way to remove strategies from the
  list, so "squash only" is a convention there, not a rule.
- **Gitea enables every style on a new repository** and defaults to
  a merge commit. A team that wants linear history turns the others
  off in the repository's settings.

## What each host can enforce

| Rule | GitHub | GitLab | Bitbucket Cloud | Gitea |
|------|--------|--------|-----------------|-------|
| Changes only through a request | Yes | Yes: push allowed to no one | Yes: merge access through pull requests | Yes: push disabled |
| Minimum approvals | Yes | Yes, through approval rules | Yes, as a merge check | Yes |
| Required CI result | Required status checks | "Pipelines must succeed" | Minimum successful builds | Status check patterns |
| Block force pushes | Yes, by default on protected branches | Yes, unless explicitly allowed | Yes | Yes |
| Require signed commits | Yes | Yes, as a push rule | Yes, for the whole repository | Yes |
| Require linear history | Yes, or a required merge type in a ruleset | By choosing the fast-forward merge method | Not documented | By limiting the enabled merge styles |
| Require code owner approval | Yes | Yes | Owners are added as reviewers; a requirement is not documented | Yes |

Two cautions on reading this table:

- **On Bitbucket Cloud, merge checks only warn by default.** Its
  documentation states that with unresolved checks users are
  warned "but they'll still be able to merge", unless the workspace
  is on a plan that offers "Prevent a merge with unresolved merge
  checks". A check
  that warns is advice, not enforcement.
- **A required check is matched by name.** On Gitea, for example,
  the status a workflow reports is named after the workflow, the
  job, and the event (`ci / test (pull_request)`), and the
  protection rule has to name it exactly. A rule that requires a
  check nothing ever reports blocks every merge. After configuring
  required checks on any host, open a test request and confirm the
  rule both blocks and unblocks.

### Signed commits

All four verify signatures and mark commits as verified, and all
four accept SSH signatures as well as GPG, which is what the
framework's [configuration](../../../git/configuration.md#commit-signing-with-ssh-keys)
uses. Each host has its own rules for registering the key. GitLab,
for example, requires the key's usage type to include signing and
the committer email to match a verified address on the account.
Bitbucket Cloud verifies only commits pushed from the command line.

### Stacked requests

A stack is a series of requests where each targets the branch of
the one below, used to keep a large change reviewable in
[small pieces](branching-strategies.md#making-short-branches-possible).

- **GitHub** documents stacked pull requests natively.
- **GitLab** detects stacks automatically and, separately, supports
  explicit merge request dependencies.
- **Gitea** supports dependencies between pull requests and issues,
  which block a merge until the dependency is closed.
- **Bitbucket Cloud** documents neither.

Any host works with a stack built by hand: open each request against
the branch below it, and retarget after the lower one merges. The
framework's `rebase.updateRefs` setting keeps the local branches in
step (see [Stacked branches](integrating.md#stacked-branches)).

## Gitea and Forgejo

Gitea is open source and small enough to run on a spare machine,
which is why the next page uses it. Forgejo is the other name that
appears in the same conversations. Its own account is that it "was
created in October 2022 after a for profit company took over the
Gitea project", began as a soft fork, and that "a decision was made
in early 2024 to become a hard fork". The two are now separate
projects. Guides written for one do not reliably apply to the
other.

## Staying portable

A team's host is rarely chosen by its engineers and occasionally
changes. Three habits keep that cheap.

- **Keep logic out of the CI file.** A workflow that runs
  `mise run lint` and `mise run test` moves between hosts by
  rewriting twenty lines. A workflow with the build written out in
  the host's own syntax does not.
  [Bootstrapping a Project](../bootstrapping.md#9-ci-and-branch-protection)
  sets projects up this way.
- **Script the settings.** Branch protection, merge methods, and
  team permissions applied through the host's API or command-line
  tool are documented by the script and can be reapplied.
- **Keep decisions in the repository.** A pull request description
  lives on the host and is lost in a migration unless exported. The
  commit message is in git and goes everywhere the history goes.

The next page, [Running a Code Host](running-a-code-host.md), installs Gitea and
works through the administration that the settings pages on this
page's hosted services normally hide.

## Sources

- GitHub: [About merge methods](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/configuring-pull-request-merges/about-merge-methods-on-github),
  [About protected branches](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches),
  [About rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets),
  [Checking out pull requests locally](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/reviewing-changes-in-pull-requests/checking-out-pull-requests-locally).
- GitLab: [Merge methods](https://docs.gitlab.com/user/project/merge_requests/methods/),
  [Protected branches](https://docs.gitlab.com/user/project/repository/branches/protected/),
  [Code Owners](https://docs.gitlab.com/user/project/codeowners/).
- Bitbucket Cloud: [Merge a pull request](https://support.atlassian.com/bitbucket-cloud/docs/merge-a-pull-request/),
  [Use branch permissions](https://support.atlassian.com/bitbucket-cloud/docs/use-branch-permissions/),
  [Suggest or require checks before a merge](https://support.atlassian.com/bitbucket-cloud/docs/suggest-or-require-checks-before-a-merge/).
- Gitea: [Protected branches](https://docs.gitea.com/usage/access-control/protected-branches),
  [Code owners](https://docs.gitea.com/usage/repository/code-owners),
  [Permissions](https://docs.gitea.com/usage/access-control/permissions).
  Gitea's merge style labels and the `refs/pull/N/head` ref were
  confirmed on a local Gitea 28.5.0 instance.
- Forgejo: [Forgejo forks its own path forward](https://forgejo.org/2024-02-forking-forward/).
