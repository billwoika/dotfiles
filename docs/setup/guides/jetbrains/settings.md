# Settings

VS Code resolves every setting through
[eleven layers](../vscode/settings.md#the-layers), and most settings
confusion there is a question of which layer won. JetBrains IDEs are
simpler and more rigid: each setting lives at exactly **one** of two
scopes, the IDE or the project, and there is no merging between them.
The questions are which scope a setting belongs to, and which of the
project's files belong in git.

This page covers the two scopes, the settings the framework cares
about (code style, EditorConfig, Actions on Save, inspections, run
configurations, data sources), and what to commit from `.idea/`.

## Two scopes

**IDE settings** "apply to all projects that you open with a specific
installation or version" of the IDE. They are stored in the IDE's
[configuration directory](index.md#where-the-ide-keeps-its-files):
keymaps, appearance, editor behavior, installed plugins, and the IDE
code style scheme.

**Project settings** "apply to the current project only" and are
stored as XML in the project's `.idea/` directory: the project code
style, inspection profiles, run configurations, Actions on Save,
version control mappings, data sources, and required plugins.

In the Settings dialog (++cmd+comma++ on macOS, ++ctrl+alt+s++ on
Linux), project settings are marked with a **For current project**
icon. A setting without the icon is an IDE setting.

**Settings for new projects.** **File | New Projects Setup | Settings
for New Projects** sets the default value of project settings for
projects created afterward. It is where an engineer's preferred
project defaults (Actions on Save off, a preferred inspection
profile) belong, so they do not have to be repeated per project.
Existing projects are unaffected.

The contrast with VS Code matters in one direction. A VS Code user
preference can override a team's workspace setting by accident,
through a language block; a JetBrains IDE setting cannot override a
project setting, because they are never the same setting. The cost is
the reverse: a project setting that one engineer prefers differently
has no personal override. Changing it changes the shared file.

## Code style and EditorConfig

The IDE ships two code style schemes:

- **The Project scheme**, stored in `.idea/codeStyles/` and shared
  through version control. There is only one per project.
- **IDE-level schemes** (the Default scheme and any copies), stored in
  the configuration directory and not shared.

**EditorConfig** support is bundled and enabled by default. The
options in an `.editorconfig` file apply to its directory and every
subdirectory "on top of the current project code style", and
anything `.editorconfig` does not define comes from the current
scheme. When several `.editorconfig` files apply, the one closest to
the edited file wins for the options it sets.

The framework's position, from the
[editor positions](../../../tools/editors.md#editorconfig): `.editorconfig`
is the cross-editor formatting contract (indentation, line endings,
final newline, trailing whitespace) and applies the same way in
VS Code and every JetBrains IDE. The Project code style scheme covers
what EditorConfig cannot express, such as wrapping and alignment
rules, and is committed so that the IDE's formatter agrees across
the team.

The IDE's formatter is not the project's formatter. RuboCop, Ruff,
and Biome, run by the [pre-commit hooks](../../../git/tool-enforced-practices.md#pre-commit-hooks-via-lefthook),
are the source of truth for formatting. The Project scheme should be
configured to agree with them as far as it can, and where they
disagree, the hook wins.

## Actions on Save

**Settings | Tools | Actions on Save** is the JetBrains counterpart of
VS Code's format-on-save. It is a project setting, and it offers
Reformat code, Optimize imports, Rearrange code, Run code cleanup,
Update copyright notice, Run Prettier, and Build project, among
others.

The framework's position is to
[leave format-on-save off](../../../tools/editors.md#disable-format-on-save):
formatting is applied deliberately, by a command or by the hook, so
that diffs contain only intended changes. In JetBrains terms, leave
**Reformat code**, **Optimize imports**, and **Rearrange code**
unchecked in each project, and set them off once in **Settings for
New Projects** so new projects start that way.

Because each setting has a single scope, the problem described on the
VS Code settings page, where a language extension silently re-enables
format-on-save, does not arise here. A JetBrains project that has
Actions on Save off has it off.

## Inspection profiles

Inspections are the IDE's built-in static analysis, and their
severities are configured in profiles at either scope:

- **Profiles stored in the project**, saved to `.idea/inspectionProfiles/`
  and shareable through version control. The default is named
  *Project Default*.
- **Profiles stored in the IDE**, saved in the configuration directory
  and not shareable.

A team that commits its *Project Default* profile agrees on which
inspections are errors, which are warnings, and which are off, in the
same way a committed linter configuration does. **Copy to Project**
and **Copy to IDE** in **Settings | Editor | Inspections** move a
profile between the scopes.

Where an inspection duplicates a rule the project's linter already
enforces, the linter is the authority; the inspection can be turned
down to avoid two warnings for one problem.

## Run configurations

A run configuration describes how to run, test, or debug something,
the JetBrains counterpart of a VS Code launch configuration. Each one
is either:

- **Temporary**, created by running something from the editor gutter.
  The IDE keeps at most five and replaces the oldest.
- **Permanent**, saved explicitly, which remains until removed.

A permanent configuration with **Store as project file** enabled
(**Run | Edit Configurations**) is written to `.idea/runConfigurations/`
by default, or to another chosen location, and can be committed.
Enabling the option does not commit anything by itself.

The framework ships two as templates, `RSpec_current_file.xml` and
`Pytest_current_file.xml` in the dotfiles' `jetbrains/runConfigurations/`.
Each runs the test file open in the editor through the `$FilePath$`
macro, so one configuration serves every test file. As
`jetbrains/README.md` puts it, a committed run configuration is
documentation of how to run a piece of the project.
[Debugging](debugging.md#run-configurations) covers them in depth.

## Data sources

The database tools (in DataGrip, and bundled in RubyMine, PyCharm,
and WebStorm) store connection definitions as **data sources**, at one
of two levels:

- **Project** (the default), stored in `.idea/dataSources.xml`.
- **Global**, available in every project the IDE opens. **Make
  Global** and **Move to Project**, in the data source's context menu,
  switch between them.

Passwords are not written to the project files. The IDE "uses the
native password management system or KeePass", configured in
**Settings | Appearance & Behavior | System Settings | Passwords**.
There is one exception: a password included in the JDBC URL itself is
saved with the URL.

### Whether to commit `dataSources.xml`

The framework leaves this to each team. Both choices are sound:

- **Commit `dataSources.xml`.** Everyone who clones the project gets
  the development database connections, pointing at the local Compose
  services, without setup. It suits a team that works mostly in
  JetBrains IDEs.
- **Ignore it, and document connections elsewhere** (a `db/README.md`
  with hosts, ports, and database names). It suits a mixed team, where
  VS Code and terminal users get nothing from a JetBrains file, and it
  removes any chance of a production connection reaching git.

Whichever a team chooses:

- **Never commit** `.idea/dataSources.local.xml` or the
  `.idea/dataSources/` directory. They hold per-developer and cached
  state. The framework's `gitignore.example` ignores both.
- **Review `dataSources.xml` before committing it.** It must contain
  only development connections, and no JDBC URL with an embedded
  password.
- **Keep production and shared-environment connections global** (or
  in DataGrip), not in a project file that could be committed.

## What to commit from `.idea/`

When version control is enabled, the IDE moves `workspace.xml`, the
file of personal state, into its own ignore list automatically.
Beyond that, JetBrains' guidance lists what not to share: `workspace.xml`,
`usage.statistics.xml`, the `dictionaries` and `shelf` directories,
and, for Maven and Gradle projects, generated library and module
files.

The framework's position, encoded in `gitignore.example`:

| Path | Commit? | Why |
|------|---------|-----|
| `.idea/codeStyles/` | Yes | The Project code style scheme |
| `.idea/inspectionProfiles/` | Yes | Team inspection severities |
| `.idea/runConfigurations/` | Yes | Shared run and debug configurations |
| `.idea/externalDependencies.xml` | Yes | [Required plugins](applications.md#work-and-personal-without-profiles) |
| `.idea/vcs.xml` | Yes | Version control mapping |
| `.idea/*.iml`, `.idea/modules.xml` | Yes, outside Maven and Gradle projects | Module structure |
| `.idea/pyLspTools.xml` | Review first | PyCharm's [Python tools](code-intelligence.md#python-pycharms-python-tools); share enabled tools, not a manually chosen executable path |
| `.idea/dataSources.xml` | Team's choice | See [above](#whether-to-commit-datasourcesxml) |
| `.idea/workspace.xml` | No | Personal UI and window state |
| `.idea/usage.statistics.xml` | No | Personal usage data |
| `.idea/dictionaries/`, `.idea/shelf/` | No | Personal spelling dictionary, shelved changes |
| `.idea/dataSources.local.xml`, `.idea/dataSources/` | No | Per-developer and cached data source state |

The files are XML that the IDE writes, not files people edit, and the
IDE rewrites them freely. Two habits keep them manageable: review the
`.idea/` part of a diff before committing, as with any other change,
and commit settings changes on their own rather than mixed into a
feature. JetBrains' directory-based project format splits settings
across many files precisely so that merge conflicts in them are rare.

## Where the framework draws the line

- **`.editorconfig` first**, the Project code style second, and the
  project's formatter and linter as the final authority.
- **Actions on Save off**, per project and in Settings for New
  Projects.
- **Commit the team's decisions:** code style, inspection profile, run
  configurations, required plugins. Never personal state.
- **Data sources are a team decision,** with local state and
  credentials kept out of git either way.
