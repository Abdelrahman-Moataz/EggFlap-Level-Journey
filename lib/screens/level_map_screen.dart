import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../game/environments.dart';
import '../models.dart';
import '../save_game.dart';
import '../widgets/chapter_rail.dart';
import '../widgets/ui.dart';
import 'boss_screen.dart';
import 'game_screen.dart';

/// World Tour: one continuous path, level 1 at the bottom and the last level at
/// the top, so the only way to go is up. The road is a switchback: it runs
/// across a place, turns at the edge and comes back, so each place is a shape
/// on the ground rather than a ladder up the middle of it. Each node carries a
/// small scene disc from its environment, and the backdrop changes place as the
/// path climbs, which is what makes the tour read as zones rather than as a
/// list of levels.
const double _nodeBox = 58;
const double _topPad = 64;
const double _bottomPad = 104;

/// The road is a switchback, the way a climbing route looks drawn on a hill:
/// it runs across the place, turns at the edge and comes back, so a place has
/// a shape on the ground instead of being a ladder up the middle of it. A band
/// is one crossing of the place, and this is how many levels it carries before
/// the road turns.
const int _perBand = 4;

/// Height between one crossing and the next. Deep enough that the U-turn at
/// the edge rounds out with a road's width of air inside it.
const double _bandPitch = 134;

/// How far the outermost node sits from the edge of the screen, leaving room
/// for the turn to swing out past it.
const double _roadMargin = 34;

/// The gap the tour crosses when one place ends and the next begins. It is a
/// bridge, not a page turn: the road runs on, and the player walks over it.
const double _bridgeHeight = 148;

/// Height of one place's stretch of road.
int _bandsFor(int levels) => (levels + _perBand - 1) ~/ _perBand;

/// The colour a place's ground actually ends in at the bottom of its page.
Color _floorOf(Environment e) => e.scenery == Scenery.coast ? e.ground : e.hill;

double _chapterHeight(int chapter) =>
    _topPad + _bottomPad + _bandPitch * (_bandsFor(kChapters[chapter].levels) - 1) + _nodeBox;

/// One smooth road through the nodes, Catmull-Rom so it passes through every
/// node and never bulges past the ones either side of it.
Path _roadPath(List<Offset> nodes, int from, int to) {
  final path = Path()..moveTo(nodes[from].dx, nodes[from].dy);
  if (to <= from) return path;
  for (var i = from; i < to; i++) {
    final p0 = nodes[i > from ? i - 1 : i];
    final p1 = nodes[i];
    final p2 = nodes[i + 1];
    final p3 = nodes[i + 2 <= to ? i + 2 : to];
    final c1 = Offset(p1.dx + (p2.dx - p0.dx) / 6, p1.dy + (p2.dy - p0.dy) / 6);
    final c2 = Offset(p2.dx - (p3.dx - p1.dx) / 6, p2.dy - (p3.dy - p1.dy) / 6);
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
  }
  return path;
}

/// World Tour, one place per page. Each chapter is its own page with its own
/// horizon, its own road and its own five or ten levels, so climbing the tour
/// reads as turning pages through places instead of scrolling one long road.
/// The rail on the right is the sixteen places in order, and it jumps pages.
class LevelMapScreen extends StatefulWidget {
  const LevelMapScreen({super.key, required this.state});

  final AppState state;

  @override
  State<LevelMapScreen> createState() => _LevelMapScreenState();
}

class _LevelMapScreenState extends State<LevelMapScreen> {
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<int> _page = ValueNotifier<int>(0);

  /// Where each place begins in the one long road, filled in on layout.
  List<double> _starts = const [];
  bool _jumped = false;

  int get _unlockedChapter => chapterIndexForLevel(kTestLandingLevel > 0
      ? kTestLandingLevel
      : widget.state.save.highestLevel);

  @override
  void initState() {
    super.initState();
    _page.value = _unlockedChapter;
    _scroll.addListener(_followScroll);
    if (kBridgeDemo) {
      kBridgeBuildMs = int.tryParse(Uri.base.queryParameters['bms'] ?? '') ?? kBridgeBuildMs;
      Timer(const Duration(milliseconds: 2500), () {
        if (!mounted) return;
        widget.state.save.highestLevel += 1;
        widget.state.refresh();
      });
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_followScroll);
    _scroll.dispose();
    _page.dispose();
    super.dispose();
  }

  /// The place you are looking at is whichever stretch of road is under the
  /// middle of the screen.
  void _followScroll() {
    if (_starts.isEmpty || !_scroll.hasClients) return;
    final at = _scroll.offset + _scroll.position.viewportDimension * 0.5;
    // The places run up the scroll, so the one you are looking at is the one
    // whose stretch starts highest above the middle of the screen.
    var found = _page.value;
    var best = -1.0;
    for (var i = 0; i < _starts.length; i++) {
      if (_starts[i] <= at && _starts[i] > best) {
        best = _starts[i];
        found = i;
      }
    }
    if (found != _page.value) _page.value = found;
  }

  void _goToChapter(int c) {
    final target = c.clamp(0, kChapters.length - 1);
    if (!_scroll.hasClients || _starts.isEmpty) {
      _page.value = target;
      return;
    }
    _scroll.animateTo(
      _starts[target],
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOut,
    );
  }

