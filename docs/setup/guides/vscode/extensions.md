# Extensions

Out of the box, VS Code edits text, runs terminals, and shows a git
diff. Everything else it knows about a language, a framework, a
container, or a code host comes from extensions. Choosing, installing,
and maintaining them is most of what configuring VS Code means, and
the [cost the framework names](../choosing-an-ide.md#vs-code) for
choosing VS Code.

This page covers what an extension is and what it can do, where
extensions live and how they relate to profiles, how a project
recommends them, how they update, and how far to trust them.

## What an extension is

An extension is a package with a manifest (`package.json`) that
declares what it **contributes** to the editor and when it should
**activate**.

Contributions are declarative and cost nothing until used:

- **Languages and grammars**: file associations and syntax
  highlighting
- **Commands**, menus, and keybindings
- **Settings**: new settings with their defaults and scopes
- **Configuration defaults**: values for existing settings, including
  language-specific ones such as `"[ruby]": { … }`. These sit in the
  language-default layer of the
  [settings hierarchy](settings.md#rule-two-language-specific-beats-everything-below-it)
  and outrank non-language workspace settings, which is why
  installing an extension can change behavior nobody configured.
- **Debuggers, task types, snippets, themes, and views**

**Activation** is when the extension's code starts running in the
[extension host](index.md#the-process-model). A well-behaved
extension activates only when needed: when a file of its language is
opened, when one of its commands runs, or when the workspace contains
a marker file such as a `Gemfile`. An extension that activates on
startup costs every window, whether or not it is used there.

Most language extensions are thin. On activation they start a
language server, a formatter, or a linter as a separate process and
relay between it and the editor. The extension decides *which*
executable to run, which matters for the framework (see
[Extensions and the toolchain](#extensions-and-the-toolchain)).

### Kinds of extension

| Kind | What it does | Examples |
|------|--------------|----------|
| Language support | Grammar, plus usually a language server client | Ruby LSP, Python, Even Better TOML |
| Formatter and linter | Runs a tool on the file and reports or applies results | Biome, Ruff, ShellCheck |
| Tool integration | Brings an external system into the editor | Docker, Dev Containers, pull request extensions for each code host |
| Appearance and input | Themes, icon sets, keymaps, Vim emulation | |
| Extension pack | Installs a list of other extensions at once; no code of its own | Language and framework "starter" packs |

Extension packs are convenient and opaque. A pack installs everything
it lists, including extensions the project does not need, and
uninstalling one member is not the same as removing the pack.
Installing members individually keeps the list deliberate.

## Where extensions are installed

Extensions are installed per user in `~/.vscode/extensions/`, on both
macOS and Linux. Each extension version is a directory named
`publisher.name-version`.

With [profiles](profiles.md), each extension is stored on disk
**once**, and each profile keeps its own list of the extensions it
uses (an `extensions.json` in the profile's directory). Installing the
same extension in five profiles stores it once; uninstalling it from
one profile leaves it in the others. This was verified on VS Code
1.147 by installing the same extension into two profiles and
inspecting both the extensions directory and each profile's list.

### Installing from the command line

```sh
code --install-extension charliermarsh.ruff                      # latest version, current profile
code --install-extension charliermarsh.ruff --profile work-python
code --install-extension tamasfe.even-better-toml@0.21.2         # a specific version
code --install-extension ./internal-tool-1.4.0.vsix              # a downloaded package
code --list-extensions --profile work-python                     # one ID per line
code --uninstall-extension charliermarsh.ruff --profile work-python
```

`--install-extension` with `--profile` requires the profile to exist
and fails with *Profile not found* otherwise; unlike opening a window
with `code --profile`, it does not create one.

`code --list-extensions --profile <name>` is the quickest way to
compare a profile with its tenant base, or to rebuild a stack profile
after the base changes.

## Extensions and profiles

Every install, uninstall, enable, and disable applies to the active
profile. This is what makes the [tenant-first scheme](profiles.md#organizing-profiles-tenant-first-then-stack)
work: the work code host's pull request extension exists only in work
profiles, and the Ruby tooling only in Ruby profiles.

Three controls go beyond a single profile:

- **Apply Extension to all Profiles**, in the extension's context
  menu in the Extensions view, makes it present in every profile. It
  suits tenant-neutral extensions (EditorConfig, a Vim emulator, a
  theme) and is wrong for anything tied to an account, for the same
  reason apply-to-all settings are.
- **Disable (Workspace)** turns an extension off for the current
  folder only, leaving it enabled everywhere else in the profile. It
  is the right tool when one repository conflicts with an extension
  the profile otherwise needs. The state is local to the machine and
  is not committed.
- **Install (Do not Sync)** installs an extension on this machine
  without Settings Sync carrying it to others.

## Recommending extensions for a project

A project lists the extensions it expects in `.vscode/extensions.json`:

```jsonc
{
  "recommendations": [
    "Shopify.ruby-lsp",
    "EditorConfig.EditorConfig"
  ],
  "unwantedRecommendations": [
    "rebornix.ruby"
  ]
}
```

- **`recommendations`**: VS Code prompts to install these the first
  time the workspace is opened, and `Extensions: Show Recommended
  Extensions` (the `@recommended` filter) lists them at any time.
- **`unwantedRecommendations`**: extensions VS Code should stop
  suggesting for this project, typically a deprecated predecessor of
  the one recommended.

Recommendations are suggestions, never installs. An engineer can
ignore them, and `extensions.ignoreRecommendations` silences the
prompts entirely. In a multi-root workspace the same lists go under
`extensions` in the `.code-workspace` file.

### Recommendations and settings are one contract

A committed `.vscode/settings.json` that names a formatter
(`"editor.defaultFormatter": "charliermarsh.ruff"`) depends on that
extension being installed. Without it, `Format Document` reports that
no formatter is installed. Every extension ID that appears in the
project's settings belongs in its recommendations, and the two files
change together.

The framework's template, `vscode/extensions.json.example`, follows
this rule:

| Extension | Why it is recommended |
|-----------|-----------------------|
| `biomejs.biome` | Formatter and linter for TypeScript, JavaScript, and JSON, named in the settings template |
| `charliermarsh.ruff` | Formatter and linter for Python, named in the settings template |
| `ms-python.python` | Python environments, tests, and the Python Debugger that the `debugpy` configurations in the launch template need |
| `Shopify.ruby-lsp` | Language server and formatter for Ruby, named in the settings template |
| `tamasfe.even-better-toml` | TOML support for `mise.toml`, `pyproject.toml`, and similar |
| `ms-azuretools.vscode-docker` | Dockerfile and Compose support |
| `EditorConfig.EditorConfig` | Applies `.editorconfig`, the cross-editor formatting contract |
| `ms-vscode-remote.remote-containers` | Dev Containers, for the framework's [devcontainer pattern](../../../tools/containers.md#devcontainers) |

A project copies the template and removes the languages it does not
use. A Python service has no reason to recommend Ruby LSP.

What does not belong in recommendations: themes, keymaps, AI
assistants, and anything else that is a matter of preference. The
recommendations file answers "what does this project need to work as
configured", not "what does the team like".

## Extensions and the toolchain

Formatter, linter, and language server extensions run an executable,
and the extension decides which one. Many ship a **bundled** copy of
their tool so that they work immediately; others look for the tool on
the PATH or in the project.

The framework's contract is that the editor and the pre-commit hook
run the **same** tool at the **same** version: the one mise pins for
the project. A bundled copy breaks that silently. The editor formats
with one version of Ruff, lefthook checks with another, and the
difference surfaces as a commit that fails on formatting the editor
just applied.

For each formatter and linter extension a project uses, check its
settings for how it chooses the executable (commonly a path setting
or an "import strategy" or "use bundled" option), and prefer the one
that uses the environment's tool. Because VS Code inherits mise's
shims on the PATH (see
[Where the environment comes from](index.md#where-the-environment-comes-from)),
"use the tool on the PATH" resolves to the mise-pinned version.

Executable path settings are usually machine-scoped, so they belong
in user settings or not at all; a workspace file cannot set them.
The [settings page](settings.md#not-every-setting-is-allowed-in-every-layer)
explains why.

## Updates

Extensions update automatically by default. The relevant settings:

- `extensions.autoUpdate`: whether updates install automatically
- `extensions.autoCheckUpdates`: whether VS Code checks at all

Individual extensions can be excluded from auto-update from their
context menu, and **Install Another Version** in the same menu rolls
back to an earlier release. Extensions installed from a `.vsix` file
do not auto-update.

Automatic updates are the right default; extensions fix bugs and
security problems continually. The exception is an extension whose
new release breaks the project, where pinning the previous version
and turning off its auto-update is a reasonable stopgap until the
extension or the project catches up. A pin is a reminder to revisit,
not a permanent state.

## How far to trust an extension

**Extensions are not sandboxed.** The extension host runs with the
same permissions as VS Code itself: an extension can read and write
any file the user can, make network requests, and start processes.
Installing an extension is installing software with the engineer's
full access, including to SSH keys, cloud credentials, and every
repository on the machine.

The Visual Studio Marketplace provides some protection. It scans
published packages for malware, runs them in an isolated environment
before listing, signs packages so VS Code can verify them on install,
and removes and remotely uninstalls extensions confirmed as
malicious. A **verified publisher** check mark means the publisher
has proven ownership of a domain and has been in good standing for at
least six months. It says nothing about the quality or intent of a
particular extension.

Since VS Code 1.97, the first install from a new third-party publisher
asks for confirmation that the publisher is trusted. Installs from
the command line do not trust the publisher automatically.
`Extensions: Manage Trusted Extensions Publishers` lists and revokes
publisher trust.

The framework recommends treating extensions as dependencies:

- **Prefer fewer.** Each extension is code with full access and a
  process in every window where it activates.
- **Prefer first-party and well-known publishers.** The language's own
  maintainers, the tool's own maintainers, or Microsoft.
- **Look before installing** an extension from an unfamiliar
  publisher: its source repository, how recently it was updated, and
  whether its install count matches its claims.
- **Remove what is not used.** An extension installed for one task
  months ago is still running.

[Workspace Trust](index.md#workspace-trust) is a separate protection.
It limits what a *repository's* configuration can make extensions do,
not what an installed extension can do on its own.

Organizations can restrict which extensions may be installed at all
with the `extensions.allowed` setting, usually applied through device
management as a [policy](settings.md#the-layers). When it is set,
anything not on the list is blocked from installing.

## When an extension misbehaves

Work from cheapest to most thorough:

1. **The Output panel.** Most extensions log to their own channel.
   A language server that stopped answering usually says why.
2. **`Developer: Show Running Extensions`.** Activation time and
   status for every active extension. An unexpected entry here is an
   extension activating where it is not needed.
3. **`Developer: Reload Window`.** Restarts the extension host.
4. **Disable (Workspace)** the suspect extension and reload.
5. **Extension Bisect.** VS Code disables half the extensions, asks
   whether the problem persists, and repeats until it finds the
   culprit. It is in the Extensions view's *More Actions* (`...`)
   menu.
6. **A temporary profile**
   (`Profiles: Create a Temporary Profile`) or
   `code --disable-extensions .` to confirm the problem is in the
   extensions at all.

## Forks and other registries

The Visual Studio Marketplace's terms limit it to Microsoft's own
builds of VS Code. Forks such as VSCodium use the **Open VSX**
registry instead, which carries most open-source extensions but not
Microsoft's proprietary ones (Pylance, the Remote Development pack,
and others). [Choosing an IDE](../choosing-an-ide.md#when-this-framing-is-wrong)
covers what that costs. On a fork, check each recommended extension
against Open VSX before relying on the project's recommendations.

## Where the framework draws the line

- **Project-level:** `.vscode/extensions.json`, committed, listing
  what the project's committed settings depend on. Nothing else.
- **Engineer-level:** everything installed, enabled, or disabled, in
  whichever profile. Personal, never committed, never required by the
  project.
- **Toolchain:** extensions run the project's mise-pinned tools, not
  bundled copies, so the editor and the hooks agree.

The next page, Language Servers, opens up the largest category of
extension: what the Language Server Protocol is, what a server does
for the editor, and how to tell when it is wrong.
