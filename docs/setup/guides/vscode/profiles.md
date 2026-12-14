# Profiles

One VS Code installation serves every language and every project.
Left alone, that means one set of user settings and one list of
extensions serving all of them: the Ruby tooling loads in the Python
project, the work account's pull request extension loads in personal
repositories, and every window pays for every extension.

A **profile** is a named, self-contained set of user customizations.
Switching profiles swaps the whole set. This page covers what a
profile holds, how profiles relate to each other and to the settings
hierarchy, and how the framework recommends organizing them: by
tenant first, then by stack.

## What a profile holds

A profile can contain:

- **Settings**: the profile's own user `settings.json`
- **Keyboard shortcuts**
- **Snippets**
- **Tasks**: user-level tasks
- **MCP servers**
- **Extensions**: which extensions are installed and enabled
- **UI state**: view layout, open panels, and similar

Every installation has a **Default** profile. It is what VS Code used
before profiles existed, and it stays in use until another profile is
created and selected.

In the [settings hierarchy](settings.md#the-layers), a profile
replaces the **User** layer. The active profile's `settings.json` is
the user settings for that window. Workspace, folder, and
language-specific layers are unchanged, so a project's committed
`.vscode/settings.json` applies the same way under every profile.

Profiles live alongside the user settings, one directory per profile:

| Platform | Location |
|----------|----------|
| macOS | `~/Library/Application Support/Code/User/profiles/` |
| Linux | `~/.config/Code/User/profiles/` |

Each profile directory holds the files for the parts it overrides. A
profile's `settings.json` appears only once a setting has been changed
in that profile.

## How profiles relate to each other

Three mechanisms connect profiles. They behave differently, and the
difference shapes everything in the rest of this page.

**Falling back to Default.** When a profile is created, each part
(settings, keyboard shortcuts, snippets, tasks, MCP servers,
extensions) can be left out. A part that is left out comes from the
Default profile. A profile that omits keyboard shortcuts uses
Default's shortcuts, so one set of keybindings can serve every
profile.

**Copying from another profile.** A new profile can start as a copy
of an existing profile, a built-in template, or an exported profile
file. The copy is made once. VS Code keeps no link to the source, so
later changes to the source do not reach the copy.

**Applying to all profiles.** A single setting or extension can be
marked with *Apply Setting to all Profiles* (in the Settings editor)
or *Apply Extension to all Profiles* (in the Extensions view). From
then on, changing it in any profile changes it in every profile.

What VS Code does **not** offer is inheritance between profiles. A
profile cannot take another non-Default profile's settings and
override a few of them. The documentation says so directly, and the
feature request is open. Every organizing scheme has to work around
this.

## Organizing profiles: tenant first, then stack

The framework organizes repositories by tenant: work repositories
under `~/development/work/`, personal ones under
`~/development/personal/`, with a separate
[git identity](../../../git/configuration.md) for each. Profiles
follow the same split, then divide by language stack inside each
tenant.

```mermaid
flowchart TB
    default["Default<br/>(tenant-neutral: keybindings, theme, font)"]
    wbase["work-base<br/>(work SCM, issue tracker, cloud tooling)"]
    pbase["personal-base<br/>(personal SCM)"]
    wruby["work-ruby"]
    wpy["work-python"]
    wmin["work-minimal"]
    pruby["personal-ruby"]
    pts["personal-typescript"]
    pmin["personal-minimal"]

    wbase -. "copy" .-> wruby
    wbase -. "copy" .-> wpy
    wbase -. "copy" .-> wmin
    pbase -. "copy" .-> pruby
    pbase -. "copy" .-> pts
    pbase -. "copy" .-> pmin
    default -- "fallback" --> wbase
    default -- "fallback" --> pbase
```

### Why tenant comes first

A tenant boundary is a boundary between accounts and organizations,
and those are the things that should never cross it by accident.

- **Source control hosting.** A work organization may use GitHub
  Enterprise, GitLab, Bitbucket, or Azure DevOps; personal
  repositories are usually on a personal GitHub account. Each has its
  own pull request and review extension, and each extension expects
  one account.
- **Organization tooling.** Issue tracker integrations, internal
  extensions, cloud provider toolkits signed in to work accounts, and
  any AI assistant the organization licenses belong to the work
  tenant only.
- **Organization policy.** An employer may require some settings
  (telemetry off, a specific AI assistant, a proxy) that have no
  reason to apply to personal projects.

A stack, by contrast, is a matter of which language tooling loads.
Ruby tooling is the same in both tenants. Getting it wrong costs
memory. Getting the tenant wrong can mean a personal project opened
with a work account's extensions active, or the reverse.

VS Code's documentation does not say whether account sign-ins are
separate per profile. Profiles separate the extensions and the
settings that point at an account; the **Accounts** menu in the
Activity Bar shows which accounts the current window is signed in
to, and is worth checking once after setting up a tenant's profiles.

### What goes where

| Level | Holds | Examples |
|-------|-------|----------|
| **Default** | Customizations that are the engineer's own and identical in every tenant | Keybindings, theme, font, editor feel; tenant-neutral extensions such as EditorConfig and a Vim emulator |
| **Tenant base** (`work-base`, `personal-base`) | Everything tied to the tenant's accounts and organization | SCM and pull request extension, issue tracker, cloud toolkit, organization-required settings |
| **Minimal** (`work-minimal`, `personal-minimal`) | A copy of the tenant base, plus tooling for work that belongs to no application stack | ShellCheck, Docker, YAML with schema support for CI/CD files, a minimal Python setup |
| **Stack** (`work-ruby`, `personal-python`) | A copy of the tenant base, plus the language's tooling | Ruby LSP, Ruff, Biome, test adapters, language-specific user settings |

The base profiles are templates and are not opened for daily work.

### The minimal profile

Much of a working week is not application code: a Dockerfile, a
deploy script, a GitHub Actions or GitLab CI pipeline, a Compose file,
a Makefile, the dotfiles themselves. None of it justifies opening a
stack profile and starting its language server, and all of it is
worse in the bare base profile, which has no shell or YAML tooling.

The framework recommends one **minimal profile per tenant** for this
work: a copy of the tenant base with lightweight, stack-independent
tooling added. Typical contents:

- **Shell:** ShellCheck diagnostics and a shell formatter such as shfmt
- **Containers:** Dockerfile and Compose support
- **CI/CD:** YAML support with schema validation, so a pipeline file
  is checked against its provider's schema before it is pushed
- **Python, kept small:** the Python extension and Ruff, without the
  data science or framework tooling of a full Python stack profile

The minimal profile is also the right home for repositories that have
no stack of their own: infrastructure repositories that are mostly
YAML and HCL, documentation repositories, and scripts repositories.
It inherits the tenant's accounts from the base, so a work CI pipeline
is still edited with the work SCM extension present.

!!! tip "Opinion: a small Python setup earns its place everywhere"

    A minimal profile without Python is missing the most useful
    general-purpose tool in it. Shell is the right language for
    gluing commands together, and the wrong one as soon as a task
    involves parsing JSON, reshaping a CSV, calling an API with
    retries, or anything with more than one level of data structure.
    Python is the natural next step for that work, and CI/CD
    pipelines, deploy scripts, and one-off data fixes reach that point
    constantly.

    IPython deserves particular mention. Beyond a better Python REPL
    (tab completion, syntax highlighting, history across sessions,
    `?` and `??` for documentation and source), it works well as an
    interactive shell in its own right: `!command` runs a shell command
    and returns its output as a Python list, `%cd` and `%ls` move
    around the filesystem, and the result of any command can be
    filtered and transformed in Python on the next line. Exploring an
    API response, reconciling two exports, or poking at a production
    log extract is faster there than in either a pure shell or a
    script.

    With the framework's mise-managed `uv`, it needs no installation:

    ```sh
    uvx ipython                          # a throwaway IPython session
    uvx --with httpx --with polars ipython   # with packages for this session only
    uv run --with ipython ipython        # inside a project, with the project's dependencies
    ```

    Nothing is installed globally, and each session gets exactly the
    packages it asks for.

Lowercase, hyphenated names (`work-ruby`) are easy to type and need no
quoting with `code --profile`.

### Keeping the template honest

Because a stack profile is a one-time copy of its base, the base and
its copies drift. A change that belongs in every profile of a tenant
has to be made in each of them. Three practices keep this manageable:

- **Keep shared parts in Default.** When a stack profile is created,
  leave keyboard shortcuts and snippets out of it so they fall back to
  Default. Those then stay identical everywhere without copying.
- **Change the base first, then propagate.** Make the change in the
  tenant base, then repeat it in that tenant's stack profiles. With
  two or three stacks per tenant this is a minute's work. For a larger
  change, delete the stack profile and recreate it from the base.
- **Use apply-to-all sparingly.** *Apply Setting to all Profiles*
  crosses tenants. It suits tenant-neutral settings (a font size)
  and is wrong for anything that names an account or an organization.

Exporting each tenant base to a `.code-profile` file (see below) gives
a fixed copy of the template to rebuild from, independent of the
profile currently installed.

## Associating profiles with folders

Selecting a profile associates it with the current folder or
workspace. Whenever that folder is opened again, its profile becomes
active. Opening a different folder switches to that folder's profile
if it has one.

Combined with the tenant directory layout, this makes the profile
nearly automatic: each repository is associated once, the first time
it is opened, and from then on a work repository opens in its work
profile and a personal repository in its personal one.

The associations are listed in the Profiles editor under
**Folders & Workspaces**. `Developer: Reset Workspace Profiles
Associations` clears all of them without deleting any profile.

## Managing profiles

Profiles are managed in the **Profiles editor**, reached from the
gear menu in the Activity Bar. It creates, copies, renames, deletes, exports, and imports
profiles, and shows each profile's contents.

From the command line:

```sh
code --profile work-ruby .                  # open the current directory with a profile
code --list-extensions --profile work-ruby  # extensions in one profile
code --install-extension Shopify.ruby-lsp --profile work-ruby
```

The extension commands require the profile to exist already.
`code --profile` with a name that does not exist **creates a new,
empty profile** with that name instead of failing. A typo in the
profile name opens the project with no extensions and default
settings. When a window opens unexpectedly bare, check the profile
name first.

### Templates

VS Code offers built-in profile templates (Python, Data Science, Doc
Writer, Node.js, Angular, Java General, and Java Spring) when creating
a profile. They are a reasonable look at what a stack needs. The
framework's scheme starts stack profiles from the tenant base
instead, so the tenant's accounts and tools are present from the
start, and adds a template's extensions by hand where they are
useful.

### Exporting and importing

A profile can be exported to a local `.code-profile` file or to a
secret GitHub gist, and imported from either. Machine-specific
settings are left out of the export, since they would not apply on
another machine.

Exports suit a few situations: a fixed copy of a tenant base to
rebuild stack profiles from, carrying a profile to a machine without
Settings Sync, or giving a new team member a starting point. A
profile is still personal; an exported team profile is a suggestion
for the recipient to adapt, not configuration the team maintains.

### Temporary profiles

`Profiles: Create a Temporary Profile` opens a profile that is deleted
when VS Code closes. It is the quickest way to check whether a
problem comes from the user's own customizations: if the problem
disappears in an empty temporary profile, it lives in the profile,
not in the project.

## Profiles and Settings Sync

With **Profiles** checked in `Settings Sync: Configure`, every profile
is synced to every machine signed in to the same account. Tenant
profiles therefore travel together. An engineer who keeps work and
personal machines strictly apart may prefer to leave profile syncing
off, or to sync with a different account on each, rather than carry
work profiles onto a personal machine.

Extensions are not synced to or from remote windows (Remote-SSH, Dev
Containers, WSL); those are covered on the Devcontainers page.

## Where the framework draws the line

Profiles are user-level customization. Nothing about them is
committed to a project, and the framework does not ship profiles,
profile templates, or exported profile files.

The split is the same one the [settings page](settings.md#what-belongs-in-each-layer)
describes: what the team depends on lives in the project's committed
`.vscode/` directory, where it applies under every profile; what the
engineer prefers lives in the profile. A project must work for an
engineer who opens it in a bare profile with only the recommended
extensions installed. Recommending those extensions is the job of
`.vscode/extensions.json`, which the next page, Extensions, covers
along with how extensions are enabled per profile.
