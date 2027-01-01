# For developers

| Path | What it is |
|---|---|
| `AWA/` | The addon. `AWA.toc` has the load order |
| `AWA/Suite.lua`, `AWA/Media/Suite/` | The same files in all four addons of the WASD AddOn Suite. Never change them here alone |
| `tests/` | Tests outside the game: `lua5.1 tests/run_tests.lua` |
| `tools/render/` | Draws the windows and slides from the addon's own code |
| `docs/release-notes/` | Text of each GitHub release, named after the version |

Draw the slides: `pip install lupa pillow numpy`, then `cd tools/render && sh get_fonts.sh && python3 slides.py out`.

A release tag like `v5.0.0` starts `.github/workflows/release.yml`, which builds the zip and adds it to the release.
