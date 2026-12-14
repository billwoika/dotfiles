# Observability and Production Debugging

In production, the instruments from the rest of this section are
gone. Nobody attaches a debugger to a live payment service, opens
DevTools in a customer's browser, or adds a print statement and
redeploys to see what happens. Everything an engineer will know
about a production failure was decided before it happened: what the
application logs, what it measures, what it traces, and what it
reports when it fails.

That is the central point of this page. **Debuggability is a property
of the code, built in advance.** An incident is the moment the
investment is collected, or found missing.

How to write good telemetry is covered in the
[Logging](../../../handbook/logging.md) handbook: structured events,
correlation IDs, the three signals, OpenTelemetry, and keeping
personal data out. This page is the other side: how that telemetry is
used to investigate, what error trackers and APM platforms add, and
how a production investigation ends in the same place as every other
one, with a local reproduction and a debugger.

## What each signal answers

During an investigation, each kind of telemetry answers a different
question. Reaching for the wrong one wastes the first, most expensive
minutes of an incident.

| Question | Signal | Typical tool |
|----------|--------|--------------|
| Is something wrong, how badly, and since when? | **Metrics**: error rate, latency percentiles, throughput, queue depth | APM dashboards, Prometheus, alerts |
| What changed just before it started? | **Change events**: deploys, configuration changes, feature flags | Deploy markers in the APM or error tracker |
| Which failures, how many users, which release? | **Errors**: exceptions grouped by cause | Rollbar, Sentry |
| Where in the request path does it go wrong? | **Traces**: the timing and outcome of each step of one request, across services | New Relic, Datadog, any OpenTelemetry backend |
| What exactly happened to this request, this order, this customer? | **Logs**: structured events with correlation IDs | The log platform |

The order matters. Metrics establish that there is a problem and its
shape. Change events suggest a cause. Errors and traces locate it.
Logs supply the specifics of individual cases. An investigation that
starts by searching logs, before knowing when the problem began or
which component it is in, is searching a haystack without knowing
which field it is in.

## Debuggability is decided before the incident

The same incident, investigated twice.

A customer reports that their payment failed at about 2:10 in the
afternoon and they were charged anyway. Support has the customer's
email address.

### With unstructured logs

The application logs free text:

```text
Processing payment
Payment failed
Error processing order
NoMethodError: undefined method 'amount' for nil
```

The investigation:

1. Search the day's logs for `Payment failed`. Two thousand matches,
   across six application hosts, with no customer, order, or request
   in any of them.
2. Narrow by time to 2:05–2:15. Forty matches, interleaved with every
   other request those hosts were serving.
3. Guess which `NoMethodError` belongs to which `Payment failed` by
   proximity in time. On a busy host, proximity means nothing.
4. Ask the payment provider's dashboard whether a charge was made.
   It was. The application's own records cannot say why it believed
   otherwise.

An hour in, the cause is a hypothesis, and the evidence for it is the
order in which unrelated lines happened to be written.

### With structured events and correlation

The application logs structured events carrying a request ID, as the
handbook's [structured logging](../../../handbook/logging.md#structured-logging)
section describes:

```json
{"event":"payment.initiated","request_id":"req-a3f1b8c2","trace_id":"4bf92f3577b34da6a3ce929d0e0e4736","order_id":9917,"customer_id":4821,"amount_cents":12900}
{"event":"payment.provider_response","request_id":"req-a3f1b8c2","order_id":9917,"status":201,"duration_ms":2140}
{"event":"payment.failed","request_id":"req-a3f1b8c2","order_id":9917,"error":"NoMethodError","release":"a1c9e42"}
```

The investigation:

1. Support's email address resolves to customer 4821, whose most
   recent order is 9917.
2. One log query, `order_id = 9917`, returns the three events above.
   The provider accepted the charge (`201`), and the failure happened
   afterward, in the application.
3. The `trace_id` opens the request's trace in the APM: the provider
   call took 2.1 seconds, and the error was raised in the code that
   records the provider's response.
4. The error tracker groups this `NoMethodError` with 37 other
   occurrences, all since release `a1c9e42`, deployed at 1:52. Its
   stack trace points at a line that reads the charge amount from a
   field the provider renamed in its latest API version.

Ten minutes, and every step is an observation rather than a guess.
The difference is not tooling. Both versions could have had the same
log platform, APM, and error tracker. The difference is three
decisions made when the code was written: structured events, a
correlation ID on each, and the release recorded with every report.

