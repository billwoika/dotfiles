# Language Servers

Go to definition, find references, rename a symbol across a project,
hover documentation, completion, the red underline under a misspelled
method: none of it comes from VS Code. It comes from a **language
server**, a separate program that understands one language and
answers the editor's questions about it.

This page covers the Language Server Protocol, what passes between
the editor and a server, how a server finds the project and its
dependencies, where servers are weak, and what to do when one is
wrong. It is the longest of the VS Code pages because language
servers are where most "the editor doesn't understand my code"
problems live.

## The problem the protocol solves

Before language servers, every editor implemented every language
itself. Ruby support in Vim, Emacs, Sublime Text, Eclipse, and each
IDE was a separate project with separate bugs, and a new editor
started with no language support at all. The work scaled with
editors multiplied by languages.

The **Language Server Protocol (LSP)** turns that into editors *plus*
languages. Microsoft published it in 2016, alongside VS Code, as an
open specification. A language community writes one server; any
editor that speaks the protocol gets that language's code
intelligence. The same Ruby LSP server that runs under VS Code also
runs under Neovim, Helix, Emacs, and Zed.

## How it works

The editor (the **client**) starts the server as a child process and
talks to it over standard input and output. Messages are JSON-RPC: a
`Content-Length` header followed by a JSON body.

A go-to-definition request and its answer:

```text
Content-Length: 187

{"jsonrpc":"2.0","id":42,"method":"textDocument/definition",
 "params":{"textDocument":{"uri":"file:///home/dev/shop/app/models/order.rb"},
           "position":{"line":17,"character":12}}}
```

```text
Content-Length: 196

{"jsonrpc":"2.0","id":42,
 "result":[{"uri":"file:///home/dev/shop/app/models/line_item.rb",
            "range":{"start":{"line":3,"character":6},"end":{"line":3,"character":14}}}]}
```

Positions are line and character, counted from zero. The server
answers with a location; the editor opens it. Neither side knows
anything about the other's internals.

### The lifecycle

```mermaid
sequenceDiagram
    participant E as Editor (client)
    participant S as Language server
    E->>S: initialize (workspace root, client capabilities)
    S-->>E: server capabilities
    E->>S: initialized
    Note over S: indexes the project
    E->>S: textDocument/didOpen (full text)
    S-->>E: textDocument/publishDiagnostics
    E->>S: textDocument/didChange (each edit)
    E->>S: textDocument/hover, /definition, /completion ...
    S-->>E: results
    E->>S: shutdown, exit
```

Three points in that sequence explain most behavior:

- **Capabilities are negotiated.** In `initialize`, each side declares
  what it supports. A server that does not implement rename simply
  does not advertise it, and VS Code greys out `Rename Symbol`. "This
  feature does nothing" is often "this server does not offer it".
- **The editor owns the text.** The editor sends the open file's full
  contents, then every change as it happens. The server analyzes the
  unsaved buffer, not the file on disk, which is why diagnostics
  update while typing.
- **The server owns the understanding.** On startup the server reads
  the project, and usually its dependencies, into an index. Until
  that finishes, answers are partial. A large project takes a
  noticeable time to index, and the status bar usually shows it.

### What a server can provide

| Feature | Protocol method (abbreviated) | Where it appears in VS Code |
|---------|-------------------------------|-----------------------------|
| Diagnostics | `publishDiagnostics` | Squiggles, the Problems panel |
| Completion | `completion` | Suggestions while typing |
| Hover | `hover` | Documentation on mouse-over |
| Go to definition, references, implementation | `definition`, `references`, `implementation` | ++f12++, ++shift+f12++, Peek |
| Rename | `rename` | `Rename Symbol` (++f2++) across files |
| Code actions | `codeAction` | The lightbulb: quick fixes, refactors |
| Formatting | `formatting`, `rangeFormatting` | `Format Document` |
| Document and workspace symbols | `documentSymbol`, `workspace/symbol` | Outline view, ++cmd+t++ / ++ctrl+t++ |
| Semantic tokens | `semanticTokens` | Highlighting by meaning, not only syntax |
| Inlay hints | `inlayHint` | Inferred types and parameter names inline |

The protocol is versioned (3.18 is current) and grows; servers
implement the subset that suits their language.

## Not everything is LSP

The protocol is the common case, not the only one.

