# After Installation

The [Onboarding Runbook](../onboarding.md) ends with a validated
environment. These guides cover what comes next: how the installed
tools actually work, so that their behavior is predictable rather
than surprising.

The [Framework](../../shell-environment/index.md) section states the
framework's positions: which editor settings it requires, which
tools it rejects, and why. The guides here explain the mechanisms
underneath those positions: where an editor's settings come from,
what a language server is, and how a new project is assembled from
the pieces the framework provides. Where a guide touches a position,
it links to the Framework page rather than restating it.

Each guide assumes the runbook is complete and is written for
engineers at every level. A reader new to the tool gets the model; a
reader who already uses it gets the framework-specific details.

## Guides

- **[Text Editors and IDEs](editors-and-ides.md)**: what separates
  the two, whether Microsoft Word is an IDE (it is), and why the
  framework cares less about how much a tool understands than about
  where it stores that understanding.
- **[Choosing an IDE: VS Code or JetBrains](choosing-an-ide.md)**:
  the two families' opposite models, where each fits, and four
  questions that settle the choice. The guides after it split by IDE.

### VS Code

- **[How VS Code Works](vscode/index.md)**: the process model, where
  the editor's environment comes from, where its files live, the
  workspace model and Workspace Trust, and the `code` command.
- **[Settings and the Settings Hierarchy](vscode/settings.md)**: the
  eleven layers, why objects merge and language-specific values beat
  everything below them, setting scopes, and the framework template
  layer by layer.
- **[Profiles](vscode/profiles.md)**: what a profile holds, why
  profiles copy rather than inherit, and organizing them by tenant
  first and stack second, with a base profile and a minimal profile
  per tenant.
- **[Extensions](vscode/extensions.md)**: contributions and
  activation, how extensions are stored across profiles, project
  recommendations as a contract with settings, keeping extensions on
  the mise-pinned toolchain, updates, and how far to trust them.
- **[Language Servers](vscode/language-servers.md)**: the Language
  Server Protocol and its lifecycle, how servers find each project's
  runtime (Ruby LSP with rv, Pylance with `.venv`, the workspace
  TypeScript), where static analysis runs out, and diagnosing a
  server that is wrong.
- **[Debugging in VS Code](vscode/debugging.md)**: the Debug Adapter
  Protocol, `launch.json` and the framework's template, logpoints and
  the other breakpoint types, debugging tests, attaching, the
  environment the debugger sees, and containers.
- **[Source Control in VS Code](vscode/source-control.md)**: the
  editor runs the same git as the terminal, so identity, signing, and
  hooks apply; why the two can still disagree; staging, commit
  settings, blame, merge conflicts, and code host extensions.
- **[Devcontainers](vscode/devcontainers.md)**: how the editor's
  backend runs in a container, the framework's template, the
  lifecycle and when dotfiles arrive, personalization, and why
  commits belong on the host.

### JetBrains

- **[How JetBrains IDEs Work](jetbrains/index.md)**: installing with
  the Toolbox App, one JVM process with its own code model and index,
  memory, where the environment comes from, where the IDE keeps its
  files, the `.idea/` project model and Safe Mode, and the command
  line.
- **[Applications](jetbrains/applications.md)**: one IDE per stack,
  what each bundles beyond its language, choosing the application for
  a repository, licensing, and how the work and personal split holds
  without profiles.
- **[Settings](jetbrains/settings.md)**: IDE versus project scope,
  code style and EditorConfig, Actions on Save, inspection profiles,
  run configurations, data sources, and what to commit from `.idea/`.
- **[Plugins](jetbrains/plugins.md)**: plugins run inside the IDE,
  bundled versus installed, updates across major versions, required
  versus suggested plugins, custom repositories, what Backup and Sync
  installs, and how far to trust a plugin.
- **[Code Intelligence](jetbrains/code-intelligence.md)**: the IDE's
  own code model versus language servers, the LSP API, how RubyMine
  understands Ruby (symbol engine, RBS, Sorbet, Rails navigation),
  PyCharm's Python tools, and which copy of each linter runs.
