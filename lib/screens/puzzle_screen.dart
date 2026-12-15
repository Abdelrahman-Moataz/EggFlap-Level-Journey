import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';

/// The block puzzle: a shape falls from the top of an eight-by-eight board.
///
/// Slide it left and right and turn it while it falls, and it locks where it
/// lands. A full row clears and everything above drops down a row. The run ends
/// when a new shape has no room to land.
class PuzzleScreen extends StatefulWidget {
  const PuzzleScreen({super.key, required this.state, this.level = 1});

  final AppState state;

  /// Which round of the puzzle this is: the line target climbs with it.
  final int level;

  /// Lines he has to clear to win this round. 4 at level 1, +1 a level.
  static int targetFor(int level) {
    if (level <= 10) return 3 + level; // 4 lines at level 1 up to 13 at level 10
    return 13 + (level - 10) ~/ 2; // then one more every second level, 23 at level 30
  }

  @override
  State<PuzzleScreen> createState() => _PuzzleScreenState();
}

class _PuzzleScreenState extends State<PuzzleScreen> {
  /// A taller, wider board than the old eight by eight: more squares, so the
  /// shapes read as smaller against it.
  static const int cols = 10;
  static const int rows = 16;

  final math.Random _rand = math.Random();
  final List<List<int>> _board = List.generate(rows, (_) => List.filled(cols, 0));

  _Piece? _piece;
  _Piece? _next;
  int _row = 0;
  int _col = 0;

  Timer? _tick;
  double _fall = 0;
  int _lines = 0;
  bool _over = false;
  bool _won = false;
  bool _saved = false;
  int _earned = 0;
  Timer? _autoOut;

  late final int _target = kTestQuickWin ? 1 : PuzzleScreen.targetFor(widget.level);

  static const List<List<List<int>>> _shapes = [
    [[1, 1, 1, 1]],
    [[1, 1], [1, 1]],
    [[1, 1, 1], [0, 1, 0]],
    [[0, 1, 1], [1, 1, 0]],
    [[1, 1, 0], [0, 1, 1]],
    [[1, 0, 0], [1, 1, 1]],
    [[0, 0, 1], [1, 1, 1]],
    [[1], [1], [1, 1]],
    [[0, 1], [0, 1], [1, 1]],
  ];

  static const List<Color> _palette = [
    Color(0xFF38BDF8),
    Color(0xFFFBBF24),
    Color(0xFF34D399),
    Color(0xFFF472B6),
    Color(0xFFA78BFA),
  ];

  @override
  void initState() {
    super.initState();
    if (kTestQuickWin) {
      // One drop from a clear: every bottom cell but the middle one is filled.
      for (var c = 0; c < cols; c++) {
        if (c == cols ~/ 2) continue;
        _board[rows - 1][c] = _palette[c % _palette.length].value;
      }
    }
    _spawn();
    _tick = Timer.periodic(const Duration(milliseconds: 16), (_) => _step(0.016));
  }