  void _openLevel(int id) {
    // maintainState: false frees the map while a level is open: the 130 level
    // widgets, their painters and the chapter backdrops go away instead of
    // sitting in memory behind the game. The map rebuilds when we come back.
    Navigator.of(context).push(MaterialPageRoute(
      maintainState: false,
      builder: (_) => BossScreen.isBossLevel(id)
          ? BossScreen(state: widget.state, levelId: id)
          : GameScreen(state: widget.state, level: LevelConfig.forLevel(id), levelId: id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF100B2E),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.state,
          builder: (context, _) {
            final save = widget.state.save;
            return Column(
              children: [
                _header(context, save),
                Expanded(
                  child: Stack(
                    children: [
                      // One long road: every place is a stretch of it, and the
                      // gaps between them are the bridges.
                      Builder(
                        builder: (context) {
                          // One climb, end to end: the last place sits at the
                          // top of the scroll and the first at the bottom, so
                          // every step forward is a step up and a place's top
                          // hands straight over to the next place's bottom.
                          final order = List<int>.generate(
                              kChapters.length, (k) => kChapters.length - 1 - k);
                          final starts = List<double>.filled(kChapters.length, 0);
                          var y = 0.0;
                          for (var k = 0; k < order.length; k++) {
                            starts[order[k]] = y;
                            y += _chapterHeight(order[k]);
                            if (k < order.length - 1) y += _bridgeHeight;
                          }
                          _starts = starts;
                          final current = _page.value;
                          if (!_jumped) {
                            _jumped = true;
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (!mounted || !_scroll.hasClients) return;
                              final target = _starts[_page.value]
                                  .clamp(0.0, _scroll.position.maxScrollExtent);
                              _scroll.jumpTo(target);
                            });
                          }
                          return SingleChildScrollView(
                            controller: _scroll,
                            child: Column(
                              children: [
                                for (var k = 0; k < order.length; k++) ...[
                                  if (k > 0)
                                    SizedBox(
                                      height: _bridgeHeight,
                                      width: double.infinity,
                                      child: _Bridge(
                                        from: kEnvironments[kChapters[order[k - 1]].env],
                                        to: kEnvironments[kChapters[order[k]].env],
                                        index: order[k],
                                        crossed: widget.state.save.highestLevel >=
                                            kChapters[order[k]].firstLevel,
                                      ),
                                    ),
                                  SizedBox(
                                    height: _chapterHeight(order[k]),
                                    // Every place is drawn at full strength:
                                    // the map is one picture that runs on, and
                                    // dimming the neighbours put a tone change
                                    // across the screen at every boundary. What
                                    // says where you are is the bird, the ring
                                    // on the current node and the rail.
                                    child: _ChapterPage(
                                      key: ValueKey<int>(order[k]),
                                      state: widget.state,
                                      chapter: order[k],
                                      showBird: order[k] == current,
                                      onOpen: _openLevel,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                      Positioned(
                        right: 4,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: ValueListenableBuilder<int>(
                            valueListenable: _page,
                            builder: (context, w, _) => ChapterRail(
                              current: w,
                              unlocked: _unlockedChapter,
                              light: !kEnvironments[w].night,
                              onPick: _goToChapter,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(BuildContext context, SaveGame save) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 2),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: _page,
              builder: (context, w, _) {
                final chapter = kChapters[w];
                final place = kEnvironments[chapter.env];
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('World Tour',
                        style: TextStyle(fontFamily: 'Fredoka', fontSize: 20, color: Colors.white)),
                    const SizedBox(height: 1),
                    Text(
                      'CHAPTER ${w + 1} OF ${kChapters.length}  ·  ${place.name.toUpperCase()}  ·  ${chapter.firstLevel}-${chapter.lastLevel}',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          EggPill(count: save.eggs),
        ],
      ),
    );
  }
}

/// One place: its sky, its horizon, its road and its levels, with the tour bird
/// standing on the level you are up to. The bird walks the road inside the page
/// and the level opens when it gets there.
class _ChapterPage extends StatefulWidget {
  const _ChapterPage({
    super.key,
    required this.state,
    required this.chapter,
    required this.onOpen,
    this.showBird = true,
  });

  final AppState state;
  final int chapter;
  final ValueChanged<int> onOpen;

  /// Only the place the player is standing in carries the tour bird; the rest
  /// of the road is empty so the eye follows the one marker.
  final bool showBird;

  @override
  State<_ChapterPage> createState() => _ChapterPageState();
}

class _ChapterPageState extends State<_ChapterPage> with TickerProviderStateMixin {
  final ScrollController _scroll = ScrollController();
  late final AnimationController _idle;
  late final AnimationController _walk;
  int _birdLevel = 1;
  int? _walkTarget;
  bool _opened = false;

  Chapter get _chapter => kChapters[widget.chapter];

  @override
  void initState() {
    super.initState();
    final save = widget.state.save;
    final here = kTestLandingLevel > 0 ? kTestLandingLevel : save.highestLevel;
    _birdLevel = here.clamp(_chapter.firstLevel, _chapter.lastLevel);
    _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();
    _walk = AnimationController(vsync: this, duration: const Duration(milliseconds: 850));
  }

  @override
  void dispose() {
    _scroll.dispose();
    _idle.dispose();
    _walk.dispose();
    super.dispose();
  }

  /// Node centres for this place, first level lowest and last level highest,
  /// laid out as a switchback: bands run across the place, alternating
  /// direction, so the road doubles back on itself the way the reference he
  /// sent does. A band that is not full is centred rather than left hanging at
  /// one edge.
  List<Offset> _layout(double width, double contentHeight) {
    final out = <Offset>[];
    final left = _roadMargin + _nodeBox / 2;
    final right = width - _roadMargin - _nodeBox / 2;
    final spacing = (right - left) / (_perBand - 1);
    for (var i = 0; i < _chapter.levels; i++) {
      final band = i ~/ _perBand;
      final along = i % _perBand;
      // A band that is not full keeps the side the road arrived on, so the
      // turn at the edge stays a turn and the last nodes are not stranded in
      // the middle of the place.
      final x = band.isEven ? left + spacing * along : right - spacing * along;
      final y = contentHeight - _bottomPad - band * _bandPitch - _nodeBox / 2;
      out.add(Offset(
        x.clamp(_nodeBox / 2 + 6, width - _nodeBox / 2 - 6),
        y,
      ));
    }
    return out;
  }

  /// Walk the bird along this place's road to [level], then open that level.
  void _walkToAndOpen(int level) {
    final target = level.clamp(_chapter.firstLevel, _chapter.lastLevel);
    if (_walk.isAnimating) return;
    if (target == _birdLevel) {
      widget.onOpen(target);
      return;
    }
    setState(() => _walkTarget = target);
    _walk.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() {
        _birdLevel = target;
        _walkTarget = null;
      });
      widget.onOpen(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    final save = widget.state.save;
    final place = kEnvironments[_chapter.env];
    return LayoutBuilder(
      builder: (context, cons) {
        final width = cons.maxWidth;
        final contentHeight = math.max(
          cons.maxHeight,
          _chapterHeight(widget.chapter),
        );
        final nodes = _layout(width, contentHeight);
        final walkedTo = save.highestLevel >= _chapter.firstLevel
            ? math.min(save.highestLevel, _chapter.lastLevel) - _chapter.firstLevel
            : -1;
        if (!_opened) {
          _opened = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!_scroll.hasClients) return;
            final here = save.highestLevel.clamp(_chapter.firstLevel, _chapter.lastLevel);
            final target = (nodes[here - _chapter.firstLevel].dy - cons.maxHeight * 0.62)
                .clamp(0.0, _scroll.position.maxScrollExtent);
            _scroll.jumpTo(target);
          });
        }
        return Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _PlaceBackdrop(env: place, index: _chapter.env)),
              ),
            ),
            Positioned.fill(
              child: SingleChildScrollView(
                controller: _scroll,
                physics: const NeverScrollableScrollPhysics(),
                child: SizedBox(
                  width: width,
                  height: contentHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(painter: _RoadPainter(nodes: nodes, walkedTo: walkedTo)),
                        ),
                      ),
                      for (var i = 0; i < _chapter.levels; i++)
                        Positioned(
                          left: nodes[i].dx - _nodeBox / 2,
                          top: nodes[i].dy - _nodeBox / 2,
                          child: _node(context, _chapter.firstLevel + i, save),
                        ),
                      if (widget.showBird)
                        Positioned.fill(child: _birdOnMap(nodes, save)),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 14,
              bottom: 14,
              child: Text(
                place.tagline,
                style: TextStyle(
                  fontFamily: 'Quicksand',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: place.hill.computeLuminance() < 0.42
                      ? Colors.white.withValues(alpha: 0.88)
                      : const Color(0xFF100B2E).withValues(alpha: 0.78),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// The tour bird, drawn on top of the road. It stands on the level you are
  /// up to, and when you tap it (or tap a level further along) it walks the
  /// road to that level, hops at the door, and the level opens.
  Widget _birdOnMap(List<Offset> nodes, SaveGame save) {
    final character = characterById(save.selected);
    return AnimatedBuilder(
      animation: Listenable.merge([_idle, _walk]),
      builder: (context, _) {
        final from = (_birdLevel - _chapter.firstLevel).clamp(0, nodes.length - 1);
        final to = ((_walkTarget ?? _birdLevel) - _chapter.firstLevel).clamp(0, nodes.length - 1);
        var pos = nodes[from];
        var walking = false;
        var hop = 0.0;
        if (to != from) {
          walking = true;
          final path = _roadPath(nodes, from, to);
          final metric = path.computeMetrics().first;
          final t = Curves.easeInOut.transform(_walk.value);
          final at = metric.getTangentForOffset(metric.length * t);
          if (at != null) pos = at.position;
          hop = math.sin(math.pi * _walk.value) * 8;
        }
        final facing = to < from ? -1 : 1;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: pos.dx + 6,
              top: pos.dy - 66 - hop,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Sfx.instance.playCycle('click');
                  _walkToAndOpen((_birdLevel + 1).clamp(_chapter.firstLevel, _chapter.lastLevel));
                },
                child: SizedBox(
                  width: 48,
                  height: 48,
                  // The bird beats every frame; its own layer keeps that repaint
                  // off the backdrop, the road and the icons.
                  child: RepaintBoundary(
                    child: CustomPaint(
                    painter: _MapBirdPainter(
                      color: character.color,
                      beat: _idle.value,
                      walking: walking,
                      facing: facing,
                    ),
                  ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _node(BuildContext context, int id, SaveGame save) {
    final unlocked = id <= save.highestLevel;
    final stars = save.stars[id] ?? 0;
    final isCurrent = id == save.highestLevel;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Sfx.instance.playCycle('click');
        if (!unlocked) return;
        _walkToAndOpen(id);
      },
      child: SizedBox(
        width: _nodeBox,
        height: _nodeBox + 16,
        child: Column(
          children: [
            SizedBox(
              width: _nodeBox,
              height: _nodeBox,
              child: CustomPaint(painter: _NodeArt(level: id, unlocked: unlocked, current: isCurrent)),
            ),
            const SizedBox(height: 2),
            if (unlocked) StarRow(stars: stars, size: 7) else const SizedBox(height: 9),
          ],
        ),
      ),
    );
  }
}

/// The bridge between two places: the end of one season's road, a gap, and the
/// start of the next. Two ways to read it, and only one ships:
///
///   [kBridgeBuildsItself] true  - the planks drop in and the rails draw
///     across as the player walks onto it, so crossing it is something he
///     does once, at the end of a place.
///   [kBridgeBuildsItself] false - the bridge is simply there, complete, and
///     he scrolls across it on the way up.
bool kBridgeBuildsItself = true;

/// How long the deck takes to build itself. Ships at 0.9 s; a debug build can
/// stretch it with --dart-define=EGG_BRIDGE_MS=8000, or with ?bms=8000 in the
/// demo build, so the frames can be photographed.
int kBridgeBuildMs = int.fromEnvironment('EGG_BRIDGE_MS', defaultValue: 900);

/// Debug only (--dart-define=EGG_BRIDGE_DEMO=true): clears one level a couple of
/// seconds after the map opens, so the real build animation can be photographed
/// in the real game instead of through the harness.
const bool kBridgeDemo = bool.fromEnvironment('EGG_BRIDGE_DEMO');

class _Bridge extends StatefulWidget {
  const _Bridge({
    required this.from,
    required this.to,
    required this.index,
    required this.crossed,
    this.progressOverride,
  });

  final Environment from;
  final Environment to;
  final int index;
  final bool crossed;

  /// Only the render harness uses this, to photograph a half-built bridge.
  final double? progressOverride;

  @override
  State<_Bridge> createState() => _BridgeState();
}

class _BridgeState extends State<_Bridge> with SingleTickerProviderStateMixin {
  late final AnimationController _build = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: kBridgeBuildMs),
  );

  @override
  void initState() {
    super.initState();
    if (widget.progressOverride != null) {
      _build.value = widget.progressOverride!.clamp(0.0, 1.0);
    } else if (!kBridgeBuildsItself || widget.crossed) {
      _build.value = 1;
    } else {
      _build.value = 0;
    }
  }

  @override
  void didUpdateWidget(covariant _Bridge old) {
    super.didUpdateWidget(old);
    if (kBridgeBuildsItself && widget.crossed && !old.crossed && widget.progressOverride == null) {
      _build.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _build.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _build,
      builder: (context, _) => CustomPaint(
        size: Size.infinite,
        painter: _BridgePainter(
          from: widget.from,
          to: widget.to,
          index: widget.index,
          progress: Curves.easeOutCubic.transform(_build.value),
        ),
      ),
    );
  }
}

class _BridgePainter extends CustomPainter {
  _BridgePainter({
    required this.from,
    required this.to,
    required this.index,
    required this.progress,
  });

  final Environment from;
  final Environment to;
  final int index;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // The map scrolls up the screen, so the river runs across the page and the
    // deck runs up it: he walks the planks over the water to the far bank.
    final nearBank = h * 0.30;
    final farBank = h * 0.52;
    final handOver = h * 0.66;

    // A place does not always end in its hill colour: a coast ends in sand
    // under its water. The bank has to start in whatever the page above ended
    // in, or the join is a line again.
    //
    // The whole crossing is one rect with one gradient, so there is no seam
    // anywhere in it: ground, water, far bank and the next place's sky are
    // stops on the same shader rather than four rectangles stacked up.
    final fromFloor = _floorOf(from);
    final farGround = Color.lerp(_floorOf(to), const Color(0xFF5E5340), 0.45)!;
    const riverTop = Color(0xFF2E7FA8);
    const riverDeep = Color(0xFF123A57);
    final skyRect = Rect.fromLTRB(-1, 0, w + 1, h);
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            fromFloor,
            fromFloor,
            riverTop,
            riverDeep,
            farGround,
            farGround,
            to.skyTop,
          ],
          stops: const [0.0, 0.26, 0.34, 0.50, 0.60, 0.66, 1.0],
        ).createShader(skyRect),
    );

    final ripple = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.24);
    for (final r in const [0.38, 0.44, 0.49]) {
      final y = h * r;
      final inset = w * (0.06 + (r - 0.34) * 0.35);
      canvas.drawLine(Offset(inset, y), Offset(w - inset, y + 1.5), ripple);
    }

    // The deck: a narrow walkway up the path, planks across it, rails up each
    // side, a post at each end.
    final deckW = 58.0;
    final cx = w * 0.5;
    final deckTop = h * 0.10;
    final deckBottom = h * 0.80;
    final deckH = deckBottom - deckTop;

    final built = deckH * progress;

    // The dotted line is the plan: where the deck will go. It stays ahead of
    // the built end for the whole build and only goes when the deck reaches the
    // far bank, so a half-built crossing still reads as a bridge being finished
    // rather than as a crate on the bank.
    if (progress < 0.999) {
      final dot = Paint()..color = Colors.white.withValues(alpha: 0.40);
      for (var y = deckBottom - built; y >= deckTop; y -= 14) {
        canvas.drawCircle(Offset(cx, y), 2.0, dot);
      }
      if (progress <= 0.001) return;
    }

    // Shadow the deck throws, only under the part of it that exists.
    canvas.drawRect(
      Rect.fromLTRB(
        cx - deckW / 2 + 6,
        deckBottom - built + 6,
        cx + deckW / 2 + 6,
        deckBottom + 6,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.22),
    );

    // Planks, stacked from the bottom end up as the bridge is built. The
    // spacing wanders and the boards differ a little in thickness, so the deck
    // reads as laid by hand rather than as a ladder.
    const plankStep = 9.0;
    var plankIndex = 0;
    for (var d = 0.0; d < built; d += plankStep) {
      final jitter = (((plankIndex * 37) % 7) / 6.0 - 0.5) * 1.8;
      final boardH = 6.0 + ((plankIndex * 53) % 5) / 4.0 * 1.4;
      // A board falls the last few pixels into place as the deck reaches it.
      final settled = ((built - d) / 15.0).clamp(0.0, 1.0);
      final drop = (1 - settled) * -9.0;
      final y = deckBottom - d - jitter + drop;
      final r = Rect.fromCenter(center: Offset(cx, y), width: deckW, height: boardH);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.shift(const Offset(0, 2)), const Radius.circular(1.6)),
        Paint()..color = Colors.black.withValues(alpha: 0.30),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(1.6)),
        Paint()..color = const Color(0xFF8A6238),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(r.left + 1, r.top + 1, r.width - 2, 2.2),
          const Radius.circular(1.0),
        ),
        Paint()..color = const Color(0xFFD8A971),
      );
      plankIndex++;
    }

    // Rails up each side, drawn from the bottom end up.
    final rope = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF5A3A22);
    final ropeLit = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFB98A5C).withValues(alpha: 0.75);
    for (final side in const [-1.0, 1.0]) {
      final x = cx + side * (deckW / 2 - 2);
      canvas.drawLine(
        Offset(x, deckBottom),
        Offset(x, deckBottom - built),
        rope,
      );
      canvas.drawLine(
        Offset(x - 1, deckBottom - 1),
        Offset(x - 1, deckBottom - built),
        ropeLit,
      );
    }

    // Posts: the near one is set when the deck starts, the far one rides the
    // top of the deck as it grows, so nothing is ever floating on its own.
    final post = Paint()..color = const Color(0xFF6E4A2C);
    for (final py in [deckBottom - built, deckBottom + 2]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, py), width: deckW + 10, height: 5),
          const Radius.circular(2),
        ),
        post,
      );
    }

    // The sign at the far end: the whole name, shrunk to fit, never cut.
    if (progress > 0.80) {
      final a = ((progress - 0.80) / 0.12).clamp(0.0, 1.0);
      final label = to.name.toUpperCase();
      const maxTextW = 104.0;
      var fs = 9.0;
      TextPainter build() => TextPainter(
            text: TextSpan(
              text: label,
              style: TextStyle(
                fontFamily: 'Fredoka',
                fontSize: fs,
                letterSpacing: 0.3,
                color: Colors.white.withValues(alpha: a),
              ),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
      var tp = build();
      if (tp.width > maxTextW) {
        fs = fs * maxTextW / tp.width;
        tp = build();
      }
      final boxW = tp.width + 14;
      final signX = (cx + deckW / 2 + 8).clamp(8.0, w - boxW - 8);
      final signY = deckBottom + 8;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(signX, signY, boxW, 20), const Radius.circular(4)),
        Paint()..color = const Color(0xFF6E4A2C).withValues(alpha: a),
      );
      tp.paint(canvas, Offset(signX + 7, signY + (20 - tp.height) / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _BridgePainter old) =>
      old.progress != progress || old.index != index;
}

/// The road: one smooth line through all thirty nodes, the climbed part warm,
/// the road ahead pale, with a soft dark edge so it reads on a bright sky.
class _RoadPainter extends CustomPainter {
  _RoadPainter({required this.nodes, required this.walkedTo});

  final List<Offset> nodes;

  /// Local index of the last node the player has reached, or -1 for none.
  final int walkedTo;

  @override
  void paint(Canvas canvas, Size size) {
    if (nodes.length < 2) return;
    final base = _roadPath(nodes, 0, nodes.length - 1);
    canvas.drawPath(
      base,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 30
        ..strokeCap = StrokeCap.round
        ..color = Colors.black.withValues(alpha: 0.14),
    );
    canvas.drawPath(
      base,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 24
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.62),
    );
    if (walkedTo > 0) {
      canvas.drawPath(
        _roadPath(nodes, 0, walkedTo.clamp(0, nodes.length - 1)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 24
          ..strokeCap = StrokeCap.round
          ..color = kYellow,
      );
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.walkedTo != walkedTo || old.nodes != nodes;
}

/// The backdrop of one place: its own sky from top to bottom, its own horizon
/// and its own motif, so every page is a different place at a glance.
class _PlaceBackdrop extends CustomPainter {
  _PlaceBackdrop({required this.env, required this.index});

  final Environment env;
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [env.skyTop, env.skyBottom],
        ).createShader(rect),
    );
    _motif(canvas, size, env, index, 0, size.height);
  }

  /// A band whose top edge wanders instead of running straight across the
  /// screen: the shape of ground seen from above, not a rule.
  Path _wavyBand(double w, double top, double bottom, double amp, double phase) {
    final path = Path()..moveTo(0, top + math.sin(phase) * amp);
    const steps = 6;
    for (var i = 1; i <= steps; i++) {
      final x0 = w * (i - 1) / steps;
      final x1 = w * i / steps;
      final y0 = top + math.sin(phase + (i - 1) * 1.15) * amp;
      final y1 = top + math.sin(phase + i * 1.15) * amp;
      path.quadraticBezierTo((x0 + x1) / 2, math.min(y0, y1) - amp * 1.2, x1, y1);
    }
    path
      ..lineTo(w, bottom)
      ..lineTo(0, bottom)
      ..close();
    return path;
  }

  void _motif(Canvas canvas, Size size, Environment env, int c, double top, double bottom) {
    final span = bottom - top;
    final w = size.width;
    final horizon = bottom - span * 0.32;

    // Ground that comes up out of the sky instead of being laid on top of it,
    // and an edge that wanders instead of running dead straight across the
    // screen. A straight edge at full width is the thing that made the map read
    // as stacked pages; a wavy one that fades in reads as land.
    final groundTop = horizon - span * 0.06;
    final groundPath = _wavyBand(w, groundTop, bottom, span * 0.035, index * 1.7);
    canvas.drawPath(
      groundPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [env.skyBottom, env.hill, env.hill],
          stops: const [0.0, 0.18, 1.0],
        ).createShader(Rect.fromLTRB(0, groundTop, w, bottom)),
    );

    switch (env.scenery) {
      case Scenery.blossom:
        for (var i = 0; i < 5; i++) {
          final x = w * (0.08 + i * 0.21);
          _tree(canvas, x, horizon + span * 0.10, env, 1.0);
        }
      case Scenery.coast:
        // Water above the sand, with glints, and palms on the sand.
        final waterRect = Rect.fromLTRB(0, horizon, w, horizon + span * 0.16);
        canvas.drawPath(
          _wavyBand(w, horizon + span * 0.01, horizon + span * 0.16, span * 0.02, index * 2.3),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                env.hill.withValues(alpha: 0.0),
                env.hill.withValues(alpha: 0.85),
                env.hill.withValues(alpha: 0.85),
              ],
              stops: const [0.0, 0.35, 1.0],
            ).createShader(waterRect),
        );
        for (var i = 0; i < 9; i++) {
          final x = w * (0.03 + (i * 0.113) % 0.94);
          canvas.drawRect(
            Rect.fromLTWH(x, horizon + span * 0.03 + (i % 3) * span * 0.035, w * 0.05, 1.8),
            Paint()..color = Colors.white.withValues(alpha: 0.35),
          );
        }
        final sandTop = horizon + span * 0.16;
        final sandPath = _wavyBand(w, sandTop, bottom, span * 0.025, index * 1.3 + 0.7);
        canvas.drawPath(
          sandPath,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [env.ground.withValues(alpha: 0.0), env.ground, env.ground],
              stops: const [0.0, 0.18, 1.0],
            ).createShader(Rect.fromLTRB(0, sandTop - span * 0.03, w, bottom)),
        );
        for (var i = 0; i < 3; i++) {
          _palm(canvas, w * (0.16 + i * 0.32), bottom - span * 0.06, env, 1.0);
        }
      case Scenery.grove:
        for (var i = 0; i < 5; i++) {
          _tree(canvas, w * (0.06 + i * 0.22), horizon + span * 0.12, env, 1.05);
        }
      case Scenery.peaks:
        for (var i = 0; i < 3; i++) {
          final cx = w * (0.18 + i * 0.32);
          final peak = horizon - span * 0.30;
          final half = w * 0.20;
          canvas.drawPath(
            Path()
              ..moveTo(cx - half, horizon)
              ..lineTo(cx, peak)
              ..lineTo(cx + half, horizon)
              ..close(),
            Paint()..color = env.hillDark.withValues(alpha: 0.60),
          );
          canvas.drawPath(
            Path()
              ..moveTo(cx - half * 0.30, peak + span * 0.08)
              ..lineTo(cx, peak)
              ..lineTo(cx + half * 0.30, peak + span * 0.08)
              ..close(),
            Paint()..color = Colors.white.withValues(alpha: 0.80),
          );
        }
        for (var i = 0; i < 4; i++) {
          _pine(canvas, w * (0.10 + i * 0.24), horizon + span * 0.13, env, 1.0);
        }
      case Scenery.dunes:
        for (var i = 0; i < 3; i++) {
          final x = w * (0.20 + i * 0.28);
          _cactus(canvas, x, horizon + span * 0.14, env, 1.0);
        }
        canvas.drawOval(
          Rect.fromCenter(center: Offset(w * 0.62, horizon + span * 0.06), width: w * 0.24, height: span * 0.10),
          Paint()..color = env.hillDark.withValues(alpha: 0.35),
        );
      case Scenery.reef:
        for (final g in [
          [w * 0.26, top + span * 0.30, 90.0],
          [w * 0.76, top + span * 0.62, 70.0],
        ]) {
          final rect = Rect.fromCircle(center: Offset(g[0], g[1]), radius: g[2]);
          canvas.drawCircle(
            Offset(g[0], g[1]),
            g[2],
            Paint()
              ..shader = RadialGradient(
                colors: [
                  const Color(0xFF67E8F9).withValues(alpha: 0.28),
                  const Color(0xFF67E8F9).withValues(alpha: 0.0),
                ],
              ).createShader(rect),
          );
        }
        for (var i = 0; i < 18; i++) {
          final x = w * ((i * 0.191) % 1.0);
          final y = top + span * ((i * 0.271) % 0.9);
          canvas.drawCircle(
            Offset(x, y),
            1.2 + (i % 3) * 1.2,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = Colors.white.withValues(alpha: 0.38),
          );
        }
        for (var i = 0; i < 3; i++) {
          _coral(canvas, w * (0.18 + i * 0.30), horizon + span * 0.10, env, 1.0);
        }
      case Scenery.marsh:
        canvas.drawRect(
          Rect.fromLTRB(0, horizon, w, horizon + span * 0.10),
          Paint()..color = env.hillDark.withValues(alpha: 0.45),
        );
        canvas.drawCircle(
          Offset(w * 0.24, horizon - span * 0.26),
          span * 0.10,
          Paint()..color = Colors.white.withValues(alpha: 0.55),
        );
        for (var i = 0; i < 14; i++) {
          final x = w * (0.04 + i * 0.068);
          final hgt = span * (0.10 + (i % 3) * 0.04);
          canvas.drawLine(
            Offset(x, horizon + span * 0.14),
            Offset(x + (i.isEven ? 3 : -3), horizon + span * 0.14 - hgt),
            Paint()
              ..color = env.accentDark.withValues(alpha: 0.65)
              ..strokeWidth = 2,
          );
        }
        for (var i = 0; i < 7; i++) {
          canvas.drawCircle(
            Offset(w * (0.10 + (i * 0.137) % 0.85), horizon - span * (0.06 + (i % 4) * 0.08)),
            1.8,
            Paint()..color = env.accent.withValues(alpha: 0.85),
          );
        }
      case Scenery.town:
        for (var i = 0; i < 7; i++) {
          final bw = w * 0.11;
          final bh = span * (0.14 + (i % 3) * 0.07);
          final x = w * (0.02 + i * 0.145);
          canvas.drawRect(
            Rect.fromLTWH(x, horizon + span * 0.16 - bh, bw, bh),
            Paint()..color = env.hillDark.withValues(alpha: 0.85),
          );
          for (var r = 0; r < 2; r++) {
            for (var k = 0; k < 2; k++) {
              canvas.drawRect(
                Rect.fromLTWH(
                  x + bw * (0.18 + k * 0.42),
                  horizon + span * 0.16 - bh + span * (0.03 + r * 0.05),
                  bw * 0.22,
                  span * 0.022,
                ),
                Paint()..color = env.accent.withValues(alpha: 0.85),
              );
            }
          }
        }
      case Scenery.cinder:
        canvas.drawPath(
          Path()
            ..moveTo(w * 0.18, horizon + span * 0.20)
            ..lineTo(w * 0.50, horizon - span * 0.30)
            ..lineTo(w * 0.82, horizon + span * 0.20)
            ..close(),
          Paint()..color = env.hillDark.withValues(alpha: 0.90),
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(w * 0.50, horizon - span * 0.30),
            width: w * 0.16,
            height: span * 0.05,
          ),
          Paint()..color = env.accent.withValues(alpha: 0.90),
        );
        for (var i = 0; i < 10; i++) {
          canvas.drawCircle(
            Offset(w * (0.40 + (i * 0.037) % 0.22), horizon - span * (0.34 + (i % 5) * 0.05)),
            1.6,
            Paint()..color = env.accent.withValues(alpha: 0.70),
          );
        }
      case Scenery.aurora:
        for (var i = 0; i < 3; i++) {
          final y0 = horizon - span * (0.34 + i * 0.09);
          canvas.drawPath(
            Path()
              ..moveTo(-w * 0.05, y0)
              ..quadraticBezierTo(w * 0.45, y0 - span * 0.14, w * 1.05, y0 + span * 0.05),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = span * 0.035
              ..strokeCap = StrokeCap.round
              ..color = env.accent.withValues(alpha: 0.45 - i * 0.10),
          );
        }
      case Scenery.falls:
        for (var i = 0; i < 2; i++) {
          final x = w * (i == 0 ? 0.20 : 0.62);
          canvas.drawRect(
            Rect.fromLTWH(x, horizon - span * 0.42, w * 0.13, span * 0.56),
            Paint()..color = const Color(0xFFEAF9FF).withValues(alpha: 0.70),
          );
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(x + w * 0.065, horizon + span * 0.14),
              width: w * 0.20,
              height: span * 0.05,
            ),
            Paint()..color = Colors.white.withValues(alpha: 0.65),
          );
        }
      case Scenery.mesa:
        for (var i = 0; i < 3; i++) {
          final bw = w * (0.16 + (i % 2) * 0.08);
          final bh = span * (0.20 + (i % 3) * 0.06);
          final x = w * (0.06 + i * 0.30);
          canvas.drawRect(
            Rect.fromLTWH(x, horizon + span * 0.18 - bh, bw, bh),
            Paint()..color = env.hillDark.withValues(alpha: 0.85),
          );
        }
      case Scenery.storm:
        canvas.drawRect(
          Rect.fromLTRB(0, 0, w, horizon - span * 0.18),
          Paint()..color = env.hillDark.withValues(alpha: 0.35),
        );
        for (var i = 0; i < 26; i++) {
          final x = w * ((i * 0.137) % 1.0);
          final y = horizon - span * (0.10 + (i % 7) * 0.06);
          canvas.drawLine(
            Offset(x, y),
            Offset(x - 4, y + span * 0.07),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.30)
              ..strokeWidth = 1.2,
          );
        }
      case Scenery.cave:
        for (var i = 0; i < 9; i++) {
          final x = w * (0.04 + i * 0.11);
          final hgt = span * (0.10 + (i % 4) * 0.05);
          canvas.drawPath(
            Path()
              ..moveTo(x, 0)
              ..lineTo(x + w * 0.035, 0)
              ..lineTo(x + w * 0.017, hgt)
              ..close(),
            Paint()..color = env.hillDark.withValues(alpha: 0.75),
          );
        }
        canvas.drawCircle(
          Offset(w * 0.72, horizon - span * 0.22),
          span * 0.10,
          Paint()..color = env.accent.withValues(alpha: 0.28),
        );
      case Scenery.clouds:
        for (var i = 0; i < 6; i++) {
          final cx = w * ((i * 0.19) % 1.0);
          final cy = horizon - span * (0.10 + (i % 3) * 0.10);
          for (var k = 0; k < 3; k++) {
            canvas.drawCircle(
              Offset(cx + k * w * 0.05, cy + (k.isEven ? 0 : span * 0.02)),
              span * 0.06,
              Paint()..color = Colors.white.withValues(alpha: 0.55),
            );
          }
        }
      case Scenery.star:
        for (var i = 0; i < 40; i++) {
          final x = w * ((i * 0.217) % 1.0);
          final y = span * ((i * 0.313) % 0.7);
          canvas.drawCircle(
            Offset(x, y),
            i % 5 == 0 ? 1.8 : 1.1,
            Paint()..color = Colors.white.withValues(alpha: 0.75),
          );
        }
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(
            Offset(w * 0.5, horizon - span * 0.16),
            span * (0.10 + i * 0.07),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = env.accent.withValues(alpha: 0.35 - i * 0.08),
          );
        }
    }
  }

  void _tree(Canvas canvas, double x, double baseY, Environment env, double s) {
    canvas.drawRect(
      Rect.fromLTWH(x - 3 * s, baseY - 26 * s, 6 * s, 26 * s),
      Paint()..color = env.accentDark.withValues(alpha: 0.55),
    );
    canvas.drawCircle(Offset(x, baseY - 34 * s), 16 * s, Paint()..color = env.accent.withValues(alpha: 0.75));
    canvas.drawCircle(Offset(x - 12 * s, baseY - 26 * s), 11 * s, Paint()..color = env.accent.withValues(alpha: 0.65));
    canvas.drawCircle(Offset(x + 12 * s, baseY - 27 * s), 10 * s, Paint()..color = env.accent.withValues(alpha: 0.65));
  }

  void _palm(Canvas canvas, double x, double baseY, Environment env, double s) {
    final trunk = Path()
      ..moveTo(x, baseY)
      ..quadraticBezierTo(x + 8 * s, baseY - 20 * s, x + 4 * s, baseY - 38 * s);
    canvas.drawPath(
      trunk,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * s
        ..strokeCap = StrokeCap.round
        ..color = env.accentDark.withValues(alpha: 0.75),
    );
    final top = Offset(x + 4 * s, baseY - 38 * s);
    for (var f = 0; f < 4; f++) {
      final a = -math.pi / 2 + (f - 1.5) * 0.62;
      canvas.drawOval(
        Rect.fromCenter(
          center: top + Offset(math.cos(a) * 15 * s, math.sin(a) * 15 * s),
          width: 30 * s,
          height: 9 * s,
        ),
        Paint()..color = env.accent.withValues(alpha: 0.8),
      );
    }
  }

  void _pine(Canvas canvas, double x, double baseY, Environment env, double s) {
    final paint = Paint()..color = env.accent.withValues(alpha: 0.85);
    for (var t = 0; t < 3; t++) {
      final ty = baseY - 14 * s * t;
      final tw = 15 * s * (1 - t * 0.22);
      canvas.drawPath(
        Path()
          ..moveTo(x - tw, ty)
          ..lineTo(x, ty - 26 * s)
          ..lineTo(x + tw, ty)
          ..close(),
        paint,
      );
    }
  }

  void _cactus(Canvas canvas, double x, double baseY, Environment env, double s) {
    final paint = Paint()..color = env.accent.withValues(alpha: 0.85);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x - 5 * s, baseY - 34 * s, 10 * s, 34 * s), Radius.circular(5 * s)),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x - 18 * s, baseY - 26 * s, 10 * s, 14 * s), Radius.circular(5 * s)),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x + 8 * s, baseY - 21 * s, 10 * s, 12 * s), Radius.circular(5 * s)),
      paint,
    );
  }

  void _coral(Canvas canvas, double x, double baseY, Environment env, double s) {
    final stem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * s
      ..strokeCap = StrokeCap.round
      ..color = env.accent.withValues(alpha: 0.85);
    for (var a = 0; a < 3; a++) {
      final lean = (a - 1) * 0.5;
      canvas.drawPath(
        Path()
          ..moveTo(x, baseY)
          ..quadraticBezierTo(x + lean * 8 * s, baseY - 16 * s, x + lean * 14 * s, baseY - 28 * s),
        stem,
      );
    }
    for (var a = 0; a < 3; a++) {
      canvas.drawCircle(
        Offset(x + (a - 1) * 14 * s, baseY - 28 * s),
        4 * s,
        Paint()..color = const Color(0xFFF9A8D4).withValues(alpha: 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_PlaceBackdrop old) => old.index != index;
}

/// A level node: a scene disc in its world's colours, a small glyph for what
/// the level is, the level number on a badge, dimmed and padlocked when the
/// level has not been reached yet.
class _NodeArt extends CustomPainter {
  _NodeArt({required this.level, required this.unlocked, required this.current});

  final int level;
  final bool unlocked;
  final bool current;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    final env = environmentIndexFor(level);
    final world = env % 3;
    final theme = kEnvironments[env];

    canvas.drawCircle(c + const Offset(0, 3), r, Paint()..color = Colors.black.withValues(alpha: 0.20));

    var light = Color.lerp(theme.pipeLight, Colors.white, 0.30)!;
    var dark = theme.pipeDark;
    if (!unlocked) {
      light = Color.lerp(light, const Color(0xFF8FA6BB), 0.70)!;
      dark = Color.lerp(dark, const Color(0xFF5C748A), 0.70)!;
    }
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, dark],
        ).createShader(rect),
    );
    canvas.drawCircle(c, r * 0.74, Paint()..color = Colors.white.withValues(alpha: unlocked ? 0.13 : 0.07));

    _glyph(canvas, c, r, world, unlocked ? 0.94 : 0.62);

    if (current) {
      canvas.drawCircle(
        c,
        r + 5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = kYellow.withValues(alpha: 0.55),
      );
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = current ? 3.4 : 2.4
        ..color = current ? kYellow : Colors.white.withValues(alpha: unlocked ? 0.95 : 0.60),
    );

    // The badge: level number when he can play it, a padlock when he cannot.
    final badge = c + Offset(r * 0.66, r * 0.66);
    const badgeR = 10.0;
    canvas.drawCircle(badge, badgeR, Paint()..color = Colors.black.withValues(alpha: 0.18));
    canvas.drawCircle(
      badge,
      badgeR,
      Paint()..color = unlocked ? Colors.white : const Color(0xFF1E293B),
    );
    canvas.drawCircle(
      badge,
      badgeR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = current ? kYellow : Colors.white.withValues(alpha: 0.85),
    );
    if (unlocked) {
      final tp = TextPainter(
        text: TextSpan(
          text: '$level',
          style: TextStyle(
            fontFamily: 'Fredoka',
            fontSize: level >= 10 ? 9.5 : 10.5,
            height: 1.0,
            color: const Color(0xFF0C4A6E),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, badge - Offset(tp.width / 2, tp.height / 2));
    } else {
      final lock = Paint()..color = Colors.white.withValues(alpha: 0.92);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: badge + const Offset(0, 1.5), width: 8, height: 6),
          const Radius.circular(1.4),
        ),
        lock,
      );
      canvas.drawArc(
        Rect.fromCenter(center: badge + const Offset(0, -2.4), width: 6.4, height: 7),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: 0.92),
      );
    }
  }

  /// One small glyph per node, chosen from its world's set and varied by level
  /// so a meadow node never reads the same as a canyon node.
  /// One icon per level. Twelve pictures, cycling with the level number, so
  /// every node on the road carries its own mark and a player reads the map by
  /// its icons instead of by the numbers.
  void _glyph(Canvas canvas, Offset c, double r, int world, double alpha) {
    final fill = Paint()..color = Colors.white.withValues(alpha: alpha);
    final stroke = Paint()
      ..color = Colors.white.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final s = r * 0.62;

    switch (level % 12) {
      case 0: // the egg itself
        final p = Path()
          ..moveTo(c.dx, c.dy - s)
          ..cubicTo(c.dx + s * 0.95, c.dy - s * 0.1, c.dx + s * 0.72, c.dy + s * 0.95, c.dx, c.dy + s * 0.95)
          ..cubicTo(c.dx - s * 0.72, c.dy + s * 0.95, c.dx - s * 0.95, c.dy - s * 0.1, c.dx, c.dy - s)
          ..close();
        canvas.drawPath(p, fill);
        break;
      case 1: // a star
        final p = Path();
        for (var i = 0; i < 10; i++) {
          final a = -math.pi / 2 + i * math.pi / 5;
          final rr = i.isEven ? s : s * 0.45;
          final pt = c + Offset(math.cos(a), math.sin(a)) * rr;
          i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
        }
        p.close();
        canvas.drawPath(p, fill);
        break;
      case 2: // a leaf
        final p = Path()
          ..moveTo(c.dx - s * 0.8, c.dy + s * 0.8)
          ..quadraticBezierTo(c.dx - s * 0.2, c.dy - s * 1.1, c.dx + s * 0.9, c.dy - s * 0.7)
          ..quadraticBezierTo(c.dx + s * 0.3, c.dy + s * 0.9, c.dx - s * 0.8, c.dy + s * 0.8)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawLine(c + Offset(-s * 0.55, s * 0.6), c + Offset(s * 0.5, -s * 0.4), stroke);
        break;
      case 3: // a drop
        final p = Path()
          ..moveTo(c.dx, c.dy - s)
          ..quadraticBezierTo(c.dx + s, c.dy + s * 0.15, c.dx, c.dy + s * 0.95)
          ..quadraticBezierTo(c.dx - s, c.dy + s * 0.15, c.dx, c.dy - s)
          ..close();
        canvas.drawPath(p, fill);
        break;
      case 4: // a bolt
        canvas.drawPath(
          Path()
            ..moveTo(c.dx + s * 0.25, c.dy - s)
            ..lineTo(c.dx - s * 0.55, c.dy + s * 0.15)
            ..lineTo(c.dx - s * 0.02, c.dy + s * 0.15)
            ..lineTo(c.dx - s * 0.3, c.dy + s)
            ..lineTo(c.dx + s * 0.6, c.dy - s * 0.2)
            ..lineTo(c.dx + s * 0.05, c.dy - s * 0.2)
            ..close(),
          fill,
        );
        break;
      case 5: // a snowflake
        for (var i = 0; i < 3; i++) {
          final a = i * math.pi / 3;
          final d = Offset(math.cos(a), math.sin(a)) * s;
          canvas.drawLine(c - d, c + d, stroke);
        }
        canvas.drawCircle(c, s * 0.18, fill);
        break;
      case 6: // a cactus, arms joined to the trunk
        final arm = Paint()..color = Colors.white.withValues(alpha: alpha);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: c, width: s * 0.44, height: s * 1.8), Radius.circular(s * 0.22)),
          arm,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: c + Offset(-s * 0.46, s * 0.34), width: s * 0.6, height: s * 0.26),
              Radius.circular(s * 0.13)),
          arm,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: c + Offset(-s * 0.7, s * 0.12), width: s * 0.26, height: s * 0.7),
              Radius.circular(s * 0.13)),
          arm,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: c + Offset(s * 0.46, -s * 0.3), width: s * 0.6, height: s * 0.26),
              Radius.circular(s * 0.13)),
          arm,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: c + Offset(s * 0.7, -s * 0.05), width: s * 0.26, height: s * 0.56),
              Radius.circular(s * 0.13)),
          arm,
        );
        break;
      case 7: // a shell, fanned from its hinge
        final hinge = c + Offset(0, s * 0.72);
        final dome = Path()
          ..moveTo(hinge.dx - s * 0.95, hinge.dy)
          ..quadraticBezierTo(c.dx - s * 0.95, c.dy - s * 1.05, hinge.dx, hinge.dy - s * 1.5)
          ..quadraticBezierTo(c.dx + s * 0.95, c.dy - s * 1.05, hinge.dx + s * 0.95, hinge.dy)
          ..close();
        canvas.drawPath(dome, fill);
        final rib = Paint()
          ..color = Colors.black.withValues(alpha: alpha * 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4;
        for (var i = -2; i <= 2; i++) {
          final a = -math.pi / 2 + i * 0.36;
          canvas.drawLine(
            hinge,
            hinge + Offset(math.cos(a), math.sin(a)) * s * 1.15,
            rib,
          );
        }
        break;
      case 8: // a crescent moon
        final outer = Path()..addOval(Rect.fromCircle(center: c, radius: s * 0.92));
        final inner = Path()..addOval(Rect.fromCircle(center: c + Offset(s * 0.55, -s * 0.3), radius: s * 0.8));
        canvas.drawPath(Path.combine(PathOperation.difference, outer, inner), fill);
        break;
      case 9: // a cloud
        canvas.drawCircle(c + Offset(-s * 0.42, s * 0.18), s * 0.38, fill);
        canvas.drawCircle(c + Offset(s * 0.06, s * 0.02), s * 0.48, fill);
        canvas.drawCircle(c + Offset(s * 0.5, s * 0.2), s * 0.32, fill);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(0, s * 0.4), width: s * 1.5, height: s * 0.38),
              Radius.circular(s * 0.19)),
          fill,
        );
        break;
      case 10: // the obstacle itself: two pipes and the gap between them
        // Two barrels with a lip at the mouth and a wide gap between them.
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(c.dx - s * 0.26, c.dy - s * 1.3, s * 0.52, s * 0.82),
              Radius.circular(s * 0.08)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(c.dx - s * 0.34, c.dy - s * 0.52, s * 0.68, s * 0.16),
              Radius.circular(s * 0.06)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(c.dx - s * 0.26, c.dy + s * 0.48, s * 0.52, s * 0.82),
              Radius.circular(s * 0.08)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(c.dx - s * 0.34, c.dy + s * 0.36, s * 0.68, s * 0.16),
              Radius.circular(s * 0.06)),
          fill,
        );
        break;
      default: // a hill with the sun behind it
        canvas.drawCircle(c + Offset(s * 0.45, -s * 0.55), s * 0.28, fill);
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - s, c.dy + s * 0.62)
            ..quadraticBezierTo(c.dx - s * 0.1, c.dy - s * 0.95, c.dx + s, c.dy + s * 0.62)
            ..close(),
          fill,
        );
    }
  }

  @override
  bool shouldRepaint(_NodeArt old) =>
      old.level != level || old.unlocked != unlocked || old.current != current;
}

