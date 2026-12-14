# How JetBrains IDEs Work

A JetBrains IDE is one large application that understands code by
itself. Where VS Code is a small core that starts other programs to
do the work (see [How VS Code Works](../vscode/index.md)), RubyMine,
PyCharm, WebStorm, and the rest parse and analyze the whole project
inside their own process and keep the result in memory and on disk.
Most of what makes them powerful, and most of what makes them heavy,
follows from that.

This page covers installation, the architecture, where the
environment comes from, where the IDE keeps its files, the project
model, and the command line. The pages after it cover
[the application per stack](applications.md) and then, as the
VS Code branch does, [settings](settings.md), [plugins](plugins.md),
[code intelligence](code-intelligence.md), [debugging](debugging.md),
[source control](source-control.md), and
[devcontainers](devcontainers.md).

The facts on this page were checked against JetBrains' documentation
and against PyCharm, WebStorm, and DataGrip 2026.3 installed through
the Toolbox App on Linux.

## Installing

JetBrains recommends the **Toolbox App** for installing its IDEs, and
so does the framework. It installs, updates, and rolls back each IDE,
keeps several versions side by side, and generates a command-line
launcher for each.

- **macOS and Linux:** download the Toolbox App from JetBrains, then
  install each IDE from it.
- **Snap:** JetBrains publishes snap packages, and its installation
  guide warns that a snap install "may encounter issues including
  performance degradation". The framework does not use them.
