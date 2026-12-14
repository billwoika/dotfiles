# The Client and the Wire

A web application is at least three programs: the code in the
browser, the server, and whatever the server calls. Most bugs in such
a system are not inside any one of them. They are at a **boundary**:
the client sent something the server did not expect, the server
returned something the client misread, a third-party API changed
shape. A debugger inside one program sees only its side of the
boundary.

This page covers how to find which side of a boundary is wrong, and
the instruments for each side: the browser's Console and Network
panels, framework DevTools, intercepting proxies for traffic the
browser does not show, and the development tools that expose what a
Rails or Django server is doing per request. The panels themselves
are documented in [Browser Developer Tools](../../../tools/browser-devtools.md)
and the proxies in [Proxy and Traffic Capture](../../../operations/proxy-and-capture.md);
this page is about when to reach for each.

## Find the boundary first

Before setting a breakpoint anywhere, answer one question: **which
side is wrong?** Three observations settle it, in order.

```mermaid
flowchart TB
    start["The page is wrong"]
    q1{"Did the request<br/>go out at all?"}
    q2{"Was the request<br/>correct?"}
    q3{"Was the response<br/>correct?"}
    client1["Client: event handling,<br/>conditions, state"]
    client2["Client: building<br/>the request"]
    server["Server, or what<br/>the server calls"]
    client3["Client: handling the<br/>response, state, rendering"]

    start --> q1
    q1 -- "no" --> client1
    q1 -- "yes" --> q2
    q2 -- "no" --> client2
    q2 -- "yes" --> q3
    q3 -- "no" --> server
    q3 -- "yes" --> client3
```

All three are answered in the Network panel, in under a minute, with
no code changes. The answer halves the search before any debugger is
opened, and it routinely saves an afternoon of stepping through the
wrong program. A frontend engineer debugging the rendering of a
response that was wrong when it arrived is a common and expensive
mistake; so is a backend engineer debugging a controller that never
received the request.

"Correct" means correct against something: the API's documentation,
its schema, the request the same action made yesterday, or the test
that covers the endpoint. Without a reference, the observation is
only a description.

## The Network panel as the source of truth

The Network panel records what actually crossed the boundary, which
makes it the arbiter when the frontend and backend disagree about
what happened.

**Reproduce outside the browser.** Right-click a request and choose
**Copy as cURL**. The command replays the exact request, with its
headers, cookies, and body, from a terminal. If it fails there too,
the browser is no longer a suspect. It is also the form a request
should take in a bug report or a message to the team that owns the
endpoint.

**Change the response without changing the server.** Chrome's
**Override content** and **Override headers** (right-click a request
in the Network panel) serve a locally edited response body or headers
in place of the server's. It tests "would
the frontend work if the server returned this?" before anyone
changes the server.

**Follow the request into the server.** Rails' default middleware
stack includes `ActionDispatch::RequestId`, which assigns every
request an ID and returns it in the `X-Request-Id` response header. The same
ID appears in the server's log for that request, so the Network
panel's headers lead directly to the matching log lines. Applications
that log a request ID, as the [Logging](../../../handbook/logging.md)
handbook recommends, get this correlation for free; it becomes
essential in production, covered on the next page.

**Share captures with care.** A HAR export records every request in
the session. Chrome's default, **Export HAR (sanitized)**, leaves out
the `Cookie`, `Set-Cookie`, and `Authorization` headers; including
them requires turning on *Allow to generate HAR with sensitive data*
in DevTools settings. Sanitizing covers those three headers only.
Tokens in URLs, request bodies, custom headers, and response bodies
remain, so a HAR attached to a ticket should be read before it is
shared, whatever the browser.

