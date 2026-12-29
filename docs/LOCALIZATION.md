# Bullet Well localization

The game uses the device language on first launch. Settings → Language lets players override it, or switch back to Automatic. The regular game and demo keep separate preferences. Changing language preserves the rest of the profile.

## Editing strings

Edit `src/i18n/messages.csv` in UTF-8. Each row starts with the exact English source text, followed by one column per translation. Preserve line breaks and the order and types of format arguments. Keep save keys, board IDs, player handles, character names and asset paths independent of display text.

`Kit.label` translates its initial text. For composed labels, translate the template and any localized names before formatting. Use `tr()` in instance methods and `Languages.text()` in static methods. Assign translated text when updating a label directly. The game resolves regional preferences and selects font families in `src/core/languages.gd`.

## Fonts

The typefaces in `assets/fonts/noto` come from [Google Fonts](https://github.com/google/fonts/tree/main/ofl). The localized UI uses Noto Sans with regional fallback fonts. The fallback fonts contain a subset of the original glyphs. Check coverage after changing the catalogue. Retain the matching OFL files when updating fonts. Settings → Licences displays these notices in their original language. Translate the navigation and section labels only.

## Checks

Import in Godot 4.7.2 before testing a fresh checkout. The CSV importer builds the ignored translation resources.

```sh
godot --headless --import
godot --headless res://tests/languages.tscn
godot --headless res://tests/licences.tscn
godot --headless --language ar --fixed-fps 60 res://tests/layout.tscn -- edition=pc shape=1280x720 demo=1
godot --headless --language ja --fixed-fps 60 res://tests/layout.tscn -- edition=phone shape=450x800
```

The language test checks translation lookups, glyph coverage, formatting, game data, regional fallback, language switching and save persistence. The layout test checks label bounds, overlapping text, button bounds and the language picker. Review the wording with fluent players as well.

## Demo builds

With the 4.7.2 release templates installed, run `python tools/package_demo.py --godot PATH_TO_GODOT`. On Windows use the console binary. The packager removes full-only catalogue entries and their translations before Godot imports the temporary project. It verifies the demo feature, assets and translations in each export and writes the three archives to `build/demo-release/files`. The web archive is the playable browser version. Mark the other two as Windows and Linux downloads.
