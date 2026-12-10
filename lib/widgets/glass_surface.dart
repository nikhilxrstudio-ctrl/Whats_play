import 'dart:ui';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Shared frosted-glass surface widget that blurs scrolling content behind
/// top app bars or bottom navigation bars while preserving dark-theme legibility.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final double blurSigma;
  final Color tintColor;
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
    this.tintColor = AppColors.bottomBar,
    this.topOpacity = 0.32,
    this.bottomOpacity = 0.48,
    this.borderColor,
    this.borderWidth = 0.8,
    this.isTopBar = false,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedBorderColor =
        borderColor ?? Colors.white.withValues(alpha: 0.14);

    final startOpacity = isTopBar ? bottomOpacity : topOpacity;
    final endOpacity = isTopBar ? topOpacity : bottomOpacity;

    final inner = Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            tintColor.withValues(alpha: startOpacity),
            tintColor.withValues(alpha: endOpacity),
          ],
        ),
        border: Border(
          top: isTopBar
              ? BorderSide.none
              : BorderSide(color: resolvedBorderColor, width: borderWidth),
          bottom: isTopBar
              ? BorderSide(color: resolvedBorderColor, width: borderWidth)
              : BorderSide.none,
        ),
      ),
      child: child,
    );

    final Widget blurred = blurSigma > 0.1
        ? BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
            child: inner,
          )
        : inner;

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: blurred,
      );
    }

    return ClipRect(child: blurred);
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
