# Settings and the Settings Hierarchy

A VS Code setting does not have a value. It has a stack of candidate
values, one per layer, and VS Code picks the winner each time the
setting is read. Most settings confusion (a workspace setting that
does nothing, a preference that follows the engineer into a project
where it does not belong, a value nobody remembers setting) is a
question about which layer won.

This page covers the layers, the two rules that decide between them,
which settings are allowed in which layer, and how the framework's
`vscode/settings.json.example` template uses the hierarchy.

## The layers

From lowest precedence to highest. Each later layer overrides the
ones before it.

| # | Layer | Where it lives | Owned by | Committed? |
|---|-------|----------------|----------|-----------|
| 1 | Default | Built into VS Code and each extension | VS Code, extension authors | n/a |
| 2 | User | `~/.config/Code/User/settings.json` (Linux), `~/Library/Application Support/Code/User/settings.json` (macOS); per-profile copies under `User/profiles/` | The engineer | No |
| 3 | Remote | `~/.vscode-server/data/Machine/settings.json` on the remote host or container | The engineer, per machine | No |
| 4 | Workspace | `.vscode/settings.json` in the opened folder, or the `settings` block of a `.code-workspace` file | The team | Yes |
| 5 | Workspace folder | `.vscode/settings.json` in one folder of a multi-root workspace | The team | Yes |
| 6–10 | Language-specific | `"[ruby]": { … }` blocks: language defaults from extensions, then the same blocks in layers 2–5 | All of the above | Varies |
| 11 | Policy | Administrator-managed: Group Policy, macOS configuration profiles, or a policy file on Linux | The organization | n/a |

The **User** layer belongs to whichever profile is active; profiles
are covered on their own page. The **Remote** layer exists only when
VS Code is connected to a remote host, container, or WSL, and lets the
same engineer configure that machine differently from the laptop.
**Policy** settings, where an organization uses them, override
everything and appear locked in the Settings editor.

## Rule one: later layers win, except that objects merge

For settings whose value is a string, number, boolean, or array, the
highest layer that sets the value wins outright. A workspace
`"editor.rulers": [100]` replaces a user `"editor.rulers": [80, 120]`
completely; the arrays are not combined.

Settings whose value is an **object** are merged key by key across
layers. The framework's template relies on this:

```jsonc
// User settings: the engineer's own exclusions
"files.watcherExclude": { "**/tmp/**": true }

// Workspace settings: from the framework template
"files.watcherExclude": { "**/node_modules/**": true, "**/.venv/**": true }

// Effective value in that workspace
"files.watcherExclude": {
  "**/tmp/**": true,
  "**/node_modules/**": true,
  "**/.venv/**": true
}
```

The team's exclusions and the engineer's coexist. Where both layers
set the same key, the higher layer wins for that key only.

## Rule two: language-specific beats everything below it

Layers 6 through 10 are the language-specific mirror of layers 1
through 5, and **every one of them outranks every non-language
layer**. A language-specific *default*, contributed by an extension and
never written by anyone on the team, beats a non-language
*workspace* setting.

This is the most common way a committed workspace setting silently
does nothing, and the framework's own template did exactly that
until it was tested.
The template disables format-on-save at the workspace level:

```jsonc
"editor.formatOnSave": false
```

The Ruby LSP extension contributes these language defaults:

```jsonc
"[ruby]": {
  "editor.defaultFormatter": "Shopify.ruby-lsp",
  "editor.formatOnSave": true,
  "editor.formatOnType": true
}
```

