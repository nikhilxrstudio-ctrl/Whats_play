import 'dart:ui';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Shared frosted-glass surface widget that blurs scrolling content behind bars
/// while preserving dark-theme legibility and a subtle top highlight edge.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final double blurSigma;
  final Color tintColor;
  final double topOpacity;
  final double bottomOpacity;
  final Color? topBorderColor;
  final double topBorderWidth;
  final BorderRadius? borderRadius;

  const GlassSurface({
    super.key,
    required this.child,
    this.blurSigma = 22.0,
    this.tintColor = AppColors.bottomBar,
    this.topOpacity = 0.56,
    this.bottomOpacity = 0.72,
    this.topBorderColor,
    this.topBorderWidth = 0.8,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor =
        topBorderColor ?? Colors.white.withValues(alpha: 0.10);

    final content = BackdropFilter(
      filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              tintColor.withValues(alpha: topOpacity),
              tintColor.withValues(alpha: bottomOpacity),
            ],
          ),
          border: Border(
            top: BorderSide(
              color: borderColor,
              width: topBorderWidth,
            ),
          ),
        ),
        child: child,
      ),
    );

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: content,
      );
    }

    return ClipRect(child: content);
  }
}
