# Choosing an IDE: VS Code or JetBrains

The framework does not pick an editor. Its
[editor positions](../../tools/editors.md#philosophy) state that
editor choice belongs to the engineer, and its contract
(`.editorconfig`, mise shims on the PATH, format-on-save disabled,
debug configurations committed per project) is written so that both
families work in the same repository at the same time.

The choice still matters, because everything after it differs: where
settings live, how language intelligence is provided, how debugging
is configured, what gets committed. The guides that follow split into
a VS Code branch and a JetBrains branch. This page exists so a reader
picks one deliberately and reads only that branch.

## Two different models

The two families are not competing implementations of the same idea.
They are built on opposite premises.

**VS Code is an editor assembled from parts.** The core is a text
editor with a workspace model, a terminal, and a source control view.
Nearly everything language-specific arrives through extensions, and
most of those extensions are thin clients for external processes: a
language server for code intelligence, a debug adapter for debugging,
a test adapter for the test explorer. The protocols between the
editor and those processes, the Language Server Protocol (LSP) and
the Debug Adapter Protocol (DAP), are public, and the same servers
power Neovim, Helix, Emacs, and others. One installation serves every
language.

**A JetBrains IDE is an integrated product per language family.**
RubyMine, PyCharm, WebStorm, GoLand, and the rest share a platform,
but each ships its language support built in. The IDE parses the
whole project into its own index, a full syntax and reference model
of every file, and the refactorings, inspections, navigation, and
debugger all operate on that model. Nothing has to be assembled. The
cost is that the IDE owns the model: it is heavier, slower to start
on a large project, and its understanding of the code is only as good
as JetBrains' support for that language and framework.

Most practical differences follow from this split.

## Comparison

| Concern | VS Code | JetBrains |
|---------|---------|-----------|
| Language support | Per-language extensions, usually LSP servers. Quality varies by extension | Built in per IDE. Consistently deep for the IDE's own languages |
| Refactoring | What the language server implements: rename and extract are common, structural refactors are rare | Extensive and project-wide: move, change signature, inline, extract across files with preview |
| Static analysis | Linter extensions and language-server diagnostics | Hundreds of built-in inspections with quick-fixes, configurable per project |
| Framework awareness | Depends on extensions (Rails, Django, React) | Built in: routes, ORM models, templates, and migrations are navigable |
| Setup cost | Extensions must be chosen, installed, and configured | Works on first open for the supported stack |
| Resource use | Lighter core; each language server adds its own process and memory | A JVM application: high baseline memory and CPU, and a full index built on first open |
| Polyglot work | One window handles any mix of languages | One IDE per stack, or IntelliJ IDEA Ultimate with language plugins |
| Remote development | Remote-SSH, Dev Containers, and WSL are mature | Gateway and Dev Containers support exist; thin-client workflow differs |
| Database tooling | Extensions | DataGrip, standalone or bundled into the paid IDEs |
| Shared project config | `.vscode/settings.json`, `extensions.json`, `launch.json` | `.idea/codeStyles/`, `inspectionProfiles/`, `runConfigurations/` |
| Cost | Free | Subscription for commercial use; free tiers exist and their terms change. AI features are metered separately |

## When VS Code is the better fit

- **The work spans many languages.** A day that touches Ruby, a
  TypeScript frontend, Terraform, shell scripts, and YAML runs in one
  window with one set of keybindings.
- **The work is remote or containerized.** Remote-SSH and Dev
  Containers put the editor's backend on the remote host or inside the
  container, so the language servers see the same toolchain the code
  runs on. The framework's [devcontainer pattern](../../tools/containers.md#devcontainers)
  is built around this.
- **The language is outside JetBrains' coverage.** For languages with
  a strong language server and weak or no JetBrains support, VS Code
  gets the better tooling for free.
- **Configuration should be transparent.** Every VS Code setting is a
  JSON key in a file that can be read, diffed, and committed. Nothing
  is stored in an opaque binary or a settings dialog alone.
- **The machine is constrained.** On a laptop with limited memory, a
  JetBrains index of a large monorepo competes with containers and
  browsers for RAM.

## When JetBrains is the better fit

- **The project is large and lives in one stack.** A long-lived Rails
  or Django codebase is where project-wide refactoring and framework
  awareness pay for themselves. Renaming a model method and every call
  site, including the ones reached through the framework's
  conventions, is routine in RubyMine and unreliable through most
  language servers.
- **The language's language server is weak.** Ruby is the clearest
  case: dynamic dispatch and metaprogramming defeat most static
  analysis, and JetBrains has spent years on heuristics that a
  general-purpose server does not match.
- **The reader is new, to development or to the stack.** This is
  JetBrains' strongest case. Inspections and quick-fixes teach the
  idioms of the language and framework while the code is being
  written, and everything a beginner needs is present on first open.
  An empty VS Code install teaches nothing until the right extensions
  are found, and a beginner does not yet know which ones those are.
- **Setup time is the constraint.** Opening a project and having
  navigation, testing, debugging, and database access work immediately
  is worth something, especially when switching between projects often.

!!! tip "Honorable mention: DataGrip"

    DataGrip is the best query editor and executor I have used, in any
    product, at any price. Schema-aware completion that understands
    the actual database it is connected to, result grids that can be
    edited, filtered, and exported in place, query history per data
    source, and an execution model that handles one statement or a
    whole script without surprises.

    It also stands on its own. DataGrip is a separate application, so a
    VS Code user can run it beside VS Code for database work without
    adopting JetBrains for anything else. The same engine ships inside
    the paid JetBrains IDEs as the Database Tools and SQL plugin. The
    framework's broader position on database clients is in
    [Database and API Tools](../../tools/database-api.md).

## What each choice costs

Each family's strength has a matching cost, and the cost is usually
what decides it after a few months of use.

### JetBrains

- **Weight.** JetBrains IDEs are Java applications running on the
  JVM. A single IDE with a project open commonly holds a gigabyte or
  more, and indexing a large repository can saturate the CPU for
  minutes.
  On a laptop also running containers and a browser, that weight is
  felt every day.
- **One application per stack.** The product line is divided by
  language: RubyMine for Ruby, PyCharm for Python, WebStorm for
  JavaScript, DataGrip for databases. A day that crosses stacks
  crosses applications, each with its own window, index, memory
  footprint, plugin set, and update cycle. The integration that makes
  each IDE excellent inside its stack becomes a context switch at its
  edges. IntelliJ IDEA Ultimate with language plugins narrows this, at
  the cost of being the heaviest option of all.
- **Work without a home.** Files outside a project (dotfiles, an
  ad-hoc shell script, a config file) have no natural JetBrains
  application. The language IDEs bundle the Shell Script plugin
  (DataGrip does not), so most of them can edit a script, and IntelliJ
  IDEA is the closest thing to a generalist. None of them is a shell scripting IDE, and opening
  a JVM application to edit a forty-line script is out of proportion.
- **Product churn outside the core.** JetBrains builds new products
  readily and retires them when adoption disappoints. AppCode (iOS),
  Upsource (code review), Space (team collaboration), Aqua (test
  automation), Writerside (technical writing), Fleet (a lightweight
  polyglot editor), and Code With Me (pair programming) have all been
  discontinued. The flagship language IDEs and the IntelliJ platform
  beneath them have been stable for two decades; the products around
  them have not. A workflow built on a non-core JetBrains product
  should be expected to need a new home eventually.
- **AI is an additional subscription.** JetBrains' AI features
  (AI Assistant and the Junie coding agent) are licensed separately
  from the IDE and metered in credits, where one credit is a dollar of
  model usage. Agentic features consume credits quickly, and a tier
  that covers chat comfortably can be exhausted in days of agent use.
  The total cost of a JetBrains setup with AI is the IDE subscription
  plus the AI plan plus top-ups.

### VS Code

- **Nothing works until it is configured.** VS Code's flexibility is
  the absence of decisions, and every decision falls to the engineer:
  which extensions, which language server, which formatter, which test
  adapter, which debug configuration. Getting a VS Code installation
  to the point a JetBrains IDE reaches on first open means configuring
  most of the editor, and then maintaining that configuration as
  extensions change underneath it. The guides that follow exist
  largely because of this cost.
- **Quality varies by extension.** The editor is only as good as the
  extensions for the language at hand. A first-party extension backed
  by a strong language server rivals JetBrains; a hobbyist extension
  for a niche language may be unmaintained.
- **Configuration sprawl.** Settings come from up to seven layers,
  extensions add their own settings to each, and profiles multiply the
  set. Understanding why a setting has the value it has is a skill in
  its own right.

## When this framing is wrong

The comparison above describes defaults, and both families have
narrowed the gap:

- VS Code's best language extensions (Pylance for Python, the
  TypeScript server built into VS Code itself) are close to
  JetBrains depth for those languages. For a TypeScript-only codebase
  the refactoring argument for JetBrains is weak.
