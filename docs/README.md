# Documentation

The [front page](../README.md) has the pictures, the film and how to install.

## To use it

- [FEATURES](FEATURES.md): everything Selene does, with its keys
- [INSTALL](INSTALL.md): what it needs, installing by hand, updating
- [CUSTOMIZING](CUSTOMIZING.md): colours, pictures, sounds, languages, keyboard layouts
- [CREDITS](CREDITS.md): whose work is inside, and under which licence

## To change it

- [ARCHITECTURE](ARCHITECTURE.md): how it is put together. Read this first
- [EXTENDING](EXTENDING.md): recipes for an extension, a window, a sign on the bar, a shader, a word

### The parts

- [singletons](MODULES/singletons.md): who owns which state
- [bar](MODULES/bar.md): the bar
- [overlays](MODULES/overlays.md): menus, windows, lock, screensaver, wallpaper, and the pieces they are made of
- [shaders](MODULES/shaders.md): what each shader draws, and how to bake them
- [scripts](MODULES/scripts.md): the helpers

Who adds a window, a shader or a script adds a line to its page. `scripts/check-docs.py` tells when one is missing, or when a page names
something that is gone.
