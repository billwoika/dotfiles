# Plugins

A JetBrains IDE is already a collection of plugins. The language
support, the database tools, the git integration, the terminal, and
EditorConfig support are all plugins that ship with the IDE: the
2026.3 builds of PyCharm, WebStorm, and DataGrip contain 117, 123,
and 63 bundled plugin directories respectively. Installing a plugin
adds to that set, inside the same application.

Where VS Code starts with almost nothing and is assembled from
[extensions](../vscode/extensions.md), a JetBrains IDE starts nearly
complete. The plugin question is less "what does the project need
installed" and more "what, beyond the IDE's own support, is worth the
cost". This page covers how plugins work, how they are managed and
updated, how a project declares what it needs, and how far to trust
them.

## How plugins work

A plugin is described by a `plugin.xml` descriptor, which "contains
all the information about the plugin", including every **extension**
it registers. Extensions are "the most common way for a plugin to
extend the IntelliJ-based IDE's functionality": implementations
registered against the platform's extension points, of which there
are "more than 1700" across the platform and its bundled plugins.

Two consequences follow from how they are loaded:

- **Plugins run inside the IDE.** Each plugin has its own class
  loader, so plugins can use different versions of the same library,
  but they are loaded into the IDE's own process. There is no
  separate host process as VS Code has for extensions. A plugin that
  misbehaves can slow or destabilize the whole IDE, and there is no
  equivalent of restarting VS Code's extension host: recovery means
  disabling the plugin.
- **Plugins work on the IDE's code model.** A plugin can use the same
  parsed model and index that the IDE's own features use, which is why
  JetBrains plugins can offer deep refactorings and inspections
  without bringing a language server of their own.

**Dynamic plugins** can be installed, updated, and uninstalled without
restarting the IDE, if they follow the platform's restrictions. Plugins
that do not, and "third-party paid plugins", require a restart.

## Bundled and installed

The **Settings | Plugins** page has two tabs:

- **Marketplace** searches JetBrains Marketplace.
- **Installed** lists both the **bundled** plugins and the ones added
  later. Bundled plugins can be disabled but not uninstalled.

