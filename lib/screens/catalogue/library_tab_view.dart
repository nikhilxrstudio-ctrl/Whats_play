part of '../music_catalogue_screen.dart';

extension _LibraryTabView on _MusicCatalogueScreenState {
  Widget _buildLibraryView(BuildContext context) {
    return Obx(() {
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final isDetailView = child.key == const ValueKey('liked_songs_detail') ||
              (child.key is ValueKey<String> &&
                  (child.key as ValueKey<String>).value.startsWith('custom_playlist'));
          return SlideTransition(
            position: Tween<Offset>(
              begin: isDetailView ? const Offset(1.0, 0.0) : const Offset(-0.3, 0.0),
              end: Offset.zero,
            ).animate(animation),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
        child: controller.isViewingLikedSongs.value
            ? KeyedSubtree(
                key: const ValueKey('liked_songs_detail'),
                child: _buildLikedSongsDetailView(),
              )
            : controller.activeCustomPlaylist.value != null
                ? KeyedSubtree(
                    key: ValueKey(
                        'custom_playlist_${controller.activeCustomPlaylist.value!.id}'),
                    child: _buildCustomPlaylistDetailView(
                        controller.activeCustomPlaylist.value!),
                  )
                : KeyedSubtree(
                    key: const ValueKey('library_overview'),
                    child: _buildLibraryOverview(),
                  ),
      );
    });
  }



  Widget _buildLikedSongsDetailView() => const LikedSongsContent();



