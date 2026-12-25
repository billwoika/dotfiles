# Development and Testing Environments

Between a laptop and production, most teams keep a small, fixed set
of deployed environments: a few for testing work in progress, perhaps
one for demos, and one that rehearses production. They have names
(`qa-1`, `qa-2`, `demo`, `staging` on this page), and there are
always fewer of them than there are people who want one.

That makes them a shared resource, and git does not manage shared
resources. Git will happily let two people deploy two different
branches to the same environment ten minutes apart. This page covers
how a team shares environments **safely**, so that what is tested is
what ships, and **courteously**, so that nobody's afternoon is
destroyed by someone else's deploy.

The page is about fixed environments that outlive any one branch.
Environments created per pull request and destroyed afterward are a
[different answer](#a-fresh-environment-per-branch) to the same
problem and are covered briefly.

## What an environment is

An environment is more than a version of the code. Each part can be
shared, and each can be broken by someone else:

- **The code**: which commit, or which combination of branches, is
  running.
- **The schema**: the database structure, which migrations change
  and which usually cannot be changed back by deploying older code.
- **The data**: test accounts, seeded records, and whatever the last
  person left behind.
- **The configuration**: feature flags, environment variables, and
  secrets.
- **The integrations**: sandbox accounts with payment providers,
  email services, and other teams' environments.
- **The audience**: who is looking at it right now. A tester halfway
  through a regression pass and a salesperson mid-demo are both part
  of the environment's state.

Most damage comes from treating an environment as only the first
item.

## What goes wrong

The failures are consistent enough across teams to list:

- **Overwriting.** A deploy replaces a branch someone else was
  testing. They spend an hour debugging a bug that is not in their
  code.
- **Nobody knows what is running.** A bug is reported "on qa-2" and
  nobody can say which commit that was.
- **Squatting.** A branch has been on `qa-1` for three weeks. Its
  author moved on to other work and nobody feels entitled to reclaim
  it.
- **Schema left behind.** A branch ran a migration, then was
  replaced. The next branch runs against tables and columns its code
  has never heard of.
- **Poisoned data.** A test left records in a state the application
  cannot normally produce, and every later test inherits them.
- **Tested in combination, shipped alone.** A change passed testing
  while deployed alongside another branch that it silently depended
  on. It ships by itself and fails.
- **Staging that is not production.** The last environment before
  production has drifted in version, configuration, or data shape,
  so passing there proves little.

The first five are courtesy problems. The last two are safety
problems, and they come from the model the team uses to decide what
gets deployed where.

## What gets deployed where

There are five models in common use. Teams often run two at once: one
for the testing environments and another for staging.

### One branch at a time

An environment runs exactly one feature branch, deployed by whoever
holds the environment.

This is the simplest model and the easiest to reason about: what is
on `qa-1` is `master` plus one branch. Its cost is throughput. With
four environments, four branches can be under test, and everything
else waits.

### A long-lived branch per environment

Each environment has a permanent branch of the same name. To test a
feature, merge it into the `staging` branch; the environment deploys
whatever that branch holds. In the strongest form of this model, the
`staging` branch is then merged into `production` wholesale to
release.

Many people can test at once, and the environment's content is
visible in git. Those are real advantages, and they are why the
model is so common. Its problems appear with time:

- **Everything on the branch ships together.** A wholesale merge to
  production releases every feature that was merged for testing,
  including the ones that failed testing and the ones nobody has
  looked at yet. Releasing one feature without the others means
  cherry-picking or reverting under pressure.
- **The branch never gets clean.** Abandoned experiments, half-fixed
  features, and reverts of reverts accumulate. The environment
  branch diverges from `master`, and no one can describe what is on
  it.
- **Conflicts are resolved in the wrong place.** Two features
  conflict on the environment branch and are resolved there. Each
  then meets `master` separately and the resolution has to be done
  again, possibly differently.
- **What was tested is not what was reviewed.** Review happens on
  the feature's pull request to `master`. Testing happens on a
  different merge, with different neighbors.

[GitLab flow](branching-strategies.md#gitlab-flow) is the
disciplined version of environment branches: changes reach
`master` first and flow one way, downstream, so environment branches
never hold anything `master` does not. The trouble described here
comes from merging features **into** an environment branch directly.

### An environment composed from a list

The environment has a list of branches, not a branch that
accumulates. Deploying means building a throwaway integration branch
from scratch: start at `master`, merge each listed branch, deploy the
result. Removing a feature means taking it off the list and
rebuilding.

```sh
git fetch origin
git switch --no-track -C env/qa-1 origin/master
git merge --no-ff --no-edit origin/PROJ-101-refunds origin/PROJ-117-tax-rounding
git push --force-with-lease origin env/qa-1
```

`switch -C` resets the branch to `master` every time, so nothing
survives from the previous build. The branch is disposable by
design; the list is the source of truth. Git can report the contents
at any moment:

```console
$ git log --oneline --no-merges origin/master..origin/env/qa-1
ad08172 Add partial refunds
df2a263 Round tax per line item
```

This keeps the capacity of the previous model and fixes most of its
problems. Features leave as easily as they arrive, the environment
cannot drift from `master`, and nothing is ever promoted from the
integration branch: each feature still merges to `master` through
its own pull request.

What it costs:

- **It needs tooling.** Someone has to own the list and run the
  rebuild. Teams that adopt this model usually end up with an
  internal tool or a bot for it.
- **Conflicts recur.** Two listed branches that conflict will
  conflict on every rebuild. Git's
  [rerere](integrating.md#recorded-resolutions) records a resolution and
  replays it, which is what makes the model practical.
- **Combination testing remains.** A feature that passes while
  merged with three others has not been shown to work alone.
- **The schema does not rebuild.** Resetting the branch does not
  undo a migration. See [the database](#the-database-is-the-hard-part).

### Trunk everywhere, with flags

Every environment runs `master`. Unfinished work is merged behind
[feature flags](branching-strategies.md#making-short-branches-possible),
and environments differ only in which flags are on.

Contention over code disappears, because there is only one version
of it. The same build that was tested is the one that ships, with a
flag changed. The price is the discipline that
[trunk-based development](branching-strategies.md#trunk-based-development)
demands everywhere else: small changes, good automated tests, and
flags that are removed when they are done. Contention moves to the
flags, where it is far cheaper: two people can each enable their own
flag on `qa-1` without affecting the other.

### A fresh environment per branch

Every pull request gets its own environment, created when the
request opens and destroyed when it merges. Nobody shares, so nobody
collides.

This removes the problem on this page for whatever it covers. It
requires infrastructure that can be created from a definition in
minutes, a way to give each copy a usable database, and a budget.
Even teams that have it keep a fixed staging environment and
usually a fixed demo environment, because third-party integrations,
realistic data, and scheduled demonstrations do not fit in a
disposable copy.

### The models compared

| | Capacity | What is tested | Removing a feature | Tooling needed |
|--|----------|----------------|--------------------|----------------|
| One branch at a time | One feature per environment | `master` plus one branch | Deploy something else | A way to take turns |
| Branch per environment | Many | An accumulating mixture | Revert, with care | None |
| Composed from a list | Many | `master` plus a known list | Remove from the list, rebuild | A list and a rebuild job |
| Trunk with flags | Unlimited | `master`, flags vary | Turn the flag off | Flag system, strong tests |
| Fresh per branch | One each, unlimited | `master` plus one branch | Close the request | Automated infrastructure |

## One build, promoted

Whatever model serves the testing environments, the path to
production should have one property: the artifact that reaches
production is the same artifact that was verified, not a rebuild of
what is believed to be the same code.

```mermaid
flowchart LR
    pr["Pull request"] --> master["Merge to master"]
    master --> build["Build once<br/>(image tagged with the commit)"]
    build --> staging["Deploy to staging"]
    staging --> verify{"Verified?"}
    verify -- "yes" --> prod["Deploy the same<br/>image to production"]
    verify -- "no" --> fix["Fix forward or revert<br/>on master"] --> master
```

This is why staging is different from the other environments.
Testing environments exist to answer "does this change work?" and
can hold anything. Staging exists to answer "is the next release
safe?" and can only answer it if it holds exactly the next release:
`master`, built once, with production-shaped configuration. A
feature branch deployed to staging turns it into another testing
environment and leaves the release unrehearsed.

## Sharing courteously

The models decide what can be deployed. Courtesy decides whether
sharing is pleasant. These conventions cost almost nothing and work
with any of the models.

- **Claim before deploying.** An environment in use has a named
  holder. Deploying to an environment someone else holds, without
  asking, is the one thing that is never acceptable.
- **A claim says who, what, why, and until when.** "qa-2: Dana,
  PROJ-101 refunds, for QA sign-off, until Thursday noon." All four
  parts matter; the last one matters most.
- **Claims expire.** An environment whose claim has lapsed is
  available. Without expiry, every environment is eventually held by
  someone on vacation.
- **Release early.** Finishing on Tuesday and holding until Thursday
  wastes two days of the scarcest thing the team has.
- **Leave it usable.** Hand an environment back on `master`, with
  flags reset, and with any data that would confuse the next person
  cleaned up or called out.
- **One place for announcements.** A single channel or board where
  claims, releases, and "qa-1 is broken, looking into it" are
  posted. Scattered direct messages are how overwriting happens.
- **Demos are immovable.** A demo environment is frozen from an
  agreed time before the demo until it ends. No deploys, no data
  changes, no exceptions for small fixes.
- **Ask before breaking.** Anything that affects every holder at
  once (a data reset, an infrastructure change, a shared sandbox
  credential rotation) is announced before it happens, not after.
- **Report what is broken.** An environment found broken is reported
  in the shared place even by someone who was only passing through.
  The next person will otherwise lose the same half hour.

A message in a chat channel is enough to start:

> **qa-2 claimed**: Dana, `PROJ-101-refunds`, QA sign-off. Releasing
> Thursday 12:00 or sooner. Runs one additive migration (new
> `refunds` table).

## Making the state visible

Courtesy depends on being able to see. Every environment should
answer three questions without anyone being asked:

- **What is running?** The commit, and the branches if the
  environment is composed.
- **Who holds it, and until when?**
- **When was it last deployed, and by whom?**

The cheapest reliable source for the first is the application
itself. A version endpoint filled in at build time cannot be out of
date:

```json
{
  "environment": "qa-2",
  "commit": "ad08172",
  "branches": ["PROJ-101-refunds"],
  "deployed_at": "2026-12-22T15:04:00Z",
  "deployed_by": "dana"
}
```

A testing environment's version endpoint does not belong on the
public internet, and its production counterpart should say less.

Claims usually grow through three stages, and each is a reasonable
place to stop:

1. **A convention**: a pinned message or a shared table, updated by
   hand. Free, and it fails when someone forgets.
2. **A lock in the deploy path**: the deploy job refuses to run
   against an environment held by someone else, and records each
   deploy. Forgetting is no longer possible.
3. **A tool**: claims, expiry, the list of branches per environment,
   and the rebuild are one system with a page anyone can read.

Code hosts have part of this built in. GitHub and GitLab both let a
CI job name the environment it deploys to, record each deployment
against it, and require an approval before a job that targets a
protected environment runs. Gitea 28's documentation describes no
equivalent.

## The database is the hard part

Code is easy to replace. A schema is not, and it is shared by
everyone who uses the environment after a migration runs.

- **Only additive migrations on shared environments.** A new table
  or a new nullable column does not break older code deployed
  afterward. A dropped or renamed column does. The
  [expand and contract](branching-strategies.md#making-short-branches-possible)
  sequence exists to make every step additive from the point of view
  of the code that is running.
- **Say so in the claim.** A branch that migrates is announced as
  one, because it changes the environment for whoever comes next.
- **Have a reset.** A scripted way to rebuild an environment's
  database from `master`'s schema and seed data turns a poisoned
  environment from an incident into a ten-minute chore. An
  environment that cannot be reset will eventually need to be.
- **Seed data belongs in the repository.** Test accounts and fixture
  records created by a script are the same after every reset. Data
  entered by hand is lost the first time and resented every time
  after.
- **No production data without masking.** Testing environments have
  weaker access control than production, by design. Copying real
  customer records into them extends production's obligations to
  every environment and everyone who can reach one.

## The framework's position

The framework recommends:

1. **Staging runs `master` only**, built once and promoted, as in
   the diagram above.
2. **Testing environments are claimed**, with an expiry, in one
   visible place, whatever deploys to them.
3. **Nothing is promoted from an environment branch.** If a team
   needs several features in one environment, compose it from a list
   and rebuild it; do not accumulate.
4. **Every environment reports what it is running.**
5. **Flags over branches where the team can sustain them**, because
   the best way to share an environment is to need it less.

!!! tip "Opinion: the tool is not the point"

    I have worked with the staging-branch model, where feature
    branches were merged into `staging` and `staging` was merged into
    production, and with a purpose-built tool that manages which
    branches are deployed to which environment. The tool is better.
    But the teams that shared well were the ones with the habits:
    they said what they were deploying and for how long, and they
    gave environments back. A tool enforces those habits. It does
    not create them.

### Where this is wrong

- **Small teams.** Three engineers who talk all day do not need
  claims with expiry. A sentence in chat is the whole system, and
  more process would be overhead.
- **Releases that need an approval window.** Where a release must
  sit in an environment for sign-off by people outside the team, an
  environment branch records what was approved, and
  [GitLab flow](branching-strategies.md#gitlab-flow) fits better
  than promoting `master` directly.
- **Changes that cannot be flagged.** Infrastructure changes,
  dependency upgrades, and large migrations sometimes need a whole
  environment to themselves for days. Reserve one openly and say
  why; that is what the claim is for.
- **Teams that can afford an environment per branch.** Much of this
  page then applies only to staging and demo.

## The section in one paragraph

Git stores snapshots and moves names
([How Git Works](index.md)). Work is combined by merging, rebasing,
or squashing ([Integrating Changes](integrating.md)), and mistakes
are recoverable because history is rarely destroyed
([Rewriting and Recovering](rewriting.md)). Several branches can be
open at once ([Worktrees](worktrees.md)). A team agrees how long
branches live and where they merge
([Branching Strategies](branching-strategies.md)), a code host
enforces the agreement
([Pull Requests and Code Hosts](code-hosts.md),
[Running a Code Host](running-a-code-host.md)), and the result
travels through shared environments on its way to production. At
every step, the tools permit far more than a team should do. The
conventions are what make them safe to share.
