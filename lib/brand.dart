import 'package:flutter/material.dart';

/// The game's name, exactly as it appears on the portfolio site.
const String kGameName = 'EggQuest (EggFlap Level Journey)';
const String kGameShortName = 'EggQuest';
const String kGameSubtitle = 'EggFlap Level Journey';

/// The build label, visible in the bottom-right corner of the home screen so
/// the running build can be named without opening dev tools. tool/build_web.sh
/// writes the same label into version.json, index.html and the service worker,
/// so the label on screen is the build the cache holds.
const String kBuildLabel = 'b1221-1956';

/// Test builds hand out a fixed stack of mini-game rounds instead of one per
/// ten levels cleared, so all three games can be tried without grinding.
/// Zero in the real build: rounds are earned from progress.
const int kFreeRounds = int.fromEnvironment('EGG_FREE_ROUNDS');

/// Whether the last level, 200, is a boss fight instead of a normal level.
/// Off until he says he wants a final boss there.
const bool kBossOnFinalLevel = true;

/// Test builds only: pretend the player has cleared up to this level, so the
/// boss levels can be opened without playing to them, and land the map here.
/// Zero in the real build.
const int kTestUnlockLevel = int.fromEnvironment('EGG_TEST_UNLOCK_LEVEL');
const int kTestLandingLevel = int.fromEnvironment('EGG_TEST_LANDING_LEVEL');

/// Test builds only: nothing is written to the save, so a test run can never
/// move the real player's progress. Off in the real build.
const bool kTestNoSave = bool.fromEnvironment('EGG_TEST_NO_SAVE');

/// Test builds only: deals a board that is one move from finished, so the
/// win and payout screens can be checked without playing a full round.
const bool kTestQuickWin = false;

/// The portfolio site root, which is where the About sheet points: the game
/// belongs to the site, not to one page of it.
const String kPortfolioRootUrl = 'https://abdelrahman-moataz.github.io/Portofolio/';

/// The portfolio page this game belongs to.
const String kPortfolioUrl =
    'https://abdelrahman-moataz.github.io/Portofolio/flutter.html';
const String kPortfolioLabel = 'abdelrahman-moataz.github.io/Portofolio';

/// The studio credit. Every "Made by LookersHub" mark opens the brand site.
/// It used to point at the prompt library (lookershub-prompts.vercel.app),
/// which is a different thing and left the game crediting the wrong site.
const String kLookersHubUrl = 'https://lookershub.com';

/// The studio's own site (the prompt library above is a different thing).
const String kLookersHubSiteUrl = 'https://lookershub.com';
const String kLookersHubName = 'LookersHub';
const String kLookersHubLabel = 'Made by LookersHub';

// The bird sprites are Bevouliin's free flappy-bird packs, published on
// OpenGameArt. Most are CC0; the green and fat birds are OGA-BY 3.0, which
// asks for a visible credit and a link, so they are named in the about sheet.
const String kBevouliinUrl = 'https://bevouliin.com';
const String kBirdArtUrl = 'https://opengameart.org/users/bevouliincom';

/// The game's own Supabase project (Abdelrahman-Moataz's Org, free plan).
/// Both strings are public by design; row level security is the fence.
const String kSupabaseUrl = 'https://jbzvfxdvbihevxtvnheb.supabase.co';
const String kSupabaseAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImpienZmeGR2YmloZXZ4dHZuaGViIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY3MDA1ODgsImV4cCI6MjExMjI3NjU4OH0.cHunhiLgUvw_G6dPZKQDinJt3OhagRsIzHeIel52jkw';

/// Colours taken from the portfolio site's hero card.
const Color kPortfolioDark = Color(0xFF1C1917);
const Color kPortfolioCrimson = Color(0xFFBE123C);
const LinearGradient kPortfolioGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [kPortfolioDark, kPortfolioCrimson],
);

/// Game palette.
const Color kSkyTop = Color(0xFF7DD3FC);
const Color kSkyBottom = Color(0xFF0EA5E9);
const Color kYellow = Color(0xFFFBBF24);
const Color kYellowDeep = Color(0xFFB45309);
const Color kInk = Color(0xFF0F172A);
const Color kCard = Colors.white;