  @override
  void dispose() {
    _autoOut?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  /// Seconds a shape takes to fall one row. It speeds up as lines clear.
  double get _interval => math.max(0.24, 0.62 - _lines * 0.03);

  void _step(double dt) {
    if (_over || _piece == null) return;
    _fall += dt;
    if (_fall < _interval) return;
    _fall = 0;
    setState(() {
      final p = _piece!;
      if (_fits(p, _row + 1, _col)) {
        _row++;
      } else {
        _lock();
      }
    });
  }

  _Piece _newPiece() => _Piece(
      _shapes[_rand.nextInt(_shapes.length)], _palette[_rand.nextInt(_palette.length)]);

  void _spawn() {
    final p = kTestQuickWin ? _Piece([[1]], const Color(0xFF38BDF8)) : (_next ?? _newPiece());
    _next = _newPiece();
    final col = ((cols - p.cols) / 2).floor();
    _piece = p;
    // The shape starts above the board and falls in, so it never appears
    // already sitting inside the grid.
    _row = -p.rows;
    _col = col;
    _fall = 0;
    if (!_fits(p, _row, col)) {
      if (_fits(p, 0, col)) {
        _row = 0;
      } else {
        _finish();
      }
    }
  }

  bool _fits(_Piece p, int r, int c) {
    if (c < 0 || c + p.cols > cols || r + p.rows > rows) return false;
    for (var y = 0; y < p.rows; y++) {
      final rr = r + y;
      if (rr < 0) continue; // still above the board
      for (var x = 0; x < p.cols; x++) {
        if (p.cells[y][x] == 1 && _board[rr][c + x] != 0) return false;
      }
    }
    return true;
  }

  void _move(int dc) {
    if (_over || _piece == null) return;
    if (_fits(_piece!, _row, _col + dc)) setState(() => _col += dc);
  }

  void _rotate() {
    if (_over || _piece == null) return;
    final turned = _piece!.turned();
    for (final dc in const [0, -1, 1, -2, 2]) {
      if (_fits(turned, _row, _col + dc)) {
        setState(() {
          _piece = turned;
          _col += dc;
        });
        Sfx.instance.playCycle('click');
        return;
      }
    }
  }

  void _drop() {
    if (_over || _piece == null) return;
    setState(() {
      if (_fits(_piece!, _row + 1, _col)) {
        _row++;
        _fall = 0;
      } else {
        _lock();
      }
    });
  }

  void _lock() {
    final p = _piece!;
    var spilled = false;
    for (var y = 0; y < p.rows; y++) {
      final rr = _row + y;
      if (rr < 0) {
        if (p.cells[y].contains(1)) spilled = true;
        continue;
      }
      for (var x = 0; x < p.cols; x++) {
        if (p.cells[y][x] == 1) _board[rr][_col + x] = p.color.value;
      }
    }
    _piece = null;
    Sfx.instance.playCycle('click');
    _clearRows();
    if (_over) return;
    if (spilled) {
      _finish();
      return;
    }
    _spawn();
  }

  void _clearRows() {
    var cleared = 0;
    for (var r = rows - 1; r >= 0; r--) {
      if (_board[r].every((v) => v != 0)) {
        _board.removeAt(r);
        _board.insert(0, List.filled(cols, 0));
        cleared++;
        r++;
      }
    }
    if (cleared == 0) return;
    _lines += cleared;
    Sfx.instance.playCycle('point');
    if (_lines >= _target) {
      _won = true;
      _finish();
    }
  }

  int get _landingRow {
    final p = _piece;
    if (p == null) return _row;
    var r = _row;
    while (_fits(p, r + 1, _col)) {
      r++;
    }
    return r;
  }

  void _finish() {
    if (_over) return;
    _over = true;
    if (_saved) return;
    _saved = true;
    _earned = math.min(40, _lines + (_lines >= 10 ? 15 : 0));
    Sfx.instance.playCycle('lose');
    if (_earned > 0) {
      widget.state.save.eggs += _earned;
      widget.state.save.save().then((_) => widget.state.refresh());
    }
    // Collect is the way out, but a finished round never leaves him sitting on
    // the card: after a few seconds it takes him back to the Games Room itself.
    _autoOut = Timer(const Duration(seconds: 4), () {
      if (mounted) Navigator.of(context).pop(_won);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  ),
                  const Text('Block Puzzle',
                      style: TextStyle(fontFamily: 'Fredoka', fontSize: 20, color: Colors.white)),
                  const Spacer(),
                  Text('$_lines / $_target lines', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final cell = math.min(box.maxWidth / cols, box.maxHeight / rows);
                  return Center(
                    child: SizedBox(
                      width: cell * cols,
                      height: cell * rows,
                      child: CustomPaint(
                        painter: _BoardPainter(
                          board: _board,
                          cell: cell,
                          piece: _over ? null : _piece,
                          row: _row,
                          col: _col,
                          ghostRow: _landingRow,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _NextPiece(piece: _next),
                  const SizedBox(width: 8),
                  _Key(icon: Icons.arrow_left_rounded, onTap: () => _move(-1), size: 62),
                  const SizedBox(width: 6),
                  _Key(icon: Icons.rotate_right_rounded, onTap: _rotate, size: 62),
                  const SizedBox(width: 6),
                  _Key(icon: Icons.arrow_right_rounded, onTap: () => _move(1), size: 62),
                  const SizedBox(width: 6),
                  _Key(icon: Icons.arrow_downward_rounded, onTap: _drop, size: 62),
                ],
              ),
              const SizedBox(height: 10),
              _over
                  ? Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_won ? Icons.celebration_rounded : Icons.grid_off_rounded,
                          size: 30, color: _won ? const Color(0xFFF59E0B) : const Color(0xFF1F2937)),
                      const SizedBox(height: 6),
                      Text(_won ? 'Level ${widget.level} cleared' : 'No room left',
                          style: const TextStyle(
                              fontFamily: 'Fredoka', fontSize: 20, color: Color(0xFF1F2937))),
                      const SizedBox(height: 4),
                      Text('+$_earned eggs',
                          style: const TextStyle(
                              fontFamily: 'Fredoka',
                              fontSize: 26,
                              color: Color(0xFFF59E0B))),
                      Text('$_lines of $_target lines',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF0EA5E9)),
                          onPressed: () => Navigator.of(context).pop(_won),
                          child: Text(_won ? 'Collect the round' : 'Back to the nest'),
                        ),
                      ),
                    ],
                  ),
                )
                  : Text('Slide and turn the shape while it falls',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The shape after this one, so the next drop can be planned.
class _NextPiece extends StatelessWidget {
  const _NextPiece({required this.piece});
  final _Piece? piece;

  @override
  Widget build(BuildContext context) {
    final p = piece;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('NEXT',
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1)),
        const SizedBox(height: 4),
        Container(
          width: 74,
          height: 56,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: p == null
              ? const SizedBox()
              : FittedBox(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final row in p.cells)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final cell in row)
                              Container(
                                width: 11,
                                height: 11,
                                margin: const EdgeInsets.all(0.5),
                                decoration: BoxDecoration(
                                  color: cell == 1
                                      ? p.color
                                      : Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _Piece {
  _Piece(this.cells, this.color);

  final List<List<int>> cells;
  final Color color;

  int get rows => cells.length;
  int get cols => cells.first.length;

  /// Turned a quarter clockwise.
  _Piece turned() {
    final out = List.generate(cols, (y) => List.filled(rows, 0));
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        out[x][rows - 1 - y] = cells[y][x];
      }
    }
    return _Piece(out, color);
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.icon, required this.onTap, this.size = 64});

  final IconData icon;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.46),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.board,
    required this.cell,
    required this.piece,
    required this.row,
    required this.col,
    required this.ghostRow,
  });

  final List<List<int>> board;
  final double cell;
  final _Piece? piece;
  final int row;
  final int col;
  final int ghostRow;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (var r = 0; r < board.length; r++) {
      for (var c = 0; c < board[r].length; c++) {
        final rect = Rect.fromLTWH(c * cell, r * cell, cell, cell).deflate(2);
        paint.color = board[r][c] == 0 ? const Color(0xFF1E293B) : Color(board[r][c]);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)), paint);
      }
    }
    final p = piece;
    if (p == null) return;

    // Where the shape will land, drawn faintly under it.
    if (ghostRow != row) {
      paint.color = p.color.withValues(alpha: 0.20);
      for (var y = 0; y < p.rows; y++) {
        for (var x = 0; x < p.cols; x++) {
          if (p.cells[y][x] != 1 || ghostRow + y < 0) continue;
          final rect = Rect.fromLTWH((col + x) * cell, (ghostRow + y) * cell, cell, cell).deflate(3);
          canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)), paint);
        }
      }
    }

    paint.color = p.color;
    for (var y = 0; y < p.rows; y++) {
      for (var x = 0; x < p.cols; x++) {
        if (p.cells[y][x] != 1 || row + y < 0) continue;
        final rect = Rect.fromLTWH((col + x) * cell, (row + y) * cell, cell, cell).deflate(2);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}
