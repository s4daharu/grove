# Grove launcher artwork

Artwork comes from the user-supplied `assets/grove_work_dial_assets.zip`:

- `icon.png` / `icon.svg`: full indigo Work Dial tile for legacy launchers.
- `mark.png` / `mark.svg`: transparent cream/coral dial for adaptive launchers.

The supplied PNG/SVG artwork is preserved without recoloring.

Regenerate the Android density variants:

```sh
python3 tool/generate_launcher_icons.py
python3 -m unittest discover -s tool -p 'test_generate_launcher_icons.py'
```

Legacy icons retain the supplied rounded indigo tile. Adaptive icons use a
separate indigo gradient and a transparent foreground within Android's
66 dp safe circle; Android themed icons reuse the foreground alpha.