For a Ruby file, the effective value of `editor.formatOnSave` is
`true`. The workspace setting sits in layer 4; Ruby LSP's default sits
in layer 6. The framework's
[position on format-on-save](../../../tools/editors.md#disable-format-on-save)
was being overridden by an extension the template itself recommends.

The fix is to state the setting inside the language block, at the
workspace level, which puts it in layer 9:

```jsonc
"[ruby]": {
  "editor.defaultFormatter": "Shopify.ruby-lsp",
  "editor.formatOnSave": false,
  "editor.formatOnType": false
}
```

The framework's template now repeats `editor.formatOnSave: false` in
every language block it defines. The general lesson: **any setting the
team depends on should be stated at the language level for every
language the project uses.** A non-language workspace setting is a
default that any extension can quietly outrank. When a project adds a
language, its block gets the same values.

These results were verified on VS Code 1.147 with Ruby LSP 0.10.8,
using a probe extension that reads the effective value and each
layer's contribution through `workspace.getConfiguration().inspect()`:

| Workspace `settings.json` | Effective `formatOnSave` for Ruby |
|---------------------------|-----------------------------------|
| `"editor.formatOnSave": false` only | `true`; the extension default wins |
| `"[ruby]": { "editor.formatOnSave": false }` | `false` |
| `"[ruby][python]": { "editor.formatOnSave": false }` | `true` |

!!! warning "Multi-language blocks do not override extension defaults"

    VS Code accepts one block for several languages, such as
    `"[ruby][python]": { … }`, and it is tempting as a way to state a
    team rule once. It does not outrank an extension's single-language
    default. The Settings editor and `inspect()` both report the
    block's value, while the effective value remains the extension's.
    This held with the block alone, alongside a separate `"[ruby]"`
    block, in a single folder, and in a multi-root workspace. Use one
    block per language.

The same rule applies in reverse to the engineer. A user-level
`"[python]": { "editor.formatOnSave": true }` beats a non-language
workspace `false`. Language blocks in user settings are powerful and
easy to forget.

## Not every setting is allowed in every layer

Each setting declares a **scope**, which limits the layers it may be
set in:

| Scope | Can be set in | Typical examples |
|-------|---------------|------------------|
| Application | User only, shared across all profiles | Update behavior, telemetry |
| Machine | User or Remote, never Workspace | Paths to executables and other per-machine values |
| Window | User, Remote, Workspace | UI and window behavior |
| Resource | Any layer, including workspace folders | Most editor and file settings |
| Language-overridable | Any layer, and inside `"[language]"` blocks | Formatting, tab size, rulers |

The machine scope is a security boundary as much as a convenience. A
setting that names an executable, if honored from a repository's
committed `.vscode/settings.json`, would let any cloned repository
choose what VS Code runs. Machine-scoped settings in a workspace file
are ignored, and the Settings editor marks them as not applicable to
the workspace. [Workspace Trust](index.md#workspace-trust) covers the
remaining settings that could execute code.

Each setting's scope is shown in the Default settings JSON and in the
extension's documentation.

## Reading and editing settings

The Settings editor (++cmd+comma++ / ++ctrl+comma++) and the JSON files
edit the same data. The editor has tabs for **User**, **Remote** (when
connected), **Workspace**, and each **Folder** of a multi-root
workspace, and the tab selected is the layer being edited.

Useful filters in the Settings editor search box:

- `@modified`: only settings that differ from their default
- `@lang:ruby`: settings as they apply to Ruby files, including
  language-specific values
- `@ext:Shopify.ruby-lsp`: settings contributed by one extension

A setting modified in a layer other than the one being viewed shows a
note such as *Also modified in: Workspace*, which is the fastest way
to see that another layer is involved.

The JSON files are opened from the Command Palette:

- `Preferences: Open User Settings (JSON)`
- `Preferences: Open Workspace Settings (JSON)`
- `Preferences: Open Default Settings (JSON)`: read-only; every
  setting VS Code and the installed extensions know about, with its
  default value and description

Settings files are JSON with comments (JSONC): `//` and `/* */`
comments and trailing commas are allowed. The framework's template
uses comments to explain each block, and those comments survive in
the copy committed to each project.

## Finding out why a setting has its value

Work from the top of the stack down. The first layer that sets the
value is the answer.

1. **Policy.** Is the setting locked in the Settings editor?
2. **Language-specific, workspace folder and workspace.** Does
   `.vscode/settings.json` (or the `.code-workspace` file) have a
   `"[language]"` block that sets it?
3. **Language-specific, user.** Does user settings have a
   `"[language]"` block that sets it?
4. **Language-specific, extension default.** Search
   `Preferences: Open Default Settings (JSON)` for the language block,
   or use `@lang:` in the Settings editor and look for a value that
   differs from the general default.
5. **Workspace folder, workspace, remote, user**: the non-language
   layers, in that order.
6. **Default.**

Step 4 is the one people skip, and it is where extension behavior
hides. A related source of surprise is the **EditorConfig**
extension, which the template recommends: it applies a project's
`.editorconfig` values (indentation, line endings, final newline)
to each file as it opens, on top of whatever the settings layers
decided. For those properties, `.editorconfig` is the effective source
of truth, which is the framework's intent.

## What belongs in each layer

The principle from the
[editor positions](../../../tools/editors.md#philosophy): workspace
settings record team decisions; personal preferences stay in user
settings.

| Setting | Layer | Why |
|---------|-------|-----|
| Theme, font, font size, minimap | User | Personal; no effect on the code |
| Telemetry level | User | Personal, and application-scoped |
| Format-on-save disabled, per language | Workspace | Team decision that affects every diff |
| Default formatter per language | Workspace | Team decision; must match the pre-commit hook |
| `files.watcherExclude`, `search.exclude` | Workspace | Project layout knowledge |
| Integrated terminal default shell | Workspace or User | The framework's template sets zsh; personal override is fine |
| Interpreter or tool paths | Remote or User, or not at all | Machine-specific; mise shims on the PATH usually make them unnecessary |
| Indentation, line endings | `.editorconfig` | Applies to every editor, not only VS Code |

Two related files follow the same split:

- **Keybindings** (`keybindings.json`) exist only at the user level.
  There is no workspace keybindings file; a team cannot impose
  shortcuts.
- **Snippets** can be personal (user snippets) or shared
  (`.vscode/*.code-snippets` in the project). Shared snippets are a
  reasonable team artifact for boilerplate the project actually
  repeats.

## The framework's template, layer by layer

`vscode/settings.json.example` is copied to
`<project>/.vscode/settings.json` and committed. Every value in it is
a layer-4 or layer-9 setting.

- **`editor.formatOnSave`, `editor.formatOnPaste`,
  `editor.codeActionsOnSave`: off.** The non-language values set the
  workspace default. `editor.formatOnSave` is repeated inside each
  language block so that extension language defaults cannot override
  it (rule two).
- **`editor.acceptSuggestionOnCommitCharacter`,
  `*.suggest.autoImports`: off.** Completion that commits on a
  typed character, or inserts import lines unasked, changes the file
  without an explicit decision.
- **Language blocks with `editor.defaultFormatter`.** Biome for
  TypeScript, JavaScript, and JSON; Ruff for Python; Ruby LSP for Ruby.
  The formatter runs only when invoked (`Format Document` or the
  pre-commit hook), and the editor and the hook agree on which tool
  formats which file.
- **`files.watcherExclude` and `search.exclude`.** Objects, so they
  merge with whatever the engineer excludes at the user level
  (rule one). The watcher list keeps VS Code from watching dependency
  and build directories, which matters on large repositories and on
  Linux, where file-watch handles are a limited resource.
- **`terminal.integrated.defaultProfile.osx` / `.linux`: zsh.**
  Integrated terminals start the framework's shell, so mise and direnv
  activate as they would in any other terminal.

## Settings Sync

VS Code's built-in Settings Sync stores user settings, keybindings,
snippets, extensions, UI state, and profiles in a Microsoft or GitHub
account and applies them on every machine that signs in.
Machine-scoped settings are not synced, and individual settings can be
excluded with `settingsSync.ignoredSettings`.

The framework does not manage VS Code user settings through the
dotfiles. They are personal, they change often through the UI, and
VS Code rewrites the file freely. Settings Sync is the supported way
to carry them between machines; whether to use it is the engineer's
choice. Everything a project depends on lives in the project's
committed `.vscode/` directory, where Settings Sync never touches it.
