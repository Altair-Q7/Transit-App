import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// A vector mark keeps the Sarathy identity sharp at every screen density.
class SarathyBrand extends StatelessWidget {
  const SarathyBrand({
    super.key,
    this.module,
    this.compact = false,
    this.light = false,
  });
  final String? module;
  final bool compact, light;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: compact ? 34 : 42,
        height: compact ? 34 : 42,
        decoration: BoxDecoration(
          color: SarathyColors.orange,
          borderRadius: BorderRadius.circular(compact ? 11 : 14),
        ),
        child: Icon(
          Icons.directions_bus_filled_rounded,
          size: compact ? 22 : 27,
          color: SarathyColors.navy,
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'sarathy',
              style: TextStyle(
                fontSize: compact ? 23 : 28,
                fontWeight: FontWeight.w900,
                letterSpacing: -1.1,
                color: light
                    ? Colors.white
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
            if (module != null)
              Text(
                module!.toUpperCase(),
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                  color: light
                      ? Colors.white70
                      : Theme.of(context).colorScheme.primary,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
