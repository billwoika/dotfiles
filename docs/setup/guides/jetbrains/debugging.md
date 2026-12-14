# Debugging in JetBrains IDEs

[Debugging in VS Code](../vscode/debugging.md) describes one
architecture: the editor speaks the Debug Adapter Protocol (DAP) to an
adapter per language, configured in `launch.json`. JetBrains IDEs have
no single equivalent. Each language IDE integrates its own debugger,
and the configuration that starts it, the **run configuration**, is
the same platform feature in all of them.

This page covers the debugger behind each IDE, run configurations, the
framework's two templates, breakpoints, attaching to running
processes, and the environment a debugged process gets. The concepts
(breakpoints, stepping, frames, post-mortem) are on
[Terminal Debuggers](../debugging/in-process.md#the-concepts) and are
not repeated here. The facts are taken from JetBrains' documentation
for the 2026.3 releases and from PyCharm 2026.3 installed locally.

## Which debugger runs

| IDE | Debugger | Protocol |
|-----|----------|----------|
| PyCharm | debugpy by default; pydevd for remote targets and Attach to Process | DAP (debugpy) |
| RubyMine | `debase` and `ruby-debug-ide`; can also debug applications that use the `debug` gem | RubyMine's own |
| WebStorm | Node's built-in inspector | Chrome DevTools Protocol |
| VS Code, for comparison | One adapter per language | DAP |

### PyCharm: debugpy

PyCharm has moved onto the same engine VS Code uses.
[debugpy](https://github.com/microsoft/debugpy) arrived as an optional
backend in PyCharm 2026.1 and became the default in 2026.2. In the
current documentation's words, "PyCharm uses debugpy as the default
debugger for Python 3.9 or later, on local and WSL interpreters. It is
based on the Debug Adapter Protocol". The 2026.3 build bundles it in
the Python plugin's helpers, alongside the older **pydevd**.

JetBrains lists two gains: support for
[PEP 669](https://peps.python.org/pep-0669/), the low-overhead
monitoring API in Python 3.12, and the debug console and expression
evaluation working inside `asyncio` code.

pydevd remains in use where debugpy does not yet reach:

- **Interpreters on a remote target** (SSH, Docker, Vagrant). For
  these, JetBrains recommends **Attach to DAP**, described under
  [Attaching](#attaching-to-a-running-process).
- **Attach to Process**, which "uses the pydevd backend regardless of
  the debugger mode selected in settings".
- **Some data views**, such as View as Image, are pydevd-only.

**Settings | Python | Debugger | Debugger mode** switches between
them, as does a selector in the Debug tool window. The choice is
stored per project in `.idea/workspace.xml`, which is never committed,
so it is a per-engineer setting.

### RubyMine: debase and ruby-debug-ide

RubyMine's own debugger "uses the debase and ruby-debug-ide gems added
to the project interpreter", and offers to install them the first time
a debug session starts. They have native extensions, so the machine
needs a compiler (`build-essential` on Linux, the Command Line Tools
on macOS). They are installed into the project's Ruby, not added to
its `Gemfile`; with the framework's per-project Rubies managed by rv,
each Ruby version gets its own copy.

RubyMine "can also debug applications that use the debug gem", which
requires Ruby 2.6 or later. The documentation does not describe how
that mode is selected or configured, and its remote debugging guide
uses `rdebug-ide` from `ruby-debug-ide`. The framework's position:

- **The `debug` gem stays in the `Gemfile`** for the terminal and for
  VS Code, as on [Terminal Debuggers](../debugging/in-process.md#debug-rdbg).
  Rails puts it in the `development` and `test` groups of every new
  application.
- **RubyMine's debugger uses its own gems**, which it installs and
  manages. Nothing about them belongs in the project.
- **Remove byebug and similar gems** from projects debugged in
  RubyMine. JetBrains warns that they "may affect the RubyMine debugger
  and cause slowdowns or unexpected behavior".

### WebStorm: the Node inspector

WebStorm debugs Node through the same inspector that
[`node --inspect`](../debugging/in-process.md#with-chrome-devtools-inspect)
opens for Chrome DevTools. A Node.js run configuration starts the
process with the inspector enabled. "WebStorm recognizes `--inspect`,
`--inspect-brk`, and now deprecated `--debug` flags", so a process
started with one of them in the integrated terminal shows a
`Debugger listening` link that starts a session when clicked.

## Run configurations

A run configuration is the JetBrains counterpart of a `launch.json`
entry, with two differences. It is edited in a dialog, not as text,
and the same configuration serves **Run**, **Debug**, and, where
installed, **Coverage** and **Profile**. There is no separate debug
definition; debugging is running the configuration under the
debugger.

[Settings](settings.md#run-configurations) introduced the basics:
temporary configurations, created from the gutter and limited to five,
and permanent ones, saved explicitly and optionally stored as project
files. The rest of the model:

- **Templates.** "All run/debug configurations are based on
  templates", one per configuration type. **Run | Edit Configurations
  | Edit configuration templates** changes a type's default values,
  such as default pytest arguments, for configurations created
  afterward. JetBrains warns against setting a working directory in a
  template, which can leave new configurations with unresolved
  targets.
- **Before launch.** Tasks that run, in order, before the
  configuration starts: another run configuration (which must finish
  first), an external tool, an npm script, a TypeScript compile, or
  launching a browser, with the JavaScript debugger if wanted. It is
  the counterpart of VS Code's `preLaunchTask`.
- **Compound configurations** start several configurations in
  parallel, such as a Rails server and a frontend dev server, the
  counterpart of a VS Code compound.
- **Folders** group configurations of one type when there are many.
- **Macros** such as `$FilePath$` and `$PROJECT_DIR$` are resolved
  when the configuration starts, as VS Code's `${file}` and
  `${workspaceFolder}` are.

**Running from the gutter** is the everyday path. The run icon beside
a test, an example group, or a `__main__` block creates a temporary
configuration and runs or debugs it, and one that proves useful can
be saved as a permanent configuration. A project rarely needs many
permanent configurations; the ones worth committing are the ones that
encode something non-obvious.

## The framework's templates

The framework ships two run configurations in the dotfiles'
`jetbrains/runConfigurations/`, copied into a project's
`.idea/runConfigurations/` and committed:

| File | IDE | What it runs |
|------|-----|--------------|
| `RSpec_current_file.xml` | RubyMine | RSpec on the file open in the editor, with `--format documentation` |
| `Pytest_current_file.xml` | PyCharm | pytest on the file open in the editor, with `-v` |

Both use `$FilePath$`, so one configuration serves every test file,
and **Debug** on either stops at breakpoints in the test or the code
under test. Neither names an interpreter: both use the project's Ruby
SDK or Python interpreter, so the files contain nothing specific to a
machine. For the Python template to match the terminal, the project
interpreter must be the project's uv environment (`.venv/bin/python`),
which is the interpreter `uv run pytest` uses.

The equivalent VS Code entries are in the
[framework's `launch.json` template](../vscode/debugging.md#the-frameworks-template).

## Breakpoints

The breakpoint model is shared by every IntelliJ-based IDE, with
language-specific options. **Run | View Breakpoints** lists every
breakpoint in the project, with its properties.

| Kind | What it does | VS Code counterpart |
|------|--------------|---------------------|
| Line | Suspends at a line | Line breakpoint |
| Conditional | Suspends only when an expression is true | Conditional breakpoint |
| Logging | With **Suspend** cleared, logs a "Breakpoint hit" message, a stack trace, or the result of **Evaluate and log** | Logpoint |
| Exception | Suspends when an exception is raised; for Python, **On raise** or **On termination**, and **Ignore library files** | Exception breakpoints |
| Dependent | **Disable until breakpoint is hit** keeps it off until another breakpoint fires | Triggered breakpoint |

Three of these deserve habits:

- **A logging breakpoint replaces a print statement.** **Add Logging
  Breakpoint** in the gutter menu evaluates an expression and writes it
  to the console without stopping, and without editing the file. There
  is nothing to remove before committing.
- **A dependent breakpoint finds the call that matters.** A breakpoint
  in a method called thousands of times becomes useful when it is
  disabled until a breakpoint in the specific request handler fires.
  The trigger breakpoint can have **Suspend** cleared, so it only arms
  the second.
- **Exception breakpoints with library files ignored** stop at the
  first exception in the project's own code, which is usually where
  the investigation starts.

The **Suspend** policy can be **All** threads or only the **Thread**
that hit the breakpoint. **Thread** keeps the rest of a multithreaded
server running while one request is paused.

## Attaching to a running process

Launching under the debugger is the default; attaching is for
processes something else started.

- **Run | Attach to Process** lists local processes and attaches to
  the one selected, in PyCharm and RubyMine. PyCharm's documentation
  notes that on Linux distributions that restrict `ptrace`, the first
  attempt can fail with `ptrace: Operation not permitted`, and
  documents changing
  `kernel.yama.ptrace_scope`, which is a system-wide security setting
  and a decision for the machine's owner, not a step to take casually.
- **Attach to DAP** (PyCharm) connects to a debugpy server started in
  the target. It is the route for containers, WSL, remote hosts, and
  processes launched by another tool:

    ```sh
    python -m debugpy --listen 5678 app.py
    python -m debugpy --listen 5678 --wait-for-client app.py   # stop before the first line
    python -m debugpy --listen 5678 --pid 12345                # attach to a running process
    ```

    The configuration takes the host, the port, and **Path Mappings**
    between the local project and its location in the target.
- **Ruby Remote Debug** (RubyMine) connects to a process started under
  `rdebug-ide` in the target, with the same kind of path mappings.
- **Attach to Node.js/Chrome** (WebStorm) connects to a process
  started with `--inspect` or `--inspect-brk`, on port 9229 by
  default. With **Reconnect automatically** on, it reattaches when
  nodemon restarts the process.

Bind debug ports to `127.0.0.1`, as described for
[containers on the VS Code page](../vscode/debugging.md#debugging-in-containers):
a debugger port accepts arbitrary code from whoever connects to it.

## The environment

A debugged process gets two things from the IDE: an interpreter, and a
set of environment variables. When either is wrong, the program
behaves differently under the debugger than in the terminal, and the
cause is invisible from the debugger itself. Both are easier to get
right with an understanding of what a Python environment actually is.

### What a virtual environment is

A virtual environment is a directory, not a mode the shell enters. In
the words of the Python documentation, creating one places a
`pyvenv.cfg` file in it "with a `home` key pointing to the Python
installation from which the command was run". Alongside it are a
`bin/` directory with a `python` that refers back to that base
installation, and a `site-packages` directory for the environment's
own packages.

When Python starts, it looks for `pyvenv.cfg` in the directory above
its own executable. Finding one, it sets `sys.prefix` to the environment's
directory, and imports resolve from the environment's
`site-packages`. Nothing else is needed:

- **Activation is optional.** Activating an environment does two
  things: it prepends the environment's `bin/` to `PATH`, and it sets
  `VIRTUAL_ENV`. The documentation is explicit: "You don't
  specifically need to activate a virtual environment, as you can just
  specify the full path to that environment's Python interpreter".
- **Installed scripts know their interpreter.** A tool installed into
  the environment, such as `pytest` or `alembic`, has a shebang line
  with the absolute path of the environment's Python, so it "will run
  with that interpreter regardless of the value of PATH".
- **`VIRTUAL_ENV` proves nothing.** Because activation is not required,
  the documentation warns that `VIRTUAL_ENV` "cannot be relied upon to
  determine whether a virtual environment is being used".

Two separate questions follow, and most environment confusion comes
from treating them as one. **Which packages get imported** depends
only on which `python` executable runs. **Which program a bare command
name finds** (`ruff`, `node`, or a `subprocess.run(["alembic", ...])`
inside the code) depends on `PATH`. A process can have the right
interpreter and the wrong `PATH`, and then the imports work while
every shelled-out tool comes from somewhere else. Code that calls
Python tools as subprocesses avoids the question with
`[sys.executable, "-m", "tool"]`.

### The tools that make them

Every Python environment tool produces the same structure. They differ
in where they put the directory and how they fill it:

| Tool | Where the environment goes | Notes |
|------|----------------------------|-------|
| `venv` | Wherever it is told | The standard library module; creates the environment and nothing else |
| `virtualenv` | Wherever it is told | The third-party tool `venv` was modeled on, with more options |
| uv | `.venv` next to `uv.lock`, or `UV_PROJECT_ENVIRONMENT` | `uv sync` creates it from the lockfile; `uv run` syncs and runs inside it |
| Poetry | `{cache-dir}/virtualenvs` by default, or an existing `.venv` in the project | `virtualenvs.in-project = true` puts it in `.venv`; `poetry env info --path` shows where it is |

PyCharm can also create and manage pipenv, Hatch, and conda
environments. The framework uses uv, as described in
[Package Managers](../../../tools/package-managers.md#uv-python-dependency-management),
and does not use conda.

The framework's arrangement is uv with the environment in the
project's `.venv`, and mise's `python.uv_venv_auto = "create|source"`
setting in `mise/config.toml`. On `cd` into a project that has a
`uv.lock`, in a directory mise trusts, mise creates `.venv` with uv if
it is missing and activates it: `.venv/bin` goes first on `PATH` and
`VIRTUAL_ENV` is set. Every tool then finds the environment in the
same place.

A project that uses Poetry, as some work repositories will, is best
set to `virtualenvs.in-project = true` (with `poetry config --local`,
which writes `poetry.toml` in the project). The environment then lives
in `.venv`, where PyCharm, VS Code, and mise all look, instead of in a
cache directory each tool has to be pointed at.

### What PyCharm does with the environment

PyCharm's **project interpreter** is a path to an environment's
`python`. Pointing it at `.venv/bin/python`, as the uv, Poetry, or
Virtualenv interpreter type, is the whole of the setup.

When a run configuration starts, PyCharm runs that interpreter
directly, which settles the import question. It also applies the
environment's activation to the process: the platform code that
prepares the command line "alters PATH so that a virtualenv is
activated". So under PyCharm, the environment's `bin/` is on `PATH` for
the debugged process even when the IDE itself was started without it,
and shelled-out tools resolve to the project's copies.

What PyCharm cannot supply is everything else the project's shell
provides: the variables in `mise.toml`'s `[env]` block (including any
`.env` file it loads with `_.file`) and direnv's `.envrc`.

### Where the variables come from

[How JetBrains IDEs Work](index.md#where-the-environment-comes-from)
describes where the IDE's own environment comes from. The two cases
lead to different answers:

- **Launched from the project directory in a terminal** (`pycharm .`,
  `rubymine .`), the IDE inherits a shell in which mise has already
  activated `.venv` and loaded `[env]`, and direnv has loaded
  `.envrc`. Every run configuration inherits the same. With the shell
  configured correctly, nothing needs to be repeated in the IDE:
  PyCharm's **Paths to ".env" files** field and per-configuration
  variables are unnecessary.
- **Launched from the desktop**, the IDE has a login shell's
  environment captured once from the home directory. mise and direnv
  ran there, so none of the project's variables are present. A test
  that needs `DATABASE_URL` from `mise.toml` fails under the debugger
  and passes in the terminal, while the imports, which depend only on
  the interpreter, work in both.

The framework's answer is the first case: **launch the IDE from the
project directory in a terminal**. Where that is not practical, a run
configuration can carry variables itself:

- **Environment variables**, per configuration. They are stored in the
  configuration file, so secrets do not belong in a committed one.
- **Paths to ".env" files** (PyCharm's Python configurations) loads
  variables from files, in order. When the project's `mise.toml`
  already loads a `.env` file with `_.file`, pointing this field at
  the same file gives the IDE the same values without a second copy.
  Values that `mise.toml` computes or resolves from a secret store are
  not in any file, and only the shell provides them.

**Diagnosing a difference** takes three checks, run in the terminal
and again in the debug console while paused:

```python
import os, sys
sys.executable              # which interpreter: the import question
os.environ["PATH"].split(":")[:3]   # what bare command names find
os.environ.get("DATABASE_URL")      # whether the project's variables arrived
```

Whichever of the three differs names the layer that is missing. The
same layering applies to Ruby: RubyMine runs the project's Ruby SDK,
and the project's variables reach it only through the shell the IDE
was started from or through the run configuration.

## Containers and remote targets

Running and debugging against an interpreter inside a container is
part of JetBrains' remote development and devcontainer support, which
[Devcontainers](devcontainers.md) covers. For a one-off
investigation, the attach routes above work against any container
that exposes the debug port on the loopback interface.

## Where the framework draws the line

- **Debug from run configurations**, created from the gutter, and
  commit only the ones that encode something non-obvious, such as the
  framework's two templates.
- **Run configurations name no interpreter**, so the committed files
  work on every machine; the project interpreter is the project's own
  Ruby or `.venv`.
- **Logging breakpoints instead of print statements.**
- **The `debug` gem in the Gemfile, RubyMine's gems in the
  interpreter, and no byebug** alongside RubyMine's debugger.
- **Environments in `.venv`**, created by uv and activated by mise;
  Poetry projects set to `virtualenvs.in-project`.
- **Launch the IDE from a terminal** so debugged processes get the
  project's variables; the IDE's `.env` fields are a fallback, not a
  second source of truth.
- **Debug ports on `127.0.0.1` only.**
