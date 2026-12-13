# Debugging in VS Code

The [terminal debuggers](../debugging/in-process.md) do everything
covered on this page. VS Code puts them behind a single interface:
breakpoints set by clicking in the gutter, variables in a tree,
the call stack in a panel, and one set of keys for every language.
The concepts do not change; the friction does.

This page covers how VS Code talks to each language's debugger, the
`launch.json` file and the framework's template, the breakpoint types
VS Code adds, and the situations that need care: tests, attaching,
the environment, and containers.

## The Debug Adapter Protocol

VS Code does not contain a debugger for any language. It speaks the
**Debug Adapter Protocol (DAP)**, the debugging counterpart of the
[Language Server Protocol](language-servers.md), and a **debug
adapter** translates between DAP and the language's real debugger.

```mermaid
flowchart LR
    ui["VS Code<br/>(breakpoints, variables,<br/>call stack, debug console)"]
    subgraph adapters["Debug adapters"]
        rb["Ruby LSP"]
        py["debugpy"]
        js["js-debug (built in)"]
    end
    subgraph runtimes["Debuggers in the running program"]
        rdbg["debug gem (rdbg)"]
        pyd["debugpy in the Python process"]
        v8["V8 inspector"]
    end
    ui <-- "DAP" --> rb
    ui <-- "DAP" --> py
    ui <-- "DAP" --> js
    rb <--> rdbg
    py <--> pyd
    js <-- "Chrome DevTools Protocol" --> v8
```

| Language | Extension | Adapter | Underlying debugger |
|----------|-----------|---------|---------------------|
| Ruby | Ruby LSP (`Shopify.ruby-lsp`) | Built into Ruby LSP | The `debug` gem (rdbg) |
| Python | Python Debugger (`ms-python.debugpy`), installed with the Python extension | debugpy | debugpy, in the Python process |
| JavaScript, TypeScript | Built into VS Code | js-debug | The V8 inspector, in Node or Chrome |

A debugging session is a conversation: VS Code sends the breakpoints
(`setBreakpoints`) and starts the program (`launch`) or connects to
it (`attach`). When execution pauses, the adapter sends a `stopped`
event, and VS Code asks for the threads, the stack frames, the scopes
in the selected frame, and the variables in each scope. Every click
on Step Over is a `next` request. The terminal debuggers do the same
work; DAP lets one UI drive all of them.

The protocol has the same consequence as LSP: the debug adapters are
not VS Code's. debugpy, the `debug` gem, and js-debug also serve
Neovim, Emacs, and other DAP clients.

## launch.json

A **debug configuration** describes how to start or attach to a
program. Configurations live in `.vscode/launch.json` and appear in
the dropdown of the Run and Debug view (++cmd+shift+d++ /
++ctrl+shift+d++). ++f5++ starts the selected one.

```jsonc
{
  "version": "0.2.0",
  "configurations": [
    {
      "type": "debugpy",          // which debug adapter
      "request": "launch",        // launch a program, or attach to one
      "name": "Python: pytest current file",
      "module": "pytest",
      "args": ["${file}", "-v"],
      "console": "integratedTerminal",
      "justMyCode": false
    }
  ]
}
```

Three attributes are universal:

- **`type`** picks the debug adapter, and therefore the extension
  that must be installed.
- **`request`** is `launch` (VS Code starts the program under the
  debugger) or `attach` (the program is already running and listening
  for a debugger).
- **`name`** is the label in the dropdown.

Everything else is defined by the adapter. `program` means a script
path to debugpy and a full command line to Ruby LSP. IntelliSense in
`launch.json` lists the valid attributes for the chosen `type`, and
**Add Configuration...** inserts each adapter's starting snippets.

### Variables

Configurations are templates resolved when the session starts:

| Variable | Resolves to |
|----------|-------------|
| `${workspaceFolder}` | The workspace root |
| `${file}` | The absolute path of the file in the active editor |
| `${relativeFile}` | That path relative to the workspace root |
| `${lineNumber}` | The cursor's line in the active editor |
| `${env:NAME}` | An environment variable |
| `${input:id}` | A value prompted for at launch, defined in `inputs` |

`${file}` is what makes "debug the current test file" a single
configuration rather than one per file.

### Attributes worth knowing

