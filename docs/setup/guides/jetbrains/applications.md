# Applications

VS Code fans out by [profile](../vscode/profiles.md): one installation,
many named configurations. JetBrains fans out by **application**: one
IDE per technology stack, each a separate installation with its own
settings, plugins, caches, index, and process.

This page covers the product line, what each language IDE bundles
beyond its own language, choosing the application for a repository,
licensing, and how the framework's work and personal split maps onto
a model that has no profiles.

## The product line

JetBrains' current IDEs, with the languages JetBrains lists for each:

| IDE | Primary languages |
|-----|-------------------|
| IntelliJ IDEA | Java, Kotlin |
| PyCharm | Python, Jupyter, SQL |
| RubyMine | Ruby and Rails |
| WebStorm | JavaScript, TypeScript |
| GoLand | Go |
| RustRover | Rust |
| PhpStorm | PHP |
| CLion | C, C++ |
| Rider | .NET, Unity, Unreal Engine |
| DataGrip | Databases, SQL, NoSQL |

All of them are the same IntelliJ Platform with a different set of
bundled plugins. That is why keymaps, settings dialogs, run
configurations, and the debugger work the same way in every one, and
why moving between them costs less than it first appears.

## Each IDE covers more than its name

The language IDEs bundle the web and database tooling that real
projects need alongside the main language:

- **RubyMine** "includes all of WebStorm's features" for JavaScript,
  TypeScript, HTML, and CSS, and database tools "powered by DataGrip".
  A Rails application with a React or Hotwire frontend and a Postgres
  database is one RubyMine project.
- **PyCharm**'s paid tier adds deeper frontend framework support and
  database tools for "more than 40 databases" to the Python core. The
  2026.3 build bundles the JavaScript, database, and Shell Script
  plugins.
- **WebStorm** 2026.3 bundles the database plugin and the Shell Script
  plugin alongside its JavaScript and TypeScript support.
- **DataGrip** is the database tool alone. It does not bundle the
  Shell Script plugin.

The bundled-plugin details were read from the `product-info.json` of
PyCharm, WebStorm, and DataGrip 2026.3. In practice, the stack's
*primary* language decides the application, and the other languages
in the repository come along.

## Choosing the application for a repository

| Repository | Application |
|------------|-------------|
| Rails application, with or without a JavaScript frontend | RubyMine |
| Python service, data pipeline, or Django application | PyCharm |
| JavaScript or TypeScript only | WebStorm |
| Database work across projects | DataGrip, or the database tools in the language IDE |
| Dotfiles, shell scripts, infrastructure, CI configuration | Any IDE with the Shell Script plugin, or VS Code |

