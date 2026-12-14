# Devcontainers

A devcontainer moves the development environment into a container
defined in the repository, while the editor stays on the host. The
window, the keyboard, and the theme are local; the terminal, the
language servers, the debuggers, the runtimes, and `git` run inside
the container, next to the code and the toolchain the project needs.

The framework's default is the opposite arrangement: the application
runs on the host under mise, and only its services (Postgres, Redis)
run in containers. [Containers](../../../tools/containers.md#devcontainers)
states when a devcontainer is worth opting into and when to stay on
the host. This page covers how a devcontainer works in VS Code, the
framework's template, and the parts that need care: personalization,
extensions, and git.

## How it works

The **Dev Containers** extension (`ms-vscode-remote.remote-containers`,
which the framework's template recommends) builds and starts the
container, installs a **VS Code Server** inside it, and connects the
local window to that server.

```mermaid
flowchart LR
    subgraph host["Host"]
        ui["VS Code window<br/>(UI, themes, keymaps)"]
        src["Project folder"]
    end
    subgraph ctr["Container"]
        server["VS Code Server<br/>and extension host"]
        tools["Language servers, debuggers,<br/>terminals, git, runtimes"]
        ws["/workspaces/&lt;project&gt;"]
    end
    ui <--> server
    server --> tools
    src -. "bind mount" .-> ws
```

- **The project folder is bind-mounted** at `/workspaces/<folder
  name>`. Edits in the container are edits on the host, and the host's
  git sees them.
- **Extensions split by kind.** UI extensions (themes, keymaps,
  snippets) run locally. Workspace extensions (language support,
  linters, debuggers) run in the container, where they see the
  container's toolchain. The [Extensions](extensions.md) page
  describes the split.
- **Ports are forwarded.** A server listening in the container on a
  port listed in `forwardPorts`, or detected automatically, is
  reachable from the host's browser on `localhost`.

The definition, `.devcontainer/devcontainer.json`, follows the open
[Dev Container specification](https://containers.dev/). GitHub
Codespaces, JetBrains IDEs, and the `devcontainer` CLI read the same
file.

### Container runtime

The extension calls `docker` by default. The framework recommends
[Podman](../../../tools/containers.md#the-framework-recommends-podman),
which VS Code's documentation describes as mostly compatible with
Docker's CLI from version 5. Point the extension at it in user
settings:

```jsonc
"dev.containers.dockerPath": "podman"
```

## The framework's template

The `devcontainer/` directory of the dotfiles holds the templates,
copied into a project's `.devcontainer/`:

| File | Purpose |
|------|---------|
| `devcontainer.json` | The container definition |
| `Dockerfile.dev` | Debian 13 (trixie) slim, a non-root `vscode` user, zsh, mise, and rv |
| `post-create.sh` | Installs the project's runtimes and dependencies after the container is created |
| `compose.yml.example` | The project's services (Postgres, Redis), published on `127.0.0.1` only |

The fields of `devcontainer.json`:

- **`build`**: builds `Dockerfile.dev` rather than pulling a prebuilt
  image, so the environment is reviewed and versioned with the code.
- **`forwardPorts`**: the application's development ports.
- **`remoteUser`**: the non-root user the Dockerfile creates.
- **`postCreateCommand`**: runs `post-create.sh`. Lifecycle commands
  start in the workspace folder, so the path is relative.
- **`customizations.vscode.extensions`**: extensions installed in the
  container. The container does not read `.vscode/extensions.json`,
  so this list repeats it and the two must be kept in step.
- **`customizations.vscode.settings`**: written to the container's
  own machine settings, the **Remote** layer of the
  [settings hierarchy](settings.md#the-layers). The project's
  committed `.vscode/settings.json` still sits above it and applies
  unchanged. The template sets only the terminal shell.
- **`hostRequirements`**: CPU and memory the project expects. VS Code
  warns when the host falls short; it does not refuse to start.

What the template leaves out on purpose: personal extensions, AI
assistants, and the engineer's dotfiles. A committed
`devcontainer.json` is shared by the whole team, and personal setup
belongs in each engineer's user settings (see
[Personalization](#personalization)).

## The lifecycle

The specification defines a sequence of commands. Each runs from the
workspace folder, and if one fails, the ones after it do not run.

| Command | Runs | When |
|---------|------|------|
| `initializeCommand` | On the **host** | Before the container is created, and on each start |
| `onCreateCommand` | In the container | Once, when the container is created |
| `updateContentCommand` | In the container | After creation, and when content is updated (prebuilds) |
| `postCreateCommand` | In the container | Once, after creation |
| *(dotfiles)* | In the container | Once, after `postCreateCommand` |
| `postStartCommand` | In the container | Every time the container starts |
| `postAttachCommand` | In the container | Every time VS Code attaches |

The dotfiles row is not part of the specification. It is VS Code's
**personalization** step, and its position matters: the Dev
Containers extension (version 0.486, examined directly) installs the
engineer's dotfiles **after** `postCreateCommand` and before
`postStartCommand`.

The consequence for `post-create.sh`: when it runs, the framework's
global mise configuration, which arrives with the dotfiles, is not
yet in the container. Every tool the script uses must be declared in
the **project's** `mise.toml`. The template's script checks for uv
and bun and skips their steps, with a message, when the project does
not declare them. A team's container should not depend on one
engineer's dotfiles to build in any case.

The template installs Ruby gems with rv directly (`rv ruby install`,
then `rv ci` from the lockfile, or `rv run bundle install` without
one), which needs no shell integration and works in the
non-interactive shell that lifecycle commands use.

## Personalization

### Dotfiles

Each engineer points VS Code at their own dotfiles repository once,
in user settings:

```jsonc
"dotfiles.repository": "github.com/your-username/dotfiles"
```

On container creation, VS Code clones it to `~/dotfiles` (the default
`dotfiles.targetPath`) and runs the first executable script it finds
from this list: `install.sh`, `install`, `bootstrap.sh`, `bootstrap`,
`script/bootstrap`, `setup.sh`, `setup`, `script/setup`. The
framework's `bootstrap.sh` is found automatically, so
`dotfiles.installCommand` is not needed. The script must be
executable; one that is not is reported as not executable and
skipped. The framework commits `bootstrap.sh` with its executable
bit set.

Inside the container, the framework's zsh configuration detects the
environment through the `REMOTE_CONTAINERS` variable that VS Code
sets, and exports `IS_DEVCONTAINER` for anything that needs to behave
differently there.

The template does not bind-mount a dotfiles checkout from the host.
Docker refuses to create a container when a `--mount` bind source
does not exist, so a mount of one engineer's path breaks the
container for every teammate who keeps their dotfiles somewhere else.

### Extensions

Extensions an engineer wants in every container, such as a Vim
emulator, go in user settings:

```jsonc
"dev.containers.defaultExtensions": ["vscodevim.vim"]
```

User settings belong to the active [profile](profiles.md), so a work
profile and a personal profile can carry different container
extensions, which keeps tenant-specific tools out of the other
tenant's containers.

When VS Code installs an extension in a container, it installs the
Marketplace version, not the copy installed locally.

## Git inside the container

The Dev Containers extension shares git access with the container in
three ways: it forwards the host's SSH agent, shares the host's git
credential helper, and copies the host's `~/.gitconfig` into the
container on startup (`dev.containers.copyGitConfig`, on by default).

Under the framework, the third does nothing. The framework keeps git
configuration at the XDG path, `~/.config/git/config`, and there is no
`~/.gitconfig` to copy. The dotfiles bootstrap installs the framework's
git configuration in the container, but the
[identity rules](../../../git/configuration.md#profile-files) select
the work or personal identity from the repository's path under
`~/development/`, and in the container the repository is at
`/workspaces/<project>`. No rule matches, so commits made inside the
container have no identity and no signing configuration.

The framework's recommendation: **commit from the host.** The project
folder is the same directory on both sides of the bind mount, so a
terminal on the host sees every change made in the container, and
commits there use the right identity, the right signing key, and the
host's hooks. The container is for running and editing code; history
is written on the host.

An engineer who prefers committing in the container can set
`user.name`, `user.email`, and the signing configuration in the
container's repository-local git config, accepting that it has to be
repeated whenever the container is rebuilt.

## Debugging and ports

Debuggers run in the container alongside the program, so the
[launch configurations](debugging.md) work unchanged, with paths
that already match. Services the application talks to are reached
by their Compose service names when the devcontainer joins the
Compose network, or through forwarded ports.

Ports published by Compose or by `docker run` should bind to
`127.0.0.1` on the host, as the template's `compose.yml.example`
does. Development services use throwaway credentials, and a database
published on all interfaces is reachable from the network.

## Where the framework draws the line

- **Committed:** `.devcontainer/` with the container definition, the
  project's extension list, and a `post-create.sh` that depends only
  on what the project declares.
- **Personal:** dotfiles, default extensions, and the container
  runtime path, all in user settings.
- **History on the host:** commits made from a host terminal, where
  identity and signing are configured.
- **Opt in deliberately:** a devcontainer solves environment
  problems mise does not; it is not the default way to work.