  Widget _buildCustomPlaylistDetailView(PlaylistModel playlist) {
    final playerCtrl = Get.isRegistered<PlayerController>()
        ? Get.find<PlayerController>()
        : null;

    final gradient = PlaylistIconHelper.getGradient(playlist.iconKey);
    final icon = PlaylistIconHelper.getIcon(playlist.iconKey);

    return Obx(() {
      final tracks = controller.activePlaylistTracks;
      final currentPlaylist =
          controller.activeCustomPlaylist.value ?? playlist;

      return Column(
        children: [
          // Large Custom Playlist Header
          Builder(
            builder: (innerContext) => Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.paddingOf(innerContext).top + 10.h,
                left: 16.w,
                right: 16.w,
                bottom: 10.h,
              ),
              child: Row(
              children: [
                Container(
                  width: 80.w,
                  height: 80.w,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: gradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(8.r),
                    boxShadow: [
                      BoxShadow(
                        color: gradient.first.withValues(alpha: 0.35),
                        blurRadius: 12.r,
                        offset: Offset(0, 4.h),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      color: Colors.white,
                      size: 38.sp,
                    ),
                  ),
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentPlaylist.name,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        '${tracks.length} ${tracks.length == 1 ? 'song' : 'songs'}',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (tracks.isNotEmpty && playerCtrl != null)
                  GestureDetector(
                    onTap: () {
                      playerCtrl.playTrack(
                        tracks.first,
                        queue: tracks,
                      );
                      Get.toNamed(AppRoutes.player, arguments: tracks.first);
                    },
                    child: Container(
                      width: 48.w,
                      height: 48.w,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          CupertinoIcons.play_fill,
                          color: Colors.black,
                          size: 24.sp,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ),
          SizedBox(height: 8.h),
          // Custom Playlist Tracks List or Empty Placeholder
          Expanded(
            child: controller.isLoadingPlaylistTracks.value
                ? const Center(
                    child: CircularProgressIndicator(
                      valueColor:
                          AlwaysStoppedAnimation<Color>(AppColors.primary),
                    ),
                  )
                : tracks.isEmpty
                    ? Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 32.w),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                icon,
                                size: 52.sp,
                                color: AppColors.textMuted,
                              ),
                              SizedBox(height: 14.h),
                              Text(
                                'No songs in this collection yet',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 6.h),
                              Text(
                                'Add songs by tapping ⋮ on any track in Liked Songs, Search, or long-pressing in the music player screen.',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12.5.sp,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : Builder(
                        builder: (innerContext) => ListView.builder(
                          padding: EdgeInsets.only(
                            top: 4.h,
                            bottom:
                                4.h + MediaQuery.paddingOf(innerContext).bottom,
                          ),
                          itemCount: tracks.length,
                          itemBuilder: (context, index) {
                            final track = tracks[index];
                            return MusicTrackCard(
                              track: track,
                              onTap: () {
                                if (playerCtrl != null) {
                                  playerCtrl.playTrack(
                                    track,
                                    queue: tracks,
                                  );
                                }
                                Get.toNamed(AppRoutes.player, arguments: track);
                              },
                              onMoreTap: () => TrackOptionsSheet.show(
                                context,
                                track,
                                currentPlaylistId: currentPlaylist.id,
                                onOpenCreatePlaylist: () =>
                                    _showCreatePlaylistSheet(context),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      );
    });
  }



  Widget _buildLibraryUpdateTile() {
    if (!Get.isRegistered<AppUpdateService>()) {
      return const SizedBox.shrink();
    }
    final updateService = AppUpdateService.to;

    return Obx(() {
      final hasUpdate = updateService.isUpdateAvailable.value;
      final latest = updateService.latestUpdate.value;
      if (!hasUpdate || latest == null) {
        return const SizedBox.shrink();
      }

      final stage = updateService.updateStage.value;
      final progress = updateService.updateDownloadProgress.value.clamp(0.0, 1.0);
      final percent = (progress * 100).round();
      final isDownloading = stage == AppUpdateInstallStage.downloading;

      final subtitle = switch (stage) {
        AppUpdateInstallStage.downloading =>
          'Downloading in-app ($percent%) • Tap to view progress',
        AppUpdateInstallStage.downloaded =>
          'Update APK ready • Tap to install now',
        AppUpdateInstallStage.permissionRequired =>
          'Install permission required • Tap to continue',
        AppUpdateInstallStage.error =>
          'Update paused • Tap to retry download',
        AppUpdateInstallStage.ready =>
          '${latest.formattedSize} • Tap to update app in-app',
      };

      return Container(
        margin: EdgeInsets.only(bottom: 14.h),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.primary.withValues(alpha: 0.22),
              const Color(0xFF1F2B22),
              const Color(0xFF181818),
            ],
          ),
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.45),
            width: 1.2.w,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14.r),
            onTap: () {
              HapticFeedback.lightImpact();
              updateService.openUpdateSheet();
            },
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
              child: Row(
                children: [
                  Container(
                    width: 40.w,
                    height: 40.w,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(11.r),
                    ),
                    child: Icon(
                      Icons.system_update_rounded,
                      color: AppColors.primary,
                      size: 21.sp,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Update Available • ${latest.displayVersion}',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13.5.sp,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 10.w),
                  if (isDownloading)
                    SizedBox(
                      width: 22.w,
                      height: 22.w,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        value: progress > 0 ? progress : null,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.primary,
                        ),
                        backgroundColor: Colors.white.withValues(alpha: 0.15),
                      ),
                    )
                  else
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 5.h,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(100.r),
                      ),
                      child: Text(
                        stage == AppUpdateInstallStage.downloaded
                            ? 'Install'
                            : 'Update',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }


  Widget _buildLibraryOverview() {
    final playerCtrl = Get.isRegistered<PlayerController>()
        ? Get.find<PlayerController>()
        : null;

    return Obx(() {
      final currentFilter = controller.selectedLibraryFilter.value;

      final isEmptyAiPlaylists = currentFilter == 'AI Playlists' &&
          !controller.customPlaylists.any((pl) => pl.iconKey == 'ai_mood');

      return Builder(
        builder: (innerContext) {
          final topInset = MediaQuery.paddingOf(innerContext).top + 14.h;
          return NestedScrollView(
            controller: _libraryScrollController,
            physics: isEmptyAiPlaylists
                ? const NeverScrollableScrollPhysics()
                : const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(
                    top: topInset,
                    left: 16.w,
                    right: 16.w,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // In-App Update Tile (shown in Your Library when an update is available)
                      _buildLibraryUpdateTile(),

                      // Category Pills: Playlists, AI Playlists, Blends, History, Downloaded, Artists
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: [
                            _buildLibraryPill(
                              'Playlists',
                              isSelected: currentFilter == 'Playlists',
                              onTap: () =>
                                  controller.selectLibraryFilter('Playlists'),
                            ),
                            SizedBox(width: 8.w),
                            _buildLibraryPill(
                              'AI Playlists',
                              isSelected: currentFilter == 'AI Playlists',
                              onTap: () =>
                                  controller.selectLibraryFilter('AI Playlists'),
                            ),
                            SizedBox(width: 8.w),
                            _buildLibraryPill(
                              'Blends',
                              isSelected: currentFilter == 'Blends',
                              onTap: () =>
                                  controller.selectLibraryFilter('Blends'),
                            ),
                            SizedBox(width: 8.w),
                            _buildLibraryPill(
                              'History',
                              isSelected: currentFilter == 'History',
                              onTap: () =>
                                  controller.selectLibraryFilter('History'),
                            ),
                            SizedBox(width: 8.w),
                            _buildLibraryPill(
                              'Downloaded',
                              isSelected: currentFilter == 'Downloaded',
                              onTap: () =>
                                  controller.selectLibraryFilter('Downloaded'),
                            ),
                            SizedBox(width: 8.w),
                            _buildLibraryPill(
                              'Artists',
                              isSelected: currentFilter == 'Artists',
                              onTap: () =>
                                  controller.selectLibraryFilter('Artists'),
                            ),
                          ],
                        ),
                      ),
                      if (Get.isRegistered<MusicLanguageService>())
                        Obx(() {
                          final langs = MusicLanguageService.to.selectedLanguages;
                          if (langs.isEmpty) return const SizedBox.shrink();
                          return Padding(
                            padding: EdgeInsets.only(top: 10.h),
                            child: GestureDetector(
                              onTap: () => controller.changeTab(3),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.language_rounded,
                                    size: 14.sp,
                                    color: AppColors.textMuted,
                                  ),
                                  SizedBox(width: 6.w),
                                  Expanded(
                                    child: Text(
                                      'Languages: ${MusicLanguageService.to.displaySummary}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 11.5.sp,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      SizedBox(height: 16.h),
                    ],
                  ),
                ),
              ),
            ],
            body: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: MediaQuery.removePadding(
                context: innerContext,
                removeTop: true,
                child: currentFilter == 'AI Playlists'
                    ? _buildAiPlaylistsSection()
                    : currentFilter == 'Blends'
                        ? _buildBlendsSection()
                        : currentFilter == 'Artists'
                            ? _buildFollowedArtistsSection()
                            : currentFilter == 'History'
                                ? _buildHistorySection(playerCtrl)
                                : currentFilter == 'Downloaded'
                                    ? _buildDownloadedSection(playerCtrl)
                                    : _buildPlaylistsSection(playerCtrl),
              ),
            ),
          );
        },
      );
    });
  }



  Widget _buildAiPlaylistsSection() {
    return Obx(() {
      final aiPlaylists = controller.customPlaylists
          .where((pl) => pl.iconKey == 'ai_mood')
          .toList();

      final generateButton = Padding(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => MoodPlaylistSheet.show(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
              padding: EdgeInsets.symmetric(vertical: 11.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22.r),
              ),
              elevation: 0,
            ),
            icon: Icon(
              CupertinoIcons.sparkles,
              size: 17.sp,
              color: Colors.black,
            ),
            label: Text(
              'Generate AI Playlist',
              style: TextStyle(
                fontSize: 13.5.sp,
                fontWeight: FontWeight.w800,
                color: Colors.black,
              ),
            ),
          ),
        ),
      );

      if (aiPlaylists.isEmpty) {
        return Column(
          children: [
            generateButton,
            Expanded(
              child: Container(
                width: double.infinity,
                height: double.infinity,
                margin: EdgeInsets.only(top: 6.h, bottom: 16.h),
                padding: EdgeInsets.all(20.w),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      CupertinoIcons.sparkles,
                      color: AppColors.primary,
                      size: 32.sp,
                    ),
                    SizedBox(height: 10.h),
                    Text(
                      'No AI Playlists Yet',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      'Tap "Generate AI Playlist" above to create a custom mood mix and save it here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5.sp,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }

      return ListView(
        physics: const BouncingScrollPhysics(),
        children: [
          generateButton,
          SizedBox(height: 6.h),
          ...aiPlaylists.map((pl) {
              return ListTile(
                contentPadding: EdgeInsets.zero,
                splashColor: Colors.transparent,
                hoverColor: Colors.transparent,
                focusColor: Colors.transparent,
                leading: Container(
                  width: 52.w,
                  height: 52.w,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: PlaylistIconHelper.getGradient(pl.iconKey),
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  child: Icon(
                    PlaylistIconHelper.getIcon(pl.iconKey),
                    color: Colors.white,
                    size: 24.sp,
                  ),
                ),
                title: Text(
                  pl.name,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.5.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'AI Playlist • ${pl.songCount} ${pl.songCount == 1 ? 'song' : 'songs'}',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.sp,
                  ),
                ),
                trailing: IconButton(
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: AppColors.textMuted,
                    size: 18.sp,
                  ),
                  onPressed: () {
                    final ctx = Get.overlayContext ?? Get.context;
                    if (ctx != null) _showPlaylistOptions(ctx, pl);
                  },
                ),
                onTap: () => controller.openCustomPlaylist(pl),
              );
            }),
        ],
      );
    });
  }

  Widget _buildPlaylistsSection(PlayerController? playerCtrl) {
    return Obx(() {
      final items = <String, Widget>{};

      if (playerCtrl != null) {
        final likedCount = playerCtrl.likedTracks.length;
        items['liked'] = ListTile(
          contentPadding: EdgeInsets.zero,
          splashColor: Colors.transparent,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          leading: Container(
            width: 52.w,
            height: 52.w,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF450AF5), Color(0xFFC4EFD9)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(4.r),
            ),
            child: Icon(
              CupertinoIcons.heart_fill,
              color: Colors.white,
              size: 24.sp,
            ),
          ),
          title: Text(
            'Liked Songs',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14.5.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            'Playlist • $likedCount ${likedCount == 1 ? 'song' : 'songs'}',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.sp,
            ),
          ),
          trailing: Icon(
            CupertinoIcons.chevron_right,
            color: AppColors.textMuted,
            size: 16.sp,
          ),
          onTap: () => Get.to(
            () => const LikedSongsScreen(),
            transition: Transition.cupertino,
          ),
        );

        final dlCount = playerCtrl.downloadedTracks.length;
        items['downloaded'] = ListTile(
          contentPadding: EdgeInsets.zero,
          splashColor: Colors.transparent,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          leading: Container(
            width: 52.w,
            height: 52.w,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF009688), Color(0xFF1DB954)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(4.r),
            ),
            child: Icon(
              CupertinoIcons.arrow_down_circle_fill,
              color: Colors.white,
              size: 24.sp,
            ),
          ),
          title: Text(
            'Downloaded Songs',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14.5.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            'Playlist • $dlCount ${dlCount == 1 ? 'song' : 'songs'}',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.sp,
            ),
          ),
          trailing: Icon(
            CupertinoIcons.chevron_right,
            color: AppColors.textMuted,
            size: 16.sp,
          ),
          onTap: () => controller.selectLibraryFilter('Downloaded'),
        );
      }

      final historyCount = controller.listeningHistory.length;
      items['history'] = ListTile(
        contentPadding: EdgeInsets.zero,
        splashColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        leading: Container(
          width: 52.w,
          height: 52.w,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E88E5), Color(0xFF42A5F5)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(4.r),
          ),
          child: Icon(
            CupertinoIcons.clock_fill,
            color: Colors.white,
            size: 24.sp,
          ),
        ),
        title: Text(
          'Listening History',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14.5.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'History • $historyCount ${historyCount == 1 ? 'song played' : 'songs played'}',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.sp,
          ),
        ),
        trailing: Icon(
          CupertinoIcons.chevron_right,
          color: AppColors.textMuted,
          size: 16.sp,
        ),
        onTap: () => controller.selectLibraryFilter('History'),
      );

      for (final pl in controller.customPlaylists) {
        items['custom:${pl.id}'] = ListTile(
          contentPadding: EdgeInsets.zero,
          splashColor: Colors.transparent,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          leading: Container(
            width: 52.w,
            height: 52.w,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: PlaylistIconHelper.getGradient(pl.iconKey),
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(4.r),
            ),
            child: Icon(
              PlaylistIconHelper.getIcon(pl.iconKey),
              color: Colors.white,
              size: 24.sp,
            ),
          ),
          title: Text(
            pl.name,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14.5.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            'Playlist • ${pl.songCount} ${pl.songCount == 1 ? 'song' : 'songs'}',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.sp,
            ),
          ),
          trailing: IconButton(
            icon: Icon(
              Icons.more_vert_rounded,
              color: AppColors.textMuted,
              size: 18.sp,
            ),
            onPressed: () {
              final ctx = Get.overlayContext ?? Get.context;
              if (ctx != null) _showPlaylistOptions(ctx, pl);
            },
          ),
          onTap: () => controller.openCustomPlaylist(pl),
        );
      }