- **Third-party Flatpak builds** are not JetBrains' packages and run
  in a sandbox with the same problem described for
  [VS Code](../vscode/index.md#installing): tools the IDE starts see
  the sandbox, not the host's mise-managed toolchain. Avoid them.

On Linux, Toolbox installs each IDE under
`~/.local/share/JetBrains/Toolbox/apps/` and writes launcher scripts
to `~/.local/share/JetBrains/Toolbox/scripts/`. That directory is not
on the framework's PATH. Either add it, or set Toolbox's **Shell
scripts location** (in its settings) to `~/.local/bin`, which the
framework already puts on the PATH. Then `pycharm .` and `rubymine .`
work from any terminal. On macOS, the scripts go to
`~/Library/Application Support/JetBrains/Toolbox/scripts`.

## The architecture

```mermaid
flowchart TB
    subgraph jvm["One JVM process per IDE (JetBrains Runtime)"]
        ui["UI: every open project window"]
        psi["PSI: parsed model of every file"]
        idx["Indexes and stubs<br/>(on disk, per IDE version)"]
        insp["Inspections, refactorings,<br/>navigation, completion"]
        plugins["Plugins"]
    end
    ext["External processes:<br/>run configurations, test runners,<br/>debuggers, build tools, terminals"]
    ui --- insp
    insp --- psi
    psi --- idx
    plugins --- psi
    jvm --> ext
```

**One process, every window.** The IDE runs as a single Java process.
Opening a second project opens a second window in the same process,
sharing its memory and its plugins.

**The JetBrains Runtime.** Each IDE bundles its own Java runtime, the
JetBrains Runtime (JBR), so no system Java is needed to run it. The
2026.3 releases ship JBR on Java 25. A system JDK is still needed to
*develop* Java applications; the bundled runtime is the IDE's own.

**PSI and the index.** The IntelliJ Platform's **Program Structure
Interface (PSI)** is, in JetBrains' words, "the layer in the IntelliJ
Platform responsible for parsing files and creating the syntactic and
semantic code model". On top of it, the IDE builds **indexes** over
every file in the project and its dependencies, including compact
**stubs** that hold each file's externally visible declarations.
Navigation, find usages, completion, inspections, and refactorings
query this model directly, in process.

This is the opposite of the [Language Server Protocol](../vscode/language-servers.md)
model, where a separate server per language holds the understanding
and the editor asks it questions. JetBrains IDEs hold the
understanding themselves, which is why a rename in RubyMine can reach
every call site across the project, and why the IDE needs a large
heap to do it. There are exceptions: WebStorm verifies TypeScript
"mainly based on the data from the TypeScript Language Service",
combining it with its own engine, and the platform can host LSP
servers for languages it does not support natively.
[Code Intelligence](code-intelligence.md) covers the difference in
depth.

**External processes** do everything that runs code: run
configurations, test runners, debuggers, build tools, package
managers, and terminals. Like VS Code's child processes, they inherit
the IDE's environment, which is the subject of the next section.

### What the architecture costs

- **Indexing on open.** The first time a project is opened, and after
  large changes such as a dependency update, the IDE indexes it in the
  background. Until indexing finishes, features that need the index
  are unavailable or limited. On a large monorepo this takes minutes.
  For IntelliJ IDEA, **shared indexes** "are generated once and are
  later reused on other computers", which shortens indexing for teams
  that set them up.
- **Memory.** The heap limit is set in the IDE's VM options. PyCharm
  2026.3 ships with `-Xmx2048m`. **Help | Change Memory Settings**
  changes it and writes an override file to the IDE's configuration
  directory, so the change survives updates. A project that makes the
  IDE sluggish, with the memory indicator near its limit, usually
  needs more heap.

## Where the environment comes from

The environment question is the same as for VS Code, and the answer
is nearly the same.

**Launched from a terminal** (`pycharm .`), the IDE inherits the
terminal's environment directly: mise's PATH, direnv's variables for
the project, `SSH_AUTH_SOCK`.

**Launched from the desktop**, the IDE loads the user's shell
environment at startup. The platform's startup code runs `$SHELL` as
an interactive login shell (`-l -i`), with the variable
`INTELLIJ_ENVIRONMENT_READER` set, captures the resulting environment,
and uses it for everything it starts. It skips this step when it
detects it was launched from a terminal (it checks `SHLVL`), and the
`ij.load.shell.env` property turns it off. This was confirmed in the
2026.3 platform code; JetBrains' documentation does not describe it.

The consequences match VS Code's:

- **It happens once, from the home directory.** direnv's per-project
  variables are not in the captured environment, so a run
  configuration that needs one fails when the IDE was started from the
  desktop.
- **Slow shell startup delays the IDE.** The framework's
  [performance budget](../../../shell-environment/performance.md)
  keeps it well inside the limit.
- **The integrated terminal is different.** It starts a fresh shell in
  the project directory, so mise and direnv activate normally there.

The framework's recommendation is the same for both IDE families:
**launch from the project directory in a terminal**, which is the
only route that carries direnv's variables. The defenses for the
other cases are in
[the IDE-spawned subprocess problem](../../../tools/editors.md#the-ide-spawned-subprocess-problem).

## Where the IDE keeps its files

Each IDE version has its own directories, named
`<product><version>`, such as `PyCharm2026.3` or `RubyMine2026.3`.

| What | Linux | macOS |
|------|-------|-------|
| Configuration (settings, keymaps, custom VM options) | `~/.config/JetBrains/<product><version>` | `~/Library/Application Support/JetBrains/<product><version>` |
| Plugins | `~/.local/share/JetBrains/<product><version>` | `~/Library/Application Support/JetBrains/<product><version>/plugins` |
| System (caches, indexes) | `~/.cache/JetBrains/<product><version>` | `~/Library/Caches/JetBrains/<product><version>` |
| Logs | `~/.cache/JetBrains/<product><version>/log` | `~/Library/Logs/JetBrains/<product><version>` |

**Help | Diagnostic Tools | Special Files and Folders** lists the
exact paths for the running IDE.

Two consequences of the per-version naming:

- **A major update starts with new directories.** The new version
  offers to import settings from the previous one on first launch.
- **Old versions leave old directories behind.** Caches and indexes
  for versions no longer installed can be deleted.

As with VS Code, nothing here is symlinked from the dotfiles. IDE-level
settings are personal; project-level settings live in each
repository's `.idea/` directory.

## The project model

Opening a directory makes it a **project** and creates an `.idea/`
directory in it. `.idea/` holds the project-level configuration:
code style, inspection profiles, run configurations, data sources,
version control mappings, and the per-developer workspace state.
Some of it is team configuration that belongs in git; some of it is
personal state that must never be committed. [Settings](settings.md)
covers the split, and the framework's
[`gitignore.example`](../../repository.md) encodes it.

A project contains one or more **modules**, each described by an
`.iml` file, with the list in `.idea/modules.xml`. For most Ruby,
Python, and JavaScript projects there is one module, the project
root.

### Project security

The first time a project is opened, the IDE asks whether to trust it.
An untrusted project opens in **Safe Mode**, which, among other
things, executes no build scripts and resolves no dependencies, runs
no startup tasks, disables version control support entirely, and
opens no database connections. As with VS Code's Workspace Trust, the
question is real: a project's configuration can run code.

**Settings | Appearance & Behavior | Trusted Locations** lists trusted
directories. Trusting `~/development/` once covers every repository in
the framework's directory layout, and **Trust all projects in
folder** in the trust dialog does the same from the prompt.

## The command line

With the Toolbox scripts on the PATH:

```sh
pycharm .                    # open the current directory as a project
rubymine app/models/order.rb # open a file
pycharm diff old.py new.py   # the IDE's diff viewer
```

The launcher also provides `merge`, `format`, and `inspect` commands
for using the IDE's three-way merge tool, formatter, and inspections
from the command line, and accepts `--wait`, which blocks until the file is
closed, so the IDE can serve as git's editor. The framework keeps vim
as `$EDITOR` and git's editor; using an IDE there is a personal
choice.

## Finding out what the IDE is doing

- **The IDE log** (`idea.log` in the logs directory above) records
  startup, indexing, plugin errors, and exceptions.
- **The status bar** shows indexing progress and, when enabled, heap
  use.
- **File | Repair IDE** troubleshoots "unresolved code or corrupted
  caches in your project without invalidating the cache and restarting
  the IDE". Try it first.
- **File | Invalidate Caches** removes "the cache files for all
  projects ever run in the current version of the IDE" and forces a
  full re-index. It is the heavier fix for an IDE that resolves code
  wrongly after a branch switch or a dependency change.

## Remote development

JetBrains' remote development runs a **backend IDE** on a remote
machine, in a development container, or in WSL, and connects a local
**JetBrains Client** to it as a thin client, so no source code needs
to be on the local machine. JetBrains Gateway is one way to make the
SSH connection. [Devcontainers](devcontainers.md) covers the
container case, including the newer native mode, and how it differs
from VS Code's.