/// A small bird for the tour map: stands and breathes, then walks with a step
/// cycle and a wing beat while it travels the road.
class _MapBirdPainter extends CustomPainter {
  _MapBirdPainter({
    required this.color,
    required this.beat,
    required this.walking,
    required this.facing,
  });

  final Color color;
  final double beat;
  final bool walking;
  final int facing;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width * 0.26;
    final c = Offset(size.width / 2, size.height * 0.44);
    final dark = Color.lerp(color, Colors.black, 0.35)!;
    final light = Color.lerp(color, Colors.white, 0.55)!;

    canvas.save();
    if (facing < 0) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }

    final step = walking ? math.sin(beat * math.pi * 6) : 0.0;
    final bob = walking ? (math.sin(beat * math.pi * 6).abs() * r * 0.10) : math.sin(beat * math.pi * 2) * r * 0.04;

    // Legs.
    final leg = Paint()
      ..color = const Color(0xFFB45309)
      ..strokeWidth = math.max(1.4, r * 0.16)
      ..strokeCap = StrokeCap.round;
    for (final side in [-1.0, 1.0]) {
      final swing = step * side * r * 0.34;
      canvas.drawLine(
        Offset(c.dx + side * r * 0.16, c.dy + r * 0.52 - bob),
        Offset(c.dx + side * r * 0.16 + swing, c.dy + r * 1.02),
        leg,
      );
    }

    // Tail.
    final tail = Path()
      ..moveTo(c.dx - r * 0.72, c.dy - r * 0.10 - bob)
      ..lineTo(c.dx - r * 1.32, c.dy - r * 0.42 - bob)
      ..lineTo(c.dx - r * 1.24, c.dy + r * 0.12 - bob)
      ..close();
    canvas.drawPath(tail, Paint()..color = dark);

    // Body.
    final body = Rect.fromCenter(center: Offset(c.dx, c.dy - bob), width: r * 1.9, height: r * 1.6);
    canvas.drawOval(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.6, -1),
          end: const Alignment(0.6, 1),
          colors: [light, color, dark],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(body),
    );

    // Wing, beating while it walks.
    final flap = walking ? 0.35 + 0.45 * math.sin(beat * math.pi * 6).abs() : 0.30 + 0.18 * math.sin(beat * math.pi * 2);
    canvas.save();
    canvas.translate(c.dx - r * 0.06, c.dy - r * 0.10 - bob);
    canvas.rotate(-flap);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-r * 0.34, 0), width: r * 1.05, height: r * 0.60),
      Paint()..color = Color.lerp(color, Colors.white, 0.35)!,
    );
    canvas.restore();

    // Head, beak, eye.
    final head = Offset(c.dx + r * 0.66, c.dy - r * 0.62 - bob);
    canvas.drawCircle(head, r * 0.52, Paint()..color = color);
    canvas.drawCircle(head, r * 0.52, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, r * 0.08)
      ..color = Colors.black.withValues(alpha: 0.18));
    final beak = Path()
      ..moveTo(head.dx + r * 0.34, head.dy - r * 0.06)
      ..lineTo(head.dx + r * 0.86, head.dy + r * 0.08)
      ..lineTo(head.dx + r * 0.32, head.dy + r * 0.22)
      ..close();
    canvas.drawPath(beak, Paint()..color = const Color(0xFFF59E0B));
    canvas.drawCircle(Offset(head.dx + r * 0.20, head.dy - r * 0.16), r * 0.15, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(head.dx + r * 0.23, head.dy - r * 0.15), r * 0.08, Paint()..color = const Color(0xFF111827));

    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapBirdPainter old) =>
      old.beat != beat || old.walking != walking || old.facing != facing || old.color != color;
}

