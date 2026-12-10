import 'dart:typed_data';
import 'dart:ui';

/// Per-frame tally of what the level actually asks the canvas to do. A frame
/// that draws four hundred small paths and a frame that draws twelve big ones
/// look identical in a millisecond stopwatch but not in the rasteriser, so
/// this counts them instead of timing them.
class DrawStats {
  static int ops = 0; // draw calls, not state changes
  static int paths = 0;
  static int pics = 0; // drawPicture: one op here, unknown ops inside
  static int images = 0;
  static int layers = 0; // saveLayer: forces an offscreen surface
  static int blur = 0; // draws whose paint carries a MaskFilter
  static int shader = 0; // draws whose paint carries a shader

  static void reset() {
    ops = 0;
    paths = 0;
    pics = 0;
    images = 0;
    layers = 0;
    blur = 0;
    shader = 0;
  }

  static String get label =>
      'ops $ops  path $paths  pic $pics  img $images\nlayer $layers  blur $blur  shader $shader';

  static void _count(Paint? paint) {
    ops++;
    if (paint == null) return;
    if (paint.maskFilter != null) blur++;
    if (paint.shader != null) shader++;
  }
}

/// A Canvas that forwards every call to the real one and tallies the draws on
/// the way through. Only used when ?opt2=1, so normal play pays nothing.
class CountingCanvas implements Canvas {
  CountingCanvas(this.inner);

  final Canvas inner;

  @override
  void save() => inner.save();
  @override
  void saveLayer(Rect? bounds, Paint paint) {
    DrawStats.layers++;
    inner.saveLayer(bounds, paint);
  }

  @override
  void restore() => inner.restore();
  @override
  void restoreToCount(int count) => inner.restoreToCount(count);
  @override
  void translate(double dx, double dy) => inner.translate(dx, dy);
  @override
  void scale(double sx, [double? sy]) => inner.scale(sx, sy);
  @override
  void rotate(double radians) => inner.rotate(radians);
  @override
  void skew(double sx, double sy) => inner.skew(sx, sy);
  @override
  void transform(Float64List matrix4) => inner.transform(matrix4);
  @override
  void clipRect(Rect rect, {ClipOp clipOp = ClipOp.intersect, bool doAntiAlias = true}) =>
      inner.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias);
  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      inner.clipRRect(rrect, doAntiAlias: doAntiAlias);
  @override
  void clipRSuperellipse(RSuperellipse rsuperellipse, {bool doAntiAlias = true}) =>
      inner.clipRSuperellipse(rsuperellipse, doAntiAlias: doAntiAlias);
  @override
  void clipPath(Path path, {bool doAntiAlias = true}) =>
      inner.clipPath(path, doAntiAlias: doAntiAlias);
  @override
  void drawColor(Color color, BlendMode blendMode) {
    DrawStats._count(null);
    inner.drawColor(color, blendMode);
  }

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    DrawStats._count(paint);
    inner.drawLine(p1, p2, paint);
  }

  @override
  void drawPaint(Paint paint) {
    DrawStats._count(paint);
    inner.drawPaint(paint);
  }

  @override
  void drawRect(Rect rect, Paint paint) {
    DrawStats._count(paint);
    inner.drawRect(rect, paint);
  }

  @override
  void drawRRect(RRect rrect, Paint paint) {
    DrawStats._count(paint);
    inner.drawRRect(rrect, paint);
  }

  @override
  void drawRSuperellipse(RSuperellipse rsuperellipse, Paint paint) {
    DrawStats._count(paint);
    inner.drawRSuperellipse(rsuperellipse, paint);
  }

  @override
  void drawDRRect(RRect outer, RRect inner, Paint paint) {
    DrawStats._count(paint);
    this.inner.drawDRRect(outer, inner, paint);
  }

  @override
  void drawOval(Rect rect, Paint paint) {
    DrawStats._count(paint);
    inner.drawOval(rect, paint);
  }

  @override
  void drawCircle(Offset c, double radius, Paint paint) {
    DrawStats._count(paint);
    inner.drawCircle(c, radius, paint);
  }

  @override
  void drawArc(Rect rect, double startAngle, double sweepAngle, bool useCenter, Paint paint) {
    DrawStats._count(paint);
    inner.drawArc(rect, startAngle, sweepAngle, useCenter, paint);
  }

  @override
  void drawPath(Path path, Paint paint) {
    DrawStats.paths++;
    DrawStats._count(paint);
    inner.drawPath(path, paint);
  }

  @override
  void drawImage(Image image, Offset offset, Paint paint) {
    DrawStats.images++;
    DrawStats._count(paint);
    inner.drawImage(image, offset, paint);
  }

  @override
  void drawImageRect(Image image, Rect src, Rect dst, Paint paint) {
    DrawStats.images++;
    DrawStats._count(paint);
    inner.drawImageRect(image, src, dst, paint);
  }

  @override
  void drawImageNine(Image image, Rect center, Rect dst, Paint paint) {
    DrawStats.images++;
    DrawStats._count(paint);
    inner.drawImageNine(image, center, dst, paint);
  }

  @override
  void drawPicture(Picture picture) {
    DrawStats.pics++;
    DrawStats.ops++;
    inner.drawPicture(picture);
  }

  @override
  void drawParagraph(Paragraph paragraph, Offset offset) {
    DrawStats._count(null);
    inner.drawParagraph(paragraph, offset);
  }

  @override
  void drawPoints(PointMode pointMode, List<Offset> points, Paint paint) {
    DrawStats._count(paint);
    inner.drawPoints(pointMode, points, paint);
  }

  @override
  void drawRawPoints(PointMode pointMode, Float32List points, Paint paint) {
    DrawStats._count(paint);
    inner.drawRawPoints(pointMode, points, paint);
  }

  @override
  void drawVertices(Vertices vertices, BlendMode blendMode, Paint paint) {
    DrawStats._count(paint);
    inner.drawVertices(vertices, blendMode, paint);
  }

  @override
  void drawAtlas(Image atlas, List<RSTransform> transforms, List<Rect> rects, List<Color>? colors,
      BlendMode? blendMode, Rect? cullRect, Paint paint) {
    DrawStats.images++;
    DrawStats._count(paint);
    inner.drawAtlas(atlas, transforms, rects, colors, blendMode, cullRect, paint);
  }

  @override
  void drawRawAtlas(Image atlas, Float32List rstTransforms, Float32List rects, Int32List? colors,
      BlendMode? blendMode, Rect? cullRect, Paint paint) {
    DrawStats.images++;
    DrawStats._count(paint);
    inner.drawRawAtlas(atlas, rstTransforms, rects, colors, blendMode, cullRect, paint);
  }

  @override
  void drawShadow(Path path, Color color, double elevation, bool transparentOccluder) {
    DrawStats.ops++;
    inner.drawShadow(path, color, elevation, transparentOccluder);
  }

  @override
  int getSaveCount() => inner.getSaveCount();
  @override
  Float64List getTransform() => inner.getTransform();
  @override
  Rect getLocalClipBounds() => inner.getLocalClipBounds();
  @override
  Rect getDestinationClipBounds() => inner.getDestinationClipBounds();
}
