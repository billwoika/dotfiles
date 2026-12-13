# How VS Code Works

VS Code looks like a single application. It is a small set of
cooperating processes, and most of the behavior that surprises people
(a tool that works in the terminal but not in the editor, an
extension that slows every window, a setting that applies in one
folder and not another) makes sense once the parts are visible.

This page covers the architecture, where VS Code keeps its files, the
workspace model, and the `code` command. The pages after it build on
this one: the settings hierarchy, profiles, extensions, language
servers, debugging, source control, and devcontainers.

## Installing

Install from Microsoft's packages, not from a sandboxed store build:

- **Fedora:** the Microsoft RPM repository; see
  [Fedora → Flatpak considerations](../../platform-setup/fedora.md#flatpak-considerations)
- **Debian / Ubuntu:** the Microsoft apt repository; see
  [Debian / Ubuntu → VS Code installation](../../platform-setup/debian-ubuntu.md#vs-code-installation)
- **macOS:** `brew install --cask visual-studio-code`

The Flatpak and Snap builds run VS Code inside a sandbox. Every
process the editor spawns (terminals, language servers, debuggers,
`git`) then sees the sandbox's filesystem and PATH rather than the
host's, and mise-managed tools disappear. The native packages avoid
the problem entirely.

## The process model

```mermaid
flowchart TB
    main["Main process<br/>(windows, menus, updates)"]
    subgraph window["One per window"]
        renderer["Renderer<br/>(the UI)"]
        exthost["Extension host<br/>(Node.js)"]
    end
    pty["Pty host<br/>(integrated terminals)"]
    ls["Language servers"]
    da["Debug adapters"]
    tools["Formatters, linters,<br/>test runners, git"]

    main --> renderer
    main --> pty
    renderer <--> exthost
    exthost --> ls
    exthost --> da
    exthost --> tools
```

- **The main process** owns the application: windows, menus, the
  update check. It does no editing work.
- **The renderer** draws one window. It is a web page, which is why
  VS Code is themeable down to individual pixels and why the
  Developer Tools (`Help → Toggle Developer Tools`) work on the editor
  itself.
- **The extension host** is a separate Node.js process, one per
  window, that runs every installed extension. Isolating extensions
  here is what keeps a misbehaving extension from freezing the UI: the
  window stays responsive while the extension host is busy or crashed,
  and VS Code offers to restart it.
- **The pty host** runs the integrated terminals, so a stuck terminal
  does not take the window down with it.
- **Child processes** are where the real work happens. Most language
  extensions are thin: they start a language server, a debug adapter,
  or a command-line tool and relay messages between it and the UI. The
  Python extension does not understand Python; Pylance does, in its
  own process.

Two consequences follow.

**Extensions cost resources even when idle.** Each language server is
a long-running process with its own memory. Ten language extensions
activated in one window can mean ten servers. `Developer: Show Running
Extensions` in the Command Palette lists what is active and how long
each took to start.

**Every tool runs as a child process, and inherits an environment.**
That environment is the subject of the next section.

## Where the environment comes from

A child process inherits its environment from the process that
started it. For VS Code, that chain begins with how the application
itself was launched.

**Launched from a terminal** (`code .`), VS Code inherits that
terminal's environment directly: the mise-activated PATH, direnv's
variables for the current directory, `SSH_AUTH_SOCK`, all of it.

**Launched from the desktop** (Dock, application menu, file manager),
VS Code has only the minimal environment the desktop session provides.
To compensate, it starts the user's login shell once at startup,
interactively and with `VSCODE_RESOLVING_ENVIRONMENT=1` set, reads the
environment that shell produces, and applies it to everything it
spawns afterward. Three details matter:

- **It happens once.** The environment is captured when VS Code
  starts, from a shell started in the home directory. Opening a
  different project later does not re-run it, so direnv's per-project
  variables are not present. Changes to shell configuration take
  effect only after VS Code is fully quit and restarted, not when a
  window is reloaded.
- **It runs the full interactive startup.** Slow shell startup delays
  the editor, and VS Code gives up after a timeout with a warning
  about being unable to resolve the shell environment. The framework's
  [shell performance budget](../../../shell-environment/performance.md)
  keeps this well inside the limit.
- **Integrated terminals are different.** Each new integrated
  terminal starts a fresh shell in the workspace folder, so mise and
  direnv activate normally there. A command that works in the
  integrated terminal and fails when run as a task or by an extension
  is almost always this difference.

The framework's defenses (mise shims on the PATH, the system-level
PATH opt-in, and launching from the terminal) are documented in
[the IDE-spawned subprocess problem](../../../tools/editors.md#the-ide-spawned-subprocess-problem).
Of the three, launching with `code .` from the project directory is
the only one that also carries direnv's variables.

The framework detects VS Code's shell integration through
`VSCODE_INJECTION` and leaves the integration itself to VS Code; see
[Shell Integration Strategy](../../../shell-environment/integration-strategy.md).

## Where VS Code keeps its files

| What | macOS | Linux |
|------|-------|-------|
| User settings, keybindings, snippets | `~/Library/Application Support/Code/User/` | `~/.config/Code/User/` |
| Profiles | `…/Code/User/profiles/` | `~/.config/Code/User/profiles/` |
| Installed extensions | `~/.vscode/extensions/` | `~/.vscode/extensions/` |
| Caches, logs, workspace state | `~/Library/Application Support/Code/` | `~/.config/Code/` |
| Server on a remote host or container | `~/.vscode-server/` (on the remote side) | same |

VS Code Insiders uses `Code - Insiders` and `~/.vscode-insiders/` in
place of `Code` and `~/.vscode/`, so the two channels never share
settings or extensions.

VS Code does not follow XDG on macOS and places extensions in
`~/.vscode/` on both platforms regardless of `XDG_DATA_HOME`. The
framework does not fight this. Nothing under these paths is symlinked
from the dotfiles: user-level settings are personal, and project-level
settings live in each repository's `.vscode/` directory.

## The workspace model

Every VS Code window has a **workspace**, and the workspace decides
which project-level settings, tasks, and debug configurations apply.

- **A folder** is the common case. Opening a directory makes it the
  workspace, and its `.vscode/` subdirectory supplies
  `settings.json`, `extensions.json`, `launch.json`, and `tasks.json`.
  This is the shape the framework's templates assume.
- **A multi-root workspace** combines several folders in one window,
  defined by a `.code-workspace` file. Each folder keeps its own
  `.vscode/` directory, and the `.code-workspace` file adds a settings
  layer of its own above them. It suits a service and its client
  library edited together; it is unnecessary for a single repository.
- **No workspace**, a single file opened directly, has user
  settings only.

### Workspace Trust

The first time a folder is opened, VS Code asks whether its authors
are trusted. The question is real. A repository's `.vscode/` directory
can define tasks that run shell commands, debug configurations that
launch programs, and settings that point extensions at executables.
In **Restricted Mode**, VS Code disables tasks and debugging, ignores
settings that could execute code, and keeps extensions that have not
declared themselves safe from running.

Trust the directories that hold the reader's own and the team's
repositories. Open unfamiliar code, such as a dependency's source or a
repository from an issue report, in Restricted Mode. Trust can be
granted per folder or for a parent directory, so trusting
`~/development/` once covers every repository under the framework's
directory layout.

## The `code` command

The `code` command-line tool is the bridge between the shell and the
editor. The Linux packages install it automatically. On macOS, run
`Shell Command: Install 'code' command in PATH` from the Command
Palette once.

```sh
code .                          # open the current directory as the workspace
code -r .                       # reuse the current window instead of opening a new one
code --goto app/models/user.rb:42:5   # open at line 42, column 5
code --diff old.rb new.rb       # side-by-side diff
code --list-extensions          # installed extensions, one ID per line
code --install-extension charliermarsh.ruff
code --profile Ruby .           # open with a named profile
code --disable-extensions .     # troubleshooting: start with every extension off
```

`code --wait` blocks until the file is closed, which lets VS Code act
as git's editor (`git config core.editor "code --wait"`). The
framework keeps vim as `$EDITOR` and git's editor so that commit
messages open instantly in the terminal; using VS Code there is a
personal preference, not a framework change.

## Finding out what VS Code is doing

When something misbehaves, VS Code usually says why, in places that
are easy to miss.

- **The Command Palette** (++cmd+shift+p++ / ++ctrl+shift+p++) reaches
  every command, including ones with no menu entry. Most of the
  commands below are found by typing part of the name.
- **The Output panel** has a dropdown listing a log channel per
  extension and per language server. A language server that has
  stopped answering almost always explains itself here.
- **`Developer: Reload Window`** restarts the window and its extension
  host without quitting the application. It fixes most transient
  extension problems. It does not re-resolve the shell environment.
- **`Developer: Show Running Extensions`** shows activation times and
  flags extensions that are slowing startup.
- **`Help → Toggle Developer Tools`** opens the browser developer tools
  on the editor itself, for errors that never reach the Output panel.

## Telemetry

VS Code sends usage and crash telemetry to Microsoft by default.
`"telemetry.telemetryLevel": "off"` in user settings disables it.
Extensions may collect their own telemetry; well-behaved ones honor
this setting, and others document a setting of their own. This is a
user-level choice and does not belong in a project's
`.vscode/settings.json`.