      for (final artist in controller.followedArtists) {
        items['artist:${artist.id}'] = ListTile(
          contentPadding: EdgeInsets.zero,
          splashColor: Colors.transparent,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(26.r),
            child: SizedBox(
              width: 52.w,
              height: 52.w,
              child: artist.imageUrl != null && artist.imageUrl!.isNotEmpty
                  ? Image.network(
                      artist.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: AppColors.surfaceLight,
                        child: Icon(
                          CupertinoIcons.person_fill,
                          color: AppColors.textMuted,
                        ),
                      ),
                    )
                  : Container(
                      color: AppColors.surfaceLight,
                      child: Icon(
                        CupertinoIcons.person_fill,
                        color: AppColors.textMuted,
                      ),
                    ),
            ),
          ),
          title: Text(
            artist.name,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14.5.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            'Artist • Following',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.sp,
            ),
          ),
          trailing: Icon(
            CupertinoIcons.chevron_right,
            color: AppColors.textMuted,
            size: 16.sp,
          ),
          onTap: () {
            Get.toNamed(AppRoutes.artist, arguments: artist);
          },
        );
      }

      for (final artist in controller.featuredArtists.take(4)) {
        items['featured:${artist.id}'] = ListTile(
          contentPadding: EdgeInsets.zero,
          splashColor: Colors.transparent,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(4.r),
            child: SizedBox(
              width: 52.w,
              height: 52.w,
              child: artist.imageUrl != null
                  ? Image.network(
                      artist.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: AppColors.surfaceLight,
                        child: Icon(
                          CupertinoIcons.person_fill,
                          color: AppColors.textMuted,
                        ),
                      ),
                    )
                  : Container(color: AppColors.surfaceLight),
            ),
          ),
          title: Text(
            '${artist.name} Hits',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14.5.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            'Artist • Official Mix',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.sp,
            ),
          ),
          onTap: () {
            Get.toNamed(AppRoutes.artist, arguments: artist);
          },
        );
      }

      // Apply user's saved order while keeping pinned items locked at the top
      // and any newly added items at the end.
      final defaultKeys = items.keys.toList();
      final savedOrder = controller.libraryItemOrder;
      final pinnedSet = controller.pinnedLibraryItems.toSet();
      final combinedKeys = <String>[
        for (final key in savedOrder)
          if (items.containsKey(key)) key,
        for (final key in defaultKeys)
          if (!savedOrder.contains(key)) key,
      ];
      final orderedKeys = <String>[
        for (final key in combinedKeys)
          if (pinnedSet.contains(key)) key,
        for (final key in combinedKeys)
          if (!pinnedSet.contains(key)) key,
      ];

      return Builder(
        builder: (innerContext) => ReorderableListView.builder(
          buildDefaultDragHandles: false,
          padding: EdgeInsets.only(
            bottom: 16.h + MediaQuery.paddingOf(innerContext).bottom,
          ),
          itemCount: orderedKeys.length,
          onReorderStart: (_) => HapticFeedback.lightImpact(),
          onReorder: (oldIndex, newIndex) {
            HapticFeedback.selectionClick();
            controller.reorderLibraryItems(oldIndex, newIndex, orderedKeys);
          },
          proxyDecorator: (child, index, animation) {
            return Material(
              color: AppColors.surfaceHighlight,
            elevation: 8,
            shadowColor: Colors.black.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(10.r),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.45),
                  width: 1,
                ),
              ),
              child: child,
            ),
          );
        },
        itemBuilder: (context, index) {
          final key = orderedKeys[index];
          final isPinned = pinnedSet.contains(key);

          return GestureDetector(
            key: ValueKey('lib_item_$key'),
            onLongPress: () {
              HapticFeedback.mediumImpact();
              _showLibraryItemPinSheet(context, key, isPinned);
            },
            child: Padding(
              padding: EdgeInsets.only(bottom: 6.h),
              child: Row(
                children: [
                  if (isPinned)
                    Padding(
                      padding: EdgeInsets.only(right: 6.w),
                      child: Icon(
                        CupertinoIcons.pin_fill,
                        color: AppColors.primary,
                        size: 16.sp,
                      ),
                    )
                  else
                    ReorderableDragStartListener(
                      index: index,
                      child: Padding(
                        padding: EdgeInsets.only(right: 6.w),
                        child: Icon(
                          Icons.drag_indicator_rounded,
                          color: AppColors.textMuted.withValues(alpha: 0.55),
                          size: 18.sp,
                        ),
                      ),
                    ),
                  Expanded(child: items[key]!),
                ],
              ),
            ),
          );
        },
      ),
      );
    });
  }


  Widget _buildFollowedArtistsSection() {
    return Obx(() {
      final followed = controller.followedArtists;

      if (followed.isEmpty) {
        return Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  CupertinoIcons.person_crop_circle_badge_plus,
                  size: 56.sp,
                  color: AppColors.textMuted,
                ),
                SizedBox(height: 16.h),
                Text(
                  'No artists followed yet',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  'Follow your favorite artists from their details page to see them here.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5.sp,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      }

      return Builder(
        builder: (innerContext) => ListView(
          padding: EdgeInsets.only(
            bottom: 16.h + MediaQuery.paddingOf(innerContext).bottom,
          ),
          children: [
          for (final artist in followed)
            ListTile(
              contentPadding: EdgeInsets.symmetric(vertical: 4.h),
              splashColor: Colors.transparent,
              hoverColor: Colors.transparent,
              focusColor: Colors.transparent,
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(26.r), // Circular avatar for artists
                child: SizedBox(
                  width: 52.w,
                  height: 52.w,
                  child: artist.imageUrl != null && artist.imageUrl!.isNotEmpty
                      ? Image.network(
                          artist.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            color: AppColors.surfaceLight,
                            child: Icon(CupertinoIcons.person_fill, color: AppColors.textMuted),
                          ),
                        )
                      : Container(
                          color: AppColors.surfaceLight,
                          child: Icon(CupertinoIcons.person_fill, color: AppColors.textMuted),
                        ),
                ),
              ),
              title: Text(
                artist.name,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Artist',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.sp,
                ),
              ),
              trailing: Icon(
                CupertinoIcons.chevron_right,
                color: AppColors.textMuted,
                size: 16.sp,
              ),
              onTap: () {
                Get.toNamed(AppRoutes.artist, arguments: artist);
              },
            ),
        ],
      ),
      );
    });
  }



  Widget _buildHistorySection(PlayerController? playerCtrl) {
    return Obx(() {
      final grouped = controller.groupedListeningHistory;
      if (grouped.isEmpty) {
        return Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  CupertinoIcons.clock,
                  size: 56.sp,
                  color: AppColors.textMuted,
                ),
                SizedBox(height: 16.h),
                Text(
                  'No listening history yet',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  'Songs you listen to will automatically be recorded and organized here by day.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5.sp,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      }

      return Builder(
        builder: (innerContext) => ListView(
          padding: EdgeInsets.only(
            bottom: 16.h + MediaQuery.paddingOf(innerContext).bottom,
          ),
          children: [
          for (final entry in grouped.entries) ...[
            Padding(
              padding: EdgeInsets.only(top: 14.h, bottom: 6.h, left: 4.w, right: 4.w),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.calendar,
                    size: 14.sp,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 6.w),
                  Text(
                    entry.key,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${entry.value.length} ${entry.value.length == 1 ? 'song' : 'songs'}',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11.5.sp,
                    ),
                  ),
                ],
              ),
            ),
            for (final track in entry.value)
              MusicTrackCard(
                track: track,
                onTap: () {
                  if (playerCtrl != null) {
                    playerCtrl.playTrack(track, queue: entry.value);
                  }
                  Get.toNamed(AppRoutes.player, arguments: track);
                },
                onMoreTap: () => TrackOptionsSheet.show(
                  Get.overlayContext ?? Get.context,
                  track,
                ),
              ),
          ],
          SizedBox(height: 20.h),
        ],
      ),
      );
    });
  }

  Widget _buildOfflineEmptyState({
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 28.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.wifi_slash,
              size: 52.sp,
              color: AppColors.primary,
            ),
            SizedBox(height: 14.h),
            Text(
              title,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17.sp,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 6.h),
            Text(
              subtitle,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13.sp,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 18.h),
            ElevatedButton.icon(
              onPressed: () => controller.openDownloadedLibrary(),
              icon: Icon(
                CupertinoIcons.arrow_down_circle_fill,
                size: 18.sp,
              ),
              label: const Text('Go to Downloaded Songs'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.black,
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 11.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24.r),
                ),
                textStyle: TextStyle(
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDownloadedSection(PlayerController? playerCtrl) {
    if (playerCtrl == null) return const SizedBox.shrink();

    return Obx(() {
      final downloaded = playerCtrl.downloadedTracks;
      if (downloaded.isEmpty) {
        return Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  CupertinoIcons.arrow_down_circle,
                  size: 56.sp,
                  color: AppColors.textMuted,
                ),
                SizedBox(height: 16.h),
                Text(
                  'No downloaded songs yet',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  'Tap the download icon in the player or song options to listen offline anytime.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5.sp,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      }

      return Builder(
        builder: (innerContext) => ListView(
          padding: EdgeInsets.only(
            bottom: 16.h + MediaQuery.paddingOf(innerContext).bottom,
          ),
          children: [
          if (controller.isOffline.value)
            Container(
              margin: EdgeInsets.only(bottom: 10.h),
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.wifi_slash,
                    size: 16.sp,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      'Offline Mode • Playing from your downloaded library',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 4.w),
            child: Row(
              children: [
                Icon(
                  CupertinoIcons.arrow_down_circle_fill,
                  size: 14.sp,
                  color: AppColors.primary,
                ),
                SizedBox(width: 6.w),
                Text(
                  '${downloaded.length} ${downloaded.length == 1 ? 'Song' : 'Songs'} Offline',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    playerCtrl.toggleShuffle();
                    playerCtrl.playTrack(downloaded.first, queue: downloaded);
                  },
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.shuffle,
                        size: 14.sp,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        'Shuffle',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final track in downloaded)
            MusicTrackCard(
              track: track,
              onTap: () {
                playerCtrl.playTrack(track, queue: downloaded);
                Get.toNamed(AppRoutes.player, arguments: track);
              },
              onMoreTap: () => TrackOptionsSheet.show(
                Get.overlayContext ?? Get.context,
                track,
              ),
            ),
          SizedBox(height: 20.h),
        ],
      ),
      );
    });
  }

  Widget _buildLibraryPill(
    String title, {
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Text(
          title,
          style: TextStyle(
            color: isSelected ? Colors.black : AppColors.textPrimary,
            fontSize: 12.sp,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }


  Widget _buildBlendsSection() {
    final blendService = Get.isRegistered<BlendService>()
        ? BlendService.to
        : Get.put(BlendService());

    return Obx(() {
      final blends = blendService.userBlends;

      return ListView(
        physics: const BouncingScrollPhysics(),
        children: [
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8.h),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final auth = Get.isRegistered<AuthService>() ? AuthService.to : null;
                      if (auth != null && !auth.isLoggedIn.value) {
                        _showGoogleSignInBottomSheet(
                          context,
                          subtitle: 'Sign in with Google to create and host a Blend playlist with friends.',
                          onSuccess: () => _showCreateBlendSheet(context),
                        );
                        return;
                      }
                      _showCreateBlendSheet(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.black,
                      padding: EdgeInsets.symmetric(vertical: 10.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      elevation: 0,
                    ),
                    icon: Icon(Icons.add_rounded, size: 18.sp, color: Colors.black),
                    label: Text(
                      'Create Blend',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w800,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _showJoinBlendSheet(context);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                      padding: EdgeInsets.symmetric(vertical: 10.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                    ),
                    icon: Icon(Icons.tag_rounded, size: 16.sp, color: AppColors.primary),
                    label: Text(
                      'Join with Code',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),

          if (blends.isEmpty)
            _buildBlendEmptyStateCard()
          else
            ...blends.map((blend) => _buildBlendTile(blend)),
        ],
      );
    });
  }

  Widget _buildBlendTile(BlendModel blend) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        splashColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        onTap: () {
          Get.toNamed(AppRoutes.blendDetail, arguments: blend);
        },
        leading: Container(
          width: 52.w,
          height: 52.w,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: blend.gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(4.r),
          ),
          child: Center(
            child: Text(
              blend.icon,
              style: TextStyle(fontSize: 22.sp),
            ),
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                blend.name,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14.5.sp,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (blend.isOfficialBlend) ...[
              SizedBox(width: 6.w),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4.r),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.5),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      size: 11.sp,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 3.w),
                    Text(
                      'Official',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 9.5.sp,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          blend.isOfficialBlend
              ? 'Official Blend • ${blend.tracksCount} ${blend.tracksCount == 1 ? 'song' : 'songs'}'
              : 'Shared Blend • ${blend.tracksCount} ${blend.tracksCount == 1 ? 'song' : 'songs'} • ${blend.members.length} ${blend.members.length == 1 ? 'member' : 'members'}',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.sp,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Icon(
          CupertinoIcons.chevron_right,
          color: AppColors.textMuted,
          size: 16.sp,
        ),
      ),
    );
  }

  Widget _buildBlendEmptyStateCard() {
    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        children: [
          Icon(Icons.auto_awesome_rounded, size: 40.sp, color: AppColors.primary),
          SizedBox(height: 12.h),
          Text(
            'No Blends Yet',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            'Tap "Create Blend" to get a unique 6-character code, or tap "Join with Code" to connect with a friend\'s Blend.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5.sp,
              height: 1.35,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

}