- JetBrains IDEs can host LSP-based plugins for languages they do not
  support natively, so "outside JetBrains' coverage" is less absolute
  than it was.
- Several Microsoft-published extensions, including Pylance and the
  Remote Development pack, are licensed only for Microsoft's own
  builds of VS Code. On a VS Code fork they are unavailable, and the
  VS Code column of the table above no longer holds as written.
- Team convention can outweigh all of it. If every reviewer on the
  team uses one IDE and the project's committed configuration targets
  it, matching the team usually costs less than maintaining a second
  setup alone.

## What does not decide it

- **Keybindings.** Each family ships a keymap that emulates the other,
  and both support Vim emulation.
- **Themes and fonts.** Both are fully themeable.
- **Git integration.** Both cover interactive staging, blame, and
  merge conflict resolution well. The framework's position on
  [what the IDE should and should not do with git](../../tools/editors.md#source-control-integration)
  applies to both equally.
- **The rest of the framework.** mise, direnv, lefthook, and
  EditorConfig behave the same under either IDE, provided the
  [IDE-spawned subprocess problem](../../tools/editors.md#the-ide-spawned-subprocess-problem)
  is handled.

## Deciding

Four questions, in order, settle most cases:

1. **Does the team already standardize on one?** If yes, start there.
2. **Is the work mostly one large codebase in one stack that
   JetBrains supports well?** If yes, JetBrains.
3. **Is the work polyglot, remote, or containerized?** If yes,
   VS Code.
4. **Is the machine short on memory?** If yes, VS Code.

If none of these applies, either choice is sound. Using both is also
legitimate: JetBrains for the main codebase, VS Code for everything
around it. The framework's committed configuration supports that
without conflict, because each family reads only its own directory
(`.vscode/` or `.idea/`) and both read `.editorconfig`.

The guides that follow cover each family in full: how it is built,
where its settings come from, its extensions or plugins, language
intelligence, debugging, source control, and devcontainers. Read the
branch for the IDE chosen here, then continue to bootstrapping a
project.