- **TypeScript and JavaScript** in VS Code are built in and talk to
  `tsserver`, TypeScript's own server, over its own JSON protocol. The
  features look the same. Other editors reach `tsserver` through an
  LSP wrapper.
- **Linters and formatters are often servers too.** Ruff and Biome
  each run as a language server that provides only diagnostics, code
  actions, and formatting. A Python file can have two servers attached
  at once: Pylance for navigation and types, Ruff for lint and
  format. Each diagnostic in the Problems panel names its source.
- **Some extensions are not servers at all** and call a command-line
  tool on save or on demand. The distinction matters only when
  debugging: a server has a long-running process and an Output
  channel; a command-line integration has neither.

## How a server finds the project

A language server is only as good as its picture of the project:
which files belong to it, which dependencies it uses, and which
version of the language runs it. Most server problems are a wrong
picture, not a bug.

The picture is assembled from three things:

1. **The workspace root**, sent in `initialize`. Open the repository
   root, not a subdirectory, or the server misses configuration that
   lives at the root.
2. **Project configuration files**: `Gemfile` and `Gemfile.lock`,
   `pyproject.toml`, `tsconfig.json`, `package.json`.
3. **The language runtime and installed dependencies.** The server
   reads the actual installed gems, packages, or `node_modules` to
   understand imported code. This is where the framework's toolchain
   enters.

