# Setup

This section takes a machine from a fresh OS install to a working
development environment, then explains how the installed pieces
work. Every page is bound to a specific artifact in the repository
(a config file, a script, a directory structure) and stays current
with the code.

## Start here

1. **Prepare the machine.** Follow the [Platform Setup](platform-setup/index.md)
   page for the operating system:
   [macOS](platform-setup/macos.md),
   [Fedora](platform-setup/fedora.md), or
   [Debian / Ubuntu](platform-setup/debian-ubuntu.md). On a new
   physical machine, work through the
   [Firmware Checklist](platform-setup/firmware-checklist.md) and the
   [Disk and Partition Strategy](platform-setup/disk-strategy.md)
   before the OS installer runs.
2. **Install the framework.** The [Onboarding Runbook](onboarding.md)
   goes from `git clone` through `bootstrap.sh`, `mise bootstrap`, SSH
   keys, git identities, and validation.
3. **Learn the environment.** The [After Installation](guides/index.md)
   guides explain how the installed tools work: settings hierarchies,
   language servers, and how to bootstrap a new project inside the
   framework.

## Also in this section

- **[Repository Structure](repository.md)**: the full file layout,
  what `bootstrap.sh` does, and the symlinked-vs-copied distinction.
- **[Customization](customization.md)**: the placeholder string
  convention and what to substitute when forking.
- **[Test Suite](test-suite.md)**: the 30-test POSIX test suite for
  the `~/.profile` shim, with test groups and key tests explained.
- **[Troubleshooting](troubleshooting.md)**: common issues with mise,
  git identity, SSH, shell startup, direnv, and 1Password.

Background material that setup does not require (firmware, UEFI,
and hardware internals) lives in the [Reference](../reference/index.md)
section.
