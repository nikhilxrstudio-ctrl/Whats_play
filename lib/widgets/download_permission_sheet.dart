import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../constants/app_colors.dart';
import '../services/analytics_service.dart';
import '../services/download_permission_service.dart';

class DownloadPermissionSheet extends StatefulWidget {
  final DownloadPermissionStatus initialStatus;

  const DownloadPermissionSheet({
    super.key,
    required this.initialStatus,
  });

  static Future<bool> show(
    BuildContext context, {
    DownloadPermissionStatus? initialStatus,
  }) async {
    final status = initialStatus ?? await DownloadPermissionService.checkStatus();
    if (status == DownloadPermissionStatus.granted) {
      return true;
    }
    if (!context.mounted) return false;

    final result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DownloadPermissionSheet(initialStatus: status),
    );
    return result ?? false;
  }

  @override
  State<DownloadPermissionSheet> createState() => _DownloadPermissionSheetState();
}

class _DownloadPermissionSheetState extends State<DownloadPermissionSheet>
    with WidgetsBindingObserver {
  late DownloadPermissionStatus _status;
  bool _isRequesting = false;
  bool _didDenyOnce = false;
  bool _openedSettings = false;

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
    WidgetsBinding.instance.addObserver(this);
    AnalyticsService.instance.logDownloadPermissionPrompted(_status.name);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _openedSettings) {
      _openedSettings = false;
      _refreshStatusAfterSettings();
    }
  }

  Future<void> _refreshStatusAfterSettings() async {
    final updated = await DownloadPermissionService.checkStatus();
    if (!mounted) return;
    if (updated == DownloadPermissionStatus.granted) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _status = updated;
    });
  }

  Future<void> _handlePrimaryAction() async {
    if (_isRequesting) return;
    HapticFeedback.mediumImpact();

    if (_status == DownloadPermissionStatus.permanentlyDenied) {
      _openedSettings = true;
      await DownloadPermissionService.openAppSettings();
      return;
    }

    setState(() {
      _isRequesting = true;
    });

    final result = await DownloadPermissionService.requestPermission();
    if (!mounted) return;
    AnalyticsService.instance.logDownloadPermissionResult(result.name);

    setState(() {
      _isRequesting = false;
      _status = result;
      _didDenyOnce = result == DownloadPermissionStatus.denied;
    });

    if (result == DownloadPermissionStatus.granted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPermanentlyDenied = _status == DownloadPermissionStatus.permanentlyDenied;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        systemNavigationBarColor: Color(0xFF141414),
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF161616).withValues(alpha: 0.92),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.10),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.6),
                  blurRadius: 30,
                  offset: const Offset(0, -10),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              bottom: true,
              child: Padding(
                padding: EdgeInsets.fromLTRB(24.w, 14.h, 24.w, 20.h),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Top Pull Bar
                    Center(
                      child: Container(
                        width: 40.w,
                        height: 4.5.h,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(3.r),
                        ),
                      ),
                    ),
                    SizedBox(height: 22.h),

                    // Header Icon
                    Container(
                      width: 70.w,
                      height: 70.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: isPermanentlyDenied
                              ? [const Color(0xFFFFA726), const Color(0xFFFF7043)]
                              : [const Color(0xFF1DB954), const Color(0xFF00BFA5)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: (isPermanentlyDenied
                                    ? const Color(0xFFFF7043)
                                    : AppColors.primary)
                                .withValues(alpha: 0.35),
                            blurRadius: 22,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Icon(
                          isPermanentlyDenied
                              ? Icons.folder_off_rounded
                              : Icons.download_for_offline_rounded,
                          size: 34.sp,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    SizedBox(height: 18.h),

                    // Title
                    Text(
                      isPermanentlyDenied
                          ? 'Storage Permission Required'
                          : 'Allow Music Downloads',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    SizedBox(height: 8.h),

                    // Subtitle
                    Text(
                      isPermanentlyDenied
                          ? 'Storage/Audio permission was permanently denied. Open Android Settings and enable permission so WhatsPlay can save songs for offline playback.'
                          : 'Allow storage & audio access so WhatsPlay can download tracks and play them anytime, even without internet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13.5.sp,
                        height: 1.45,
                      ),
                    ),
                    SizedBox(height: 18.h),

                    // State feedback banner when denied
                    if (_didDenyOnce || isPermanentlyDenied)
                      Container(
                        width: double.infinity,
                        margin: EdgeInsets.only(bottom: 16.h),
                        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                        decoration: BoxDecoration(
                          color: (isPermanentlyDenied
                                  ? Colors.orangeAccent
                                  : Colors.redAccent)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: (isPermanentlyDenied
                                    ? Colors.orangeAccent
                                    : Colors.redAccent)
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isPermanentlyDenied
                                  ? Icons.settings_suggest_rounded
                                  : Icons.info_outline_rounded,
                              color: isPermanentlyDenied
                                  ? Colors.orangeAccent
                                  : Colors.redAccent,
                              size: 18.sp,
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Text(
                                isPermanentlyDenied
                                    ? 'Permission denied permanently. Tap "Open Settings" below to allow access.'
                                    : 'Permission denied. Tap "Allow" to grant access and start downloading.',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 12.sp,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Feature highlights
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Column(
                        children: [
                          _buildRow(
                            Icons.offline_pin_rounded,
                            'Offline Playback',
                            'Listen to saved songs without mobile data or Wi-Fi',
                          ),
                          SizedBox(height: 10.h),
                          _buildRow(
                            Icons.lock_outline_rounded,
                            'Private App Storage',
                            'Downloads stay safely inside WhatsPlay only',
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // Primary Action Button
                    SizedBox(
                      width: double.infinity,
                      height: 50.h,
                      child: ElevatedButton(
                        onPressed: _isRequesting ? null : _handlePrimaryAction,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25.r),
                          ),
                          elevation: 0,
                        ),
                        child: _isRequesting
                            ? SizedBox(
                                width: 20.w,
                                height: 20.w,
                                child: const CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.black,
                                ),
                              )
                            : Text(
                                isPermanentlyDenied ? 'Open Settings' : 'Allow',
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                    SizedBox(height: 10.h),

                    // Dismiss Button
                    SizedBox(
                      width: double.infinity,
                      height: 44.h,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white60,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22.r),
                          ),
                        ),
                        child: Text(
                          'Not Now',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(IconData icon, String title, String subtitle) {
    return Row(
      children: [
        Container(
          width: 34.w,
          height: 34.w,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Icon(icon, color: AppColors.primary, size: 18.sp),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 11.5.sp,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