Plugins are installed per IDE, in that IDE version's
[plugins directory](index.md#where-the-ide-keeps-its-files). Installing
a plugin in PyCharm does not install it in RubyMine.

Other ways to install:

- **Install Plugin from Disk**, in the gear menu on the Plugins page,
  installs a ZIP or JAR. It is the way to install a specific version or
  an internal plugin.
- **From the command line**, `installPlugins` with the plugin's ID
  (shown in the Marketplace page's Additional Information):

    ```sh
    pycharm installPlugins com.example.plugin.id
    ```

### Disabling what is not used

Every enabled plugin costs memory and startup time, including bundled
ones. A PyCharm used only for Python services carries Jupyter,
several frontend framework plugins, and more. Disabling bundled
plugins for languages and frameworks never used is a legitimate way
to make an IDE lighter, and can be undone at any time.

The gear menu also offers **Disable all downloaded plugins**, which
turns off everything not bundled in one step, the first move when the
IDE misbehaves after a plugin was added.

## Updates and compatibility

Plugins declare the IDE builds they support. JetBrains recommends that
plugin authors set only a minimum (`since-build`) and leave the
maximum open, so a plugin keeps working across IDE updates; where a
plugin needs a separate release per major IDE version, "the IDE will
automatically install only the corresponding compatible build".

When an update is available, an **Update** button appears on the
plugin's entry, and the IDE can be set to download plugin updates
automatically and apply them at the next restart.

Major IDE upgrades are the moment plugins break. Each major version
has new [configuration and plugin directories](index.md#where-the-ide-keeps-its-files),
and a plugin whose declared build range excludes the new version
cannot run in it until its author publishes a compatible release. A workflow that depends on a third-party plugin should
check that the plugin has kept up before upgrading the IDE, which is
the plugin-level version of the
[product churn](../choosing-an-ide.md#jetbrains) risk.

## Declaring what a project needs

Two mechanisms connect plugins to projects, and they are easily
confused.

**Suggested plugins** are the IDE's own idea: when a project is
opened, the IDE "can suggest installing and enabling plugins based on
libraries and facets used in your project". **Don't suggest again**
silences a suggestion.

**Required plugins** are the team's decision: listed in
**Settings | Appearance & Behavior | Required Plugins** and stored in
`.idea/externalDependencies.xml`, committed with the project. This is
the counterpart of VS Code's
[recommended extensions](../vscode/extensions.md#recommending-extensions-for-a-project),
and the same rule applies: list what the project's committed
configuration depends on, not what the team happens to like. Adding
**IDE Core** to the list also states the minimum IDE version the
project expects.

Because the language IDEs bundle most of what a project needs, the
required list is usually short or empty. It earns its place for
organization-specific plugins and for third-party plugins that a
committed configuration refers to.

## Organizations: custom repositories

By default the IDE installs plugins from JetBrains Marketplace. An
organization that builds internal plugins can host a **custom plugin
repository**: an `updatePlugins.xml` file on an HTTPS server listing
each plugin's ID, version, and download URL. Engineers add it under
**Manage Plugin Repositories** in the Plugins page's gear menu, and
the IDE then offers and updates the internal plugins like any other.

This is a work-tenant concern. A custom repository added to the IDE
applies to every project the IDE opens, which is part of the
[shared-plugin limitation](applications.md#work-and-personal-without-profiles)
of the JetBrains model.

## Plugins across machines and applications

**Backup and Sync** synchronizes the list of enabled and disabled
plugins through the JetBrains Account. Its rules: a plugin installed
on both IDEs has its enabled state synchronized; a plugin installed
and enabled on one IDE but missing on the other "will install it on
the other IDE"; uninstalling a plugin on one IDE disables, but does
not uninstall, it on the other.

The second rule means that, with sync on, a plugin installed for one
tenant's work arrives in every synced IDE, on every machine signed in
to the same account. The same caution applies as for VS Code's
[Settings Sync](../vscode/profiles.md#profiles-and-settings-sync): an
engineer who keeps work and personal machines apart should check what
the sync scope covers before turning it on.

## How far to trust a plugin

A plugin runs inside the IDE with the IDE's own permissions: it can
read every file the IDE can open, run processes, and make network
requests, and it sees the code model of every project the IDE opens.
The trust question is the same one the
[Extensions page](../vscode/extensions.md#how-far-to-trust-an-extension)
asks about VS Code, with one difference: a JetBrains plugin is not
even separated from the IDE by a process boundary.

JetBrains Marketplace reviews every plugin before it is published.
Its approval guidelines state that "along with automated checks, we
manually review each Plugin and Plugin update one-by-one, before it
becomes publicly available", including the Plugin Verifier's
compatibility checks. The criteria include that a plugin "does not
introduce any security vulnerabilities or privacy issues" and "asks
for explicit permission from the user" before collecting personal,
statistical, or telemetry data. JetBrains may re-review a published
plugin and withdraw its approval.

That is a stronger gate than most extension marketplaces apply, and
it is still a review of what the vendor submitted, not a guarantee
about every version's behavior on a given machine. The framework
treats Marketplace approval as a meaningful signal and keeps the same
habits regardless.

The framework's recommendations are the same as for VS Code:

- **Prefer what is bundled.** The bundled plugins are JetBrains' own,
  ship with the IDE, and update with it.
- **Prefer fewer.** Each plugin is code with full access, loaded into
  every project window.
- **Look before installing** a plugin from an unfamiliar vendor: its
  source, its update history, and whether it is still maintained.
- **Remove what is not used**, and disable bundled plugins for stacks
  never touched.

Some Marketplace plugins are paid or freemium, licensed separately
from the IDE, which is one more reason to check a plugin's terms
before building a workflow on it.

## Where the framework draws the line

- **The bundled set first.** Install third-party plugins only for
  needs the IDE does not cover.
- **Required plugins declare the project's dependencies**, committed
  in `.idea/externalDependencies.xml`; personal plugins stay personal.
- **Check plugins before a major IDE upgrade**, and keep the list
  short enough that checking is quick.
- **Know what sync carries** before letting it install plugins on
  every machine.

The next page, Code Intelligence, covers the largest thing the bundled
plugins provide: the IDE's own analysis of the code, and how it
differs from a language server.