- **`console`**: where the program's input and output go.
  `integratedTerminal` runs it in a terminal panel, which supports
  `stdin` and color; `internalConsole` sends output to the Debug
  Console, which cannot take input. A program that reads from `stdin`
  needs the terminal.
- **`justMyCode`** (debugpy) and **`skipFiles`** (js-debug): whether
  stepping enters library code. The framework's template sets
  `justMyCode: false`, because the bug is sometimes in how the
  project calls a library, and seeing inside the library is how to
  tell. `skipFiles` keeps Node's internals out of the way.
- **`env`** and **`envFile`**: environment variables for the
  program. See [The environment](#the-environment) below.
- **`preLaunchTask`**: a task from `tasks.json` to run first, such as
  starting a database container or compiling TypeScript.

### Committed, personal, and compound configurations

`.vscode/launch.json` is committed. A team that ships working
configurations spares every engineer from writing them, which is the
point of the framework's template.

Personal configurations that do not belong to the team (a script only
one engineer runs, a local port) go in user settings under a
`"launch"` key with the same structure. They appear in the dropdown
alongside the project's.

A **compound** starts several configurations together, for debugging
a Rails API and its Node frontend in one session:

```jsonc
"compounds": [
  {
    "name": "Full stack: Rails + Node",
    "configurations": ["Ruby: Attach to running process", "Node: Attach to running process"],
    "stopAll": true
  }
]
```

## The framework's template

`vscode/launch.json.example` is copied to `<project>/.vscode/launch.json`,
with the sections for languages the project does not use removed.

| Configuration | Does |
|---------------|------|
| Ruby: Run current file | `ruby ${file}` under the debugger |
| Ruby: RSpec current file | `bundle exec rspec ${file}` under the debugger |
| Ruby: Attach to running process | Connects to a Ruby process started with `RUBY_DEBUG_OPEN=true`, such as a Rails server |
| Python: Current file | Runs the active file with the workspace's interpreter |
| Python: pytest current file | Runs pytest on the active file |
| Python: Attach to remote | Connects to debugpy listening on port 5678, mapping the workspace to `/app` in a container |
| Node: Current file | Runs the active file with Node |
| Node: Attach to running process | Connects to a Node process started with `--inspect` on port 9229 |

Every `type` in `launch.json` depends on an extension, so the
template's types and the [recommended extensions](extensions.md#recommendations-and-settings-are-one-contract)
must agree: `ruby_lsp` needs Ruby LSP, `debugpy` needs the Python
extension, and `node` is built in.

## Breakpoints in VS Code

Clicking in the gutter sets a line breakpoint. Right-clicking the
gutter offers the rest:

- **Conditional breakpoint**: an expression (`order.id == 4182`) or a
  **hit count** (pause on the 50th time this line runs).
- **Logpoint**: a message logged to the Debug Console each time the
  line runs, without pausing and without editing the source.
  Expressions in braces are evaluated:
  `Applying {discount.code} to order {order.id}, total {order.total}`.
  A logpoint is the replacement for a temporary print statement: it
  gives the same output, needs no cleanup, and cannot be committed.
- **Triggered breakpoint**: inactive until another chosen breakpoint
  is hit. It answers "pause here, but only on the path that went
  through there".
- **Inline breakpoint** (++shift+f9++): on a specific expression
  within a line, for lines with several calls or a chained
  expression.

**Exception breakpoints** are in the Breakpoints section of the Run
and Debug view. Each adapter offers its own: debugpy distinguishes
raised and uncaught exceptions, and js-debug distinguishes caught
and uncaught. Pausing on *uncaught* exceptions is a sensible default
to leave on.

## While paused

- **Variables** shows the scopes of the selected frame. Values can be
  edited in place (**Set Value**) to test a hypothesis without
  restarting.
- **Watch** re-evaluates expressions at every pause.
- **Call Stack** lists every thread and frame. Clicking a frame
  shows its source and its variables; this is the "up" of the
  terminal debuggers.
- **The Debug Console** evaluates expressions in the selected frame,
  with completion. It is the terminal debugger's prompt, attached to
  the frame selected in the Call Stack.
- **Run to Cursor** (right-click in the editor) continues to the
  cursor's line without setting a breakpoint.
- **Hovering** over a variable in the editor shows its value.

| Action | macOS | Linux |
|--------|-------|-------|
| Start or continue | ++f5++ | ++f5++ |
| Step over | ++f10++ | ++f10++ |
| Step into | ++f11++ | ++f11++ |
| Step out | ++shift+f11++ | ++shift+f11++ |
| Restart | ++cmd+shift+f5++ | ++ctrl+shift+f5++ |
| Stop | ++shift+f5++ | ++shift+f5++ |
| Toggle breakpoint | ++f9++ | ++f9++ |

## Debugging tests

Tests are the best place to debug, because a failing test is a
repeatable reproduction.

- **Ruby LSP** shows **Run** and **Debug** code lenses above each
  test and example group. **Debug** runs that single test under the
  debugger.
- **The Python extension** discovers pytest tests in the Testing
  view. Each test has a **Debug Test** action, which uses debugpy.
- **The template's "current file" configurations** cover whole files
  for any of the three languages.

A breakpoint inside the code under test, plus **Debug** on the
failing test, is the fastest loop VS Code offers.

## Attaching

**Attach** connects to a program that is already running, which is
the only option when VS Code cannot start the program itself: a
server started by a Procfile, a process in a container, a script
started by another script.

| Language | Start the program with | Then |
|----------|------------------------|------|
| Ruby | `RUBY_DEBUG_OPEN=true bin/rails server` | *Ruby: Attach to running process* |
| Python | `python -m debugpy --listen 127.0.0.1:5678 --wait-for-client app.py` | *Python: Attach to remote* |
| Node | `node --inspect app.js` | *Node: Attach to running process* |

`--wait-for-client` holds the Python program until the debugger
connects, so breakpoints in startup code are hit.

For Node, the **JavaScript Debug Terminal** (from the `+` menu of the
terminal panel) is easier still: every Node process started in that
terminal, including ones started by `npm` scripts and test runners,
is attached automatically.

## The environment

A program started from `launch.json` is a child of VS Code and gets
VS Code's environment, which is not the integrated terminal's
environment. As
[How VS Code Works](index.md#where-the-environment-comes-from)
explains, VS Code launched from the desktop has the login shell's
environment, captured once, and **none of direnv's per-project
variables**.

The symptom: the program works when run in the terminal and fails
under the debugger, with a missing `DATABASE_URL` or an API key that
is not set.

The fixes, in order of preference:

1. **Launch VS Code from the project directory** with `code .`, so it
   inherits the direnv-loaded environment.
2. **`envFile`** in the configuration, pointing at a file of
   `KEY=value` lines (supported by debugpy and js-debug).
3. **`env`** in the configuration, for a few non-secret values.

Secrets never belong in a committed `launch.json`. The framework's
[secrets model](../../../operations/secrets.md) keeps them out of
files in the repository.

## Debugging in containers

The application runs inside a container; VS Code runs on the host.
Two approaches:

- **Attach across the container boundary.** Start the program in the
  container with its debugger listening, publish the port to the host
  on `127.0.0.1` only (`"127.0.0.1:5678:5678"`), and attach. Paths
  differ between the host and the container, so the configuration
  maps them: `pathMappings` for debugpy, `localfsMap` for Ruby LSP,
  `localRoot` and `remoteRoot` for js-debug.
- **Run VS Code inside the container** with Dev Containers. The
  debugger, the language server, and the program all run in the same
  place, paths match, and the configurations work unchanged. The
  Devcontainers page covers this.

!!! warning "Debug ports are remote code execution"

    A listening debugger accepts arbitrary code from whoever
    connects. Publish debug ports on `127.0.0.1`, never on all
    interfaces, and never ship a debugger listener to a deployed
    environment.

## Where the framework draws the line

- **Committed:** `.vscode/launch.json` with configurations the whole
  team uses, every `type` backed by a recommended extension, no
  secrets, no machine-specific paths.
- **Personal:** extra configurations under `"launch"` in user
  settings.
- **Practice:** logpoints instead of temporary print statements,
  breakpoints set in the editor rather than written in source, and a
  failing test as the starting point of every debugging session.

For what the debugger cannot reach (the browser, the network, and
production), continue to the [Debugging](../debugging/index.md#the-instruments)
section's other instruments.