The last row is the weak spot named in
[Choosing an IDE](../choosing-an-ide.md#jetbrains): work that belongs
to no stack has no natural JetBrains application. Opening RubyMine to
edit a forty-line deploy script works, but it is out of proportion.
VS Code's [minimal profile](../vscode/profiles.md#the-minimal-profile)
is the better tool for that work, and using both families is a
legitimate arrangement.

### IntelliJ IDEA as the generalist

IntelliJ IDEA can host other languages through JetBrains' own
plugins. The Ruby plugin is described on JetBrains Marketplace as
providing "the same functionality as RubyMine", and the Python plugin,
according to the IntelliJ IDEA documentation, "implements all the
features of PyCharm". Which capabilities need the paid subscription
rather than the free core is listed on JetBrains' product comparison
page, and has changed with each licensing revision. One IntelliJ IDEA window can
then hold a Ruby service, a Java library, and a TypeScript frontend.

The cost is the one named in
[Choosing an IDE](../choosing-an-ide.md#what-each-choice-costs): it is
the heaviest option, and the configuration of every language lives in
one IDE. It suits engineers who genuinely work across JVM and
non-JVM stacks every day. For most Ruby or Python engineers, the
dedicated IDE is simpler.

### Running several at once

Each application is a separate JVM with its own heap and its own
index (see [How JetBrains IDEs Work](index.md#what-the-architecture-costs)).
Two IDEs open at once cost roughly twice the memory of one. A day
that crosses stacks crosses applications, and each switch is a
different window, a different index, and a different plugin set.
This is the context-switching cost of the JetBrains model, and
grouping work so that one IDE stays open for long stretches is the
practical answer.

## Licensing

JetBrains' licensing has changed often, and the current terms are on
its site. As of the 2026.3 releases:

- **IntelliJ IDEA** has been a single product since 2025.3, combining
  the former Community and Ultimate editions. Its core functionality
  is free for commercial and non-commercial use; the rest is a paid
  subscription.
- **PyCharm**'s "core features are free forever, for both commercial
  and non-commercial use", with a paid Pro tier.
- **CLion, DataGrip, Rider, RubyMine, RustRover, and WebStorm** are
  free for non-commercial use and paid for commercial use.
- **The All Products Pack** is a single subscription covering every
  IDE.

Licenses belong to a JetBrains Account. A non-commercial license does
not cover work for an employer, which makes licensing the first place
the work and personal split shows up in the JetBrains model.

## Work and personal without profiles

The framework splits everything by tenant first:
[repositories](../../../git/configuration.md#profile-files) under
`~/development/work/` and `~/development/personal/`, and in VS Code,
[profiles](../vscode/profiles.md#organizing-profiles-tenant-first-then-stack)
per tenant. JetBrains IDEs have no profile mechanism. One installation
of RubyMine has one set of IDE-level settings and one set of
installed plugins, whichever repository it opens.

What carries the split instead:

- **Commit identity and signing** come from git's configuration, which
  selects the work or personal identity by the repository's path.
  JetBrains IDEs run the same git, so the most important tenant
  boundary holds without any IDE configuration.
- **Project-level settings** live in each repository's `.idea/`
  directory: code style, inspections, run configurations, data
  sources. They differ per project by design.
- **Required plugins** are declared per project in
  **Settings | Appearance & Behavior | Required Plugins**, stored in
  `.idea/externalDependencies.xml`. A work repository can declare its
  organization's plugins there, committed with the project. This is
  the JetBrains counterpart of a project's recommended extensions.
- **Licenses** follow the JetBrains Account signed in to the IDE.

What does not split: installed plugins, IDE-level settings, and code
host accounts are shared by every project the IDE opens. Plugins are
enabled and disabled for the IDE as a whole, not per project. A work
organization's plugin, once installed, is present when personal
repositories are open too.

For most engineers, this is acceptable. Where the separation must be
strict (an employer requirement, a plugin that must never see personal
code, separate accounts that cannot coexist), the documented route is
a separate configuration: a properties file that sets
`idea.config.path`, `idea.system.path`, and `idea.plugins.path` to
tenant-specific directories, selected at launch through the
`IDEA_PROPERTIES` environment variable for IntelliJ IDEA. It works, and
it means maintaining two complete IDE configurations. The framework
does not set this up; an engineer who needs it is better served by
using a different application or a separate machine account per
tenant.

## Settings across applications

Because every application has its own configuration directory, a
change to a keymap or a color scheme in PyCharm does not appear in
RubyMine. Two mechanisms carry settings between them:

- **Backup and Sync** stores IDE settings in the JetBrains Account
  and can share them "between different JetBrains IDE products",
  including keymaps, code style, color schemes, and plugin states,
  with a scope that can cover all JetBrains IDEs. It syncs through a
  single account, so it is a cross-tenant mechanism in the same way
  as VS Code's
  [Settings Sync with profiles](../vscode/profiles.md#profiles-and-settings-sync).
- **File | Manage IDE Settings | Export Settings** writes the IDE-level
  settings to a file that another IDE imports with **Import
  Settings**. Project-level settings are not exported.

Settings are covered in depth on the next page.

## Where the framework draws the line

- **One application per stack**, chosen by the repository's primary
  language; the bundled web and database tooling covers the rest.
- **Tenant separation through git and the project**, not the IDE:
  identity and signing from git configuration, per-project settings
  and required plugins in `.idea/`.
- **Work outside any stack** in VS Code's minimal profile or any IDE
  with the Shell Script plugin, without forcing a JetBrains
  application to fit.
