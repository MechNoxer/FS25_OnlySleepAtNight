# Only Sleep At Night (FS25)

A Farming Simulator 25 mod that stops players from sleeping during the day.

By default you can only sleep between **20:00 and 07:00**. Admins can turn the block on or off and change the hours from the in-game settings menu.

## Features

- Blocks the sleep dialog during daytime and shows a message with the allowed hours.
- Settings are in **Pause menu → Settings → General**, under the "Only Sleep At Night" header.
- Works in multiplayer:
  - Only admins (the host or master users) can change the settings.
  - The server checks every sleep request, so a client can't get around the block.
  - Players who join mid-session get the current settings straight away.
- Settings are saved per savegame (in `careerSavegame.xml`).
- Translations: English, German, French, Dutch.

## Installation

1. Download `FS25_OnlySleepAtNight.zip`.
2. Copy the zip, without unpacking it, to your mods folder:
   - Windows: `Documents\My Games\FarmingSimulator2025\mods`
   - Linux (Proton/Steam): `<steam prefix>/drive_c/users/steamuser/Documents/My Games/FarmingSimulator2025/mods`
3. Enable the mod when you load or create a savegame.

## Settings

| Setting             | Default | Description                                   |
|---------------------|---------|-----------------------------------------------|
| Block Daytime Sleep | On      | Turns the sleep block on or off.              |
| Day Starts At       | 07:00   | From this hour on, sleeping is blocked.       |
| Day Ends At         | 20:00   | From this hour on, sleeping is allowed again. |

If the start hour is later than the end hour, the "day" wraps past midnight. If both are the same, sleeping is never blocked.

## Repository layout

```
FS25_OnlySleepAtNight/
├── modDesc.xml                          # Mod metadata, title, description, source files
├── icon_OnlySleepAtNight.dds            # Mod icon
├── l10n/                                # Translations (en, de, fr, nl)
└── scripts/
    ├── OnlySleepAtNight.lua             # Sleep block, save/load, settings UI
    └── OnlySleepAtNightSettingsEvent.lua # Multiplayer sync event
build.sh                                 # Builds the zip
.github/workflows/build.yml              # Builds and releases the zip on push
FS25_OnlySleepAtNight.zip                # Packaged mod, ready to install
```

## Building the zip

Run the build script from the repo root:

```sh
./build.sh
```

It finds the folder that contains `modDesc.xml` and zips its **contents** into `FS25_OnlySleepAtNight.zip`, so `modDesc.xml` sits at the root of the archive. It skips junk files like `.DS_Store` and `Thumbs.db`. The script finds the mod folder by itself, so you can copy `build.sh` into another mod repo without changing it.

### Automatic builds

Every push to `main` runs [`.github/workflows/build.yml`](.github/workflows/build.yml) on GitHub. It runs `build.sh` and publishes the zip as a GitHub Release, tagged with the `<version>` from `modDesc.xml` (for example `v1.0.0.0`):

- **New version:** a new release is created.
- **Same version:** the zip on the existing release is replaced.

To publish a new release, bump `<version>` in `modDesc.xml` and push.

## Adding a translation

1. Copy `l10n/l10n_en.xml` to `l10n/l10n_<lang>.xml` (for example `l10n_es.xml`).
2. Translate the text values. Keep the `%s` placeholders.
3. Add a `<lang>` entry for the title and description in `modDesc.xml`.

## Author

MechNoxer
