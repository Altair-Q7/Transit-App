import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../shared/app_scope.dart';
import 'live_route_map.dart';

/// A deliberately illustrated, entirely local route preview. No map SDK, tiles,
/// geolocation permission, or network requests are used by this demo.
class IllustratedRouteMap extends StatefulWidget {
  const IllustratedRouteMap({
    super.key,
    this.height = 290,
    this.tripId,
    this.routeId,
    this.showBus = false,
    this.stale = false,
    this.progress = .48,
    this.label = 'FICTIONAL ROUTE · LOCAL PREVIEW',
    this.interactive = true,
  });

  final double height;
  final String? tripId, routeId;
  final bool showBus;
  final bool stale;
  final double progress;
  final String label;
  final bool interactive;

  @override
  State<IllustratedRouteMap> createState() => _IllustratedRouteMapState();
}

class _IllustratedRouteMapState extends State<IllustratedRouteMap> {
  double _zoom = 1;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.maybeOf(context);
    if (state?.serverMode == true) {
      return LiveRouteMap(
        state: state!,
        height: widget.height,
        tripId: widget.tripId,
        routeId: widget.routeId,
        showBus: widget.showBus,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        height: widget.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              label: widget.showBus
                  ? '${widget.stale ? 'Last known' : 'Simulated'} bus position on a fictional route'
                  : 'Illustrated assigned route, with numbered stops and destination',
              child: ClipRect(
                child: Transform.scale(
                  scale: _zoom,
                  child: CustomPaint(
                    painter: _RoutePainter(
                      showBus: widget.showBus,
                      dark: AppPalette.of(context).dark,
                      stale: widget.stale,
                      progress: widget.progress,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 14,
              left: 14,
              right: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppPalette.of(context).surfaceRaised,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.label,
                  style: TextStyle(
                    color: AppPalette.of(context).text,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .8,
                  ),
                ),
              ),
            ),
            if (widget.interactive)
              Positioned(
                bottom: 14,
                right: 14,
                child: Material(
                  color: AppPalette.of(context).surfaceRaised,
                  elevation: 2,
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      IconButton(
                        tooltip: 'Zoom route preview in',
                        onPressed: _zoom < 1.7
                            ? () => setState(() => _zoom += .2)
                            : null,
                        icon: const Icon(Icons.add, size: 22),
                      ),
                      const SizedBox(width: 30, child: Divider(height: 1)),
                      IconButton(
                        tooltip: 'Zoom route preview out',
                        onPressed: _zoom > 1.05
                            ? () => setState(() => _zoom -= .2)
                            : null,
                        icon: const Icon(Icons.remove, size: 22),
                      ),
                    ],
                  ),
                ),
              ),
            const Positioned(left: 14, bottom: 15, child: _MapLegend()),
          ],
        ),
      ),
    );
  }
}

class _MapLegend extends StatelessWidget {
  const _MapLegend();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: AppPalette.of(context).surfaceRaised,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.route, size: 13, color: AppPalette.of(context).warning),
        const SizedBox(width: 4),
        Text(
          'Route illustration',
          style: TextStyle(fontSize: 9, color: AppPalette.of(context).text),
        ),
      ],
    ),
  );
}