## Error trackers

An error tracker receives a report for every exception the
application raises and does not handle, and turns thousands of
reports into a short list of distinct problems. Rollbar and Sentry
are the two most common; the concepts are the same in both.

**Grouping.** Individual reports are grouped by their underlying
cause. Rollbar calls the reports **occurrences** and the groups
**items**; Sentry calls them **events** and **issues**. Both compute
a fingerprint from the exception and its stack trace, and both allow
custom fingerprinting when the default groups too much or too little.
The list of groups, not the stream of reports, is what an engineer
reads.

**Context.** Each report carries the stack trace with source, the
request (URL, parameters, headers), the affected user, the
environment, and the code version. Both tools record a trail of
events leading up to the error: Sentry calls these **breadcrumbs**;
Rollbar's **Telemetry** provides them in its JavaScript, iOS, and
.NET SDKs.

**Releases and regressions.** When the application reports its
version and the deploy pipeline reports each deploy (Rollbar's
**Deploy Tracking**, Sentry's **releases**), the tracker knows which
release introduced each problem. A problem marked resolved that
recurs in a newer version is reopened automatically: Rollbar marks
it **Reactivated**, Sentry **Regressed**. Sentry's **Suspect
Commits** goes further and names the most recent commit to the code
in the stack trace.

**Source maps.** Frontend errors arrive with minified stack traces.
Uploading each build's source maps to the tracker (from the deploy
pipeline, keyed by version) turns them back into the original
source. Rollbar can also fetch them from the `sourceMappingURL`
comment, and describes that method as less reliable than uploading.

### Practices that keep an error tracker useful

- **Report once.** An exception that is logged, reported, re-raised,
  and reported again by the framework appears twice. Report at the
  boundary where the exception is finally handled, as
  [Error Handling](../../../handbook/error-handling.md) describes.
- **Attach the correlation ID.** A report that carries the request or
  trace ID leads straight to the logs and the trace for that request.
  Sentry's OpenTelemetry integration links errors to the active OTel
  trace. With other SDKs, include the ID in the extra data the SDK
  attaches to each report.
- **Record the release.** Without a code version on each report and
  a deploy event from the pipeline, "since when, and which change" has
  no answer.
- **Keep the list short.** A tracker with five hundred open items is
  a tracker nobody reads. Resolve what is fixed, mute what is
  understood and accepted, and treat a growing list as debt.
