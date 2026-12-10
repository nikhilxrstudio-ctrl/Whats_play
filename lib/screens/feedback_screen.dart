import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../constants/app_colors.dart';
import '../controllers/music_controller.dart';
import '../services/analytics_service.dart';
import '../services/app_update_service.dart';
import '../services/auth_service.dart';
import '../widgets/glass_surface.dart';
import '../widgets/spotify_back_button.dart';

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const List<String> _topics = [
    'Bug Report',
    'Feature Request',
    'Audio / Playback',
    'Missing Song / Lyrics',
    'UI / Design',
    'Other',
  ];

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();

  String _selectedTopic = 'Bug Report';
  String? _descriptionError;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final auth = Get.isRegistered<AuthService>() ? AuthService.to : null;
    if (auth != null) {
      if (auth.isLoggedIn.value) {
        _nameCtrl.text = auth.userName.value;
        _emailCtrl.text = auth.userEmail.value;
      } else if (auth.guestUserName.value.isNotEmpty) {
        _nameCtrl.text = auth.guestUserName.value;
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<Map<String, String>> _collectDeviceMetadata() async {
    String deviceModel = Platform.operatingSystem;
    String osVersion = Platform.operatingSystemVersion;
    try {
      if (Platform.isAndroid) {
        final info = await DeviceInfoPlugin().androidInfo;
        deviceModel = '${info.manufacturer} ${info.model}'.trim();
        osVersion = 'Android ${info.version.release} (SDK ${info.version.sdkInt})';
      }
    } catch (_) {}
    return {'deviceModel': deviceModel, 'osVersion': osVersion};
  }

  Future<void> _submitFeedback() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final description = _messageCtrl.text.trim();
    if (description.isEmpty) {
      setState(() {
        _descriptionError = 'Please enter your issue description or message.';
      });
      Get.snackbar(
        'Issue Description Required',
        'Please describe your feedback, bug, or feature request.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFF1E1E1E),
        colorText: Colors.white,
      );
      return;
    }

    setState(() {
      _descriptionError = null;
      _isSubmitting = true;
    });
    try {
      final auth = Get.isRegistered<AuthService>() ? AuthService.to : null;
      final isLoggedIn = auth?.isLoggedIn.value ?? false;
      final uid = auth?.currentUser.value?.uid;
      final deviceId = auth?.currentDeviceId.value ?? 'unknown_device';
      final updateService =
          Get.isRegistered<AppUpdateService>() ? AppUpdateService.to : null;
      final musicCtrl =
          Get.isRegistered<MusicController>() ? Get.find<MusicController>() : null;
      final devInfo = await _collectDeviceMetadata();
      final autoLocation =
          '${DateTime.now().timeZoneName} (${Platform.localeName})';

      final payload = <String, dynamic>{
        'topic': _selectedTopic,
        'message': description,
        'issueDescription': description,
        'isLoggedIn': isLoggedIn,
        'authType': isLoggedIn ? 'google' : 'guest',
        'userId': uid ?? 'device_$deviceId',
        'deviceId': deviceId,
        'name': _nameCtrl.text.trim().isNotEmpty
            ? _nameCtrl.text.trim()
            : 'Guest User',
        'email': _emailCtrl.text.trim(),
        'location': autoLocation,
        'timezone': DateTime.now().timeZoneName,
        'locale': Platform.localeName,
        'deviceModel': devInfo['deviceModel'],
        'osVersion': devInfo['osVersion'],
        'appVersion': updateService?.installedVersionLabel.value ?? 'unknown',
        'networkStatus': (musicCtrl?.isOffline.value ?? false) ? 'Offline' : 'Online',
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      };

      await FirebaseFirestore.instance.collection('feedback').add(payload);
      AnalyticsService.instance.logFeedbackSubmitted(
        topic: _selectedTopic,
        authType: isLoggedIn ? 'google' : 'guest',
      );

      if (!mounted) return;
      Get.back();
      Get.snackbar(
        'Feedback Submitted',
        'Thank you! Your $_selectedTopic has been received.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFF1DB954),
        colorText: Colors.black,
        duration: const Duration(seconds: 3),
      );
    } catch (e) {
      if (!mounted) return;
      Get.snackbar(
        'Submission Failed',
        'Could not send feedback right now. Please check your internet connection.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFF1E1E1E),
        colorText: Colors.white,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Get.isRegistered<AuthService>() ? AuthService.to : null;
    final isLoggedIn = auth?.isLoggedIn.value ?? false;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 56.h,
          leadingWidth: 52.w,
          titleSpacing: 8.w,
          leading: const SpotifyBackButton(),
          flexibleSpace: const GlassSurface(
            isTopBar: true,
            child: SizedBox.expand(),
          ),
          title: Text(
            'Feedback & Bug Report',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 19.sp,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
        body: Builder(
          builder: (innerContext) => ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              18.w,
              MediaQuery.paddingOf(innerContext).top + 16.h,
              18.w,
              28.h + MediaQuery.paddingOf(innerContext).bottom,
            ),
            children: [
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                itemCount: _topics.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10.h,
                  crossAxisSpacing: 10.w,
                  childAspectRatio: 3.6,
                ),
                itemBuilder: (context, index) {
                  final topic = _topics[index];
                  final selected = _selectedTopic == topic;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedTopic = topic),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      alignment: Alignment.center,
                      padding: EdgeInsets.symmetric(horizontal: 12.w),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.primary
                            : AppColors.surfaceLight,
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Text(
                        topic,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: selected
                              ? Colors.black
                              : AppColors.textPrimary,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                },
              ),
              SizedBox(height: 18.h),

              if (isLoggedIn && auth != null) ...[
                Container(
                  padding: EdgeInsets.all(14.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1A1A),
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20.r,
                        backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                        backgroundImage: auth.userPhotoUrl.value.isNotEmpty
                            ? NetworkImage(auth.userPhotoUrl.value)
                            : null,
                        child: auth.userPhotoUrl.value.isEmpty
                            ? Icon(
                                CupertinoIcons.person_fill,
                                color: AppColors.primary,
                                size: 18.sp,
                              )
                            : null,
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              auth.userName.value.isNotEmpty
                                  ? auth.userName.value
                                  : 'Signed-in User',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (auth.userEmail.value.isNotEmpty)
                              Text(
                                auth.userEmail.value,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12.sp,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 18.h),
              ] else ...[
                _buildFieldLabel('Your Name'),
                SizedBox(height: 6.h),
                _buildTextField(
                  controller: _nameCtrl,
                  hint: 'Enter your name',
                  icon: CupertinoIcons.person,
                ),
                SizedBox(height: 14.h),
                _buildFieldLabel('Email (Optional)'),
                SizedBox(height: 6.h),
                _buildTextField(
                  controller: _emailCtrl,
                  hint: 'you@example.com',
                  icon: CupertinoIcons.mail,
                  keyboardType: TextInputType.emailAddress,
                ),
                SizedBox(height: 14.h),
              ],

              _buildFieldLabel('Issue Description *'),
              SizedBox(height: 6.h),
              TextField(
                controller: _messageCtrl,
                maxLines: 5,
                onChanged: (_) {
                  if (_descriptionError != null) {
                    setState(() => _descriptionError = null);
                  }
                },
                style: TextStyle(color: AppColors.textPrimary, fontSize: 14.sp),
                decoration: InputDecoration(
                  hintText:
                      'Describe the bug, steps to reproduce, or feature idea...',
                  hintStyle: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13.sp,
                  ),
                  errorText: _descriptionError,
                  filled: true,
                  fillColor: const Color(0xFF1E1E1E),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14.r),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14.r),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14.r),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                ),
              ),
              SizedBox(height: 10.h),
              Text(
                'App version, device model, and network state are included automatically to help diagnose issues.',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11.5.sp,
                ),
              ),
              SizedBox(height: 24.h),

              SizedBox(
                width: double.infinity,
                height: 50.h,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitFeedback,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25.r),
                    ),
                    textStyle: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: _isSubmitting
                      ? SizedBox(
                          width: 20.w,
                          height: 20.w,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.black,
                          ),
                        )
                      : const Text('Submit Feedback'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 12.5.sp,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: TextStyle(color: AppColors.textPrimary, fontSize: 14.sp),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 13.sp),
        prefixIcon: Icon(icon, color: AppColors.primary, size: 18.sp),
        filled: true,
        fillColor: const Color(0xFF1E1E1E),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.r),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.r),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.r),
          borderSide: const BorderSide(color: AppColors.primary),
        ),
      ),
    );
  }
}
