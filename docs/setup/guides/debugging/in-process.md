# Terminal Debuggers

Python, Ruby, and Node each ship a debugger that runs in the
terminal, with no editor and no configuration. They are worth
learning first, for three reasons: they work everywhere (a server
over SSH, a container, a CI job reproduced locally), they make the
concepts visible without a UI in the way, and every IDE debugger is
a graphical front end to the same operations.

This page covers the concepts once, then each language's debugger,
then the situations that need special handling: tests, post-mortem,
containers, and attaching to a process that is already running.

## The concepts

Every debugger on this page, and every IDE debugger, offers the same
operations under different names.

**Breakpoints** pause execution before a line runs.

- A **line breakpoint** pauses every time.
- A **conditional breakpoint** pauses only when an expression is true
  (`order.id == 4182`), which makes breakpoints usable inside loops
  and frequently called methods.
- A **temporary breakpoint** pauses once and removes itself.
- An **exception breakpoint** pauses when an exception is raised,
  at the line that raised it, before any `rescue` or `except`
  unwinds the stack.

**Stepping** advances execution from a pause:

| Operation | Does | Typical use |
|-----------|------|-------------|
| **Next** (step over) | Runs the current line, including any calls it makes, and pauses on the next line | Moving through the method being examined |
| **Step** (step into) | Enters the first call on the current line | Following the flow into a method |
| **Finish** (step out) | Runs to the end of the current method and pauses in its caller | Leaving a method that turned out to be irrelevant |
| **Continue** | Runs until the next breakpoint | Jumping to the next point of interest |

**The stack** is the chain of calls that led to the current line.
Moving **up** a frame shows the caller's local variables as they are
now, paused mid-call; moving **down** returns. Most bugs are found
by going up: the method that failed received a bad value, and the
question is which caller produced it.

**Inspecting** prints a value; **evaluating** runs an arbitrary
expression in the paused frame. Evaluation can call methods and
change state. `order.save` in a debugger saves the order. That power
is the point, and it is also a hazard against a database that
matters.

**Watching** re-evaluates an expression at every pause, so a value's
changes are visible while stepping.

**Post-mortem** debugging opens the debugger at the frame where an
unhandled exception was raised, after the fact, with the stack
intact.

## Python: pdb

pdb is in the standard library. The built-in `breakpoint()` function
(Python 3.7 and later) stops there:

```python
def apply_discount(order, code):
    discount = Discount.lookup(code)
    breakpoint()
    order.total -= discount.amount
```

Running the program stops at that line with a `(Pdb)` prompt. To
start a whole script under the debugger instead, without editing it:

```sh
python -m pdb scripts/reconcile_exports.py
```

### Commands

| Command | Does |
|---------|------|
| `n` | Next: run the current line |
| `s` | Step into the call on the current line |
| `r` | Return: run until the current function returns |
| `c` | Continue to the next breakpoint |
| `l`, `ll` | List source around the line; the whole current function |
| `p expr`, `pp expr` | Print, pretty-print |
| `w` | Where: print the stack |
| `u`, `d` | Up and down the stack |
| `b app/billing.py:42`, `b apply_discount` | Breakpoint at a line or function |
| `b 42, order.id == 4182` | Conditional breakpoint |
| `tbreak 42` | Temporary breakpoint |
| `display expr` | Watch: show the expression's value when it changes |
| `interact` | A full Python REPL with the frame's variables |
| `q` | Quit |

A bare expression at the prompt is evaluated. A name that collides
with a command (a variable called `n`) needs `p n` or `!n`.

### IPython