- **Decide what personal data is sent.** See
  [Limits and costs](#limits-and-costs).

## Application performance monitoring

An APM platform (New Relic and Datadog are the most common) measures
every request the application serves and keeps detailed traces of a
sample of them.

- **Service metrics**: throughput, response time, and error rate per
  endpoint, which is where most alerts and most investigations begin.
- **Traces**: New Relic's **transaction traces** record "the
  available function calls, database calls, and external calls" for
  a single request. They answer "where did the time go" for a slow
  request the way the browser's Performance panel does for a page.
- **Distributed tracing**: when one request crosses several services,
  each service propagates the trace context to the next, and the
  platform assembles the spans into one timeline.
- **Logs correlated with traces**: New Relic's **logs in context**
  and Datadog's trace and log correlation attach each log line to the
  trace it belongs to, so a slow span leads to its log lines and back.
- **Change tracking**: deploy markers on every chart, so a step change
  in latency can be matched to the release that caused it.

### OpenTelemetry and trace propagation

The handbook's recommendation is to
[instrument with OpenTelemetry](../../../handbook/logging.md#vendor-lock-in-and-open-protocols)
rather than a vendor SDK. Both platforms accept it: New Relic
supports native OTLP ingest and recommends it as the preferred way
to send OpenTelemetry data, and Datadog accepts OTLP through its
Agent, through its own OpenTelemetry Collector distribution, and at
a direct intake endpoint. Sentry ingests OTLP traces and logs.

Distributed traces depend on every service passing the trace along.
The standard is the W3C **Trace Context** `traceparent` header, a W3C
Recommendation since 2021:

```text
traceparent: 00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01
             │  │                                │                └ flags (01: sampled)
             │  │                                └ parent span ID
             │  └ trace ID, shared by every span in the trace
             └ version
```

OpenTelemetry SDKs propagate it by default (`OTEL_PROPAGATORS`
defaults to `tracecontext,baggage`). A service that does not forward
the header, such as a hand-written HTTP client that builds its own
headers, breaks the trace in two. When a distributed trace stops at a
service boundary, a missing `traceparent` on the outgoing request is
the first thing to check, and an
[intercepting proxy](browser-and-network.md#beyond-the-browser-intercepting-proxies)
shows whether it was sent.

## The incident flow

An incident and a development bug follow the same
[method](index.md#the-method), with one addition at the front:
**mitigate before diagnosing**.

1. **Detect.** An alert on a metric, an error tracker notification,
   or a customer report.
2. **Scope.** Metrics and the error tracker: how many users, which
   endpoints, since when.
3. **Mitigate.** If the problem started with a deploy, roll back. If a
   feature flag is involved, turn it off. Restoring service does not
   wait for the root cause; the telemetry from the incident is still
   there afterward.
4. **Locate.** Traces and errors narrow it to a service, an endpoint,
   a line.
5. **Explain.** Logs for specific affected requests confirm or refute
   the hypothesis.
6. **Reproduce locally.** Take the request's parameters from the logs
   and the code at the release the error tracker names, and write a
   failing test. From here on, the
   [terminal debuggers](in-process.md) and the
   [IDE](../vscode/debugging.md) take over.
7. **Fix and pin.** The fix ships with the test that reproduced it.

Production telemetry narrows the search; the local debugger confirms
the cause. Telemetry alone produces a plausible story. A reproduction
under a debugger produces a verified one.

Reproducing with production data has its own rule: copy the **shape**
of the data that triggered the bug into a test fixture, not the data
itself. A customer's record on an engineer's laptop is a data
handling incident of its own.

## Limits and costs

Observability is not free, and more of it is not always better.

- **Sampling.** Tracing every request is expensive, so traces are
  sampled. **Head sampling** decides at the start of a request,
  before anything is known about it, which means the one failing
  request an investigation needs may not have been kept. **Tail
  sampling** decides after the trace is complete, so it can keep
  every error and every slow request, but it needs a component (the
  OpenTelemetry Collector's tail sampling processor) that buffers
  whole traces before deciding. Logs and error reports are the record
  of last resort when the trace was sampled out.
- **Cardinality.** Every distinct combination of label values on a
  metric is a separate time series. Prometheus' guidance is explicit:
  do not use labels for "high cardinality (many different label
  values), such as user IDs, email addresses, or other unbounded sets
  of values". Per-customer questions belong in logs and traces, which
  are built for them; metrics are for aggregates.
- **Volume and cost.** Most platforms bill by volume: log gigabytes,
  spans, or error events (Sentry's quota is consumed by events, not
  issues). A noisy log line or an error raised on every request has a
  monthly price. Debug-level logging in production is a cost decision
  as well as a signal-to-noise one.
- **Alert fatigue.** An alert that fires and is ignored trains the
  team to ignore alerts. Alert on symptoms users feel (error rate,
  latency), not on every cause, and delete alerts nobody acts on.
- **Personal data.** Error trackers capture request data by design,
  and their defaults are narrower than most teams assume. The Rollbar
  Ruby gem's default `scrub_fields` covers password and secret fields;
  everything else in the request is sent. In Rails it calls
  `current_user` to identify the affected person automatically. Sentry
  scrubs on its servers by default, but recent major versions of its
  SDKs collect user identity by default (Python SDK 3.0's
  `data_collection`, Ruby SDK 8.0's `user_info`), where older versions
  did not. Review what each SDK sends, against the handbook's rules on
  [personal data](../../../handbook/logging.md#pii-and-sensitive-data-in-logs),
  before the first production deploy, and again on every major SDK
  upgrade.

## Where the framework draws the line

- **Telemetry is part of the feature.** Structured events with
  correlation IDs, the release on every error report, and a deploy
  event from the pipeline are written with the code, not added after
  the first incident.
- **Open protocols.** OpenTelemetry for traces, W3C Trace Context for
  propagation, vendor SDKs isolated behind adapters, as the
  [handbook](../../../handbook/logging.md#the-logging-hierarchy)
  describes.
- **Mitigate first, then diagnose.** Roll back, then investigate with
  the telemetry the incident left behind.
- **Every production investigation ends locally.** A reproduction, a
  debugger, and a regression test, never a fix based on a plausible
  reading of the logs alone.