class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.showBus,
    required this.dark,
    required this.stale,
    required this.progress,
  });
  final bool showBus;
  final bool dark;
  final bool stale;
  final double progress;
  Offset p(Size s, double x, double y) => Offset(s.width * x, s.height * y);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = (dark ? const Color(0xff19242e) : const Color(0xffeaf0e2)),
    );
    final green = Paint()
      ..color = (dark ? const Color(0xff20382d) : const Color(0xffd7e4ca));
    final greenLight = Paint()
      ..color = (dark ? const Color(0xff293e34) : const Color(0xffe0ebd3));
    final patches = [
      const Rect.fromLTWH(-.1, .05, .48, .34),
      const Rect.fromLTWH(.63, .02, .47, .32),
      const Rect.fromLTWH(.1, .66, .45, .42),
      const Rect.fromLTWH(.71, .62, .4, .45),
    ];
    for (var i = 0; i < patches.length; i++) {
      final r = patches[i];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            r.left * size.width,
            r.top * size.height,
            r.width * size.width,
            r.height * size.height,
          ),
          const Radius.circular(35),
        ),
        i.isEven ? green : greenLight,
      );
    }
    final river = Path()
      ..moveTo(0, size.height * .67)
      ..cubicTo(
        size.width * .3,
        size.height * .25,
        size.width * .15,
        size.height,
        size.width * .48,
        size.height * .65,
      )
      ..cubicTo(
        size.width * .7,
        size.height * .4,
        size.width * .75,
        size.height * .9,
        size.width,
        size.height * .55,
      );
    canvas.drawPath(
      river,
      Paint()
        ..color = (dark ? const Color(0xff20475a) : const Color(0xffb9dce1))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22,
    );
    final streets = [
      Path()
        ..moveTo(0, size.height * .26)
        ..lineTo(size.width, size.height * .56),
      Path()
        ..moveTo(0, size.height * .84)
        ..lineTo(size.width, size.height * .29),
      Path()
        ..moveTo(size.width * .24, 0)
        ..lineTo(size.width * .72, size.height),
      Path()
        ..moveTo(size.width * .78, 0)
        ..lineTo(size.width * .4, size.height),
    ];
    for (final path in streets) {
      canvas.drawPath(
        path,
        Paint()
          ..color = (dark ? const Color(0xff617387) : const Color(0xffd6dbc9))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = (dark ? const Color(0xff34485a) : const Color(0xfffffef9))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8,
      );
    }
    final buildings = Paint()
      ..color = (dark ? const Color(0xff3e515f) : const Color(0xffd0d8c8));
    for (var i = 0; i < 16; i++) {
      final x = ((i * 37 + 14) % 100) / 100;
      final y = ((i * 23 + 16) % 90) / 100;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: p(size, x, y),
            width: 12 + i % 3 * 4,
            height: 8 + i % 2 * 6,
          ),
          const Radius.circular(2),
        ),
        buildings,
      );
    }
    final route = Path()
      ..moveTo(size.width * .25, size.height * .88)
      ..cubicTo(
        size.width * .17,
        size.height * .68,
        size.width * .65,
        size.height * .65,
        size.width * .47,
        size.height * .43,
      )
      ..cubicTo(
        size.width * .3,
        size.height * .23,
        size.width * .74,
        size.height * .28,
        size.width * .68,
        size.height * .12,
      );
    canvas.drawPath(
      route,
      Paint()
        ..color = dark ? const Color(0xff617387) : Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      route,
      Paint()
        ..color = const Color(0xffe6af14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    final stops = [
      p(size, .25, .88),
      p(size, .37, .66),
      p(size, .47, .43),
      p(size, .68, .12),
    ];
    for (var i = 0; i < stops.length; i++) {
      canvas.drawCircle(stops[i], 11, Paint()..color = Colors.white);
      canvas.drawCircle(
        stops[i],
        8,
        Paint()
          ..color = i == stops.length - 1
              ? const Color(0xff2d6547)
              : const Color(0xffffc400),
      );
      _text(
        canvas,
        i == stops.length - 1 ? 'D' : '${i + 1}',
        stops[i] - const Offset(3, 6),
        9,
        i == stops.length - 1 ? Colors.white : const Color(0xff3d371f),
      );
    }
    _text(
      canvas,
      'FICTIONAL AREA',
      p(size, .07, .11),
      10,
      (dark ? const Color(0xffc4d1de) : const Color(0xff50624e)),
    );
    _text(
      canvas,
      'ROUTE PREVIEW',
      p(size, .58, .76),
      8,
      (dark ? const Color(0xffc4d1de) : const Color(0xff50624e)),
    );
    if (showBus) {
      final metrics = route.computeMetrics().first;
      final tangent = metrics.getTangentForOffset(
        metrics.length * progress.clamp(.05, .95),
      );
      if (tangent != null) {
        final pos = tangent.position;
        canvas.drawCircle(
          pos,
          26,
          Paint()
            ..color = (stale ? Colors.grey : const Color(0xffffc400))
                .withValues(alpha: .15),
        );
        canvas.drawShadow(
          Path()..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: pos, width: 27, height: 35),
              const Radius.circular(7),
            ),
          ),
          Colors.black26,
          4,
          false,
        );
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(tangent.angle + math.pi / 2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-12, -17, 24, 34),
            const Radius.circular(6),
          ),
          Paint()
            ..color = stale ? const Color(0xff9a9b91) : const Color(0xffffc400),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-8, -12, 16, 9),
            const Radius.circular(2),
          ),
          Paint()..color = const Color(0xff344943),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-8, 7, 16, 6),
            const Radius.circular(2),
          ),
          Paint()..color = const Color(0xff344943),
        );
        canvas.restore();
      }
    }
  }

  void _text(Canvas canvas, String value, Offset at, double size, Color color) {
    final text = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: .8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, at);
  }

  @override
  bool shouldRepaint(covariant _RoutePainter old) =>
      old.showBus != showBus ||
      old.dark != dark ||
      old.stale != stale ||
      old.progress != progress;
}
