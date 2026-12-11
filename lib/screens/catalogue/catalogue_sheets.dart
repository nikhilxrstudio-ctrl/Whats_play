part of '../music_catalogue_screen.dart';

extension _CatalogueSheets on _MusicCatalogueScreenState {
  void _showGoogleSignInBottomSheet(
    BuildContext context, {
    String? subtitle,
    VoidCallback? onSuccess,
  }) {
    final auth = Get.isRegistered<AuthService>() ? AuthService.to : null;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            systemNavigationBarColor: Color(0xFF191919),
            systemNavigationBarIconBrightness: Brightness.light,
            systemNavigationBarDividerColor: Colors.transparent,
          ),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 18.h),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF242424), Color(0xFF141414)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  SizedBox(height: 22.h),
                  Container(
                    width: 58.w,
                    height: 58.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primary.withValues(alpha: 0.25),
                          AppColors.primary.withValues(alpha: 0.05),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.2),
                          blurRadius: 18,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        Icons.group_add_rounded,
                        color: AppColors.primary,
                        size: 28.sp,
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    'Sign in with Google',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    subtitle ??
                        'Connect your Google account to sync playlists, liked songs, and create shared Blends with friends.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.sp,
                      height: 1.4,
                      fontWeight: FontWeight.w400,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 20.h),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Column(
                      children: [
                        _buildSignInBenefit(
                          Icons.merge_type_rounded,
                          'Create & share Blend playlists with friends',
                        ),
                        SizedBox(height: 8.h),
                        _buildSignInBenefit(
                          Icons.cloud_sync_rounded,
                          'Sync liked songs & history across devices',
                        ),
                        SizedBox(height: 8.h),
                        _buildSignInBenefit(
                          Icons.backup_rounded,
                          'Securely back up your custom playlists',
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 22.h),
                  if (auth != null)
                    Obx(() {
                      final isLoading = auth.isLoading.value;
                      return SizedBox(
                        width: double.infinity,
                        height: 48.h,
                        child: ElevatedButton(
                          onPressed: isLoading
                              ? null
                              : () async {
                                  final success = await auth.signInWithGoogle(source: 'blend_prompt');
                                  if (success && sheetContext.mounted) {
                                    Navigator.pop(sheetContext);
                                    Get.snackbar(
                                      'Welcome back!',
                                      'Signed in as ${auth.userName.value}',
                                      snackPosition: SnackPosition.BOTTOM,
                                      backgroundColor: AppColors.surfaceLight,
                                      colorText: AppColors.textPrimary,
                                      duration: const Duration(seconds: 2),
                                    );
                                    onSuccess?.call();
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24.r),
                            ),
                          ),
                          child: isLoading
                              ? SizedBox(
                                  width: 20.w,
                                  height: 20.w,
                                  child: const CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.black,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 20.w,
                                      height: 20.w,
                                      alignment: Alignment.center,
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        'G',
                                        style: TextStyle(
                                          color: const Color(0xFF4285F4),
                                          fontSize: 14.sp,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 10.w),
                                    Text(
                                      'Continue with Google',
                                      style: TextStyle(
                                        fontSize: 14.5.sp,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      );
                    }),
                  SizedBox(height: 10.h),
                  TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                    ),
                    child: Text(
                      'Not Now',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSignInBenefit(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16.sp, color: AppColors.primary),
        SizedBox(width: 10.w),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: AppColors.textPrimary.withValues(alpha: 0.9),
              fontSize: 12.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }


  void _showLibraryItemPinSheet(
    BuildContext context,
    String itemKey,
    bool isPinned,
  ) {
    Get.bottomSheet<void>(
      GlassSurface(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        topOpacity: 0.72,
        bottomOpacity: 0.88,
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 20.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  ListTile(
                    contentPadding: EdgeInsets.symmetric(horizontal: 6.w),
                    leading: Container(
                      width: 40.w,
                      height: 40.w,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isPinned
                            ? CupertinoIcons.pin_slash_fill
                            : CupertinoIcons.pin_fill,
                        color: AppColors.primary,
                        size: 19.sp,
                      ),
                    ),
                    title: Text(
                      isPinned ? 'Unpin from top' : 'Pin to top',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15.5.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      isPinned
                          ? 'Allow dragging to reorder this item'
                          : 'Lock this item at the top of Your Library',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.sp,
                      ),
                    ),
                    onTap: () {
                      Get.back();
                      HapticFeedback.selectionClick();
                      controller.togglePinLibraryItem(itemKey);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
    );
  }


  void _showCreateOptionsBottomSheet(BuildContext context) {
    Get.bottomSheet<void>(
      GlassSurface(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        topOpacity: AppColors.isDark ? 0.72 : 0.86,
        bottomOpacity: AppColors.isDark ? 0.88 : 0.96,
        child: SafeArea(
          top: false,
          bottom: true,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Pull Handle
                  Container(
                    width: 38.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: AppColors.textMuted.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Create',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  // Option 1: Playlist
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 48.w,
                      height: 48.w,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        CupertinoIcons.music_note_list,
                        color: AppColors.textPrimary,
                        size: 24.sp,
                      ),
                    ),
                    title: Text(
                      'Playlist',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Build a playlist with custom songs & icon',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.sp,
                      ),
                    ),
                    onTap: () {
                      Get.back();
                      _showCreatePlaylistSheet(context);
                    },
                  ),
                  SizedBox(height: 8.h),
                  // Option 2: Create Blend
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 48.w,
                      height: 48.w,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        color: AppColors.primary,
                        size: 22.sp,
                      ),
                    ),
                    title: Text(
                      'Create Blend',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Generate unique code & blend music with friends',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.sp,
                      ),
                    ),
                    onTap: () {
                      Get.back();
                      final auth = Get.isRegistered<AuthService>()
                          ? AuthService.to
                          : null;
                      if (auth != null && !auth.isLoggedIn.value) {
                        _showGoogleSignInBottomSheet(
                          context,
                          subtitle:
                              'Sign in with Google to create and host a Blend playlist with friends.',
                          onSuccess: () => _showCreateBlendSheet(context),
                        );
                        return;
                      }
                      _showCreateBlendSheet(context);
                    },
                  ),
                  SizedBox(height: 8.h),
                  // Option 3: Join Blend with Code
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 48.w,
                      height: 48.w,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.tag_rounded,
                        color: const Color(0xFF00E5FF),
                        size: 22.sp,
                      ),
                    ),
                    title: Text(
                      'Join with Code',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Enter a friend\'s 6-character code to join their Blend',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.sp,
                      ),
                    ),
                    onTap: () {
                      Get.back();
                      _showJoinBlendSheet(context);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
    );
  }

  void _showCreateBlendSheet(BuildContext context) {
    final textController = TextEditingController(text: 'Our Blend');
    final blendService = Get.isRegistered<BlendService>() ? BlendService.to : Get.put(BlendService());
    final isCreating = false.obs;
    final selectedPreset = kBlendPresets.first.obs;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            systemNavigationBarColor: Color(0xFF191919),
            systemNavigationBarIconBrightness: Brightness.light,
            systemNavigationBarDividerColor: Colors.transparent,
          ),
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 18.h),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF242424), Color(0xFF141414)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1,
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ),
                    SizedBox(height: 18.h),
                    Text(
                      'Create a Shared Blend',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 19.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      'A unique 6-character code will be generated. Share it with friends to blend music in real-time!',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5.sp,
                        height: 1.35,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 20.h),
                    TextField(
                      controller: textController,
                      autofocus: true,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Blend Name',
                        labelStyle: TextStyle(
                          color: AppColors.primary,
                          fontSize: 14.sp,
                        ),
                        hintText: 'e.g. Weekend Vibes',
                        hintStyle: TextStyle(color: Colors.white30, fontSize: 14.sp),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14.r),
                          borderSide: BorderSide(
                            color: AppColors.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14.r),
                          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                        ),
                        prefixIcon: const Icon(Icons.auto_awesome_rounded, color: AppColors.primary),
                      ),
                    ),
                    SizedBox(height: 14.h),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Choose Blend Emoji & Color Mood',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SizedBox(height: 10.h),
                    SizedBox(
                      height: 48.h,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemCount: kBlendPresets.length,
                        separatorBuilder: (context, index) => SizedBox(width: 8.w),
                        itemBuilder: (context, index) {
                          final preset = kBlendPresets[index];
                          final color = Color(int.parse('FF${preset.colorHex.replaceAll('#', '')}', radix: 16));
                          return Obx(() {
                            final isSelected = selectedPreset.value.icon == preset.icon;
                            return GestureDetector(
                              onTap: () => selectedPreset.value = preset,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: EdgeInsets.symmetric(horizontal: 12.w),
                                decoration: BoxDecoration(
                                  color: isSelected ? color.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(14.r),
                                  border: Border.all(
                                    color: isSelected ? color : Colors.white.withValues(alpha: 0.1),
                                    width: isSelected ? 1.8 : 1,
                                  ),
                                  boxShadow: isSelected
                                      ? [
                                          BoxShadow(
                                            color: color.withValues(alpha: 0.4),
                                            blurRadius: 10,
                                            spreadRadius: 1,
                                          )
                                        ]
                                      : null,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(preset.icon, style: TextStyle(fontSize: 18.sp)),
                                    SizedBox(width: 6.w),
                                    Text(
                                      preset.label,
                                      style: TextStyle(
                                        color: isSelected ? Colors.white : Colors.white60,
                                        fontSize: 12.sp,
                                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          });
                        },
                      ),
                    ),
                    SizedBox(height: 22.h),
                    Obx(() {
                      final activePreset = selectedPreset.value;
                      final activeColor = Color(int.parse('FF${activePreset.colorHex.replaceAll('#', '')}', radix: 16));
                      return SizedBox(
                        width: double.infinity,
                        height: 48.h,
                        child: ElevatedButton(
                          onPressed: isCreating.value
                              ? null
                              : () async {
                                  final name = textController.text.trim();
                                  if (name.isEmpty) return;
                                  isCreating.value = true;
                                  final newBlend = await blendService.createBlend(
                                    name: name,
                                    icon: activePreset.icon,
                                    colorHex: activePreset.colorHex,
                                  );
                                  isCreating.value = false;
                                  if (newBlend != null && sheetContext.mounted) {
                                    Navigator.pop(sheetContext);
                                    final auth = Get.isRegistered<AuthService>() ? AuthService.to : null;
                                    final userEmail = auth?.userEmail.value ?? '';
                                    if ((auth?.isLoggedIn.value ?? false) && userEmail.isNotEmpty) {
                                      Get.snackbar(
                                        'Blend Created!',
                                        'Blend code "${newBlend.code}" and invite template sent to $userEmail',
                                        snackPosition: SnackPosition.BOTTOM,
                                        backgroundColor: const Color(0xFF2C2C2C),
                                        colorText: Colors.white,
                                        icon: const Icon(Icons.mark_email_read_rounded, color: AppColors.primary),
                                        duration: const Duration(seconds: 4),
                                      );
                                    }
                                    Get.toNamed(AppRoutes.blendDetail, arguments: newBlend);
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: activeColor,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24.r),
                            ),
                            elevation: 0,
                          ),
                          child: isCreating.value
                              ? SizedBox(
                                  width: 20.w,
                                  height: 20.w,
                                  child: const CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.black,
                                  ),
                                )
                              : Text(
                                  'Create & Get Code',
                                  style: TextStyle(
                                    fontSize: 15.sp,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.black,
                                  ),
                                ),
                        ),
                      );
                    }),
                    SizedBox(height: 10.h),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showJoinBlendSheet(BuildContext context) {
    final codeController = TextEditingController();
    final blendService = Get.isRegistered<BlendService>() ? BlendService.to : Get.put(BlendService());
    final auth = Get.isRegistered<AuthService>() ? AuthService.to : null;
    final isJoining = false.obs;
    final errorMessage = ''.obs;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            systemNavigationBarColor: Color(0xFF191919),
            systemNavigationBarIconBrightness: Brightness.light,
            systemNavigationBarDividerColor: Colors.transparent,
          ),
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 18.h),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF242424), Color(0xFF141414)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1,
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ),
                    SizedBox(height: 18.h),
                    Text(
                      'Join a Friend\'s Blend',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 19.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      'Enter the 6-character code shared by your friend to blend your music together in real-time.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5.sp,
                        height: 1.35,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 12.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.person_rounded, size: 14, color: AppColors.primary),
                        SizedBox(width: 5.w),
                        Text(
                          'Joining as ${auth?.effectiveUserName ?? "Music Lover"}',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),
                    TextField(
                      controller: codeController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.characters,
                      textAlign: TextAlign.center,
                      maxLength: 6,
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 24.sp,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 8,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'CODE',
                        hintStyle: TextStyle(
                          color: Colors.white24,
                          fontSize: 24.sp,
                          letterSpacing: 8,
                          fontWeight: FontWeight.w700,
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16.r),
                          borderSide: BorderSide(
                            color: AppColors.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16.r),
                          borderSide: const BorderSide(color: AppColors.primary, width: 2),
                        ),
                      ),
                      onChanged: (val) {
                        errorMessage.value = '';
                      },
                    ),
                    Obx(() {
                      if (errorMessage.value.isNotEmpty) {
                        return Padding(
                          padding: EdgeInsets.only(top: 8.h),
                          child: Text(
                            errorMessage.value,
                            style: TextStyle(
                              color: const Color(0xFFFF5252),
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    }),
                    SizedBox(height: 22.h),
                    Obx(() {
                      return SizedBox(
                        width: double.infinity,
                        height: 48.h,
                        child: ElevatedButton(
                          onPressed: isJoining.value
                              ? null
                              : () async {
                                  final code = codeController.text.trim();
                                  if (code.length != 6) {
                                    errorMessage.value = 'Please enter a valid 6-character code.';
                                    return;
                                  }
                                  isJoining.value = true;
                                  final result = await blendService.joinBlendWithCode(
                                    code,
                                    guestName: (auth != null && !auth.isLoggedIn.value)
                                        ? auth.effectiveUserName
                                        : null,
                                  );
                                  isJoining.value = false;

                                  if (result['success'] == true && sheetContext.mounted) {
                                    Navigator.pop(sheetContext);
                                    final blend = result['blend'] as BlendModel?;
                                    if (blend != null) {
                                      Get.toNamed(AppRoutes.blendDetail, arguments: blend);
                                    }
                                  } else {
                                    errorMessage.value = result['message']?.toString() ?? 'Failed to join Blend';
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24.r),
                            ),
                            elevation: 0,
                          ),
                          child: isJoining.value
                              ? SizedBox(
                                  width: 20.w,
                                  height: 20.w,
                                  child: const CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.black,
                                  ),
                                )
                              : Text(
                                  'Join Blend',
                                  style: TextStyle(
                                    fontSize: 15.sp,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.black,
                                  ),
                                ),
                        ),
                      );
                    }),
                    SizedBox(height: 10.h),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }


  void _showCreatePlaylistSheet(BuildContext context) {
    final textController = TextEditingController();
    final selectedIcon = 'music_note'.obs;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (bottomSheetContext) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            systemNavigationBarColor: Color(0xFF191919),
            systemNavigationBarIconBrightness: Brightness.light,
            systemNavigationBarDividerColor: Colors.transparent,
          ),
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(bottomSheetContext).viewInsets.bottom,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF191919),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
              ),
              child: SafeArea(
                top: false,
                bottom: true,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 16.h),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 38.w,
                            height: 4.h,
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(2.r),
                            ),
                          ),
                        ),
                        SizedBox(height: 18.h),
                        Text(
                          'Create Playlist',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 18.h),
                        // Live Icon Preview
                        Center(
                          child: Obx(() {
                            final iconKey = selectedIcon.value;
                            return Container(
                              width: 72.w,
                              height: 72.w,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: PlaylistIconHelper.getGradient(iconKey),
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(10.r),
                                boxShadow: [
                                  BoxShadow(
                                    color: PlaylistIconHelper.getGradient(iconKey)
                                        .first
                                        .withValues(alpha: 0.4),
                                    blurRadius: 16.r,
                                    offset: Offset(0, 6.h),
                                  ),
                                ],
                              ),
                              child: Icon(
                                PlaylistIconHelper.getIcon(iconKey),
                                color: Colors.white,
                                size: 36.sp,
                              ),
                            );
                          }),
                        ),
                        SizedBox(height: 20.h),
                        // Name TextField
                        TextField(
                          controller: textController,
                          autofocus: true,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w600,
                          ),
                          cursorColor: AppColors.primary,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.surfaceLight,
                            hintText:
                                'My Playlist #${controller.customPlaylists.length + 1}',
                            hintStyle: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 14.5.sp,
                              fontWeight: FontWeight.w400,
                            ),
                            contentPadding:
                                EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8.r),
                              borderSide: BorderSide.none,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                CupertinoIcons.clear_circled_solid,
                                color: AppColors.textMuted,
                              ),
                              onPressed: () => textController.clear(),
                            ),
                          ),
                        ),
                        SizedBox(height: 20.h),
                        Text(
                          'Choose an icon',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 10.h),
                        // Icon Selection Row
                        SizedBox(
                          height: 58.h,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: PlaylistIconHelper.icons.keys.length,
                            separatorBuilder: (context, index) =>
                                SizedBox(width: 10.w),
                            itemBuilder: (context, index) {
                              final key =
                                  PlaylistIconHelper.icons.keys.elementAt(index);
                              return Obx(() {
                                final isSelected = selectedIcon.value == key;
                                final gradient =
                                    PlaylistIconHelper.getGradient(key);

                                return GestureDetector(
                                  onTap: () => selectedIcon.value = key,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    width: 52.w,
                                    height: 52.w,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: gradient,
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(10.r),
                                      border: isSelected
                                          ? Border.all(
                                              color: Colors.white, width: 2.5)
                                          : null,
                                    ),
                                    child: Icon(
                                      PlaylistIconHelper.getIcon(key),
                                      color: Colors.white,
                                      size: 24.sp,
                                    ),
                                  ),
                                );
                              });
                            },
                          ),
                        ),
                        SizedBox(height: 28.h),
                        // Action buttons: Cancel and Create
                        Row(
                          children: [
                            Expanded(
                              child: TextButton(
                                onPressed: () => Navigator.pop(bottomSheetContext),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.symmetric(vertical: 13.h),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24.r),
                                  ),
                                ),
                                child: Text(
                                  'Cancel',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 14.5.sp,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () async {
                                  final name = textController.text.trim();
                                  Navigator.pop(bottomSheetContext);
                                  await controller.createCustomPlaylist(
                                    name,
                                    selectedIcon.value,
                                  );
                                  Get.snackbar(
                                    'Playlist Created',
                                    'Added to Your Library',
                                    snackPosition: SnackPosition.BOTTOM,
                                    backgroundColor: AppColors.surfaceLight,
                                    colorText: AppColors.textPrimary,
                                    duration: const Duration(seconds: 2),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  padding: EdgeInsets.symmetric(vertical: 13.h),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24.r),
                                  ),
                                ),
                                child: Text(
                                  'Create',
                                  style: TextStyle(
                                    color: Colors.black,
                                    fontSize: 14.5.sp,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showPlaylistOptions(BuildContext context, PlaylistModel playlist) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            systemNavigationBarColor: Color(0xFF1F1F1F),
            systemNavigationBarIconBrightness: Brightness.light,
            systemNavigationBarDividerColor: Colors.transparent,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF1F1F1F),
              borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
            ),
            child: SafeArea(
              top: false,
              bottom: true,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 20.h),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      playlist.name,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 14.h),
                    ListTile(
                      leading:
                          const Icon(CupertinoIcons.trash, color: Colors.redAccent),
                      title: const Text('Delete Playlist',
                          style: TextStyle(color: Colors.redAccent)),
                      onTap: () async {
                        Navigator.pop(bottomSheetContext);
                        await controller.deleteCustomPlaylist(playlist.id);
                        Get.snackbar(
                          'Deleted',
                          'Playlist "${playlist.name}" removed',
                          snackPosition: SnackPosition.BOTTOM,
                          backgroundColor: AppColors.surfaceLight,
                          colorText: AppColors.textPrimary,
                          duration: const Duration(seconds: 2),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
