# EggQuest (EggFlap Level Journey)

A flappy-style arcade game. Play it in the browser or install it on an Android phone.

| | |
|---|---|
| **Play in the browser** | https://abdelrahman-moataz.github.io/EggFlap-Level-Journey/ |
| **Download the Android APK** | https://github.com/Abdelrahman-Moataz/EggFlap-Level-Journey/releases/download/latest-apk/eggflap.apk |
| **Part of my portfolio** | https://abdelrahman-moataz.github.io/Portofolio/flutter.html |

![Home](docs/screenshots/1-home.png)
![Level map](docs/screenshots/2-levels.png)
![Game](docs/screenshots/4-game.png)
![Shop](docs/screenshots/3-shop.png)

## The game

Tap anywhere to flap. Fly through the gaps, grab the eggs, and finish the level without touching a pipe.

- **30 levels in three worlds** - Sunny Meadow, Sunset Canyon and Night Nebula, each with its own palette. Speed and gap size ramp up level by level.
- **Three stars per level** - one for finishing, two for half the eggs, three for all of them.
- **Moving pipes and wind** - pipes start drifting up and down at level 12, and the night world pushes you around from level 22.
- **Egg economy and five birds** - eggs buy birds with real perks: slower fall, stronger flap, an egg magnet, or a smaller hitbox.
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

## Where the code is

- `flutter` branch - the game itself, written in Flutter. That is the current version, and it is what builds the web page and the APK above.
- `main` (this branch) - the original React / TypeScript prototype, kept for reference.

To read or change the game, switch to the `flutter` branch:

```bash
git clone -b flutter https://github.com/Abdelrahman-Moataz/EggFlap-Level-Journey.git
cd EggFlap-Level-Journey
flutter pub get
flutter run -d chrome          # or: flutter run -d <android device>
```

The `flutter` branch's README has the full code layout and the build commands. Both builds run automatically from `.github/workflows/flutter.yml`: the web build is published to the `gh-pages` branch, and the APK is attached to the `latest-apk` release so the download link never changes.

---

Made by **Abdelrahman Moataz** - Flutter developer.
More apps at [abdelrahman-moataz.github.io/Portofolio/flutter.html](https://abdelrahman-moataz.github.io/Portofolio/flutter.html).
