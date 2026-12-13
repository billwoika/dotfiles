#!/bin/sh
# .devcontainer/post-create.sh
# ─────────────────────────────────────────────────────────────────────
# Runs once, after the container is created, as the non-root user, from
# the workspace folder (lifecycle commands always start there).
# Installs runtimes and project dependencies.
#
# Dotfiles are not installed here: VS Code clones and bootstraps each
# engineer's own repository from their "dotfiles.repository" user
# setting. IS_DEVCONTAINER is set by the framework's zsh config from the
# REMOTE_CONTAINERS variable that VS Code sets in the container.
#
# Reference template: copy to <project>/.devcontainer/post-create.sh
# and adapt the dependency-install section per project.
# ─────────────────────────────────────────────────────────────────────
set -eu

# ── Install runtimes from the project's mise.toml ───────────────────
# This script runs BEFORE VS Code installs the engineer's dotfiles, so
# only tools the project itself declares are available. A tool used
# below (uv, bun) must be in the project's mise.toml, not only in the
# framework's global mise config.
if [ -f mise.toml ] || [ -f .mise.toml ]; then
  echo ">> Trusting and installing mise tools..."
  mise trust
  mise install
fi

need() {
  command -v "$1" >/dev/null 2>&1 && return 0
  echo ">> $1 not found: declare it in the project's mise.toml. Skipping." >&2
  return 1
}

# ── Project dependency installs (idempotent) ────────────────────────
# rv needs no shell integration here: "rv ci" installs from the lockfile,
# and "rv run" makes the pinned Ruby available for one command.
if [ -f Gemfile ]; then
  echo ">> Installing Ruby and gems..."
  rv ruby install
  if [ -f Gemfile.lock ]; then
    rv ci
  else
    rv run bundle install
  fi
fi

if [ -f pyproject.toml ] && need uv; then
  echo ">> uv sync..."
  uv sync
fi

if [ -f package.json ] && need bun; then
  echo ">> bun install..."
  bun install
fi

echo ""
echo ">> Devcontainer ready. Open a terminal to begin."
