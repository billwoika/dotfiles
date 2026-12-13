# Bootstrapping a Project

Every piece a new project needs already exists somewhere in the
framework: tool pinning in [mise and Make](../../tools/mise-and-make.md),
dependency management in [Package Managers](../../tools/package-managers.md),
linter configuration in [Code Quality](../../tools/code-quality.md),
hooks in [Tool-Enforced Practices](../../git/tool-enforced-practices.md),
and editor files in the guides before this one. This page puts them
in order, as one worked example: a small Python service, built from
an empty directory to a repository that a stranger can clone and run.

The order matters. Each layer depends on the ones before it, and a
project assembled out of order tends to work on its author's machine
and nowhere else. The last step, the clone test, is what proves it
does not.

Every command and template on this page was run end to end on a
scratch project before publishing, including the failures it is meant
to catch. Ruby differences are noted at each step.

## The templates

The dotfiles carry starting points for the files a project commits.
They are copied, never symlinked: each project owns its copy and
changes it.

| Template | Becomes | Covered in |
|----------|---------|------------|
| `project/mise.toml.example` | `mise.toml` | [Step 2](#2-misetoml) |
| `.editorconfig.example` | `.editorconfig` | [Step 4](#4-editorconfig) |
| `project/lefthook.yml.example` | `lefthook.yml` | [Step 5](#5-hooks) |
| `gitignore.example` | appended to `.gitignore` | [Step 6](#6-gitignore-and-gitattributes) |
| `project/gitattributes.example` | `.gitattributes` | [Step 6](#6-gitignore-and-gitattributes) |
| `vscode/*.example` | `.vscode/` | [Step 7](#7-editor-files) |
| `jetbrains/runConfigurations/` | `.idea/runConfigurations/` | [Step 7](#7-editor-files) |
| `devcontainer/` | `.devcontainer/` | [Step 8](#8-optional-layers) |

The examples below use `$DOTFILES` for the dotfiles checkout,
`~/development/personal/repos/dotfiles`.

## 1. The repository and the scaffold

**Where it lives decides who commits.** The framework selects the git
identity and signing key from the
[repository's path](../../git/configuration.md#profile-files), so a
work project goes under `~/development/work/` and a personal one under
`~/development/personal/`. Create it in the right place first:

```sh
mkdir -p ~/development/personal/repos/orders-service
cd ~/development/personal/repos/orders-service
uv init --package --name orders-service .
git config user.email      # check the identity before the first commit
```

`uv init` creates the project and, outside an existing repository,
runs `git init` as well. It writes `pyproject.toml`, a `README.md`, a
`.gitignore` covering Python build output and `.venv`, and a
`.python-version` pinning the interpreter, which uv reads from then
on.

**Use `--package`.** It creates the `src/` layout
(`src/orders_service/__init__.py`) with a build backend, so the
project is installed into its own environment and tests import it the
way users will. The default flat layout puts `main.py` at the root,
and a test in `tests/` cannot import a module beside it without extra
configuration. That failure appeared in this page's own test run.

**Ruby:** `rv ruby pin` writes `.ruby-version` and `rv ruby install`
installs it. A Rails application starts from `rails new`, which since
Rails 7.2 also generates a RuboCop configuration (rubocop-rails-omakase),
a GitHub CI workflow, and Brakeman. A plain Ruby project starts from
`bundle init`, as in
[Package Managers](../../tools/package-managers.md#project-setup).

## 2. `mise.toml`

`mise.toml` is the project's entry point: the tools it needs beyond the
language runtime, its non-secret environment, and the tasks every
engineer runs.

```sh
cp "$DOTFILES/project/mise.toml.example" mise.toml
mise trust
```

The template is commented for each language. For this service, the
active parts are:

```toml
[tools]
lefthook = "2"

[tasks.setup]
description = "One-time project setup; run after git clone"
run = [
  "mise install",
  "lefthook install",
  "uv sync",
]

[tasks.test]
description = "Run the test suite"
run = "uv run pytest"

[tasks.lint]
description = "Lint and check formatting across the whole project"
run = [
  "uv run ruff check .",
  "uv run ruff format --check .",
]
```

What the template deliberately leaves out:

- **The language runtime.** Python's version is in `.python-version`
  and Ruby's in `.ruby-version`, where uv and rv read them. Ruby in
  particular must not appear under `[tools]`: rv owns it.
- **Secrets.** `[env]` holds non-secret values; credentials are
  references resolved at runtime, as
  [Secrets](../../operations/secrets.md) describes.

**lefthook is pinned per project** although the framework installs it
globally, because the project's teammates may not run the framework.
The pin makes `mise install` provide the hook runner on any machine
with mise.

**Commit `mise.lock`.** The framework's mise configuration sets
`lockfile = true`, so mise writes a `mise.lock` next to `mise.toml`
recording the exact version, download URL, and checksum of each tool
(here, lefthook 2.2.2 for `"2"`). Committed, it gives every clone the
same tool versions.

**`mise trust`** is required once per clone: mise does not run a
project's configuration until the directory is trusted.

## 3. Dependencies and tool configuration

The project's linter, formatter, and test runner are development
dependencies of the project, not global tools, so the editor, the
hook, and CI all run the version in the lockfile:

```sh
uv add --dev pytest ruff
```

Ruff's configuration goes in `pyproject.toml`, from
[Code Quality](../../tools/code-quality.md#python-ruff):

```toml
[tool.ruff]
line-length = 100

[tool.ruff.lint]
select = ["E", "W", "F", "I", "B", "C4", "UP", "S", "T10"]
ignore = ["S101"]

[tool.ruff.format]
quote-style  = "double"
indent-style = "space"
line-ending  = "lf"
```

`T10` is the rule set that catches `breakpoint()` and `pdb` calls left
in code, the commit-time guard described in
[Terminal Debuggers](debugging/in-process.md#keeping-debugger-calls-out-of-commits).

**Ruby:** `bundle add rubocop --group development` (with
`rubocop-rails`, `rubocop-rspec`, and `rubocop-performance` as the
project needs), and a `.rubocop.yml`; a Rails application already has
both. `rv ci` installs the bundle from `Gemfile.lock`.

## 4. `.editorconfig`

```sh
cp "$DOTFILES/.editorconfig.example" .editorconfig
```

`.editorconfig` is the formatting contract every editor honors:
UTF-8, LF line endings, a final newline, trimmed trailing whitespace,
and indentation per language. The template sets Python to four spaces
and Ruby to two, matching what Ruff's formatter and RuboCop expect, so
the editor's behavior and the formatter's output agree before either
runs. [Settings](vscode/settings.md) and the
[JetBrains Settings](jetbrains/settings.md#code-style-and-editorconfig)
page describe how each IDE applies it.

## 5. Hooks

```sh
cp "$DOTFILES/project/lefthook.yml.example" lefthook.yml
```

The template's pre-commit hook runs Ruff (check and format), RuboCop,
and Biome on the staged files only, plus a check that blocks any
staged change containing `DO NOT COMMIT`. Its pre-push hook runs
`mise run test`. Three properties make it safe to copy unchanged:

- **Every tool comes from the project's environment:** `uv run ruff`
  from the `.venv`, `bundle exec rubocop` from the bundle, `bunx biome`
  from `node_modules`. The hook runs the version in the lockfile, the
  same one the editor and CI use.
- **Commands for absent languages do nothing.** A command whose glob
  matches no staged file is skipped, so a Python project can keep the
  RuboCop entry.
- **The marker check excludes `lefthook.yml` itself**, which contains
  the marker string. Without the exclusion, the first commit that adds
  the file blocks itself; this page's test run hit exactly that.

`lefthook install` registers the hooks with git. It runs as part of
`mise run setup`, so no engineer has to remember it, which is the
[hooks-on-clone](../../git/tool-enforced-practices.md#hooks-on-clone-via-corehookspath)
pattern.

## 6. `.gitignore` and `.gitattributes`

**`.gitignore`** has two layers, and they hold different things:

- **The framework's global ignore** (`git/ignore`) covers operating
  system and editor files, and paths the framework itself creates,
  such as `.venv/`. It applies only on machines that run the
  framework.
- **The project's `.gitignore`** covers everything specific to the
  project's languages and tools, and must stand on its own for
  teammates without the framework. Here, `uv init` wrote one; append
  the framework's `gitignore.example` for the `.idea/` and `.vscode/`
  rules, then add language tool state the project produces, such as
  Ruby LSP's `.ruby-lsp/`.

[Templates and snippets](#templates-and-snippets-where-jetbrains-shines)
below covers generating language-specific ignore files.

**`.gitattributes`**:

```sh
cp "$DOTFILES/project/gitattributes.example" .gitattributes
```

It normalizes line endings to LF and marks lockfiles as
`linguist-generated`, which collapses them in GitHub's pull request
diffs. The framework's global attributes do the same locally, but
GitHub reads only the repository's own file, so the project needs its
copy. The template keeps `uv.lock` and `Gemfile.lock` diffable, for
the reasons in
[Lockfile Discipline](../../git/tool-enforced-practices.md#lockfile-discipline-via-gitattributes).

## 7. Editor files

Editor configuration is committed where it encodes something about the
project, and kept out where it is personal.

**VS Code:**

- `.vscode/extensions.json`, from `vscode/extensions.json.example`,
  pruned to the project's languages:
  [recommended extensions](vscode/extensions.md#recommending-extensions-for-a-project)
  are a contract with the committed settings.
- `.vscode/settings.json`, from `vscode/settings.json.example`, for
  workspace settings the project depends on; see
  [Settings](vscode/settings.md).
- `.vscode/launch.json`, from `vscode/launch.json.example`, for the
  project's debug entry points; see
  [Debugging in VS Code](vscode/debugging.md#the-frameworks-template).

**JetBrains:**

- `.idea/runConfigurations/`, from the framework's
  [run configuration templates](jetbrains/debugging.md#the-frameworks-templates).
- **Required Plugins**, stored in `.idea/externalDependencies.xml`,
  for any plugin the project's configuration depends on; see
  [Plugins](jetbrains/plugins.md#declaring-what-a-project-needs).
- The Project code style and inspection profile, once configured; see
  [what to commit from `.idea/`](jetbrains/settings.md#what-to-commit-from-idea).

### Templates and snippets: where JetBrains shines

Generating boilerplate is a place where JetBrains IDEs are stronger
than VS Code, with one caveat about what can be shared.

- **Ignore files.** The **.ignore** plugin, published by JetBrains on
  the Marketplace but not bundled with the IDEs, generates `.gitignore`
  rules from GitHub's collection of language templates, and inspects
  an existing ignore file for duplicated, covered, and unused entries.
  The bundled git support covers the rest: **Git | Add to .gitignore**
  on any unversioned file.
- **File templates** define the contents of new files, in the Velocity
  template language with variables such as `${NAME}`. They have a
  **Project** scope, stored in `.idea/fileTemplates/` and
  "available to everyone who works on this project", so a team can
  commit its standard shapes for a new service object, migration, or
  test file.
- **Live templates** are snippets with variables and functions,
  expanded by abbreviation and Tab. They are IDE-level only: stored in
  the configuration directory's `templates` folder, shared by export,
  Backup and Sync, or copying files, and JetBrains warns "do not copy
  the live template configuration files into the project directory".

**VS Code's counterpart** is snippets. Language and global snippet
files are personal, but a `.code-snippets` file in the project's
`.vscode/` folder is project-scoped, which VS Code describes as
"useful for sharing snippets with all users working in that project".
VS Code has no built-in ignore-file generator.

The sharing rule follows the rest of the framework: a template that
encodes the project's conventions (JetBrains project file templates,
VS Code project snippets) is committed; a template that encodes one
engineer's habits (live templates, personal snippets) is not.

## 8. Optional layers

Add these when the project needs them, not by default:

- **`.envrc`** for environment logic that needs a shell, which
  `mise.toml`'s `[env]` cannot express; see
  [When to use direnv](../../shell-environment/environment.md#when-to-use-direnv).
- **A devcontainer**, from `devcontainer/`, when the project has
  system dependencies that mise does not cover; see
  [Devcontainers in VS Code](vscode/devcontainers.md) and
  [in JetBrains IDEs](jetbrains/devcontainers.md).
- **`compose.yml`** for local services such as Postgres and Redis,
  with ports bound to `127.0.0.1` as `devcontainer/compose.yml.example`
  shows.
- **A `Makefile`** as a thin wrapper over the mise tasks, for teams
  that expect `make setup`; see
  [The thin-wrapper pattern](../../tools/mise-and-make.md#the-thin-wrapper-pattern).

## 9. CI and branch protection

CI runs the same tasks engineers do, `mise run lint` and
`mise run test`, so a failure in CI reproduces locally with the same
command. The hooks are a convenience that `--no-verify` can skip; CI
is the enforcement that cannot be skipped. Branch protection is set
once per repository with the script in
[Branch Protection via gh CLI](../../git/tool-enforced-practices.md#branch-protection-via-gh-cli).

## 10. The README

The README's "Getting started" section is short because the setup
task does the work:

```sh
git clone <repo-url>
cd orders-service
mise trust
mise run setup
mise run test
```

Anything else a new engineer must do by hand is either a missing line
in the setup task or a missing sentence here.

## The clone test

A bootstrap is not finished when it works for its author. It is
finished when a fresh clone works:

```sh
git clone ~/development/personal/repos/orders-service /tmp/orders-clone
cd /tmp/orders-clone
mise trust
mise run setup        # installs tools, hooks, and dependencies
ls .git/hooks         # pre-commit and pre-push are installed
mise run test
```

Then prove the hooks fire by committing something they must reject.
On this page's test project:

- A file containing `breakpoint()` was blocked by Ruff's `T10` rules.
- A line containing `DO NOT COMMIT` was blocked by the marker check.
- The fresh clone's `mise run setup` installed both hooks and the
  environment, and `mise run test` passed.

The test catches what the author's machine hides: a tool installed
globally but never declared, a variable set in the author's shell, a
hook that was installed by hand. Run it once at bootstrap, and again
whenever the setup task changes.

## Where the framework draws the line

- **Location first**, so the right identity makes the first commit.
- **Runtimes in their own files** (`.python-version`, `.ruby-version`),
  everything else the project needs in `mise.toml`, with `mise.lock`
  committed.
- **Tools from the project's environment**, in the editor, the hook,
  and CI alike.
- **One setup task**, so a clone is `mise trust` and `mise run setup`.
- **Commit conventions, not habits:** recommended extensions, run
  configurations, required plugins, project templates and snippets;
  never personal state.
- **Done means a stranger's clone passes.**
