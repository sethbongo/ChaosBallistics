# Pixel-art pipeline

These scripts author all of Chaos Ballistics' art as real pixel art (1:1 pixels, no smooth drawing or filters).

| Script | Output |
|---|---|
| `pixkit.py` | Toolkit. Builds art from parts in a label buffer. Shading uses hue-shifted palette ramps, an upper-left light, selective outlines, and form shading with ordered dither for large shapes. |
| `fighters.py` | `assets/characters/<id>_sheet.png` (34 frames of 56x56) and `<id>_portrait.png` (64x64). Looks are read from `resources/characters/*.tres`. |
| `stages.py` | `assets/terrain/<arena>_bg.png`, `_fx.png` (animated overlay), `_fill.png`, `_crust.png` |
| `props.py` | obstacles, one projectile per weapon, effect sheets, UI panels and buttons, icons, logo |

```bash
cd tools/pixel_art
python fighters.py ../..
python stages.py ../..
python props.py
```

Review copies are written to `_preview/` (enlarged, not shipped). The frame layout in `fighters.py` (`ANIMS`) must match `scripts/characters/fighter_sprites.gd`.

An artist can replace any generated PNG with hand-drawn art of the same size and layout. The game code doesn't change.