The [Network panel reference](../../../tools/browser-devtools.md#network-panel)
covers the waterfall, filters, throttling, and the rest.

## The Console as a channel, not a print statement

The Console is two things, and only one of them is print debugging.

As a **channel**, it is where the browser reports what went wrong on
its own: uncaught exceptions with stack traces, unhandled promise
rejections, CORS and Content Security Policy violations, mixed
content, deprecation warnings. Many "the button does nothing" bugs
are an error already sitting in the Console. Check it first, with
**Preserve log** on so a navigation does not clear the evidence.

As a **REPL**, it evaluates expressions against the live page: `$0`
is the element selected in the Elements panel, `copy(value)` puts a
value on the clipboard, and **Live Expressions** (the eye icon)
re-evaluate an expression continuously. Paused at a breakpoint, the
Console evaluates in the paused frame.

What it should not be is the destination of `console.log` calls
added to the source and removed later. A **logpoint** in the Sources
panel (right-click the line number) logs the same message without
editing the code, and a breakpoint shows everything at once. See the
[Console reference](../../../tools/browser-devtools.md#console).

## Framework DevTools: when the question is state

In a component framework, the DOM is an output. The bug is usually
in the state that produced it: a prop that was not passed, a store
that was not updated, a component that rendered with stale data. The
framework's DevTools extension shows that state directly.

- **React Developer Tools**: the component tree with each
  component's props, state, hooks, and context, editable in place.
  The Profiler records renders and, with *Record why each component
  rendered while profiling* enabled in its settings, says why each
  one rendered. *Highlight updates when components render*, in the
  general settings, makes unnecessary re-renders visible on the page.
- **Vue DevTools**: the component tree, Pinia or Vuex state, and a
  timeline of events and mutations.
- **Redux DevTools**: every dispatched action and the state change it
  caused, with time travel to any earlier state. "Which action put
  the store in this state?" is answered by scrolling back.

The pattern is the same for each: find the component that renders
the wrong thing, check its props, follow the wrong prop up to the
component or store that supplied it. It is the
[method](index.md#the-method) applied to a component tree instead of
a call stack. Details for each extension, and the warning about
extension permissions, are in the
[DevTools extensions reference](../../../tools/browser-devtools.md#devtools-extensions).

## Beyond the browser: intercepting proxies

The Network panel shows only what the browser sends. Much of a
system's traffic never passes through a browser:

- The server's own calls to payment processors, email providers, and
  internal services
- Mobile apps and desktop clients
- Command-line tools, SDKs, and scripts
- Webhooks the application sends to others

An **intercepting proxy** such as mitmproxy sits between any client
and the network and shows every request and response, decrypted. For
backend work, the common case is a server-side HTTP call that fails
or returns something unexpected, where the question is the same as
in the browser: was the request wrong, or the response?

The workflow for a backend call:

1. Start `mitmweb`, which opens a browser UI listing captured
   traffic.
2. Point the process at the proxy through `HTTPS_PROXY` and
   `HTTP_PROXY`, scoped to that process or to a direnv-managed
   directory, never system-wide.
3. Make the process trust mitmproxy's certificate authority, which
   differs per runtime.
4. Reproduce the call and read the exchange.

Ruby's `Net::HTTP` and Python's `requests` and `httpx` honor the
proxy variables by default. Node does not: its built-in `fetch` and
`http.request()` ignore them unless `NODE_USE_ENV_PROXY=1` is set
(Node 24.0 and 22.21 onward) or Node runs with `--use-env-proxy`
(24.5 and 22.21 onward). Both are marked as active development in
Node's documentation. Either one routes `fetch` through the proxy,
verified on Node 24.19, the framework's LTS line. Libraries that
bring their own HTTP agent each have their own setting. Trust is the harder step, and the
[proxy reference](../../../operations/proxy-and-capture.md#per-tool-trust-considerations)
covers it per tool, along with the framework's recommended
[offline root CA](../../../operations/proxy-and-capture.md#the-offline-root-ca-approach-recommended)
setup and how to remove trust afterward.

Beyond reading traffic, mitmproxy can **replay** a captured request
and **intercept** one to edit it before it continues, which tests
how the application handles a malformed or unexpected response from
a dependency without waiting for the dependency to misbehave.

## The server side in development

Between the request arriving and the response leaving, a web
framework does a great deal that no breakpoint shows at a glance:
queries, cache reads, rendered partials, time spent in each.
Development-only tools expose it per request.

### Rails

- **The development log.** `log/development.log`, and the server's
  terminal output, list every request with its parameters, every SQL
  query with its duration, and every rendered template. With
  `config.active_record.verbose_query_logs` enabled (the default in
  new applications' development configuration), each query is
  followed by the line of application code that issued it. Many
  server-side bugs are visible in the log before any other tool is
  opened.
- **web-console** (in the `development` group of the `Gemfile` that
  Rails generates for non-API applications): an interactive console
  on the error page, running in the frame that raised, and a
  `console` helper to open one in any view.
- **better_errors** (with `binding_of_caller`): a richer error page
  with the source and a console for **every** frame of the stack, not
  only the one that raised.
- **rack-mini-profiler**: a badge on every page with the request's
  total time and a breakdown by SQL query and render, including each
  query's call site. With the `stackprof` gem it adds flame graphs.
  It answers "why is this page slow" for the server side the way the
  Performance panel does for the client.
- **Bullet**: detects N+1 queries and unused eager loading and
  reports them in the log, the browser console, or a page footer.
  Rails' built-in `strict_loading` turns lazy loading into an error,
  for models or associations where an N+1 is never acceptable.
  **Prosopite** takes a different approach: instead of tracking how
  associations are loaded, as Bullet does, it watches the SQL and
  reports any query that repeats from the same call stack with the
  same shape. That also catches repeated queries that do not go
  through an association, such as a `find` inside a loop.

### Python

The equivalent for Django is **Django Debug Toolbar**: a panel on
every page listing SQL queries with duplicates flagged, timing,
templates, cache calls, and signals. Its SQL panel is the quickest
way to find an N+1 in a Django view.

!!! warning "Development only, always"

    web-console, better_errors, and the debug toolbars execute
    arbitrary code or expose internals on request. They belong in the
    `development` group of the `Gemfile` (or the development
    dependencies of a Python project) and nowhere else. web-console
    accepts connections from localhost only by default; widening that
    to reach a development server from another machine or a
    container should be done deliberately and narrowly, through
    `config.web_console.permissions`.

## A worked example

A customer reports that applying a discount code shows a success
message, but the cart total does not change.

1. **Network panel.** The `POST /cart/discount` request goes out and
   returns `200`. The request body contains the code. The response
   body contains the cart, with the **old** total. The response is
   wrong: the client is cleared, and the search moves to the server.
2. **The development log.** The response's `X-Request-Id` leads to
   the request in the log. The log shows the discount looked up and
   the cart saved, and the `UPDATE` statement does not include the
   total column.
3. **A hypothesis.** The total is recalculated in a callback that
   runs before the discount is attached, so the saved total predates
   the discount.
4. **A breakpoint.** `rdbg` attached to the server, with a breakpoint
   in the cart's total calculation, shows the discount association
   empty at the moment the total is computed. Hypothesis confirmed.
5. **Fix and pin.** Reorder the calculation, and add a request spec
   that applies a code and asserts the returned total.

Five tools, each used for the one question it answers best, and no
print statement.

## Where the framework draws the line

- **Find the boundary before opening a debugger.** The Network panel,
  then the log, then the breakpoint.
- **Use the browser's own channels.** Console errors first,
  logpoints instead of `console.log` edits.
- **Proxy per process, trust deliberately.** Proxy variables scoped
  by direnv, certificate trust added for a session and removed after.
- **Development tools stay in development.** Gemfile groups and
  development dependencies, never production.

What happens once the code is deployed, and no debugger, DevTools, or
development tool is available, is the subject of the next page.
