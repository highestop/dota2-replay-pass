<p align="center">
  <img src="docs/images/icon.png" width="96" alt="Dota 2 Replay Pass app icon">
</p>

<h1 align="center">Dota 2 Replay Pass</h1>

<p align="center">
  <strong>Every replay is a ticket. Find it, name it, share it.</strong><br>
  A native macOS menu bar app for the Dota 2 replays on your Mac.
</p>

<p align="center">
  <a href="#get-started"><strong>Get started</strong></a> ·
  <a href="#privacy-and-safety">Privacy and safety</a><br>
  macOS 14 or later · Works offline · English and Simplified Chinese
</p>

> [!NOTE]
> **No signed download yet.** Until a notarized build is available, [build and install it locally](#get-started).

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/replays-dark.png">
    <img src="docs/images/replays-light.png" width="54%" alt="Replay list with five sample matches, each drawn as a ticket with both lineups, the score, and a colored stub showing K/D/A and items">
  </picture>
  <img src="docs/images/poster.png" width="41%" alt="Share poster for a sample match won as Enigma, with K/D/A, both lineups, and items">
</p>

<p align="center"><sub>Screenshots use made-up matches.</sub></p>

## What you get

- **The whole match at a glance.** Radiant on the left, Dire on the right, the score in between, and your hero enlarged. The stub holds your K/D/A and items: green for a win, red for a loss.
- **The file behind it.** See when you played, when you downloaded the replay, and how much disk space it takes. The newest match comes first.
- **Names you will remember.** Rename a replay in place. Names are stored in Dota 2's own replay index.
- **A poster worth sharing.** Turn any match you played into a portrait image led by your hero, then copy it or save it as a PNG.
- **Quick housekeeping.** Reveal a replay in Finder, copy its match ID, or move it to the Trash.

## Get started

You need Xcode 26 or later and the Steam version of Dota 2 with at least one downloaded replay.

```bash
git clone https://github.com/highestop/dota2-replay-pass.git
cd dota2-replay-pass
bash scripts/build-and-install.sh
open ~/Applications/"Dota 2 Replay Pass.app"
```

Click the torn play button in the menu bar. Hover over a ticket for its actions, or right-click it.

## Privacy and safety

- The app makes no network requests. It reads replay files and the replay index that Steam keeps on your Mac.
- Renaming edits Steam's `downloaded_replays_info.dat`. The app saves a timestamped `.bak` copy next to it before every change.
- Deleting moves the `.dem` file to the Trash, so you can put it back.

## Development

```bash
swift test
python3 scripts/fetch-assets.py   # refresh heroes and items after a Dota 2 update
```

Hero and item data comes from [OpenDota](https://www.opendota.com/) and the official [Dota 2 site](https://www.dota2.com/). Images come from Steam's public CDN.

Translations live in `Support/*.lproj`. The app follows the system language. To choose a different one, add the app under **System Settings → General → Language & Region → Applications**.

## Feedback

Found a bug or have an idea? [Open an issue](https://github.com/highestop/dota2-replay-pass/issues). Please leave out your Steam ID, match IDs, and replay index file. External pull requests are not accepted.

## Credits

- Typeface: [Smiley Sans](https://github.com/atelier-anchor/smiley-sans) by atelierAnchor, under the [SIL Open Font License 1.1](Sources/Dota2ReplayPass/Resources/Fonts/LICENSE.txt).
- Icons: [game-icons.net](https://game-icons.net), under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). See the [author list](Sources/Dota2ReplayPass/Resources/Icons/CREDITS.md).

## License and disclaimer

The code is available under the [MIT License](LICENSE). The license does not cover the typeface and icons credited above, or Dota 2 names, hero portraits and renders, or item icons, which belong to Valve Corporation.

This is an unofficial fan project for personal, non-commercial use. It is not affiliated with or endorsed by Valve. If you hold the rights to any material here and want it removed, please open an issue.
