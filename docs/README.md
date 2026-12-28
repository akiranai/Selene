# Selene documentation

Selene is a Quickshell (QML) desktop shell for Hyprland. Code lives in `config/quickshell-selene/`.

New here? Start with the **[../README.md](../README.md)**, then INSTALL.

## Index

| Document | What's inside |
|---|---|
| [../README.md](../README.md) | Pictures, the film, installing (start here) |
| [FEATURES.md](FEATURES.md) | Everything Selene does, with its keys |
| [CREDITS.md](CREDITS.md) | Whose work is inside, and under which licence |
| [INSTALL.md](INSTALL.md) | Dependencies (with graceful-degradation notes), symlink setup, machine-specific edits |
| [CUSTOMIZING.md](CUSTOMIZING.md) | Palette tokens, the theming cascade, decor packs, translations, custom sounds, swapping images |
| [ARCHITECTURE.md](ARCHITECTURE.md) | Layer/window map, singleton graph, IPC inventory, core contracts (ModalState, carousel, backdrop invariants) |
| [MODULES/singletons.md](MODULES/singletons.md) | Every `pragma Singleton` — state owners, processes, timers |
| [MODULES/bar.md](MODULES/bar.md) | The per-monitor bar and its widgets |
| [MODULES/overlays.md](MODULES/overlays.md) | Every surface: purpose, IPC target, key state |
| [MODULES/shaders.md](MODULES/shaders.md) | Fragment shaders, their uniforms, the qsb build pipeline |
| [MODULES/scripts.md](MODULES/scripts.md) | Helper scripts (reload, telemetry, asset builders, keybind tooling) |
| [EXTENDING.md](EXTENDING.md) | Cookbooks: add a carousel surface / bar widget / shader / decor pack / i18n string |

## How this documentation is maintained

- **In-repo markdown, versioned with the code.** No external tooling — greppable,
  reviewable in the same PR as the change.
- A PR that **adds or reshapes a module** updates the matching `MODULES/` page
  (one table row is usually enough) and, if it introduces a new pattern, `EXTENDING.md`.
- Resource snapshots for performance work come from `scripts/audit-snapshot.sh <label>`,
  which appends RSS/CPU numbers to `docs/audit/resources.log` (created on demand).
