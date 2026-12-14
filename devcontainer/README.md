# Devcontainer Reference Templates

This directory holds reference templates for using devcontainers with
this framework. Copy these files into a project's `.devcontainer/`
directory and adapt as needed.

See [docs/tools/containers.md](../docs/tools/containers.md) for the full rationale and
lifecycle. Quick summary:

- `devcontainer.json` — the devcontainer spec config. Goes at
  `<project>/.devcontainer/devcontainer.json`.
- `Dockerfile.dev` — a slim Debian base with mise + rv installed.
  Goes at `<project>/.devcontainer/Dockerfile.dev`.
- `post-create.sh` — runs once after container creation to install
  dotfiles and project dependencies. Goes at
  `<project>/.devcontainer/post-create.sh`.
- `compose.yml.example` — a reference compose stack for local
  dependent services (Postgres, Redis, etc.). Goes at
  `<project>/compose.yml`.

## Usage

In a project that wants devcontainer support:

```sh
DOTFILES=~/development/personal/repos/dotfiles
cd ~/development/work/repos/my-service
mkdir -p .devcontainer
cp "$DOTFILES/devcontainer/devcontainer.json"   .devcontainer/
cp "$DOTFILES/devcontainer/Dockerfile.dev"      .devcontainer/
cp "$DOTFILES/devcontainer/post-create.sh"      .devcontainer/
chmod +x .devcontainer/post-create.sh

# If the project doesn't already have a compose stack:
cp "$DOTFILES/devcontainer/compose.yml.example" compose.yml

# Customize:
$EDITOR .devcontainer/devcontainer.json   # adjust name, ports, extensions
$EDITOR compose.yml                        # adjust services
```

Then open the project in VS Code. It offers to **Reopen in Container**.

Tools that `post-create.sh` uses (uv, bun) must be declared in the
project's own `mise.toml`: the script runs before the engineer's
dotfiles are installed, so the framework's global mise config is not
yet present.

## Dotfiles inside the container

Each engineer sets this once in their VS Code **user** settings:

```json
{
  "dotfiles.repository": "github.com/yourusername/dotfiles"
}
```

VS Code clones the repository into the container (to `~/dotfiles`, the
default `dotfiles.targetPath`) after `postCreateCommand` finishes, and
runs the first executable script it finds from `install.sh`,
`install`, `bootstrap.sh`, `bootstrap`, `script/bootstrap`, `setup.sh`,
`setup`, `script/setup`. This framework's `bootstrap.sh` is found
automatically and is committed as executable, so no
`dotfiles.installCommand` is needed.

The template deliberately does not bind-mount a dotfiles checkout from
the host. A committed `devcontainer.json` is shared by the whole team,
and a bind mount of one engineer's path fails container creation for
everyone whose machine lacks it.

See [docs/setup/guides/vscode/devcontainers.md](../docs/setup/guides/vscode/devcontainers.md)
for the full walkthrough.
