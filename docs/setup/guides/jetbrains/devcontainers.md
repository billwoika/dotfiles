# Devcontainers in JetBrains IDEs

A devcontainer moves a project's toolchain into a container defined by
`.devcontainer/devcontainer.json`, the open
[Dev Container specification](https://containers.dev/) that VS Code,
GitHub Codespaces, and JetBrains IDEs all read.
[Devcontainers in VS Code](../vscode/devcontainers.md) covers the
specification, the framework's template, and its lifecycle; this page
covers what differs when the IDE is a JetBrains one.

The main difference is that JetBrains offers two ways to work in a
container, built at different times on different architectures. The
facts are taken from JetBrains' documentation for the 2026.3 releases
and from PyCharm 2026.3 installed locally.

## Two modes

| | Remote Development | Native mode |
|---|---|---|
| Since | Before 2025 | 2025.3, "still in development" |
| What runs in the container | A full backend IDE, plus the toolchain | The toolchain |
| What runs on the host | JetBrains Client, a thin window onto the backend | The ordinary local IDE |
| Windows | A separate client window | The same IDE window |
| Plugins and settings | The backend's, configured through `customizations.jetbrains` | The local IDE's |
| Container engines | Docker; Podman "under development" | Local Docker, and per some product docs Podman, Colima, and Minikube |

**Remote Development** is JetBrains' general remote architecture,
described in
[How JetBrains IDEs Work](index.md#remote-development), applied to a
container: the IDE builds the container, installs a backend IDE
inside it, and opens the project in JetBrains Client. It is started
from the gutter icon in `devcontainer.json`, with **Create Dev
Container and Mount Sources** (the local folder is bind-mounted) or
**Create Dev Container and Clone Sources** (the repository is cloned
into a Docker volume). It is also the only mode for containers on a
remote host.

**Native mode** opens the project "without connecting to a backend
and additional client windows". RubyMine's 2026.3 release describes
the result: work happens "directly from your local IDE, while your
code, Ruby installation, and development tools stay in Linux", without
"a full IDE backend inside the environment". It is enabled by
**Settings | Advanced Settings | Dev Containers | Open devcontainer
projects natively**. IntelliJ IDEA's documentation says the option is
on by default there; in PyCharm 2026.3 its default is off.

The products' documentation disagrees about which engines native mode
supports. IntelliJ IDEA's page says "only Docker-based Dev Containers
are supported"; GoLand's lists "local Docker, WSL Docker, Podman,
Colima, and Minikube connections". Native mode is unavailable for
Docker over SSH, Docker-in-Docker, and the standalone Gateway app.

**Licensing.** In PyCharm, Dev Containers are a Pro feature.

### The framework recommends native mode

Native mode is the closer match to how the framework already works:
one IDE window, with the plugins, keymap, and settings already
configured, pointed at a toolchain that lives in the container. It
avoids running a second IDE inside every container, with its memory
cost and its own plugin set to maintain.

Two cautions come with the recommendation. JetBrains still describes
native mode as in development, so it can change between releases, and
in PyCharm it must be switched on. Remote Development remains the
answer for containers on a remote host and for any case native mode
does not handle.

The framework's container recommendation is
[Podman](../../../tools/containers.md#the-framework-recommends-podman).
Remote Development does not support it yet; native mode may, depending
on the product. A team that standardizes on JetBrains devcontainers
should check its IDE's documentation for its engine before committing
to the setup, and use Docker where Podman is not supported.

## What the IDE reads from `devcontainer.json`

JetBrains supports most of the specification, but not all of it.
From its prerequisites page:

- **Supported:** build properties (`image`, `build`), general
  properties (including `forwardPorts`, `containerEnv`, and
  `remoteUser`), Docker Compose properties, lifecycle scripts, and
  variables such as `${localWorkspaceFolder}`.
- **Partly supported:** in `portsAttributes`, only `label`.
- **Not supported:** `hostRequirements`.
- **Reserved:** in Remote Development, `XDG_CACHE_HOME`,
  `XDG_CONFIG_HOME`, and `XDG_DATA_HOME` are used by the backend IDE
  "and cannot be reassigned in the `devcontainer.json` configuration
  file".

The framework's template uses `build`, `forwardPorts`,
`postCreateCommand`, `customizations`, and `hostRequirements`.
Everything but `hostRequirements` is honored, so a JetBrains user gets
no warning on a machine smaller than the project expects.

### `customizations.jetbrains`

The JetBrains block of `customizations` is read by Remote Development,
where it configures the backend IDE:

```json
{
  "customizations": {
    "jetbrains": {
      "backend": "PyCharm",
      "plugins": ["org.intellij.plugins.hcl"]
    }
  }
}
```

- **`plugins`** lists Marketplace plugin IDs to install in the backend,
  the counterpart of `customizations.vscode.extensions`.
- **`backend`** names the IDE to launch when starting a container for
  a remote project.
- **Add Modified Settings from IDE**, in the gutter menu, writes the
  IDE's non-default settings into a `settings` section of this block.

In native mode the local IDE is the IDE, so its own plugins and
settings apply, and the block has nothing to configure.

The framework's template does not include a JetBrains block. The same
rule applies as for VS Code's extension list: commit what the
project's configuration depends on, not personal preferences, which is
why **Add Modified Settings from IDE** belongs in a personal
experiment rather than a committed file.

## The framework's template under JetBrains

The template in the dotfiles' `devcontainer/` works in both modes,
with one addition for Remote Development.

The backend IDE needs packages that a slim image does not have.
JetBrains lists `curl`, `unzip`, `ps` (`procps`), `libxext`,
`libxrender`, `libxtst`, `libxi`, and `freetype`, plus `gcompat` for
Alpine images. `Dockerfile.dev` carries the Debian equivalents as a
commented block:

```dockerfile
# RUN apt-get update && apt-get install -y --no-install-recommends \
#       libfreetype6 \
#       libxext6 \
#       libxi6 \
#       libxrender1 \
#       libxtst6 \
#       procps \
#       unzip \
#     && rm -rf /var/lib/apt/lists/*
```

A team that uses Remote Development uncomments it. VS Code and native
mode do not need these packages, so the image stays small by default.

The [lifecycle](../vscode/devcontainers.md#the-lifecycle) is the
specification's, so `post-create.sh` installs the project's runtimes
with rv and uv in both IDE families. VS Code's `dotfiles.repository`
setting has no JetBrains counterpart in the documentation; a dotfiles
step that a team needs in every container belongs in the lifecycle
scripts or the image.

## Git inside the container

JetBrains copies part of the host's global `.gitconfig` into the
container: `user.email`, `user.name`, `pull.rebase`, and every
`alias.*`, if present.

The framework's git configuration does not survive that copy intact.
The work and personal identities are selected by `includeIf` rules on
the repository's path, and signing uses SSH keys configured in the
included profile files. Neither is among the copied settings, and the
container's path (`/workspaces/<project>`) would not match the rules
anyway. A commit made inside the container gets whatever identity was
in the global file and no signature.

The framework's answer is the same as for
[VS Code](../vscode/devcontainers.md#git-inside-the-container):
**commit from the host**. With mounted sources, the host's git sees
every change made in the container, and the host is where identity,
signing, and hooks are configured. Clone Sources puts the repository
in a Docker volume the host cannot see, which is one more reason to
prefer mounting.

## Debugging and ports

Run configurations and the debugger work against the container's
interpreter and toolchain, as they do locally; the
[Debugging](debugging.md) page applies unchanged. Ports listed in
`forwardPorts` are forwarded to the host. Where a debug port is
published from the container another way, bind it to `127.0.0.1`, as
the template's `compose.yml.example` does for its services and
[Debugging in VS Code](../vscode/debugging.md#debugging-in-containers)
explains.

## Where the framework draws the line

- **Native mode first**, switched on where the product leaves it off,
  with Remote Development for remote hosts and anything native mode
  does not cover.
- **Check the engine.** Podman where the IDE supports it, Docker where
  it does not.
- **No JetBrains block in the committed template**; personal settings
  stay personal.
- **The Remote Development packages are opt-in**, commented in
  `Dockerfile.dev`.
- **Mount sources and commit from the host**, where identity, signing,
  and hooks live.