/// Design review only: the season bridge on its own, frozen at [progress], so
/// both readings of it (scrolled past complete, and built while he walks) can
/// be photographed side by side before anything is deployed.
class SeasonBridgePreview extends StatelessWidget {
  const SeasonBridgePreview({
    super.key,
    required this.from,
    required this.to,
    this.progress = 1,
  });

  final Environment from;
  final Environment to;
  final double progress;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: _bridgeHeight,
        width: double.infinity,
        child: _Bridge(
          from: from,
          to: to,
          index: 1,
          crossed: true,
          progressOverride: progress,
        ),
      );
}

/// Design review only: one row of level icons, so the marks can be looked at
/// on their own before the whole road is judged.
class LevelIconPreview extends StatelessWidget {
  const LevelIconPreview({super.key, this.first = 1, this.count = 12});

  final int first;
  final int count;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (var i = 0; i < count; i++)
            SizedBox(
              width: 74,
              height: 74,
              child: CustomPaint(
                painter: _NodeArt(level: first + i, unlocked: true, current: false),
              ),
            ),
        ],
      );
}

/// Height of the whole tour as one sheet: every place stacked with a bridge
/// between each pair. Same sum the map itself lays out.
double tourSheetHeight() {
  var y = 0.0;
  for (var k = 0; k < kChapters.length; k++) {
    y += _chapterHeight(k);
    if (k < kChapters.length - 1) y += _bridgeHeight;
  }
  return y;
}

/// The whole tour in one frame, for looking at the map end to end: every place
/// with its road and its nodes, every bridge complete, no header and no rail.
/// The game never shows this; it is the map without the things you scroll.
class TourSheet extends StatelessWidget {
  const TourSheet({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    // The last place sits at the top and the first at the bottom, the way the
    // map climbs.
    final order = List<int>.generate(kChapters.length, (k) => kChapters.length - 1 - k);
    return ColoredBox(
      color: const Color(0xFF100B2E),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var k = 0; k < order.length; k++) ...[
            if (k > 0)
              SizedBox(
                height: _bridgeHeight,
                width: double.infinity,
                child: _Bridge(
                  from: kEnvironments[kChapters[order[k - 1]].env],
                  to: kEnvironments[kChapters[order[k]].env],
                  index: order[k],
                  crossed: true,
                  progressOverride: 1,
                ),
              ),
            SizedBox(
              height: _chapterHeight(order[k]),
              child: _ChapterPage(
                key: ValueKey<int>(order[k]),
                state: state,
                chapter: order[k],
                showBird: false,
                onOpen: (_) {},
              ),
            ),
          ],
        ],
      ),
    );
  }
}
