# Branching Strategies

The earlier pages in this section describe one engineer's
repository. A team has one more problem: many people changing the
same code, and one history that has to stay releasable. A
**branching strategy** is the team's agreement about how that works.

Every strategy answers the same four questions:

1. **Which branches are permanent**, and what does each one mean?
2. **How long does work stay apart** from the shared line before it
   is integrated?
3. **Where are releases built from?**
4. **How does a fix reach a version that is already released?**

The named strategies (trunk-based development, GitHub flow, GitLab
flow, Git flow) are sets of answers. This page describes each from
its primary source, compares them in two tables, and then states the
framework's default and where that default is wrong.

## The variable that matters

Most of the difference between strategies comes down to the second
question: **integration delay**, the time between writing a change
and merging it with everyone else's.

Delay has a cost that grows faster than the delay itself. Two
branches that are a day old rarely conflict. Two branches that are a
month old have each been built on assumptions the other has changed,
and the [conflicts](integrating.md#conflicts) git reports are the
smaller part of the problem. The larger part is the combination that
merges cleanly and does not work, discovered at the end, when the
context is gone.

Integrating early has its own cost. Work reaches the shared line
before the feature is finished, so the team needs a way to ship
incomplete code safely, and tests good enough to trust a merge
without a manual stabilization phase.

Each strategy is a position on that trade.

## Trunk-based development

**Source**: [trunkbaseddevelopment.com](https://trunkbaseddevelopment.com/)
and DORA's [trunk-based development](https://dora.dev/capabilities/trunk-based-development/)
capability.

There is one permanent branch, the trunk. Everyone integrates into
it at least daily. The reference site's summary is that developers
"collaborate on code in a single branch called 'trunk'" and "resist
any pressure to create other long-lived development branches".

```mermaid
flowchart LR
    t1((•)) --> t2((•)) --> t3((•)) --> t4((•)) --> t5((•)) --> t6((•))
    t1 --> a1((•)) --> t3
    t3 --> b1((•)) --> t5
    t4 --> r1["release 1.4"]
    r1 --> r2((•))
    t6 -. "cherry-pick fix" .-> r2
```

- **Feature work**: committed straight to the trunk by very small
  teams, or on branches that last hours to a day or two and belong
  to one engineer.
- **Releases**: either built from the trunk directly, or from a
  release branch cut just before the release. Release branches
  receive fixes only, and are deleted some time after the release.
- **Fixes to a release**: made on the trunk first, then
  [cherry-picked](integrating.md#cherry-pick) to the release branch.
  The trunk never lags behind a release.
- **Unfinished work**: hidden behind feature flags, or introduced
  gradually with branch by abstraction (see
  [Making short branches possible](#making-short-branches-possible)).

DORA's research found that teams perform better on delivery speed
and stability when they "have three or fewer active branches", "merge
branches to trunk at least once a day", and "don't have code freezes
and don't have integration phases". The same page lists what blocks
adoption, and the first item is "an overly heavy code-review
process".

**Fits**: services deployed continuously, teams with fast and
trustworthy automated tests.

**Costs**: demands that test suite, demands discipline about small
changes, and moves complexity from branches into the code as feature
flags, which then need removing.

## GitHub flow

**Source**: GitHub's [GitHub flow](https://docs.github.com/en/get-started/using-github/github-flow)
documentation.

One permanent branch. All work happens on a branch created from it,
goes through a pull request, and is merged back. The documented
steps are: create a branch, make changes, create a pull request,
address review comments, merge, delete the branch.

```mermaid
flowchart LR
    m1((•)) --> m2((•)) --> m3((•)) --> m4((•))
    m1 --> f1((•)) --> f2((•)) --> m3
    m2 --> g1((•)) --> m4
```

GitHub describes it as "a lightweight, branch-based workflow". It
says nothing about releases, environments, or versions, which is
both its strength and its limit. In practice the default branch is
deployed, automatically or on demand.

The difference from trunk-based development is one of degree.
GitHub flow sets no limit on how long a branch lives or how large a
pull request is. A team whose branches last a day is doing
trunk-based development with pull requests. A team whose branches
last three weeks is following every step of GitHub flow and has the
integration problems this page started with.

**Fits**: most web applications and services, libraries with a
single supported version, documentation.

**Costs**: no answer for maintaining several released versions, and
no built-in pressure to keep branches short.

## GitLab flow

**Source**: GitLab's [What is GitLab Flow?](https://about.gitlab.com/topics/version-control/what-is-gitlab-flow/)
and its [branching strategies](https://docs.gitlab.com/user/project/repository/branches/strategies/)
documentation.

GitLab flow starts from the same feature-branch-to-`main` cycle and
adds permanent branches downstream of `main`. In GitLab's words, "all
features and fixes go to the `main` branch while enabling
`production` and `stable` branches".

Two variants:

- **Environment branches.** A `production` branch, and optionally
  pre-production branches before it. "Whenever the `main` branch is
  ready to be deployed, users merge it into the production branch
  and release." With more stages, changes move "from `main` to test,
  from test to acceptance, and from acceptance to production".
  Commits flow in one direction only.
- **Release branches.** A branch per supported version (`v1`, `v2`),
  each maintained individually, for software with more than one
  version in use.

```mermaid
flowchart LR
    m1((•)) --> m2((•)) --> m3((•)) --> m4((•))
    m1 --> f1((•)) --> m2
    m2 --> p1((•))
    m4 --> p2((•))
    p1 --> p2
    p2 --- label["production"]
```

The lower line is the `production` branch. It only ever receives
merges from `main`.

**Fits**: teams that cannot deploy every merge, because releases
need a window, an approval, or an external certification, and that
want the deployed state of each environment recorded in git.

**Costs**: every extra permanent branch is a place where
environments can drift. The strategy depends on changes entering
only at `main` and moving downstream. A fix committed directly to
`production` breaks that, and the next merge from `main` then has
something to conflict with. GitLab's own documentation describes a
branch per environment as "often used with waterfall or V-model
development processes".

## Git flow

**Source**: Vincent Driessen,
[A successful Git branching model](https://nvie.com/posts/a-successful-git-branching-model/)
(2010).

Two permanent branches and three kinds of temporary one.

| Branch | Created from | Merges into | Purpose |
|--------|--------------|-------------|---------|
| `master` | | | Every commit is a production release, tagged |
| `develop` | | | Integration branch for the next release |
| Feature | `develop` | `develop` | One feature |
| `release-*` | `develop` | `master` and `develop` | Stabilize a release: fixes and version numbers only |
| `hotfix-*` | `master` | `master` and `develop` | Urgent fix to the released version |

```mermaid
flowchart LR
    subgraph master
        direction LR
        M1(["v1.0"]) --> M2(["v1.0.1"]) --> M3(["v1.1"])
    end
    subgraph develop
        direction LR
        D1((•)) --> D2((•)) --> D3((•)) --> D4((•))
    end
    M1 --> D1
    D1 --> F1["feature"] --> D2
    M1 --> H1["hotfix-1.0.1"] --> M2
    H1 --> D3
    D3 --> R1["release-1.1"] --> M3
    R1 --> D4
```

All merges use `--no-ff`, so each feature and release remains
visible as a [merge commit](integrating.md#merge-commits).

Git flow was designed for software released in numbered versions.
Its author added a note to the original post in 2020:

> If your team is doing continuous delivery of software, I would
> suggest to adopt a much simpler workflow (like GitHub flow) instead
> of trying to shoehorn git-flow into your team.
>
> If, however, you are building software that is explicitly
> versioned, or if you need to support multiple versions of your
> software in the wild, then git-flow may still be as good of a fit
> to your team as it has been to people in the last 10 years.

**Fits**: packaged, installed, or embedded software with scheduled,
numbered releases and a stabilization period before each.

**Costs**: the most ceremony of the four. Every release and every
hotfix is merged twice, and a forgotten second merge silently loses
a fix from the next release. `develop` and `master` are both
permanent, so "is it merged?" has two answers. For a continuously
deployed service, the release and hotfix branches do work that a
deploy pipeline already does.

## Long-lived release branches

This is less a strategy than an addition to any of the above, used
when several versions must be supported at once: an on-premises
product with customers on 3.x and 4.x, a library with a
long-term-support line, a mobile application where old versions stay
installed.

Each supported version gets a permanent branch (`release/3.x`). New
work goes to the main line. A fix that old versions need is made on
the main line first and then cherry-picked to each release branch
with `-x`, so the copy records where it came from. Fixing the old
version first and forgetting the main line is how a bug returns in
the next major release.

GitLab's documentation gives the warning that applies: "If you
intend to lock a long-lived branch, it is critical to define your
hotfix process and enforce it. If undefined and unenforced, every
change becomes a hotfix."

## The strategies compared

| | Trunk-based | GitHub flow | GitLab flow | Git flow |
|--|-------------|-------------|-------------|----------|
| Permanent branches | Trunk | Default branch | `main` plus environment or release branches | `master` and `develop` |
| Work branches | None, or hours to a day or two | Per change, no stated limit | Per change | Per feature, often long |
| Integrates into | Trunk | Default branch | `main` | `develop` |
| Released from | Trunk, or a just-in-time release branch | Default branch | `production` or a release branch | `master`, by way of a release branch |
| Fix to a released version | Trunk first, cherry-pick to release branch | Merge and deploy again | `main` first, then downstream | Hotfix branch, merged to both permanent branches |
| Several supported versions | With release branches | No | With release branches | Awkward: one `master` |
| Needs feature flags | Yes | For large features | For large features | Rarely |
| Needs strong automated tests | Yes, as a precondition | Yes | Helps | Less: has a stabilization phase |
| Merge style | Any | Any | Any | Merge commits (`--no-ff`) |

## Advantages and disadvantages

| Strategy | Advantages | Disadvantages |
|----------|------------|---------------|
| **Trunk-based** | Smallest integration delay. Conflicts are small and found within a day. One branch to reason about. Supported by delivery-performance research. | Requires fast, reliable CI before it is safe. Unfinished work lives on the trunk behind flags. Hard to adopt with slow or asynchronous code review. |
| **GitHub flow** | Simple enough to explain in one sentence. Every change is reviewed and tested before it lands. Matches how code hosts work by default. | Silent about releases and versions. Nothing stops branches from living for weeks. |
| **GitLab flow** | Deployment state of each environment is a branch in git. Supports release windows and approvals. Changes flow one way. | More permanent branches to keep consistent. A direct fix downstream causes drift. Promotion by merge adds a step to every release. |
| **Git flow** | Clear roles for every branch. Explicit stabilization period. Suits numbered releases. | Heaviest process. Double merges for releases and hotfixes. Long-lived `develop` delays integration with production. Its author advises against it for continuously delivered software. |
| **Release branches** (added to any) | The only real answer to supporting several versions. | Every backport is manual work, and each branch is a version to test and patch. |

## Choosing

Five questions settle most cases.

1. **Is there one running version, or several?** One deployed
   service points to trunk-based development or GitHub flow. Several
   supported versions require release branches, whatever else is
   chosen.
2. **Can every merge be deployed?** If yes, no branch beyond the
   main one is needed. If a release needs a window or a sign-off, a
   release branch cut just in time, or a tag, usually serves better
   than a permanent environment branch.
3. **How good are the automated tests?** Short-lived branches depend
   on them. With a weak suite and manual testing before each
   release, a stabilization branch does real work, and improving the
   suite is the way out.
4. **How fast is review?** If a pull request routinely waits two
   days, branches cannot live for one. Fix the review delay, or
   accept longer branches and their cost.
5. **Who contributes?** An open source project taking changes from
   strangers needs pull requests from forks and cannot ask for daily
   integration. A team of five in one room can.

Simpler is the right default. GitLab's documentation says it
directly: "Don't implement a strategy that is more complex than your
product needs."

## The framework's default

The framework's conventions and reference configuration assume one
strategy. It is GitHub flow run with trunk-based discipline:

- **One permanent branch**, `master`, always releasable and
  [protected](../../../git/tool-enforced-practices.md#branch-protection-via-gh-cli).
- **Short-lived branches** from `master`, one per change, named
  after the ticket. The handbook's limit is
  [days, not weeks](../../../handbook/git-conventions.md#naming).
- **Pull requests** for every change, with review and passing checks
  before merge.
- **Linear history**: branches are rebased onto `master` and merged
  by rebase or squash, never with a merge commit. See
  [Rebase or merge?](../../../handbook/git-conventions.md#rebase-or-merge)
- **Deploy from `master`**. Releases that need a name get an
  annotated, signed tag.
- **Release branches only when a second version must be supported**,
  with fixes cherry-picked from `master`.

### Where this default is wrong

- **Versioned and installed software.** A product with customers on
  several versions needs release branches from the start, and a team
  that ships quarterly numbered releases with a certification step
  may be better served by Git flow, as its author says.
- **Weak test suites.** Merging small changes daily into a branch
  that deploys is only safe when the tests catch regressions. Without
  that, the default moves risk into production. A stabilization
  branch is a reasonable crutch while the suite is built.
- **Slow, asynchronous review.** DORA lists asynchronous code review
  as a pitfall for trunk-based development, and the framework's
  default requires a pull request review for every change. A team
  spread across time zones may find a day-long branch impossible. The
  honest options are smaller pull requests, review as the first
  priority of each day, or longer branches.
- **The history it discards.** Linear history gives up the record of
  which commits formed a feature. Teams that read history through
  merge commits and `--first-parent` lose something real.
- **Regulated release processes.** Where an auditor needs to see
  what was approved for production and when, a `production` branch
  that only receives reviewed merges is evidence that a deploy log
  may not be.

## Making short branches possible

"Keep branches short" is advice that fails without techniques for
splitting work that takes longer than a branch should live.

- **Small pull requests.** A feature is a series of changes, each
  safe to merge alone: the migration, then the model, then the
  endpoint, then the interface.
- **Feature flags.** Unfinished code is merged but not reachable
  until a flag is turned on. A flag is a branch moved into the code:
  it has to be tested both ways while it exists, and removed when
  the feature ships. Flags that are never removed are how this
  technique goes wrong.
- **Branch by abstraction.** To replace a component, introduce an
  interface in front of the old implementation, build the new one
  behind the same interface on the main line, switch over, and
  delete the old one. No long-lived branch is needed at any step.
- **Expand and contract** for schema changes. Add the new column,
  write to both, migrate the data, read from the new one, then drop
  the old one, each as its own deployable change.
- **Stacked branches.** When later work depends on a change still in
  review, build the second branch on the first. The framework's
  `rebase.updateRefs` setting keeps a stack consistent; see
  [Stacked branches](integrating.md#stacked-branches).

## Patterns to avoid

- **Long-lived feature branches.** The cost of every strategy above
  comes mostly from this, whatever the strategy is called.
- **Merging the main line into a feature branch repeatedly.** It
  keeps the branch current and fills its history with merge commits
  that make the eventual review harder. Rebase a personal branch
  instead.
- **Fixing a released version first.** The fix has to exist on the
  main line, or the next release reintroduces the bug.
- **A shared environment branch that features are merged into for
  testing.** Work from many branches accumulates there with no clean
  way to release part of it. The last page in this section,
  [Development and Testing Environments](environments.md), covers the
  problem and the alternatives.

The next page, [Pull Requests and Code Hosts](code-hosts.md), covers
where these strategies are enforced: the review, the checks, and the
merge button.
