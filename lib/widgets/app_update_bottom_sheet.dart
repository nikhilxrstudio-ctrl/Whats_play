import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../constants/app_colors.dart';
import '../models/app_update_info.dart';
import 'glass_surface.dart';

/// WhatsPlay-themed bottom sheet showing the new version details, release notes,
/// live in-app APK download progress, and native Android installer actions.
class AppUpdateBottomSheet extends StatelessWidget {
  const AppUpdateBottomSheet({
    super.key,
    required this.installedVersionLabel,
    required this.update,
    required this.isUpdateAvailable,
    required this.stage,
    required this.downloadProgress,
    required this.downloadedBytes,
    required this.totalBytes,
    this.statusMessage,
    required this.onPrimaryAction,
    required this.onCancelDownload,
    this.onClose,
  });

  final String installedVersionLabel;
  final AppUpdateInfo update;
  final bool isUpdateAvailable;
  final AppUpdateInstallStage stage;
  final double downloadProgress;
  final int downloadedBytes;
  final int totalBytes;
  final String? statusMessage;
  final VoidCallback onPrimaryAction;
  final VoidCallback onCancelDownload;
  final VoidCallback? onClose;

  static Future<void> show({
    required Widget Function() builder,
    bool isDismissible = true,
  }) {
    if (Get.isBottomSheetOpen ?? false) {
      return Future<void>.value();
    }
    return Get.bottomSheet<void>(
      ClipRRect(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        child: GlassSurface(
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 20.h),
              child: builder(),
            ),
          ),
        ),
      ),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
      isDismissible: isDismissible,
      enableDrag: isDismissible,
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveTotal = totalBytes > 0 ? totalBytes : update.apkSizeBytes;
    final clampedProgress = downloadProgress.clamp(0.0, 1.0);
    final percent = (clampedProgress * 100).round();

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(100.r),
                ),
              ),
            ),
            SizedBox(height: 14.h),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    isUpdateAvailable ? 'Update Available' : 'You’re Up to Date',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                InkWell(
                  onTap: onClose ?? () => Navigator.of(context).maybePop(),
                  borderRadius: BorderRadius.circular(20.r),
                  child: Container(
                    padding: EdgeInsets.all(6.w),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                      size: 18.sp,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 14.h),
            _VersionPreviewBanner(
              installedVersionLabel: installedVersionLabel,
              update: update,
              isUpdateAvailable: isUpdateAvailable,
            ),
            if (update.releaseNotes.isNotEmpty) ...<Widget>[
              SizedBox(height: 14.h),
              Text(
                'What’s New in ${update.versionTitle}',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 8.h),
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: update.releaseNotes
                      .map(
                        (String note) => Padding(
                          padding: EdgeInsets.only(bottom: 7.h),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Padding(
                                padding: EdgeInsets.only(top: 5.h),
                                child: Container(
                                  width: 6.w,
                                  height: 6.w,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              SizedBox(width: 9.w),
                              Expanded(
                                child: Text(
                                  note,
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 12.5.sp,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
            ],
            if (stage == AppUpdateInstallStage.downloading ||
                stage == AppUpdateInstallStage.downloaded ||
                stage == AppUpdateInstallStage.permissionRequired) ...<Widget>[
              SizedBox(height: 14.h),
              _DownloadProgressPanel(
                stage: stage,
                progress: clampedProgress,
                percent: percent,
                downloadedLabel: _formatMb(downloadedBytes),
                totalLabel: effectiveTotal > 0
                    ? _formatMb(effectiveTotal)
                    : update.formattedSize,
              ),
            ],
            if (statusMessage != null &&
                statusMessage!.trim().isNotEmpty) ...<Widget>[
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.all(11.w),
                decoration: BoxDecoration(
                  color: stage == AppUpdateInstallStage.error
                      ? AppColors.statusError.withValues(alpha: 0.14)
                      : stage == AppUpdateInstallStage.permissionRequired
                          ? AppColors.statusWarning.withValues(alpha: 0.14)
                          : AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: stage == AppUpdateInstallStage.error
                        ? AppColors.statusError.withValues(alpha: 0.35)
                        : stage == AppUpdateInstallStage.permissionRequired
                            ? AppColors.statusWarning.withValues(alpha: 0.38)
                            : AppColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      stage == AppUpdateInstallStage.error
                          ? CupertinoIcons.exclamationmark_circle_fill
                          : stage == AppUpdateInstallStage.permissionRequired
                              ? CupertinoIcons.shield_lefthalf_fill
                              : CupertinoIcons.info_circle_fill,
                      size: 16.sp,
                      color: stage == AppUpdateInstallStage.error
                          ? AppColors.statusError
                          : stage == AppUpdateInstallStage.permissionRequired
                              ? AppColors.statusWarning
                              : AppColors.primary,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        statusMessage!,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12.sp,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            SizedBox(height: 16.h),
            if (stage == AppUpdateInstallStage.downloading)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _DownloadProgressButton(
                    progress: clampedProgress,
                    percent: percent,
                  ),
                  SizedBox(height: 8.h),
                  TextButton(
                    onPressed: onCancelDownload,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      padding: EdgeInsets.symmetric(vertical: 10.h),
                    ),
                    child: Text(
                      'Cancel Download',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              )
            else if (isUpdateAvailable)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _UpdateActionButton(
                    title: switch (stage) {
                      AppUpdateInstallStage.downloaded => 'Install Update Now',
                      AppUpdateInstallStage.permissionRequired =>
                        'Grant & Install Update',
                      AppUpdateInstallStage.error => 'Retry In-App Update',
                      _ => 'Update Now (${update.formattedSize})',
                    },
                    icon: CupertinoIcons.arrow_down_circle_fill,
                    onPressed: onPrimaryAction,
                  ),
                  SizedBox(height: 8.h),
                  TextButton(
                    onPressed: onClose ?? () => Navigator.of(context).maybePop(),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      padding: EdgeInsets.symmetric(vertical: 10.h),
                    ),
                    child: Text(
                      'Maybe Later',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              )
            else
              _UpdateActionButton(
                title: 'Done',
                icon: CupertinoIcons.check_mark_circled_solid,
                onPressed: onClose ?? () => Navigator.of(context).maybePop(),
              ),
          ],
        ),
      ),
    );
  }

  static String _formatMb(int bytes) {
    if (bytes <= 0) return '0.0 MB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _VersionPreviewBanner extends StatelessWidget {
  const _VersionPreviewBanner({
    required this.installedVersionLabel,
    required this.update,
    required this.isUpdateAvailable,
  });

  final String installedVersionLabel;
  final AppUpdateInfo update;
  final bool isUpdateAvailable;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Colors.white.withValues(alpha: 0.08),
            Colors.white.withValues(alpha: 0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: Icon(
                  isUpdateAvailable
                      ? CupertinoIcons.sparkles
                      : CupertinoIcons.checkmark_seal_fill,
                  color: AppColors.primary,
                  size: 19.sp,
                ),
              ),
              SizedBox(width: 11.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      update.versionTitle,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      'Latest: ${update.displayVersion} • ${update.formattedSize}',
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(100.r),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.28),
                  ),
                ),
                child: Text(
                  isUpdateAvailable ? 'NEW' : 'LATEST',
                  style: TextStyle(
                    fontSize: 10.sp,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 11.h),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Installed: $installedVersionLabel',
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: 8.w),
                Flexible(
                  child: Text(
                    update.releasedAt.isNotEmpty
                        ? update.releasedAt
                        : update.versionTag,
                    style: TextStyle(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DownloadProgressPanel extends StatelessWidget {
  const _DownloadProgressPanel({
    required this.stage,
    required this.progress,
    required this.percent,
    required this.downloadedLabel,
    required this.totalLabel,
  });

  final AppUpdateInstallStage stage;
  final double progress;
  final int percent;
  final String downloadedLabel;
  final String totalLabel;

  @override
  Widget build(BuildContext context) {
    final isComplete = stage != AppUpdateInstallStage.downloading;
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: isComplete ? 0.45 : 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  isComplete
                      ? 'Update APK ready to install'
                      : 'Downloading update package...',
                  style: TextStyle(
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w700,
                    color: isComplete ? AppColors.primary : AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                isComplete ? '100%' : '$percent%',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(100.r),
            child: LinearProgressIndicator(
              value: isComplete ? 1.0 : (progress > 0 ? progress : null),
              minHeight: 7.h,
              backgroundColor: AppColors.surfaceLight,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
          SizedBox(height: 7.h),
          Text(
            isComplete
                ? 'Size: $totalLabel • Saved in app update cache'
                : '$downloadedLabel of $totalLabel',
            style: TextStyle(
              fontSize: 11.sp,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DownloadProgressButton extends StatelessWidget {
  const _DownloadProgressButton({
    required this.progress,
    required this.percent,
  });

  final double progress;
  final int percent;

  @override
  Widget build(BuildContext context) {
    final label = progress > 0
        ? 'Downloading Update... $percent%'
        : 'Starting Download...';

    return ClipRRect(
      borderRadius: BorderRadius.circular(100.r),
      child: Container(
        height: 48.h,
        decoration: BoxDecoration(
          color: const Color(0xFF172C1E),
          borderRadius: BorderRadius.circular(100.r),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.55),
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: progress.clamp(0.0, 1.0),
                  heightFactor: 1.0,
                  child: Container(
                    color: AppColors.primary.withValues(alpha: 0.36),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  SizedBox(
                    width: 16.w,
                    height: 16.w,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      value: progress > 0 ? progress : null,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primary,
                      ),
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpdateActionButton extends StatelessWidget {
  const _UpdateActionButton({
    required this.title,
    required this.icon,
    required this.onPressed,
  });

  final String title;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(100.r),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(100.r),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 16.w),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 18.sp,
                color: Colors.black,
              ),
              SizedBox(width: 8.w),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