VS Code inherits mise's shims from the environment it starts in (see
[Where the environment comes from](index.md#where-the-environment-comes-from)).
Each language's server then needs to find the project's runtime, not
a system one.

### Ruby: Ruby LSP

Ruby LSP needs the project's Ruby and the project's gems. The
framework manages Ruby with [rv](../../../tools/package-managers.md#rv-ruby-version-and-gem-management),
and Ruby LSP supports rv directly:

```jsonc
// User settings
"rubyLsp.rubyVersionManager": { "identifier": "rv" }
```

The default, `auto`, tries to detect the version manager by running
the user's shell interactively, and usually succeeds. Setting `rv`
explicitly removes the guess. This is a user setting: the version
manager is a property of the engineer's machine, not the project.

On startup, Ruby LSP builds a **composed bundle** in the project's
`.ruby-lsp/` directory: a generated `Gemfile` containing everything in
the project's `Gemfile` plus the `ruby-lsp` gem (and the Rails add-on
for Rails projects). It runs `bundle install` against it and launches
the server from that bundle. The directory is generated state; it
belongs in the Ruby project's own `.gitignore`. The framework's global
ignore file deliberately leaves it out, since it lists only what the
framework itself generates in every project (such as `.venv/`), not
the state of individual language tools.

Two consequences for the framework:

- **Formatting comes from the project's bundle.** With the default
  `"rubyLsp.formatter": "auto"`, Ruby LSP formats with RuboCop (or
  Syntax Tree, or Standard) only if the project's `Gemfile` depends on
  it **directly**. Globally installed formatters are not used. This
  matches the framework's rule that the editor and the pre-commit
  hook run the same pinned tool.
- **After changing the `Gemfile`,** restart the server
  (`Ruby LSP: Restart`) so the composed bundle is rebuilt.

**Where Ruby LSP is weak.** Ruby LSP has no type system. It analyzes
statically and falls back to heuristics, so it cannot know the type
of a method's return value, and completion after a method call is
often missing. Metaprogramming (`define_method`, `method_missing`,
most of Rails' conventions) is invisible to static analysis without
help. The **Ruby LSP Rails** add-on fills part of the gap by asking
the running application about its models, routes, and associations.
Projects that adopt a type checker (Sorbet or Steep) get much more
accurate results, and Ruby LSP defers to Sorbet where it is present.
This gap is the strongest technical argument for
[RubyMine on large Rails codebases](../choosing-an-ide.md#when-jetbrains-is-the-better-fit).

### Python: Pylance and the interpreter

Python's language server needs to know which interpreter, and
therefore which installed packages, the project uses. With the
framework's mise configuration (`python.uv_venv_auto`), each project
has a `.venv/` in its root, and VS Code's Python tooling looks there
first: a workspace-local `.venv` is selected automatically before any
global interpreter.

When the choice is wrong, the status bar shows the selected
interpreter; clicking it, or `Python: Select Interpreter`, changes it.

The symptom of a wrong interpreter is unmistakable: imports of
installed packages are underlined as unresolved while the code runs
fine in the terminal. The terminal is using the project's `.venv`;
the language server is not.

Pylance uses one interpreter for the whole workspace. A multi-root
workspace with two Python projects on different virtual environments
needs one window per project, or accepts unresolved imports in one of
them.

Pylance is licensed only for Microsoft's builds of VS Code. On a fork,
the open-source servers it is built on (Pyright, or the community
fork basedpyright) provide the same core analysis.

### TypeScript: the workspace version

VS Code ships its own copy of TypeScript, which may differ from the
version in the project's `node_modules`. When a project pins
TypeScript, `TypeScript: Select TypeScript Version` → *Use Workspace
Version* makes the editor's type checking match the project's build.
Without it, the editor and `tsc` can disagree about what is an error.

## When the server is wrong

| Symptom | Likely cause | First step |
|---------|--------------|------------|
| Imports of installed packages unresolved | Wrong interpreter or Ruby, or dependencies not installed | Check the selected interpreter or version manager; install dependencies |
| Definitions in a new gem or package missing | Index or composed bundle predates the change | Restart the language server |
| Go to definition finds nothing in Ruby, works in the same file | Receiver type unknown to static analysis | Use workspace symbol search or `rg`; see "Where Ruby LSP is weak" |
| The same error reported twice | Two servers attached to the language (for example Pylance and a second Python server) | Disable one, per workspace if necessary |
| No features at all; nothing in the status bar | Server failed to start | Read its Output channel |
| Results lag far behind typing | Server still indexing, or a very large workspace | Wait for indexing; exclude generated directories |

**Restart the server, not the editor.** Each language has a command:
`Ruby LSP: Restart`, `Python: Restart Language Server`,
`TypeScript: Restart TS Server`. A restart re-reads configuration and
re-indexes, which fixes most stale-state problems in seconds.

**Read the Output channel.** Every server logs to its own channel in
the Output panel (*Ruby LSP*, *Python Language Server*, *TypeScript*).
A server that failed to start almost always says why: a missing
runtime, a failed `bundle install`, an interpreter that does not
exist.

**Trace the protocol when the log is not enough.** Extensions built on
Microsoft's language client library accept a trace setting with the
values `off`, `messages`, and `verbose`, which logs every request and
response to the Output channel. The exact setting name is in each
extension's documentation. A trace shows definitively whether the
editor asked and what the server answered.

**Exclude what is not code.** Servers index what they are given.
Generated directories (`tmp/`, `log/`, `coverage/`, build output)
cost indexing time and produce false matches. The framework's
`files.watcherExclude` and `search.exclude` template entries help;
most servers also have their own exclude setting.

## Trust the server, verify with the terminal

The framework's position, from the
[editor positions](../../../tools/editors.md#code-intelligence-the-lsp-contract),
is to rely on the language server for navigation in any project large
enough to have one. A text search cannot tell a method call from a
comment, or one `save` method from another; a server can.

The terminal is the check, not the replacement. When the server
returns nothing, or something implausible, `rg` or `git grep` answers
the narrower question of where a string appears. For dynamic
languages, the two together are more reliable than either alone:
the server for what it can prove, text search for what it cannot see.

## Beyond VS Code

Because the protocol is public, the servers on this page are not
VS Code's. Neovim has a built-in LSP client; Emacs ships Eglot; Helix
and Zed are built around LSP. JetBrains IDEs do not use LSP for the
languages they support natively. They build their own model of the
code, which is the difference the JetBrains pages examine. Their
platform can host LSP servers for languages they lack.

## Where the framework draws the line

- **Per machine (user settings):** how the server finds the runtime,
  such as the Ruby version manager, interpreter paths, and trace
  settings.
- **Per project (committed):** what the server needs to know about
  the project: `tsconfig.json`, `pyproject.toml`, the `Gemfile`
  dependencies that choose the formatter, and server-specific exclude
  settings in `.vscode/settings.json`.
- **Never committed:** generated server state, such as `.ruby-lsp/`,
  ignored in the project's own `.gitignore`.
- **The toolchain rule:** servers and formatters use the project's
  pinned runtime and dependencies, so the editor, the terminal, and
  the hooks agree.

The next page, Debugging, covers the language server's counterpart
for running code: the Debug Adapter Protocol and `launch.json`.
