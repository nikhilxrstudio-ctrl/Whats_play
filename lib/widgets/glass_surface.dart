import 'dart:ui';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Shared frosted-glass surface widget that blurs scrolling content behind
/// top app bars or bottom navigation bars while preserving dark-theme legibility.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final double blurSigma;
  final Color? tintColor;
  final double topOpacity;
  final double bottomOpacity;
  final Color? borderColor;
  final double borderWidth;
  final bool isTopBar;
  final BorderRadius? borderRadius;

  const GlassSurface({
    super.key,
    required this.child,
    this.blurSigma = 14.0,
    this.tintColor,
    this.topOpacity = 0.32,
    this.bottomOpacity = 0.48,
    this.borderColor,
    this.borderWidth = 0.8,
    this.isTopBar = false,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedTint = tintColor ??
        (isTopBar && !AppColors.isDark
            ? AppColors.background
            : AppColors.bottomBar);
    final resolvedBorderColor = borderColor ??
        (AppColors.isDark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.black.withValues(alpha: 0.08));

    final startOpacity = isTopBar ? bottomOpacity : topOpacity;
    final endOpacity = isTopBar ? topOpacity : bottomOpacity;

    final inner = Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            resolvedTint.withValues(alpha: startOpacity),
            resolvedTint.withValues(alpha: endOpacity),
          ],
        ),
        border: (isTopBar || borderRadius != null)
            ? null
            : Border(
                top: BorderSide(
                  color: resolvedBorderColor,
                  width: borderWidth,
                ),
              ),
      ),
      child: child,
    );

    final Widget bordered = (!isTopBar && borderRadius != null)
        ? CustomPaint(
            foregroundPainter: _TopRoundedBorderPainter(
              borderRadius: borderRadius!,
              color: resolvedBorderColor,
              strokeWidth: borderWidth,
            ),
            child: inner,
          )
        : inner;

    final Widget blurred = blurSigma > 0.1
        ? BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
            child: bordered,
          )
        : bordered;

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: blurred,
      );
    }

    return ClipRect(child: blurred);
  }
}

class _TopRoundedBorderPainter extends CustomPainter {
  final BorderRadius borderRadius;
  final Color color;
  final double strokeWidth;

  const _TopRoundedBorderPainter({
    required this.borderRadius,
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final half = strokeWidth / 2;
    final tl = borderRadius.topLeft.x.clamp(0.0, size.width / 2);
    final tr = borderRadius.topRight.x.clamp(0.0, size.width / 2);

    final path = Path()
      ..moveTo(half, tl)
      ..arcToPoint(
        Offset(tl, half),
        radius: Radius.circular(tl > half ? tl - half : 0),
        clockwise: true,
      )
      ..lineTo(size.width - tr, half)
      ..arcToPoint(
        Offset(size.width - half, tr),
        radius: Radius.circular(tr > half ? tr - half : 0),
        clockwise: true,
      );

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TopRoundedBorderPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Wraps a [FlexibleSpaceBar] inside a [SliverAppBar] so that when the user
/// scrolls up and the hero collapses, a frosted [GlassSurface] fades in over
/// the scrolling track list behind the pinned app bar.
class CollapsingGlassFlexibleSpace extends StatelessWidget {
  final FlexibleSpaceBar flexibleSpaceBar;

  const CollapsingGlassFlexibleSpace({
    super.key,
    required this.flexibleSpaceBar,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final settings = context
            .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
        final double t = settings != null &&
                settings.maxExtent > settings.minExtent
            ? ((settings.maxExtent - settings.currentExtent) /
                    (settings.maxExtent - settings.minExtent))
                .clamp(0.0, 1.0)
            : 0.0;
        final double glassAmount = ((t - 0.65) / 0.35).clamp(0.0, 1.0);

        return Stack(
          fit: StackFit.expand,
          children: [
            flexibleSpaceBar,
            if (glassAmount > 0.0)
              GlassSurface(
                isTopBar: true,
                blurSigma: 14.0 * glassAmount,
                topOpacity: 0.32 * glassAmount,
                bottomOpacity: 0.48 * glassAmount,
                borderColor: Colors.white.withValues(alpha: 0.14 * glassAmount),
                child: const SizedBox.expand(),
              ),
          ],
        );
      },
    );
  }
}
