import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../constants/app_colors.dart';
import '../services/equalizer_service.dart';
import 'glass_surface.dart';

class EqualizerSheet extends StatelessWidget {
  const EqualizerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const EqualizerSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final eqService = Get.find<EqualizerService>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : Colors.black.withValues(alpha: 0.04);
    final borderCol = isDark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.08);
    final textPrimary = isDark ? Colors.white : const Color(0xFF121212);
    final textSecondary =
        isDark ? const Color(0xFFB3B3B3) : const Color(0xFF555555);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.86,
        ),
        child: GlassSurface(
          blurSigma: 22.0,
          topOpacity: 0.72,
          bottomOpacity: 0.90,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          child: Obx(() {
          final enabled = eqService.isEnabled.value;
          final activePreset = eqService.activePreset.value;

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 10.h),
              Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: textSecondary.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(99.r),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(18.w, 12.h, 12.w, 8.h),
                child: Row(
                  children: [
                    Icon(
                      Icons.graphic_eq_rounded,
                      color: AppColors.primary,
                      size: 22.sp,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Equalizer & Lo-Fi FX',
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Bass boost, 5-band EQ & slowed Lo-Fi vibe',
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 11.5.sp,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: eqService.resetAll,
                      child: Text(
                        'Reset',
                        style: TextStyle(
                          color: textSecondary,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Switch.adaptive(
                      value: enabled,
                      activeTrackColor: AppColors.primary,
                      onChanged: eqService.setEnabled,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderCol),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 20.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sound Presets',
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      SizedBox(
                        height: 34.h,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: EqualizerService.presets.length,
                          separatorBuilder: (_, _) => SizedBox(width: 8.w),
                          itemBuilder: (_, index) {
                            final preset = EqualizerService.presets[index];
                            final selected = activePreset == preset.name;
                            return InkWell(
                              onTap: () => eqService.applyPreset(preset),
                              borderRadius: BorderRadius.circular(20.r),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14.w,
                                  vertical: 6.h,
                                ),
                                decoration: BoxDecoration(
                                  color: selected ? AppColors.primary : cardBg,
                                  borderRadius: BorderRadius.circular(20.r),
                                  border: selected
                                      ? null
                                      : Border.all(color: borderCol),
                                ),
                                child: Center(
                                  child: Text(
                                    preset.name,
                                    style: TextStyle(
                                      color:
                                          selected ? Colors.black : textPrimary,
                                      fontSize: 12.sp,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      SizedBox(height: 16.h),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.w,
                          vertical: 12.h,
                        ),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(color: borderCol),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6.w),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '5-Band Equalizer',
                                    style: TextStyle(
                                      color: textPrimary,
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    enabled ? activePreset : 'Off',
                                    style: TextStyle(
                                      color: enabled
                                          ? AppColors.primary
                                          : textSecondary,
                                      fontSize: 11.5.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 10.h),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: List.generate(
                                eqService.bandGains.length,
                                (i) {
                                  final gain = eqService.bandGains[i];
                                  final freq =
                                      i < eqService.bandCenterFreqsHz.length
                                          ? eqService.formatFreq(
                                              eqService.bandCenterFreqsHz[i],
                                            )
                                          : 'B${i + 1}';
                                  final minDb = eqService.minDecibels.value;
                                  final maxDb = eqService.maxDecibels.value;
                                  return Expanded(
                                    child: Column(
                                      children: [
                                        Text(
                                          '${gain >= 0 ? '+' : ''}${gain.toStringAsFixed(0)}dB',
                                          style: TextStyle(
                                            color: enabled
                                                ? AppColors.primary
                                                : textSecondary,
                                            fontSize: 10.sp,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        SizedBox(
                                          height: 130.h,
                                          child: RotatedBox(
                                            quarterTurns: 3,
                                            child: SliderTheme(
                                              data: SliderTheme.of(context)
                                                  .copyWith(
                                                trackHeight: 3.5,
                                                thumbShape:
                                                    const RoundSliderThumbShape(
                                                  enabledThumbRadius: 7,
                                                ),
                                                overlayShape:
                                                    const RoundSliderOverlayShape(
                                                  overlayRadius: 14,
                                                ),
                                              ),
                                              child: Slider(
                                                value: gain.clamp(minDb, maxDb),
                                                min: minDb,
                                                max: maxDb,
                                                activeColor: enabled
                                                    ? AppColors.primary
                                                    : textSecondary,
                                                inactiveColor: textSecondary
                                                    .withValues(alpha: 0.25),
                                                onChanged: (val) =>
                                                    eqService.setBandGain(
                                                  i,
                                                  val,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Text(
                                          freq,
                                          style: TextStyle(
                                            color: textSecondary,
                                            fontSize: 10.5.sp,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 14.h),
                      _buildSliderCard(
                        context: context,
                        cardBg: cardBg,
                        borderCol: borderCol,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        icon: Icons.speaker_rounded,
                        title: 'Bass & Volume Boost',
                        valueLabel:
                            '+${eqService.loudnessGain.value.toStringAsFixed(1)} dB',
                        value: eqService.loudnessGain.value,
                        min: 0.0,
                        max: 10.0,
                        onChanged: eqService.setLoudnessGain,
                      ),
                      SizedBox(height: 12.h),
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(color: borderCol),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.slow_motion_video_rounded,
                                  color: AppColors.primary,
                                  size: 18.sp,
                                ),
                                SizedBox(width: 6.w),
                                Expanded(
                                  child: Text(
                                    'Lo-Fi & Slowed Speed / Pitch',
                                    style: TextStyle(
                                      color: textPrimary,
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${eqService.speed.value.toStringAsFixed(2)}x',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 6.h),
                            Row(
                              children: [
                                SizedBox(
                                  width: 48.w,
                                  child: Text(
                                    'Speed',
                                    style: TextStyle(
                                      color: textSecondary,
                                      fontSize: 11.5.sp,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Slider(
                                    value: eqService.speed.value,
                                    min: 0.5,
                                    max: 1.5,
                                    divisions: 20,
                                    activeColor: AppColors.primary,
                                    inactiveColor:
                                        textSecondary.withValues(alpha: 0.25),
                                    onChanged: eqService.setSpeed,
                                  ),
                                ),
                                SizedBox(
                                  width: 44.w,
                                  child: Text(
                                    '${eqService.speed.value.toStringAsFixed(2)}x',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      color: textPrimary,
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                SizedBox(
                                  width: 48.w,
                                  child: Text(
                                    'Pitch',
                                    style: TextStyle(
                                      color: textSecondary,
                                      fontSize: 11.5.sp,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Slider(
                                    value: eqService.pitch.value,
                                    min: 0.7,
                                    max: 1.3,
                                    divisions: 24,
                                    activeColor: AppColors.primary,
                                    inactiveColor:
                                        textSecondary.withValues(alpha: 0.25),
                                    onChanged: eqService.setPitch,
                                  ),
                                ),
                                SizedBox(
                                  width: 44.w,
                                  child: Text(
                                    '${eqService.pitch.value.toStringAsFixed(2)}x',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      color: textPrimary,
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 4.h),
                            Wrap(
                              spacing: 8.w,
                              children: [
                                _quickChip(
                                  label: 'Slowed Lo-Fi',
                                  active: (eqService.speed.value - 0.85).abs() <
                                      0.02,
                                  onTap: () => eqService.applyPreset(
                                    EqualizerService.presets[1],
                                  ),
                                  cardBg: cardBg,
                                  borderCol: borderCol,
                                  textPrimary: textPrimary,
                                ),
                                _quickChip(
                                  label: '1.0x Normal',
                                  active:
                                      (eqService.speed.value - 1.0).abs() <
                                              0.02 &&
                                          (eqService.pitch.value - 1.0).abs() <
                                              0.02,
                                  onTap: () async {
                                    await eqService.setSpeed(1.0);
                                    await eqService.setPitch(1.0);
                                  },
                                  cardBg: cardBg,
                                  borderCol: borderCol,
                                  textPrimary: textPrimary,
                                ),
                                _quickChip(
                                  label: 'Nightcore 1.2x',
                                  active:
                                      (eqService.speed.value - 1.2).abs() <
                                          0.02,
                                  onTap: () async {
                                    await eqService.setSpeed(1.2);
                                    await eqService.setPitch(1.12);
                                  },
                                  cardBg: cardBg,
                                  borderCol: borderCol,
                                  textPrimary: textPrimary,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(color: borderCol),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.waves_rounded,
                                  color: AppColors.primary,
                                  size: 18.sp,
                                ),
                                SizedBox(width: 6.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Crossfade & Gapless Flow',
                                        style: TextStyle(
                                          color: textPrimary,
                                          fontSize: 13.sp,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'Smooth fade-in start, fade-out stop & transitions',
                                        style: TextStyle(
                                          color: textSecondary,
                                          fontSize: 10.5.sp,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch.adaptive(
                                  value: eqService.smoothFadeEnabled.value,
                                  activeTrackColor: AppColors.primary,
                                  onChanged: eqService.setSmoothFadeEnabled,
                                ),
                              ],
                            ),
                            SizedBox(height: 8.h),
                            Wrap(
                              spacing: 8.w,
                              runSpacing: 6.h,
                              children: [0, 2, 4, 6, 8, 10].map((sec) {
                                final active =
                                    eqService.crossfadeSeconds.value == sec;
                                return _quickChip(
                                  label: sec == 0 ? 'Off' : '${sec}s',
                                  active: active,
                                  onTap: () => eqService.setCrossfadeSeconds(sec),
                                  cardBg: cardBg,
                                  borderCol: borderCol,
                                  textPrimary: textPrimary,
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }),
        ),
      ),
    );
  }

  Widget _buildSliderCard({
    required BuildContext context,
    required Color cardBg,
    required Color borderCol,
    required Color textPrimary,
    required Color textSecondary,
    required IconData icon,
    required String title,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 18.sp),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                valueLabel,
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            activeColor: AppColors.primary,
            inactiveColor: textSecondary.withValues(alpha: 0.25),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _quickChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
    required Color cardBg,
    required Color borderCol,
    required Color textPrimary,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : cardBg,
          borderRadius: BorderRadius.circular(99.r),
          border: Border.all(color: active ? AppColors.primary : borderCol),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.black : textPrimary,
            fontSize: 11.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