[IPython](../vscode/profiles.md#the-minimal-profile) improves pdb in
two ways.

**ipdb** is pdb with IPython's tab completion, syntax highlighting,
and better object display. The `PYTHONBREAKPOINT` environment
variable tells `breakpoint()` which debugger to start, so ipdb
replaces pdb without changing any code:

```sh
PYTHONBREAKPOINT=ipdb.set_trace uv run --with ipdb python scripts/reconcile_exports.py
```

`PYTHONBREAKPOINT=0` turns every `breakpoint()` call into a no-op,
which is useful for a quick run without removing them.

**`%debug`** is post-mortem debugging from an interactive session.
After any exception in IPython, `%debug` opens the debugger at the
frame that raised it. `%pdb on` does this automatically for every
exception. For exploratory work (an API response, a data
transformation, a query) this is often the fastest loop available:
run, fail, `%debug`, inspect, fix, re-run.

`from IPython import embed; embed()` opens a full IPython shell in
the current frame. It is not a debugger (there is no stepping), but
it is the best tool for exploring the state at one point with the
full power of IPython.

### pytest

```sh
uv run pytest --pdb                 # debugger at the point of any failure
uv run pytest --trace -k discount   # debugger at the start of each selected test
uv run --with ipython pytest --pdb --pdbcls=IPython.terminal.debugger:TerminalPdb  # with IPython
```

`--pdb` is post-mortem for tests: the failing assertion, with every
local variable in the test and the code under test available. It is
the single most useful debugging flag in Python.

### Attaching to a running process

Python 3.14, the version the framework installs, can attach pdb to a
process that is already running:

```sh
python -m pdb -p 48213
```

This is the answer to a process that hangs or loops forever: attach,
look at the stack (`w`), and see where it is stuck. It uses the safe
external debugger interface added in 3.14 (PEP 768), and needs the
same permissions as any debugger attaching to a process.

For IDE debugging, the **debugpy** package implements the Debug
Adapter Protocol for Python. The VS Code debugging page covers it.

## Ruby: debug, byebug, and pry

Ruby has three debuggers in common use. Which one a project uses is
usually decided by its age.

### debug (rdbg)

The `debug` gem ships with Ruby 3.1 and later, and Rails 7 and later
include it in new applications' `Gemfile` for development and test.
It is the current standard.

```ruby
require "debug"   # Rails loads it already in development and test

def apply_discount(order, code)
  discount = Discount.lookup(code)
  binding.break   # also: debugger, binding.b
  order.total -= discount.amount
end
```

To run a whole command under the debugger, without editing code:

```sh
bundle exec rdbg -c -- bundle exec rspec spec/models/order_spec.rb
bundle exec rdbg -c -- bin/rails server
```

`-c` means the rest is a command to run, rather than a Ruby file.

| Command | Does |
|---------|------|
| `n` | Next |
| `s` | Step into |
| `fin` | Finish: run until the current frame returns |
| `c` | Continue |
| `l` | List source |
| `p expr`, `pp expr` | Print, pretty-print |
| `bt` | Backtrace |
| `up`, `down`, `f N` | Move through frames |
| `i` | Info: local variables, instance variables, and more |
| `b app/models/order.rb:42` | Breakpoint at a line |
| `b Order#total` | Breakpoint at a method |
| `b 42 if: order.id == 4182` | Conditional breakpoint |
| `catch ActiveRecord::RecordInvalid` | Exception breakpoint |
| `watch @total` | Pause when an instance variable changes |
| `trace exception` | Print every exception raised, without stopping |
| `irb` | Open an IRB console in the current frame |
| `q` | Quit |

`trace exception` deserves attention. A Rails request that swallows
an exception three layers down and returns a generic error shows
every exception raised along the way, including the ones rescued.

For a Rails server, a breakpoint in a controller pauses the request
and the `rdbg` prompt appears in the terminal running the server.
The browser waits until execution continues.

### byebug

byebug was the standard debugger before Ruby 3.1, and Rails used it
in new applications until Rails 7. Projects of that era still call
`byebug` in place of `binding.break`. Its commands are close to the
`debug` gem's. A project on Ruby 3.1 or later gains nothing by
keeping it; switching is a `Gemfile` change and a search and replace.

### pry

pry is a replacement for IRB, not a debugger. `binding.pry` opens a
pry session in the current frame with strong exploration commands:

- `ls` lists methods, variables, and constants of the current object
- `cd order` moves into an object, so its methods are in scope
- `show-source Order#total` prints a method's source
- `whereami` shows where execution is paused

Stepping requires the **pry-byebug** companion gem, which adds
`next`, `step`, `finish`, and `continue`.

The framework recommends the `debug` gem for debugging and treats
pry as an exploration tool. Modern IRB has closed much of the gap
(completion, syntax highlighting, `show_source`, `ls`), and the
`debug` gem's `irb` command opens an IRB console in any paused frame.

## Node: the inspector

Node's debugger is the **V8 inspector**, the same engine Chrome's
DevTools debug. The framework installs Node as the JavaScript runtime
(bun is the package manager only), so this is the debugger for
server-side JavaScript and TypeScript.

### In the terminal: node inspect

```sh
node inspect scripts/reconcile.js
```

Execution stops on the first line with a `debug>` prompt. A
`debugger;` statement in the source acts as a breakpoint.

| Command | Does |
|---------|------|
| `n` | Next |
| `s` | Step into |
| `o` | Step out |
| `c` | Continue |
| `sb(42)`, `sb("billing.js", 42)` | Set breakpoint |
| `bt` | Backtrace |
| `watch("order.total")` | Watch an expression |
| `repl` | Evaluate expressions in the current frame; ++ctrl+c++ to return |
| `.exit` | Quit |

The terminal client is serviceable. Most Node debugging happens in
DevTools instead.

### With Chrome DevTools: --inspect

```sh
node --inspect app.js        # run normally, accept a debugger connection
node --inspect-brk app.js    # pause before the first line until a debugger attaches
node --inspect-wait app.js   # wait for a debugger, then run without pausing
```

Then open `chrome://inspect` in Chrome and choose **Open dedicated
DevTools for Node**. The Sources panel, breakpoints, Console, and
memory and CPU profilers documented in
[Browser Developer Tools](../../../tools/browser-devtools.md#sources-panel-javascript-debugger)
all work against the Node process. `--inspect-brk` is the one to use
when the bug is in startup code.

For test runners, run the runner in a single process so breakpoints
are reached:

```sh
node --inspect-brk node_modules/.bin/jest --runInBand
npx vitest --inspect-brk --no-file-parallelism
```

!!! warning "Never expose the inspector"

    The inspector grants full code execution in the process to
    anyone who connects. `--inspect` binds to `127.0.0.1:9229` by
    default, which is safe on a development machine. Never bind it to
    `0.0.0.0` on a machine reachable from a network, and never leave
    `--inspect` in `NODE_OPTIONS` for a deployed service.

## Post-mortem debugging

Post-mortem debugging answers "what was the state when this
exception happened?" without knowing in advance where to put a
breakpoint.

| Language | Post-mortem |
|----------|-------------|
| Python | `python -m pdb script.py` stops at an unhandled exception; `pytest --pdb`; `%debug` in IPython; `import pdb; pdb.pm()` in a REPL after a traceback |
| Ruby | `catch StandardError` in rdbg, then run: pauses at the raise, with the stack intact |
| Node | DevTools' *Pause on uncaught exceptions* in the Sources panel |

## Debugging inside containers

Terminal debuggers need a terminal attached to the process. A
service started by `docker compose up` has none, so a `breakpoint()`
or `binding.break` blocks the process with nowhere to type.

Two fixes:

- **Run the service in the foreground** with
  `docker compose run --rm --service-ports web`, which attaches a
  terminal and publishes the service's ports.
- **Keep `up`, and attach.** Set `stdin_open: true` and `tty: true`
  on the service in the Compose file, then `docker attach` to the
  container when the breakpoint is hit. Detach with
  ++ctrl+p++ ++ctrl+q++; ++ctrl+c++ stops the container.

For IDE debugging inside a container, the devcontainer approach in
[Containers](../../../tools/containers.md#devcontainers) runs the
debugger and the code in the same place.

## Keeping debugger calls out of commits

A `breakpoint()` or `binding.break` committed to the main branch
blocks the next process that reaches it. The linters the framework
recommends for its [pre-commit hooks](../../../tools/code-quality.md#pre-commit-hooks-lefthook)
catch them:

| Language | Rule |
|----------|------|
| Python | Ruff `T100` (`breakpoint()`, `pdb`, `ipdb` calls) |
| Ruby | RuboCop `Lint/Debugger` (`binding.break`, `debugger`, `byebug`, `binding.pry`) |
| JavaScript, TypeScript | Biome `noDebugger` (`debugger;` statements) |

Ruff's `T100` is not in Ruff's default rule set. The framework's
[recommended Ruff configuration](../../../tools/code-quality.md#python-ruff)
enables it through the `T10` prefix; a project with its own Ruff
configuration should confirm the rule is selected. RuboCop's and
Biome's rules are on by default.

Breakpoints set in a debugger, rather than written in source,
never reach a commit at all, which is one more argument for setting
them from the debugger or the IDE.
