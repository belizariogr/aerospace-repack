# AeroSpace Repack

<img src="./resources/Assets.xcassets/AppIcon.appiconset/icon.png" width="30%" align="right">

An i3-like tiling window manager for macOS, based on [AeroSpace](https://github.com/nikitabobko/AeroSpace) by Nikita Bobko.

> [!IMPORTANT]
> **This is a separately maintained project, not the official AeroSpace.**
>
> - It split from the upstream `main` branch on 2026-11-13 (commit `6ed6af62`, after `v0.21.3-Beta`) and **doesn't follow upstream anymore**.
>   Upstream changes made after that date are not included, unless they are picked up here on purpose.
> - Its own changes (listed below) are not part of the official AeroSpace.
> - Please report problems with this project [here](https://github.com/belizariogr/aerospace-repack/issues), not in the upstream repository.
>
> If you want the official AeroSpace with its regular updates, use [nikitabobko/AeroSpace](https://github.com/nikitabobko/AeroSpace) instead.

## What's different from the official AeroSpace

### Auto-hide Dock

AeroSpace can manage the macOS Dock: when the workspace on the monitor with the Dock has tiling windows, the Dock is hidden,
and the windows take the space that the Dock used to occupy. Otherwise, the Dock is shown.

![Auto-hide Dock demo: the Dock is shown on an empty workspace and hidden on a workspace with a tiling window](./docs/assets/auto-hide-dock.webp)

**Motivation.** The goal is to reproduce on macOS what docks on Linux already do:
"Intelligent autohide" in Dash to Dock (GNOME), "Dodge windows" in KDE Plasma panels, and "Intelligent hide" in Plank.
The dock stays visible while nothing needs its space, and gets out of the way when a window does.
macOS only offers all or nothing: the Dock either always takes its space, or is always hidden until you move the mouse to the edge of the screen.

```toml
auto-hide-dock = true         # For all workspaces
auto-hide-dock = ['1', 'B']   # Only for the listed workspaces
```

- Floating windows keep their size and position, and hide the Dock only when they overlap it.
- With multiple monitors, only the workspace of the monitor with the Dock decides. If the Dock moves to another monitor, AeroSpace follows it.
- The Dock is controlled via `System Events`, so macOS asks for the Automation permission the first time. No private APIs are used.

Details: [guide → Auto-hide Dock](./docs/guide.adoc#auto-hide-dock).

### Treat the first window of an app differently

`%{window-app-index}` is the position of a window among the windows of its app, in the order they were created.
It lets `on-window-detected` keep the main window of an app tiled, but float the windows that the app opens later
(e.g. the call window of a messenger, instead of letting it split the main window):

```toml
[[on-window-detected]]
if = 'test %{app-bundle-id} = net.whatsapp.WhatsApp && test %{window-app-index} = 1'
run = 'layout tiling'  # or 'fullscreen on'

[[on-window-detected]]
if = 'test %{app-bundle-id} = net.whatsapp.WhatsApp'
run = 'layout floating'
```

- Minimized windows and windows on other workspaces keep their position. Dialogs and popups are not counted.
- When the first window is closed, the next one becomes the first, and the callbacks are run again for it
  (e.g. a splash screen closes, and the main window gets tiled).
- `%{app-window-count}` is the number of the counted windows of the app.

Details: [`%{window-app-index}`](./docs/util/interpolation-vars-window.adoc), [`%{app-window-count}`](./docs/util/interpolation-vars-app.adoc).

### Fixes

- **Multiple monitors.**
  Windows of invisible workspaces are hidden in a corner that has no monitor next to its side, so they don't show up on the other monitor for a moment.
  A monitor that has just been connected shows the workspace that is force assigned to it.
- **Hiding and showing workspaces.**
  Windows of invisible workspaces are hidden at once, from back to front, so the windows behind them don't flash.
  Floating windows get their size back when their workspace is shown again (apps may shrink hidden windows, e.g. when the Dock is shown).
- **New windows detected as popups.** Commands like `move-node-to-workspace` could be applied to the previously focused window
  when a new window wasn't recognized as a window right away.
- **Crash** when a workspace was garbage collected while the workspaces were being laid out.

### Signed and notarized releases

[Releases](https://github.com/belizariogr/aerospace-repack/releases) are signed with a Developer ID certificate, use the hardened runtime,
and are notarized by Apple, so they open on any Mac without removing the quarantine attribute.

## Installation

1. Download `AeroSpace-v<version>.zip` from the [latest release](https://github.com/belizariogr/aerospace-repack/releases/latest) and unzip it.
2. **Uninstall the official AeroSpace first** (e.g. `brew uninstall --cask aerospace`). Both apps use the same bundle id, `bobko.aerospace`.
3. Move `AeroSpace.app` to `/Applications` and open it.
4. Grant the Accessibility permission: `System Settings → Privacy & Security → Accessibility`.
5. Optional: install the CLI and the manpages.

   ```sh
   sudo cp AeroSpace-v<version>/bin/aerospace /usr/local/bin/
   sudo cp AeroSpace-v<version>/manpage/*.1 /usr/local/share/man/man1/
   ```

   Shell completion scripts are in `shell-completion/`.

> [!NOTE]
> `brew install --cask nikitabobko/tap/aerospace` installs the **official** AeroSpace, without the changes of this project.
> This project doesn't have a Homebrew tap, and releases don't update automatically.

Your existing config (`~/.aerospace.toml` or `~/.config/aerospace/aerospace.toml`) keeps working.
The options of this project (e.g. `auto-hide-dock`) are not recognized by the official AeroSpace.

In multi-monitor setup please make sure that monitors [are properly arranged](https://nikitabobko.github.io/AeroSpace/guide#proper-monitor-arrangement).

## Documentation

The official documentation applies to everything that this project didn't change:

- [AeroSpace Guide](https://nikitabobko.github.io/AeroSpace/guide)
- [AeroSpace Commands](https://nikitabobko.github.io/AeroSpace/commands)
- [AeroSpace Goodies](https://nikitabobko.github.io/AeroSpace/goodies)

The documentation of this project, including its own options, is in [`docs/`](./docs) (e.g. [`docs/guide.adoc`](./docs/guide.adoc)).
Keep in mind that the official site also describes upstream changes that this project doesn't have.

Videos about AeroSpace:
[YouTube 91 sec Demo](https://www.youtube.com/watch?v=UOl7ErqWbrk),
[YouTube Guide by Josean Martinez](https://www.youtube.com/watch?v=-FoWClVHG5g).

## Key features (inherited from AeroSpace)

- Tiling window manager based on a [tree paradigm](https://nikitabobko.github.io/AeroSpace/guide#tree)
- [i3](https://i3wm.org/) inspired
- Fast workspaces switching without animations and without the necessity to disable SIP
- [Own emulation of virtual workspaces](https://nikitabobko.github.io/AeroSpace/guide#emulation-of-virtual-workspaces) instead of relying on native macOS Spaces
- Plain text configuration (dotfiles friendly). See: [default-config.toml](https://nikitabobko.github.io/AeroSpace/guide#default-config)
- CLI first (manpages and shell completion included)
- Doesn't require disabling SIP (System Integrity Protection)
- [Proper multi-monitor support](https://nikitabobko.github.io/AeroSpace/guide#multiple-monitors) (i3-like paradigm)

## Development

- Setup, build and tests: [dev-docs/development.md](./dev-docs/development.md)
- Release: push an annotated tag named `v<upstream base version>-Repack.<n>` that is on `main`, e.g. `v0.21.3-Repack.2`.
  [The release workflow](./.github/workflows/release.yml) builds, signs, notarizes and publishes it. The tag body becomes the release notes.
- Signing credentials: copy [`.env.example`](./.env.example) to `.env` (ignored by Git) and upload them to GitHub Secrets with `./script/setup-github-secrets.sh`.
- Signed and notarized release on your Mac: `./script/build-signed-release.sh --build-version <version>` (uses the same `.env`).

## macOS compatibility

- The binary runs on macOS 13+
- Building from sources requires macOS 15+

## Credits and license

AeroSpace was created by [Nikita Bobko](https://github.com/nikitabobko) and is developed by
[its contributors](https://github.com/nikitabobko/AeroSpace/graphs/contributors).
This project is based on their work. If you find AeroSpace useful, consider [sponsoring its author](https://github.com/sponsors/nikitabobko).

This project is distributed under the same [MIT License](./LICENSE.txt), with the original copyright notice (`Copyright (c) 2023 Nikita Bobko`).
Licenses of third-party dependencies are in [`legal/`](./legal).
