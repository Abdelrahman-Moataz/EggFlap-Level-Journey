# EggQuest (EggFlap Level Journey)

A flappy-style arcade game built with **Flutter 3.50.2** (stable channel, Dart 3.14.2). One codebase, two ways to play: in the browser and as an Android app.

Two hundred levels across twenty-three places, fifteen birds that each change how you fly, an egg economy you spend in the aviary, and two mini-games that open as you climb: a night racer and a block puzzle.

| | |
|---|---|
| **Play in the browser** | https://abdelrahman-moataz.github.io/EggFlap-Level-Journey/ |
| **Preview build** | https://abdelrahman-moataz.github.io/EggFlap-Level-Journey/preview/ |
| **Download the Android APK** | [eggflap.apk, build b1215-1140](https://github.com/Abdelrahman-Moataz/EggFlap-Level-Journey/releases/download/latest-apk/eggflap.apk) |
| **Part of my portfolio** | https://abdelrahman-moataz.github.io/Portofolio/flutter.html |

![Home](docs/screenshots/live-home.png)
![Level map](docs/screenshots/live-levels.png)
![Game](docs/screenshots/live-game.png)
![Shop](docs/screenshots/live-shop.png)

## Preview build

Every change lands on the preview link first, so it can be played before it replaces the main one: https://abdelrahman-moataz.github.io/EggFlap-Level-Journey/preview/

The Aviary, with the full roster of birds:

![The Aviary](docs/screenshots/live-roster.png)

## The game

Tap anywhere to flap. Fly through the gaps, grab the eggs, and finish the level without touching a pipe.

- **200 levels across twenty-three places** - Spring Bloom, Summer Coast, Autumn Grove, Winter Peaks, Desert Dunes, Deep Reef, Twilight Marsh, Lantern Town, Cinder Peak, Aurora Ice, Jungle Falls, Red Mesa, Storm Reach, Crystal Deep, Cloud Sea, Drowned Bell, Salt Flats, Paper Mill, Night Train, Glass Storm, The Long Night, then Eggstar Crown. Each place has its own sky, ground, pipe colours and scenery: blossom and petals, palms over a glinting sea, falling leaves, snow and pines, dunes and cacti, coral and shafts of light, reeds and fireflies, paper lanterns, embers off a cone, aurora over ice, waterfalls, mesas, rain and thunder, glowing crystal, a sea of cloud, then stars. Speed and gap size ramp up level by level.
- **Three stars per level** - one for finishing, two for half the eggs, three for all of them.
- **Moving pipes and air** - pipes start drifting up and down at level 11, and from level 31 each place pushes back in its own way: rising columns lift you, sinking ones drag you down, desert thermals pulse, and Storm Reach throws lightning. Every force is drawn where it pushes, so you see the air before it moves you.
- **Egg economy and fifteen birds** - eggs buy birds with real perks: slower fall, stronger flap, an egg magnet, a smaller hitbox, a longer combo, more eggs per pipe, a wider gap, a gentler start, steadier spacing, and a double egg every fifth pickup.
- **Two mini-games** - the Games Room opens a three-lane night racer at level 70 and an 8x8 block puzzle at level 100. Eggs earned there go into the same balance you spend in the aviary.
- **Endless mode** - one life, how far can you get. Your best run is kept.
- **Daily challenge** - one seeded run per day, the same for everyone, 25 eggs for finishing it.
- **Combo eggs** - eggs collected in quick succession are worth two, then three.
- **Sound, screen shake, particles and pop-ups** on every tap, pickup, crash and clear.
- **Progress saves on the device.** No account, no login, no network needed to play.

## Controls

| Action | How |
|---|---|
| Flap | Tap anywhere on the screen (or Space / Up arrow on a keyboard) |
| Pause | The pause button in the top-left corner |
| Back | The back button on each screen |

## Code layout

```
lib/
  main.dart              app entry, theme, first screen
  brand.dart             the game name, the portfolio link and brand colours
  models.dart            level tuning, characters, star rules
  game/environments.dart the twenty-three places: palette, scenery and what drifts there
  save_game.dart         the save file (shared_preferences / localStorage)
  app_state.dart         the rules that change the save: eggs, stars, purchases
  audio.dart             tiny sound-effect player
  game/
    engine.dart          physics, pipes, eggs, particles, scoring - no widgets
    painter.dart         draws the engine on a canvas
  screens/
    home_screen.dart     logo, play, levels, shop, endless, daily, portfolio credit
    level_map_screen.dart  the tour map: one page per place, twenty-four chapters and their 200 levels
    games_screen.dart    the games room: the two mini-game cards and their locks
    racer_screen.dart    night run, the three-lane racer
    puzzle_screen.dart   the 8x8 block puzzle
    shop_screen.dart     the aviary
    game_screen.dart     canvas, HUD and the ready / crash / clear / pause cards
  widgets/ui.dart        buttons, egg counter, stars, the portfolio badge
```

The engine is deliberately plain Dart with no Flutter widgets in it, so the game rules can be read and tested on their own.

## Run it

```bash
flutter pub get
flutter run -d chrome          # or: flutter run -d <android device>
```

## Build it

```bash
# web
flutter build web --release --base-href "/EggFlap-Level-Journey/"

# Android APK
flutter build apk --release
```

The web build is published to the `gh-pages` branch, which is what GitHub Pages serves: the game at the site root and the same build under `/preview/`. The APK is attached to the `latest-apk` release, so the download link never changes. The current file is build `b1215-1140`, signed with the debug key, 58.6 MB. `.github/workflows/flutter.yml` can rebuild both from the Actions tab when you want it done on a runner instead of locally.

## Credits

The eight birds are Bevouliin's free flappy-bird sprite packs from [OpenGameArt](https://opengameart.org/users/bevouliincom), by [bevouliin.com](https://bevouliin.com): most are CC0, the green and fat birds are OGA-BY 3.0 and are credited in the game's about sheet.

## Branches

- `main` - the Flutter game, this version.
- `gh-pages` - the published web build: the game at the site root and the preview build under `/preview/`.
- The original React / TypeScript version now lives only in the history; it is no longer built or served.

---

Made by **Abdelrahman Moataz** - Flutter developer.
More apps at [abdelrahman-moataz.github.io/Portofolio/flutter.html](https://abdelrahman-moataz.github.io/Portofolio/flutter.html).

Built at **[LookersHub](https://lookershub.com)** - the name also appears in the game itself: a quiet mark in the gameplay HUD and on the level-clear and crash cards.
