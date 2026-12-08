import 'package:flutter/material.dart';

/// The game's name, exactly as it appears on the portfolio site.
const String kGameName = 'EggQuest (EggFlap Level Journey)';
const String kGameShortName = 'EggQuest';
const String kGameSubtitle = 'EggFlap Level Journey';

/// The portfolio page this game belongs to.
const String kPortfolioUrl =
    'https://abdelrahman-moataz.github.io/Portofolio/flutter.html';
const String kPortfolioLabel = 'abdelrahman-moataz.github.io/Portofolio';

/// The studio credit. One line to change if he picks a different link.
const String kLookersHubUrl = 'https://lookershub-prompts.vercel.app';

/// The studio's own site (the prompt library above is a different thing).
const String kLookersHubSiteUrl = 'https://lookershub.com';
const String kLookersHubName = 'LookersHub';
const String kLookersHubLabel = 'Made by LookersHub';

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
