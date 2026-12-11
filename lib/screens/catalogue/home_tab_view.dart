part of '../music_catalogue_screen.dart';

extension _HomeTabView on _MusicCatalogueScreenState {
  List<Widget> _buildPinnedHomeTiles(List<String> pinnedKeys) {
    final tiles = <Widget>[];
    for (final key in pinnedKeys) {
      if (key == 'liked') {
        tiles.add(
          _buildCompactPinnedTile(
            label: 'Liked Songs',
            leading: Container(
              width: 48.w,
              height: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF450AF5), Color(0xFFC4EFD9)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Icon(
                CupertinoIcons.heart_fill,
                color: Colors.white,
                size: 20.sp,
              ),
            ),
            onTap: () => Get.to(
              () => const LikedSongsScreen(),
              transition: Transition.cupertino,
            ),
          ),
        );
      } else if (key == 'downloaded') {
        tiles.add(
          _buildCompactPinnedTile(
            label: 'Downloads',
            leading: Container(
              width: 48.w,
              height: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF009688), Color(0xFF1DB954)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Icon(
                CupertinoIcons.arrow_down_circle_fill,
                color: Colors.white,
                size: 20.sp,
              ),
            ),
            onTap: () => controller.openDownloadedLibrary(),
          ),
        );
      } else if (key == 'history') {
        tiles.add(
          _buildCompactPinnedTile(
            label: 'History',
            leading: Container(
              width: 48.w,
              height: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1E88E5), Color(0xFF42A5F5)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Icon(
                CupertinoIcons.clock_fill,
                color: Colors.white,
                size: 20.sp,
              ),
            ),
            onTap: () {
              controller.selectLibraryFilter('History');
              controller.changeTab(2);
            },
          ),
        );
      } else if (key.startsWith('custom:')) {
        final plId = key.substring('custom:'.length);
        final pl = controller.customPlaylists.firstWhereOrNull((p) => p.id == plId);
        if (pl != null) {
          tiles.add(
            _buildCompactPinnedTile(
              label: pl.name,
              leading: Container(
                width: 48.w,
                height: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: PlaylistIconHelper.getGradient(pl.iconKey),
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Icon(
                  PlaylistIconHelper.getIcon(pl.iconKey),
                  color: Colors.white,
                  size: 20.sp,
                ),
              ),
              onTap: () {
                controller.openCustomPlaylist(pl);
                controller.changeTab(2);
              },
            ),
          );
        }
      } else if (key.startsWith('artist:') || key.startsWith('featured:')) {
        final isFeatured = key.startsWith('featured:');
        final artistId = key.substring(isFeatured ? 'featured:'.length : 'artist:'.length);
        final artist = (isFeatured
                ? controller.featuredArtists
                : controller.followedArtists)
            .firstWhereOrNull((a) => a.id == artistId);
        if (artist != null) {
          tiles.add(
            _buildCompactPinnedTile(
              label: isFeatured ? '${artist.name} Hits' : artist.name,
              leading: SizedBox(
                width: 48.w,
                height: double.infinity,
                child: artist.imageUrl != null && artist.imageUrl!.isNotEmpty
                    ? Image.network(
                        artist.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: AppColors.surfaceLight,
                          child: Icon(
                            CupertinoIcons.person_fill,
                            color: AppColors.textMuted,
                            size: 20.sp,
                          ),
                        ),
                      )
                    : Container(
                        color: AppColors.surfaceLight,
                        child: Icon(
                          CupertinoIcons.person_fill,
                          color: AppColors.textMuted,
                          size: 20.sp,
                        ),
                      ),
              ),
              onTap: () => Get.toNamed(AppRoutes.artist, arguments: artist),
            ),
          );
        }
      }
    }
    return tiles;
  }

  Widget _buildCompactPinnedTile({
    required String label,
    required Widget leading,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6.r),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(6.r),
            border: Border.all(
              color: AppColors.cardBorder,
              width: 0.8,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(5.r),
                ),
                child: leading,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(right: 6.w),
                child: Icon(
                  CupertinoIcons.pin_fill,
                  color: AppColors.primary,
                  size: 11.sp,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tab 0: Home Music Catalogue View
  /// Tab 0: Home Music Catalogue View (Full Page Scrolling with Sticky Category Bar)
  Widget _buildHomeView(BuildContext context) {
    return Builder(
      builder: (innerContext) => RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.surfaceLight,
        edgeOffset: MediaQuery.paddingOf(innerContext).top,
        onRefresh: () => controller.refreshCatalogue(),
        child: CustomScrollView(
          controller: _homeScrollController,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(height: MediaQuery.paddingOf(innerContext).top),
            ),

            // 1. Spotify-Style Featured Artist, Liked Songs & Favorite Categories Quick-Access Grid (Shown on 'All')
            Obx(() {
              if (controller.selectedCategory.value != 'All') {
                return const SliverToBoxAdapter(child: SizedBox.shrink());
              }
              final pinnedKeys = controller.pinnedLibraryItems.toList();
              final pinnedTiles = _buildPinnedHomeTiles(pinnedKeys);
              final likedIsPinned = pinnedKeys.contains('liked');
              return SliverToBoxAdapter(
                child: SpotifyArtistSelector(
                  artists: controller.featuredArtists,
                  selectedArtist: controller.selectedArtist.value,
                  favoriteCategories: controller.userOnboardingGenres,
                  selectedCategory: controller.selectedCategory.value,
                  pinnedTiles: pinnedTiles,
                  onArtistSelected: (artist) {
                    Get.toNamed(AppRoutes.artist, arguments: artist);
                  },
                  onCategorySelected: (category) {
                    controller.selectCategory(category);
                  },
                  onLikedSongsSelected: likedIsPinned
                      ? null
                      : () => Get.to(
                            () => const LikedSongsScreen(),
                            transition: Transition.cupertino,
                          ),
                ),
              );
            }),

            // 3. Horizontal Genre / Category Filter Bar that scrolls behind the glass AppBar
            SliverToBoxAdapter(
              child: Obx(() => SizedBox(
                    height: 46.h,
                    child: CategorySelectorBar(
                      categories: controller.categories,
                      selectedCategory: controller.selectedCategory.value,
                      onCategorySelected: (category) =>
                          controller.selectCategory(category),
                    ),
                  )),
            ),

          // Suggested for You Shelf (Built from repeat listening & user history, shown on 'All')
          Obx(() {
            if (controller.selectedCategory.value != 'All' ||
                controller.suggestedTracks.isEmpty) {
              return const SliverToBoxAdapter(child: SizedBox.shrink());
            }
            return SliverToBoxAdapter(
              child: _buildSuggestedShelf(),
            );
          }),

          // 3. Main Body Content (Loading / Error / Empty / SliverList)
          Obx(() {
            if (controller.isOffline.value && controller.tracks.isEmpty) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: _buildOfflineEmptyState(
                  title: "You're offline",
                  subtitle:
                      'Connect to the internet to stream music, or listen to your downloaded songs anytime.',
                ),
              );
            }

            if (controller.isLoading) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: LoadingView(
                  message:
                      'Loading ${controller.selectedCategory.value} tracks...',
                ),
              );
            }

            if (controller.isError) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  message: controller.errorMessage.value,
                  onRetry: () => controller.fetchTracks(forceRefresh: true),
                ),
              );
            }

            if (controller.isEmpty) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  onRefresh: () => controller.fetchTracks(forceRefresh: true),
                ),
              );
            }

            final allTracks = controller.tracks;
            final isExpanded = controller.isAllSongsExpanded.value;
            final isFilteringCategory = controller.selectedCategory.value != 'All';
            final displayCount = (isFilteringCategory || isExpanded || allTracks.length <= 10)
                ? allTracks.length
                : 10;

            return SliverMainAxisGroup(
              slivers: [
                // Category / All Songs Section Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 6.h),
                    child: Row(
                      children: [
                        Text(
                          isFilteringCategory
                              ? '${controller.selectedCategory.value} Songs'
                              : 'All Songs',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          '• ${allTracks.length}',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Songs List (max 10 initially on All, expands when See more is clicked; all shown when filtering)
                SliverPadding(
                  padding: EdgeInsets.symmetric(vertical: 4.h),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final track = allTracks[index];
                        return Obx(() {
                          final verification =
                              controller.audioVerifications[track.trackId];
                          final isVerifying =
                              controller.verifyingTrackIds.contains(track.trackId);

                          return MusicTrackCard(
                            track: track,
                            verification: verification,
                            isVerifying: isVerifying,
                            onVerifyPressed: () => controller.verifyAudio(track),
                            onTap: () {
                              if (Get.isRegistered<PlayerController>()) {
                                final playerCtrl = Get.find<PlayerController>();
                                playerCtrl.playTrack(
                                  track,
                                  queue: allTracks,
                                );
                              }
                              Get.toNamed(AppRoutes.player, arguments: track);
                            },
                          );
                        });
                      },
                      childCount: displayCount,
                    ),
                  ),
                ),

                // See more / Show less toggle button if more than 10 tracks on All view
                if (allTracks.length > 10 && !isFilteringCategory)
                  SliverToBoxAdapter(
                    child: Center(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: controller.toggleExpandAllSongs,
                        child: Container(
                          margin: EdgeInsets.only(top: 8.h, bottom: 12.h),
                          padding: EdgeInsets.symmetric(
                            horizontal: 18.w,
                            vertical: 7.h,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceLight,
                            borderRadius: BorderRadius.circular(20.r),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isExpanded
                                    ? 'Show less'
                                    : 'See more (${allTracks.length - 10} more songs)',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 12.5.sp,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(width: 6.w),
                              Icon(
                                isExpanded
                                    ? CupertinoIcons.chevron_up
                                    : CupertinoIcons.chevron_down,
                                color: AppColors.primary,
                                size: 13.sp,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // Trending Songs Shelf (placed right after All Songs section!)
                if (controller.selectedCategory.value == 'All' &&
                    controller.trendingTracks.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _buildTrendingShelf(),
                  ),

                // New Releases Shelf (Brand new drops & fresh arrivals)
                if (controller.selectedCategory.value == 'All' &&
                    controller.newReleases.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _buildNewReleasesShelf(),
                  ),

                // Top Charts: India Top 50 Ranked List Section
                if (controller.selectedCategory.value == 'All' &&
                    controller.topCharts.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _buildTopChartsRankedSection(),
                  ),

                // Romantic Melodies Shelf (Love & Soul Hits)
                if (controller.selectedCategory.value == 'All' &&
                    controller.romanticTracks.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _buildRomanticShelf(),
                  ),

                // Party & Dance Anthems Shelf (Club bangers & high energy hits)
                if (controller.selectedCategory.value == 'All' &&
                    controller.partyTracks.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _buildPartyShelf(),
                  ),

                SliverToBoxAdapter(
                  child: Builder(
                    builder: (innerContext) => SizedBox(
                      height: 16.h + MediaQuery.paddingOf(innerContext).bottom,
                    ),
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    ),
    );
  }

  /// Horizontal Shelf displaying dynamically suggested songs based on listening history
  Widget _buildSuggestedShelf() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 8.h),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Suggested for You',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Obx(() {
                      final langSummary =
                          Get.isRegistered<MusicLanguageService>()
                              ? MusicLanguageService.to.displaySummary
                              : '';
                      final sub = controller.suggestionSubtitle.value;
                      return Text(
                        langSummary.isNotEmpty ? '$sub • $langSummary' : sub,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5.sp,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      );
                    }),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Get.toNamed(
                    AppRoutes.sectionTracks,
                    arguments: SectionTracksArgs(
                      title: 'Suggested for You',
                      subtitle: controller.suggestionSubtitle.value,
                      tracks: controller.suggestedTracks.toList(),
                      sectionType: 'suggested',
                      imageUrl: controller.suggestedTracks.isNotEmpty
                          ? controller.suggestedTracks.first.artworkUrl
                          : 'https://c.saavncdn.com/editorial/Hindi-IndiaSuperhitsTop50_20261113063216_500x500.jpg',
                    ),
                  );
                },
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
                  child: Text(
                    'See all',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 12.5.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 165.h,
          child: ListView.separated(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: controller.suggestedTracks.length,
            separatorBuilder: (context, index) => SizedBox(width: 12.w),
            itemBuilder: (context, index) {
              final track = controller.suggestedTracks[index];
              return GestureDetector(
                onTap: () {
                  if (Get.isRegistered<PlayerController>()) {
                    final playerCtrl = Get.find<PlayerController>();
                    playerCtrl.playTrack(track, queue: controller.suggestedTracks);
                  }
                  Get.toNamed(AppRoutes.player, arguments: track);
                },
                child: SizedBox(
                  width: 114.w,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6.r),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              track.artworkUrl != null &&
                                      track.artworkUrl!.isNotEmpty
                                  ? Image.network(
                                      track.artworkUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              Container(
                                        color: AppColors.surfaceLight,
                                        child: const Icon(
                                          Icons.music_note_rounded,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    )
                                  : Container(
                                      color: AppColors.surfaceLight,
                                      child: const Icon(
                                        Icons.music_note_rounded,
                                        color: AppColors.primary,
                                      ),
                                    ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: Container(
                                  height: 24.h,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.black.withValues(alpha: 0.7),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        track.title,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        track.artistName,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.sp,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Horizontal Shelf displaying Trending Songs with ranking badges (#1, #2, etc.)
  Widget _buildTrendingShelf() {
    return Obx(() {
      final list = controller.trendingTracks;
      if (list.isEmpty) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 10.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.flame_fill,
                            color: const Color(0xFFFF5722),
                            size: 18.sp,
                          ),
                          SizedBox(width: 6.w),
                          Flexible(
                            child: Text(
                              'Trending Songs',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'Top chartbusters and trending hits right now',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5.sp,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Get.toNamed(
                      AppRoutes.sectionTracks,
                      arguments: SectionTracksArgs(
                        title: 'Trending Songs',
                        subtitle: 'Top chartbusters and trending hits right now',
                        tracks: list.toList(),
                        sectionType: 'trending',
                        showRank: true,
                        imageUrl: 'https://c.saavncdn.com/editorial/Hindi-IndiaSuperhitsTop50_20261113063216_500x500.jpg',
                      ),
                    );
                  },
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
                    child: Text(
                      'See all',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 165.h,
            child: ListView.separated(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, _) => SizedBox(width: 12.w),
              itemBuilder: (context, index) {
                final track = list[index];
                final rank = index + 1;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (Get.isRegistered<PlayerController>()) {
                      Get.find<PlayerController>().playTrack(track, queue: list);
                    }
                    Get.toNamed(AppRoutes.player, arguments: track);
                  },
                  child: SizedBox(
                    width: 114.w,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Card with Artwork & Ranking Badge (#1, #2, #3, ...)
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6.r),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Container(
                                  color: AppColors.surfaceLight,
                                  child: track.artworkUrl != null &&
                                          track.artworkUrl!.isNotEmpty
                                      ? Image.network(
                                          track.artworkUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (ctx, err, stack) =>
                                              Container(
                                            color: AppColors.surfaceLight,
                                            child: const Icon(
                                              Icons.music_note_rounded,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.music_note_rounded,
                                          color: AppColors.primary,
                                        ),
                                ),
                                // Gradient shade at bottom
                                Positioned(
                                  bottom: 0,
                                  left: 0,
                                  right: 0,
                                  child: Container(
                                    height: 24.h,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Colors.black.withValues(alpha: 0.7),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                // Ranking badge (#1, #2, #3, ...)
                                Positioned(
                                  top: 6.h,
                                  left: 6.w,
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 6.w,
                                      vertical: 2.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.82),
                                      borderRadius: BorderRadius.circular(4.r),
                                      border: Border.all(
                                        color: rank <= 3
                                            ? AppColors.primary
                                            : Colors.white24,
                                        width: 1.w,
                                      ),
                                    ),
                                    child: Text(
                                      '#$rank',
                                      style: TextStyle(
                                        color: rank <= 3
                                            ? AppColors.primary
                                            : Colors.white,
                                        fontSize: 10.5.sp,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          track.title,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 1.h),
                        Text(
                          track.artistName,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.sp,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: 12.h),
        ],
      );
    });
  }

  /// Horizontal Shelf displaying brand new music drops and fresh hits ("Taaza Tunes")
  Widget _buildNewReleasesShelf() {
    return Obx(() {
      final list = controller.newReleases;
      if (list.isEmpty) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 10.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.sparkles,
                            color: const Color(0xFF00E5FF),
                            size: 18.sp,
                          ),
                          SizedBox(width: 6.w),
                          Flexible(
                            child: Text(
                              'New Releases',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'Fresh music drops and latest arrivals',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5.sp,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Get.toNamed(
                      AppRoutes.sectionTracks,
                      arguments: SectionTracksArgs(
                        title: 'New Releases',
                        subtitle: 'Fresh music drops and latest arrivals',
                        tracks: list.toList(),
                        sectionType: 'new_releases',
                        imageUrl: list.isNotEmpty
                            ? list.first.artworkUrl
                            : 'https://c.saavncdn.com/editorial/Hindi-IndiaSuperhitsTop50_20261113063216_500x500.jpg',
                      ),
                    );
                  },
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
                    child: Text(
                      'See all',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 165.h,
            child: ListView.separated(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, _) => SizedBox(width: 12.w),
              itemBuilder: (context, index) {
                final track = list[index];
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (Get.isRegistered<PlayerController>()) {
                      Get.find<PlayerController>().playTrack(track, queue: list);
                    }
                    Get.toNamed(AppRoutes.player, arguments: track);
                  },
                  child: SizedBox(
                    width: 114.w,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Card with Artwork & "NEW" Badge
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6.r),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Container(
                                  color: AppColors.surfaceLight,
                                  child: track.artworkUrl != null &&
                                          track.artworkUrl!.isNotEmpty
                                      ? Image.network(
                                          track.artworkUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (ctx, err, stack) =>
                                              Container(
                                            color: AppColors.surfaceLight,
                                            child: const Icon(
                                              Icons.music_note_rounded,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.music_note_rounded,
                                          color: AppColors.primary,
                                        ),
                                ),
                                // Gradient shade at bottom
                                Positioned(
                                  bottom: 0,
                                  left: 0,
                                  right: 0,
                                  child: Container(
                                    height: 24.h,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Colors.black.withValues(alpha: 0.7),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                // "NEW" Badge
                                Positioned(
                                  top: 6.h,
                                  left: 6.w,
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 6.w,
                                      vertical: 2.h,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [Color(0xFF00E5FF), Color(0xFF1DB954)],
                                      ),
                                      borderRadius: BorderRadius.circular(4.r),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.4),
                                          blurRadius: 4.r,
                                          offset: Offset(0, 1.h),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      'NEW',
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 9.sp,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          track.title,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 1.h),
                        Text(
                          track.artistName,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.sp,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: 12.h),
        ],
      );
    });
  }

  /// Ranked Vertical List displaying Top Charts (India Top 50) with numbered ranks (#1, #2, etc.)
  Widget _buildTopChartsRankedSection() {
    return Obx(() {
      final list = controller.topCharts;
      if (list.isEmpty) return const SizedBox.shrink();

      final topDisplayTracks = list.take(5).toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 20.h, 16.w, 10.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.chart_bar_alt_fill,
                            color: const Color(0xFFFFD700),
                            size: 18.sp,
                          ),
                          SizedBox(width: 6.w),
                          Flexible(
                            child: Text(
                              'Top Charts • India Top 50',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'The most streamed songs across the nation right now',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5.sp,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Get.toNamed(
                      AppRoutes.sectionTracks,
                      arguments: SectionTracksArgs(
                        title: 'India Superhits Top 50',
                        subtitle: 'The most streamed songs across the nation right now',
                        tracks: list.toList(),
                        sectionType: 'trending',
                        showRank: true,
                        imageUrl: 'https://c.saavncdn.com/editorial/Hindi-IndiaSuperhitsTop50_20261113063216_500x500.jpg',
                      ),
                    );
                  },
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
                    child: Text(
                      'See all',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Top 5 Ranked Song Cards
          for (int i = 0; i < topDisplayTracks.length; i++)
            MusicTrackCard(
              track: topDisplayTracks[i],
              rank: i + 1,
              onTap: () {
                if (Get.isRegistered<PlayerController>()) {
                  Get.find<PlayerController>().playTrack(
                    topDisplayTracks[i],
                    queue: list,
                  );
                }
                Get.toNamed(AppRoutes.player, arguments: topDisplayTracks[i]);
              },
              onMoreTap: () => TrackOptionsSheet.show(
                Get.overlayContext ?? Get.context,
                topDisplayTracks[i],
              ),
            ),
          // Button to view all 50 chart songs
          if (list.length > 5)
            Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Get.toNamed(
                    AppRoutes.sectionTracks,
                    arguments: SectionTracksArgs(
                      title: 'India Superhits Top 50',
                      subtitle: 'The most streamed songs across the nation right now',
                      tracks: list.toList(),
                      sectionType: 'trending',
                      showRank: true,
                      imageUrl: 'https://c.saavncdn.com/editorial/Hindi-IndiaSuperhitsTop50_20261113063216_500x500.jpg',
                    ),
                  );
                },
                child: Container(
                  margin: EdgeInsets.only(top: 8.h, bottom: 8.h),
                  padding: EdgeInsets.symmetric(
                    horizontal: 18.w,
                    vertical: 7.h,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'See all ${list.length} chartbusters',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(width: 6.w),
                      Icon(
                        CupertinoIcons.arrow_right,
                        color: AppColors.primary,
                        size: 13.sp,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          SizedBox(height: 8.h),
        ],
      );
    });
  }

  /// Horizontal Shelf displaying Romantic Melodies & love ballads
  Widget _buildRomanticShelf() {
    return Obx(() {
      final list = controller.romanticTracks;
      if (list.isEmpty) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 10.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.heart_fill,
                            color: const Color(0xFFFF2D55),
                            size: 18.sp,
                          ),
                          SizedBox(width: 6.w),
                          Flexible(
                            child: Text(
                              'Romantic Melodies',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'Heart-touching acoustic & love ballads',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5.sp,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Get.toNamed(
                      AppRoutes.sectionTracks,
                      arguments: SectionTracksArgs(
                        title: 'Romantic Melodies',
                        subtitle: 'Heart-touching acoustic & love ballads',
                        tracks: list.toList(),
                        sectionType: 'category',
                        imageUrl: 'https://c.saavncdn.com/editorial/BollywoodLoveSongs_20231129150319_500x500.jpg',
                      ),
                    );
                  },
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
                    child: Text(
                      'See all',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 165.h,
            child: ListView.separated(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, _) => SizedBox(width: 12.w),
              itemBuilder: (context, index) {
                final track = list[index];
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (Get.isRegistered<PlayerController>()) {
                      Get.find<PlayerController>().playTrack(track, queue: list);
                    }
                    Get.toNamed(AppRoutes.player, arguments: track);
                  },
                  child: SizedBox(
                    width: 114.w,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6.r),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Container(
                                  color: AppColors.surfaceLight,
                                  child: track.artworkUrl != null &&
                                          track.artworkUrl!.isNotEmpty
                                      ? Image.network(
                                          track.artworkUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (ctx, err, stack) =>
                                              Container(
                                            color: AppColors.surfaceLight,
                                            child: const Icon(
                                              Icons.music_note_rounded,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.music_note_rounded,
                                          color: AppColors.primary,
                                        ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  left: 0,
                                  right: 0,
                                  child: Container(
                                    height: 24.h,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Colors.black.withValues(alpha: 0.7),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          track.title,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 1.h),
                        Text(
                          track.artistName,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.sp,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: 12.h),
        ],
      );
    });
  }

  /// Horizontal Shelf displaying Party & Dance Anthems
  Widget _buildPartyShelf() {
    return Obx(() {
      final list = controller.partyTracks;
      if (list.isEmpty) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 10.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.bolt_fill,
                            color: const Color(0xFFFFB800),
                            size: 18.sp,
                          ),
                          SizedBox(width: 6.w),
                          Flexible(
                            child: Text(
                              'Party & Dance Anthems',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'High-voltage club bangers to turn up the mood',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5.sp,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Get.toNamed(
                      AppRoutes.sectionTracks,
                      arguments: SectionTracksArgs(
                        title: 'Party & Dance Anthems',
                        subtitle: 'High-voltage club bangers to turn up the mood',
                        tracks: list.toList(),
                        sectionType: 'category',
                        imageUrl: 'https://c.saavncdn.com/editorial/NonStopParty_20261113052024_500x500.jpg',
                      ),
                    );
                  },
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
                    child: Text(
                      'See all',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 165.h,
            child: ListView.separated(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, _) => SizedBox(width: 12.w),
              itemBuilder: (context, index) {
                final track = list[index];
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (Get.isRegistered<PlayerController>()) {
                      Get.find<PlayerController>().playTrack(track, queue: list);
                    }
                    Get.toNamed(AppRoutes.player, arguments: track);
                  },
                  child: SizedBox(
                    width: 114.w,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6.r),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Container(
                                  color: AppColors.surfaceLight,
                                  child: track.artworkUrl != null &&
                                          track.artworkUrl!.isNotEmpty
                                      ? Image.network(
                                          track.artworkUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (ctx, err, stack) =>
                                              Container(
                                            color: AppColors.surfaceLight,
                                            child: const Icon(
                                              Icons.music_note_rounded,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.music_note_rounded,
                                          color: AppColors.primary,
                                        ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  left: 0,
                                  right: 0,
                                  child: Container(
                                    height: 24.h,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Colors.black.withValues(alpha: 0.7),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          track.title,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 1.h),
                        Text(
                          track.artistName,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.sp,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: 12.h),
        ],
      );
    });
  }

  /// Tab 1: Search View (Instant Music Search + Browse Categories)
}
