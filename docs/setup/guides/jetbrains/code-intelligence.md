# Code Intelligence

In VS Code, everything the editor knows about a language comes from a
[language server](../vscode/language-servers.md): a separate process
the editor asks questions over the Language Server Protocol. A
JetBrains IDE mostly answers those questions itself, from a model of
the code it builds and keeps inside its own process. It can also host
language servers, and increasingly does, for tools that have one.

This page covers the two models side by side, how RubyMine
understands Ruby (the language where the difference matters most),
PyCharm's Python tools, which copy of a linter or formatter each IDE
runs, and what to do when the IDE's understanding is wrong. The
facts are taken from JetBrains' current documentation for the 2026.3
releases.

## The IDE's own model

[How JetBrains IDEs Work](index.md#the-architecture) introduces the
pieces: the IDE parses every file into its **PSI** model, indexes the
project and its dependencies, and runs completion, navigation, find
usages, inspections, and refactorings against that model in process.

Three consequences separate this from a language server:

- **Refactorings see the whole project.** A rename, move, or change
  signature runs against the IDE's index of every file, with a preview
  of each change, including usages in templates, configuration, and
  strings where the IDE recognizes them.
- **Inspections are part of the IDE.** Hundreds of built-in checks with
  quick-fixes, configured per project in an
  [inspection profile](settings.md#inspection-profiles), not supplied
  by a separate linter process.
- **Framework knowledge is built in.** The IDE's language plugins
  understand Rails, Django, and React conventions directly, rather
  than relying on a separate framework add-on.

The cost is that the model is only as good as JetBrains' support for
the language and framework, and it takes memory and indexing time to
build.

## Language servers inside JetBrains IDEs

Since 2023.2, the IntelliJ Platform has had an **LSP API** that lets
plugins connect language servers to the IDE. It is available in
IntelliJ IDEA, WebStorm, PhpStorm, PyCharm, DataSpell, RubyMine,
CLion, DataGrip, GoLand, Rider, and RustRover, and since 2025.1 in
PyCharm without a Pro subscription. It is not available in IntelliJ
IDEA's open-source builds or in Android Studio.

The supported part of the protocol has grown release by release:

| Release | LSP features added (selection) |
|---------|--------------------------------|
| 2023.2 | Diagnostics, quick-fixes, completion, go to declaration |
| 2023.3 | Code actions, formatting, hover documentation |
| 2024.2 | Find usages, semantic highlighting |
| 2025.2 | Inlay hints, folding |
| 2025.3 | Workspace and document symbols, parameter info, call and type hierarchy |
| 2026.1 | Rename, code lens, range formatting, organize imports |

JetBrains' own position on the two models is explicit: the platform's
native language support "still offers a wider range of integration
with IDE features than handling and presenting data provided by a
Language Server", so LSP "shouldn't be considered as a replacement
for the existing language API, but rather as an added value". In
practice, the IDE's own model handles the languages it supports
natively, and language servers fill in tools and languages it does
not: linters, type checkers, and niche languages.

WebStorm is a partial exception for TypeScript: it verifies TypeScript
"mainly based on the data from the TypeScript Language Service", the
same engine VS Code uses, combined with its own analysis.

## Ruby: RubyMine

Ruby is where the two models differ most, because Ruby's dynamic
dispatch and metaprogramming defeat a purely static view of the code.
[Language Servers](../vscode/language-servers.md#ruby-ruby-lsp)
describes Ruby LSP's position: no type system, static analysis with
heuristics, and limited knowledge of what metaprogramming defines.

RubyMine starts from the same problem with more machinery:

- **A symbol-based engine.** RubyMine 2026.3 enables a
  "symbol-based code insight engine" by default, expanded in 2026.2,
  which changes "how RubyMine understands Ruby code, especially
  classes, modules, and constants". JetBrains reports Find Usages
  "about 60% faster in large projects". It recognizes namespaces
  implied by the Rails directory layout (`app/models/admin/user.rb` as
  `Admin::User`), symbols declared only in RBS, and aliases of
  dynamically created classes and modules. JetBrains notes that
  "support for methods is planned for future releases", and the
  previous implementation can be restored in **Settings | Languages &
  Frameworks | Ruby | Code Insight**.
- **RBS signatures.** RubyMine "supports RBS type signatures and uses
  them to determine the type of Ruby elements", in completion,
  parameter info, and **View | Type Info**. Its built-in **RBS
  Collection** integration downloads community signatures "for all
  gems in your project" in the background, which requires the `rbs`
  gem, version 3.2 or later, in the project's environment.
- **Sorbet signatures.** "When a type cannot be inferred reliably,"
  RubyMine uses Sorbet signatures, inline `sig` blocks or `.rbi` files,
  for parameters, return values, and expressions, and warns when an
  argument or return value does not match its signature.
- **Rails navigation.** **Navigate | Related Symbol** jumps between
  Rails components: a controller action to its view or to its route in
  `routes.rb`, a model to its factory or to its table in `schema.rb` or
  `structure.sql`. Gutter icons do the same from the editor, and URL
  path inlay hints above controller actions lead to the route
  declaration.

This is the concrete content of the
[Choosing an IDE](../choosing-an-ide.md#when-jetbrains-is-the-better-fit)
argument for RubyMine on large Rails codebases. Neither model makes
Ruby statically knowable: method-level symbol support is still to
come in RubyMine, and both tools improve substantially when a project
adopts RBS or Sorbet. A project that adds type signatures improves
code intelligence in either IDE.

## Python: PyCharm's Python tools

PyCharm uses its own model for Python and, alongside it, runs
external Python tools through the LSP API, configured in one place.
The supported tools are **Ruff** (linting and formatting), the type
checkers **Pyright**, **basedpyright**, **Pyrefly**, and **ty** (in
preview), and the formatter **Black**. PyCharm offers to enable a
tool when it detects it in the project's environment, shows the active
tools in the status bar, and saves the configuration in
`.idea/pyLspTools.xml`.

**Which copy runs** is shown in the tools table's **Lookup** column.
PyCharm tries, in order:

1. **Env:** the tool installed in a project environment
2. **Path:** an executable on the `$PATH`, or an explicit path
3. **uvx:** running the tool through `uv` without installing it

The first source that has the tool wins, and is shown in bold. Under
the framework, a project's `.venv` that lists Ruff in its development
dependencies supplies the Env copy, which is the same version the
pre-commit hook runs.

Ruff's integration covers inspections, formatting (optionally sorting
imports), the import optimizer, and **Run code fixes on save**, which
applies Ruff's safe fixes whenever a file is saved. The framework's
[position on save actions](settings.md#actions-on-save) applies: leave
it off, and apply fixes deliberately with **Code | Apply Ruff Fixes**,
which works on a whole scope at once, or through the hook.

When enabling a type checker alongside PyCharm's own analysis, expect
some overlap in the warnings, as with two servers attached to one file
in VS Code. Choose the checker the project's CI runs, so that the
editor and CI agree.

## Which copy of the tool runs

The framework's rule, stated on the
[Extensions](../vscode/extensions.md#extensions-and-the-toolchain) page
for VS Code, is that the editor and the pre-commit hook run the same
tool at the same version. JetBrains IDEs mostly locate the project's
own copy:

| Tool | IDE | Where it comes from |
|------|-----|---------------------|
| RuboCop | RubyMine | Requires the `rubocop` gem in the project's environment, and uses the project's `.rubocop.yml`. A server mode is available with RuboCop 1.31 or later |
| Ruff, Black, type checkers | PyCharm | The project environment first, then `$PATH`, then `uvx` |
| ESLint | WebStorm | With automatic configuration, the package in the project's `node_modules` and the nearest configuration file |
| Prettier | WebStorm | The package in the closest `node_modules` |
| Biome | Any | The Biome team's own plugin, which works in every JetBrains IDE |

Because RubyMine requires RuboCop from the project's bundle, it runs
whatever version the project's `Gemfile.lock` pins, which is the
version the hook runs. A project that does not have RuboCop in its
bundle gets no RuboCop inspection, and RubyMine offers to install it.

## When the IDE is wrong

| Symptom | Likely cause | First step |
|---------|--------------|------------|
| Code is red, but runs fine | Wrong interpreter or Ruby, or dependencies not installed | Check the project interpreter or Ruby SDK in Settings |
| Navigation and completion missing after opening | Indexing still running | Wait for the status bar's indexing to finish |
| Results stale after a branch switch or dependency change | Index out of date | **File \| Repair IDE**, then **Invalidate Caches** if needed |
| A Ruby method's type is unknown | Static analysis cannot see it | Add an RBS or Sorbet signature; use Find Usages and text search together |
| The same warning reported twice | An inspection and an external tool cover the same rule | Turn the inspection down, and let the project's linter own the rule |
| An LSP tool shows nothing | Executable not found in any lookup source | Check the tool's Lookup column, shown in red when nothing is found |

**Repair IDE** before **Invalidate Caches**, as
[How JetBrains IDEs Work](index.md#finding-out-what-the-ide-is-doing)
describes: it fixes most unresolved-code problems without discarding
the index.

The terminal remains the check, as in VS Code: when the IDE finds
nothing or something implausible, `rg` and `git grep` answer the
narrower question of where a string appears.

## Where the framework draws the line

- **Trust the IDE's model for what it supports natively**, and use
  language servers for the tools and languages it does not.
- **Run the project's tools.** RuboCop from the bundle, Ruff from the
  project environment, ESLint and Prettier from `node_modules`, so the
  IDE, the terminal, and the hooks agree.
- **Fixes on save off**, including Ruff's.
- **Types help every editor.** RBS or Sorbet signatures in a Ruby
  project improve RubyMine and Ruby LSP alike.