- **[Debugging](jetbrains/debugging.md)**: the debugger behind each
  IDE (debugpy in PyCharm, RubyMine's own gems, the Node inspector in
  WebStorm), run configurations, the framework's RSpec and pytest
  templates, breakpoints, attaching, and the debugged process's
  environment.
- **[Source Control](jetbrains/source-control.md)**: the same git as
  the terminal, the staging area over changelists, commit checks,
  stash over shelf, Local History, history and merges, and code host
  accounts.
- **[Devcontainers](jetbrains/devcontainers.md)**: Remote Development
  versus native mode, what the IDE reads from `devcontainer.json`,
  the template's opt-in packages, and committing from the host.

### Debugging

- **[Debugging as an Engineering Practice](debugging/index.md)**: what
  print debugging costs, when logging is the right tool, the method
  (reproduce, minimize, hypothesize, observe, narrow), and which
  instrument answers which question.
- **[Terminal Debuggers](debugging/in-process.md)**: pdb and IPython,
  the `debug` gem, byebug, and pry, the Node inspector with Chrome
  DevTools, post-mortem debugging, containers, and keeping debugger
  calls out of commits.
- **[The Client and the Wire](debugging/browser-and-network.md)**:
  finding which side of a boundary is wrong, the Network panel and
  Console as evidence, React, Vue, and Redux DevTools, mitmproxy for
  server-side calls, and Rails and Django development tools.
- **[Observability and Production Debugging](debugging/production.md)**:
  the signals and what each answers, a worked incident with and
  without structured logging, Rollbar and Sentry, New Relic and
  Datadog, OpenTelemetry and `traceparent`, the incident flow, and
  sampling, cardinality, cost, and personal data.

### Git

- **[How Git Works](git/index.md)**: the object store, why commits
  are snapshots named by their content, branches and `HEAD` as
  pointers, the index, remotes and remote-tracking branches, and why
  committed work is hard to lose.
- **[Integrating Changes](git/integrating.md)**: what fast-forwards,
  merge commits, rebases, and squashes each do to history, compared
  in one table, plus cherry-picking, reading and resolving
  conflicts, and force-pushing safely.
- **[Rewriting and Recovering](git/rewriting.md)**: amending,
  fixup commits and interactive rebase, the three reset modes,
  revert, the reflog, recovery recipes, and what cannot be
  recovered.
- **[Worktrees and Parallel Work](git/worktrees.md)**: what a linked
  worktree shares and what it does not, where to put them, what a
  new one is missing, cleaning up, and when a stash or a second
  clone fits better.
- **[Branching Strategies](git/branching-strategies.md)**:
  trunk-based development, GitHub flow, GitLab flow, Git flow, and
  release branches from their primary sources, two comparison
  tables, how to choose, and the framework's default with the cases
  where it is wrong.
- **[Pull Requests and Code Hosts](git/code-hosts.md)**: what a pull
  request is, branches versus forks, the rules worth enforcing, and
  GitHub, GitLab, Bitbucket Cloud, and Gitea compared by vocabulary,
  merge methods, and what each can enforce.
- **[Running a Code Host](git/running-a-code-host.md)**: a small,
  secure Gitea on a home network with rootless Podman, then the
  administration hosted services hide: organizations, teams, branch
  protection, a CI runner, offboarding, backups, and a tested
  restore. Ends with an optional Cloudflare Tunnel and Access
  outline.
- **[Development and Testing Environments](git/environments.md)**:
  sharing a fixed set of pre-production environments: five models
  for what gets deployed where, one build promoted to production,
  the etiquette of claiming and releasing, and why the database is
  the hard part.

### Bootstrapping

- **[Bootstrapping a Project](bootstrapping.md)**: a worked example
  from an empty directory to a repository a stranger can clone: the
  scaffold, `mise.toml` and its setup task, project-local tools,
  hooks, ignore and attribute files, editor files, JetBrains and
  VS Code templates and snippets, and the clone test.
