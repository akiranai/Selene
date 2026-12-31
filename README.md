# Selene

A moonlit desktop for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org).

<a href="https://akiranai.github.io/Selene/"><img src="art/screenshots/preview.webp" alt="Selene in motion" width="100%"></a>

**[▶ Watch the film](https://akiranai.github.io/Selene/)**

Bar, launcher, window switcher, notifications, lock screen, screensaver and settings: one night at
the lake, painted and always in motion. Change the colours and everything follows.

<p>
  <img src="art/screenshots/desktop.webp" alt="Desktop" title="Desktop" width="49%">
  <img src="art/screenshots/launcher.webp" alt="Launcher" title="Launcher" width="49%">
  <img src="art/screenshots/windows.webp" alt="Window switcher" title="Window switcher" width="49%">
  <img src="art/screenshots/screensaver.webp" alt="Screensaver" title="Screensaver" width="49%">
  <img src="art/screenshots/colours.webp" alt="Colours" title="Colours" width="49%">
  <img src="art/screenshots/lock.webp" alt="Lock screen" title="Lock screen" width="49%">
</p>

## Install

On Arch, with Hyprland 0.57 or newer:

```bash
git clone --depth 1 https://github.com/akiranai/Selene
cd Selene
./install.sh
```

The installer asks before it adds packages and keeps a backup of what it replaces. Then log out and
back in. Other systems: [install by hand](docs/INSTALL.md).

## Keys

| Press | Opens |
|---|---|
| `Super` `Space` | Launcher |
| `Super` `Tab` | Windows |
| `Super` `K` | Console: sound, Wi-Fi, Bluetooth, capture |
| `Super` `G` | Colours |
| `Super` `L` | Lock |
| `Super` `,` | Settings |
| `Super` `H` | All other keys |

## More

[Everything it does](docs/FEATURES.md) · [Make it yours](docs/CUSTOMIZING.md) · [How it is built](docs/ARCHITECTURE.md)

**Disclaimer:** 
- Usage of AI
- Some assets were not included to respect authors

English and French. Free software under [GPL-3.0](LICENSE). The paintings were made with local image
models and are coloured live by the shell; the sounds come from the
[Versilian Community Sample Library](https://github.com/sgossner/VCSL). [All credits](docs/CREDITS.md).
