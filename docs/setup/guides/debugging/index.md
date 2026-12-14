# Debugging as an Engineering Practice

Writing code is half of the work. The other half is finding out why
code does something other than what was intended, and that half is
rarely taught. Most engineers learn to debug by accident, settle on
whatever worked the first time (usually a print statement), and
keep doing it for a career.

The pages in this section treat debugging as a discipline: a method
for forming and testing hypotheses about a running system, and a set
of instruments, each suited to a different kind of question. The
instruments differ between a Python script, a Rails request, a React
component, a network call, and a production incident. The method
does not.

## Print debugging and what it costs

Print debugging works. That is its problem: it works well enough to
never be replaced.

A print statement is a sample of one value at one point, chosen
before the program runs. If the guess about where to look and what
to print was right, the answer appears. If it was wrong, the cycle
is edit, re-run, read, edit again, and each pass costs the full
time to reach that point in the program. A bug three layers deep
takes many passes, and each pass changes the source.

A debugger inverts this. Execution stops at the point of interest,
and the **entire state** is available: every local variable, every
object reachable from them, the full call stack and the state of
each caller. Expressions can be evaluated against that state, and
execution can continue one line at a time to watch it change. The
question does not have to be known in advance; it can be asked after
looking.

The second cost is cleanup. Print statements get committed. The
framework's linters catch the debugger calls (see
[Terminal Debuggers](in-process.md#keeping-debugger-calls-out-of-commits)),
but a stray `puts` or `console.log` is indistinguishable from
intended output.

!!! tip "Opinion: interviewing a witness by mail"

    Most senior engineers I know still debug with print statements.
    That is interviewing a witness by mail: every question costs a
    round trip, and the only answers are to the questions already
    thought of. A debugger puts the engineer in the room, and the
    difference between "I think this is what happens" and "I watched
    it happen" is the difference between guessing and engineering.

### When printing and logging are the right tool

The position is not absolute. A debugger pauses the program, and
some problems do not survive being paused:

- **Concurrency and timing.** A race condition that depends on two
  threads interleaving often disappears when one of them stops at a
  breakpoint. Log lines with timestamps and thread identifiers
  observe the interleaving without changing it.
- **Distributed systems.** A request that crosses four services
  cannot be single-stepped. Correlated logs and traces follow it.
- **Production.** Nobody attaches a debugger to a live payment
  service. Production is debugged through
  [observability](#the-instruments), which is built before the
  incident, not during it.
- **Hot loops.** A breakpoint in a loop that runs a million times is
  useless without a condition. A conditional breakpoint or a
  **logpoint** (a breakpoint that logs a message and continues,
  without editing the source) fits better.
- **Failures only in CI.** When the failure cannot be reproduced
  locally, the CI log is the only instrument available, and better
  log output is the fix.

None of these is an argument for temporary print statements. They
are arguments for **logpoints** in development and for permanent,
**structured logging** in the code itself, which the
[Logging](../../../handbook/logging.md) handbook covers in depth.

## The method

The instruments change; the method does not.

1. **Reproduce.** A bug that cannot be triggered on demand cannot be
   observed on demand. Find the input, state, or sequence that
   causes it. A failing automated test is the best reproduction,
   because it is repeatable and becomes the regression test later.
2. **Minimize.** Remove everything that is not needed to trigger the
   bug: other records, other steps, other services. The smaller the
   reproduction, the fewer places the cause can hide.
3. **Hypothesize.** State a specific, falsifiable claim about the
   cause: "`Order#total` is computed before the discount is applied".
   Not "something is wrong with totals".
4. **Observe.** Choose the instrument that tests the claim directly.
   Set a breakpoint where the claim would be visible, and look.
5. **Narrow.** If the claim was wrong, the observation still
   eliminated something. Move the breakpoint, refine the claim, and
   repeat. Each cycle halves the search space when done well.
6. **Fix and pin.** Fix the cause, not the symptom, and keep the
   reproduction as a test so the bug cannot return unnoticed.

When the question is *when* the bug appeared rather than *where*,
`git bisect` applies the same halving to history. Given a good
commit, a bad commit, and a test command, `git bisect run` checks
out commits between them and finds the one that introduced the
failure without any further input.

```sh
git bisect start
git bisect bad HEAD
git bisect good v2.4.0
git bisect run bundle exec rspec spec/models/order_spec.rb
git bisect reset
```

## The instruments

Each kind of question has an instrument that answers it most
directly.

| Question | Instrument | Covered in |
|----------|------------|------------|
| What is the state of this code at this line? | In-process debugger: pdb, `debug` (rdbg), Node inspector | [Terminal Debuggers](in-process.md) |
| The same, without leaving the editor | The IDE's debugger over the Debug Adapter Protocol | The VS Code and JetBrains debugging pages |
| What happened just before this exception? | Post-mortem debugging | [Terminal Debuggers](in-process.md#post-mortem-debugging) |
| Which side of a boundary is wrong? | The Network panel, then the server log | [The Client and the Wire](browser-and-network.md#find-the-boundary-first) |
| What did the browser send, and what came back? | The Network panel | [Browser Developer Tools](../../../tools/browser-devtools.md#network-panel) |
| What is the frontend's component and store state? | Framework DevTools extensions (React, Vue, Redux) | [Browser Developer Tools](../../../tools/browser-devtools.md#devtools-extensions) |
| What is a non-browser client sending over the wire? | An intercepting proxy such as mitmproxy | [Proxy and Traffic Capture](../../../operations/proxy-and-capture.md) |
| Why is this request slow, or doing N+1 queries? | Framework profilers and development tools | [The Client and the Wire](browser-and-network.md#the-server-side-in-development) |
| What happened in production, to which users? | Logs, metrics, traces, error tracking, APM | [Observability and Production Debugging](production.md) |
| Which commit introduced it? | `git bisect` | [The method](#the-method) |

The browser and proxy reference pages already document their tools
panel by panel. The pages in this section add the workflow: which
instrument to reach for, and how the instruments combine during an
investigation.

## In this section

- **[Terminal Debuggers](in-process.md)**: the debuggers built into
  Python, Ruby, and Node, how to start, step, inspect, and resume,
  post-mortem debugging, and debugging inside tests and containers.
  Every concept carries over to the IDE debuggers.
- **[The Client and the Wire](browser-and-network.md)**: finding which
  side of a boundary is wrong, the Network panel and Console as
  evidence, framework DevTools, intercepting proxies for server-side
  calls, and Rails and Django development tools.
- **[Observability and Production Debugging](production.md)**: what
  each signal answers, why debuggability is decided before the
  incident, error trackers and APM, trace propagation, the incident
  flow, and the limits and costs of telemetry.
