part of '../music_catalogue_screen.dart';

extension _SearchTabView on _MusicCatalogueScreenState {
  Widget _buildSearchView(BuildContext context) {
    return Builder(
      builder: (innerContext) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          if (controller.searchFocusNode.hasFocus) {
            controller.searchFocusNode.unfocus();
          }
          FocusScope.of(innerContext).unfocus();
        },
        child: Padding(
          padding: EdgeInsets.only(
            top: MediaQuery.paddingOf(innerContext).top + 10.h,
            left: 16.w,
            right: 16.w,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          // Fixed Height Cupertino-Styled Search Input Bar (No Height Jumps)
          Container(
            height: 46.h,
            padding: EdgeInsets.symmetric(horizontal: 12.w),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  CupertinoIcons.search,
                  color: AppColors.textPrimary,
                  size: 20.sp,
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: TextField(
                    controller: controller.searchTextController,
                    focusNode: controller.searchFocusNode,
                    onChanged: (val) => controller.onSearchQueryChanged(val),
                    onSubmitted: (val) => controller.performSearch(val),
                    textAlignVertical: TextAlignVertical.center,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14.sp,
                    ),
                    decoration: InputDecoration(
                      hintText: 'What do you want to listen to?',
                      hintStyle: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5.sp,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                Obx(() => controller.searchQuery.value.isNotEmpty
                    ? GestureDetector(
                        onTap: () => controller.clearSearch(),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 8.h),
                          child: Icon(
                            CupertinoIcons.clear_circled_solid,
                            color: AppColors.textSecondary,
                            size: 18.sp,
                          ),
                        ),
                      )
                    : const SizedBox.shrink()),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: Obx(() {
              final isFocused = controller.isSearchFieldFocused.value;
              final hasQuery = controller.searchQuery.value.trim().isNotEmpty;
              if (!isFocused && !hasQuery) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: EdgeInsets.only(top: 10.h, bottom: 4.h),
                child: SizedBox(
                  height: 34.h,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _buildSearchFilterChip(controller, 'All', 'All'),
                      SizedBox(width: 8.w),
                      _buildSearchFilterChip(controller, 'Songs', 'Songs'),
                      SizedBox(width: 8.w),
                      _buildSearchFilterChip(controller, 'Artists', 'Artists'),
                    ],
                  ),
                ),
              );
            }),
          ),
          SizedBox(height: 10.h),
          // Content: Search Results, Suggested Songs on Focus, or Browse Categories
          Expanded(
            child: MediaQuery.removePadding(
              context: innerContext,
              removeTop: true,
              child: Obx(() {
              final Widget content;

              if (controller.isSearching.value) {
                content = const Center(
                  key: ValueKey('search_loading'),
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                );
              } else if (controller.searchQuery.value.isNotEmpty) {
                if (controller.searchResults.isEmpty) {
                  content = controller.isOffline.value
                      ? KeyedSubtree(
                          key: const ValueKey('search_offline'),
                          child: _buildOfflineEmptyState(
                            title: "You're offline",
                            subtitle:
                                'Connect to search online, or play your downloaded songs anytime.',
                          ),
                        )
                      : Center(
                          key: const ValueKey('search_empty'),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.search,
                                size: 48.sp,
                                color: AppColors.textMuted,
                              ),
                              SizedBox(height: 12.h),
                              Text(
                                'No results found for "${controller.searchQuery.value}"',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 14.sp,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        );
                } else {
                  final results = controller.searchResults.toList(growable: false);
                  content = ListView.builder(
                    key: const ValueKey('search_results'),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: results.length,
                    itemBuilder: (context, index) {
                      if (index >= results.length) {
                        return const SizedBox.shrink();
                      }
                      final track = results[index];
                      return MusicTrackCard(
                        track: track,
                        onTap: () {
                          controller.searchFocusNode.unfocus();
                          if (Get.isRegistered<PlayerController>()) {
                            final playerCtrl = Get.find<PlayerController>();
                            playerCtrl.playTrack(
                              track,
                              queue: results,
                            );
                          }
                          Get.toNamed(AppRoutes.player, arguments: track);
                        },
                      );
                    },
                  );
                }
              } else if (controller.isSearchFieldFocused.value) {
                // When keyboard / search field is active and query is empty: show suggested songs from Home!
                final suggestions = (controller.suggestedTracks.isNotEmpty
                        ? controller.suggestedTracks
                        : (controller.trendingTracks.isNotEmpty
                            ? controller.trendingTracks
                            : controller.tracks))
                    .toList(growable: false);

                content = Column(
                  key: const ValueKey('search_suggestions'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: 4.h, bottom: 8.h),
                      child: Row(
                        children: [
                          Icon(
                            CupertinoIcons.sparkles,
                            color: AppColors.primary,
                            size: 16.sp,
                          ),
                          SizedBox(width: 6.w),
                          Text(
                            'Suggested for you',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: suggestions.isEmpty
                          ? Center(
                              child: Text(
                                'Type to search songs or artists',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 13.5.sp,
                                ),
                              ),
                            )
                          : ListView.builder(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              itemCount: suggestions.length,
                              itemBuilder: (context, index) {
                                if (index < 0 || index >= suggestions.length) {
                                  return const SizedBox.shrink();
                                }
                                final track = suggestions[index];
                                return MusicTrackCard(
                                  track: track,
                                  onTap: () {
                                    controller.searchFocusNode.unfocus();
                                    if (Get.isRegistered<PlayerController>()) {
                                      final playerCtrl =
                                          Get.find<PlayerController>();
                                      playerCtrl.playTrack(
                                        track,
                                        queue: suggestions,
                                      );
                                    }
                                    Get.toNamed(AppRoutes.player,
                                        arguments: track);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                );
              } else {
                // Default Search Home: Browse All Categories
                content = Column(
                  key: const ValueKey('search_browse_all'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Browse all',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        if (Get.isRegistered<MusicLanguageService>())
                          Obx(() {
                            final summary =
                                MusicLanguageService.to.displaySummary;
                            return GestureDetector(
                              onTap: () => controller.changeTab(3),
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10.w,
                                  vertical: 4.h,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceLight,
                                  borderRadius: BorderRadius.circular(16.r),
                                  border: Border.all(
                                    color: AppColors.cardBorder,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.language_rounded,
                                      size: 13.sp,
                                      color: AppColors.textSecondary,
                                    ),
                                    SizedBox(width: 4.w),
                                    Text(
                                      summary,
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                      ],
                    ),
                    SizedBox(height: 10.h),
                    Expanded(
                      child: Builder(
                        builder: (innerContext) => GridView.count(
                          controller: _searchBrowseScrollController,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EdgeInsets.only(
                            bottom: 16.h +
                                MediaQuery.paddingOf(innerContext).bottom,
                          ),
                          crossAxisCount: 2,
                          crossAxisSpacing: 10.w,
                          mainAxisSpacing: 10.h,
                          childAspectRatio: 1.75,
                          children: [
                          _buildBrowseCard(
                            title: 'Punjabi',
                            color: const Color(0xFFBA5D07),
                            query: 'Punjabi',
                            imageUrl:
                                'https://c.saavncdn.com/editorial/PunjabiHitSongs_20261027063731_500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Bollywood',
                            color: const Color(0xFF8D67AB),
                            query: 'Bollywood',
                            imageUrl:
                                'https://c.saavncdn.com/editorial/BollywoodLoveSongs_20231129150319_500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Gujarati',
                            color: const Color(0xFFE8115B),
                            query: 'Gujarati',
                            imageUrl:
                                'https://c.saavncdn.com/editorial/Gujarati-IndiaSuperhitsTop50_20260904074620_500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Pop',
                            color: const Color(0xFF148A08),
                            query: 'Pop',
                            imageUrl:
                                'https://c.saavncdn.com/245/Hass-Hass-English-2023-20231026170517-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Hip-Hop',
                            color: const Color(0xFFBC5900),
                            query: 'Hip-Hop',
                            imageUrl:
                                'https://c.saavncdn.com/artists/Yo_Yo_Honey_Singh_004_20260811095253_500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Dance / EDM',
                            color: const Color(0xFF0D73EC),
                            query: 'Electronic',
                            imageUrl:
                                'https://c.saavncdn.com/editorial/PartyTop50_20240405105214_500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Romantic',
                            color: const Color(0xFFE91429),
                            query: 'Romantic',
                            imageUrl:
                                'https://c.saavncdn.com/artists/Arijit_Singh_004_20241118063717_500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Rock & Hits',
                            color: const Color(0xFF608108),
                            query: 'Rock',
                            imageUrl:
                                'https://c.saavncdn.com/artists/Sidhu_Moose_Wala_004_20250617183705_500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Lo-Fi & Chill',
                            color: const Color(0xFF477D95),
                            query: 'Lofi Hindi',
                            imageUrl:
                                'https://c.saavncdn.com/484/Lofi-Lovee-Hindi-2024-20240416123103-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Party',
                            color: const Color(0xFFDC148C),
                            query: 'Party Hindi',
                            imageUrl:
                                'https://c.saavncdn.com/562/Nach-Party-Hindi-2026-20261116192528-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Devotional',
                            color: const Color(0xFFD86C00),
                            query: 'Bhajan Hindi',
                            imageUrl:
                                'https://c.saavncdn.com/602/Bholenath-Sahara-Shiv-Bhajan-Hindi-2026-20260606182320-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Sad Songs',
                            color: const Color(0xFF503750),
                            query: 'Sad Hindi',
                            imageUrl:
                                'https://c.saavncdn.com/056/Sathi-Ghar-Jakar-Mat-Kahana-Desh-Bhakti-Dard-Bhara-Geet-Hindi-2023-20230929101011-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Workout',
                            color: const Color(0xFF777777),
                            query: 'Workout Punjabi',
                            imageUrl:
                                'https://c.saavncdn.com/407/Hanuman-Chalisa-Gym-Workout-Hindi-2026-20260127105003-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: '90s Retro',
                            color: const Color(0xFF8C1932),
                            query: '90s Bollywood',
                            imageUrl:
                                'https://c.saavncdn.com/629/Raja-Hindustani-Hindi-1996-20240408213804-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Ghazals',
                            color: const Color(0xFF4B6B3C),
                            query: 'Ghazal',
                            imageUrl:
                                'https://c.saavncdn.com/845/Geet-Ghazal-Collection-Hindi-2020-20250820204803-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Sufi',
                            color: const Color(0xFF1E3264),
                            query: 'Sufi Hindi',
                            imageUrl:
                                'https://c.saavncdn.com/875/World-Sufi-Spirit-Festival-Kavita-Seth-Hindi-2015-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Tamil',
                            color: const Color(0xFF006450),
                            query: 'Tamil Hits',
                            imageUrl:
                                'https://c.saavncdn.com/823/Jailer-2-Tamil-2026-20261114125806-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Telugu',
                            color: const Color(0xFFAF2896),
                            query: 'Telugu Hits',
                            imageUrl:
                                'https://c.saavncdn.com/514/Idharammayilatho-2013-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Haryanvi',
                            color: const Color(0xFFB02897),
                            query: 'Haryanvi Hits',
                            imageUrl:
                                'https://c.saavncdn.com/522/Teri-Lat-Lag-Ja-Gi-Haryanvi-2022-20221109120208-500x500.jpg',
                          ),
                          _buildBrowseCard(
                            title: 'Indie',
                            color: const Color(0xFF056952),
                            query: 'Indian Indie',
                            imageUrl:
                                'https://c.saavncdn.com/492/Trending-Indie-Hits-Hindi-2023-20260513212948-500x500.jpg',
                          ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }

              return AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: content,
              );
            }),
            ),
          ),
        ],
      ),
    ),
    ),
    );
  }

  Widget _buildSearchFilterChip(MusicController controller, String label, String filterKey) {
    return Obx(() {
      final isSelected = controller.searchFilter.value == filterKey;
      return GestureDetector(
        onTap: () => controller.setSearchFilter(filterKey),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.cardBorder,
              width: 1,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.black : AppColors.textPrimary,
                fontSize: 12.5.sp,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildBrowseCard({
    required String title,
    required Color color,
    required String query,
    required String imageUrl,
  }) {
    return InkWell(
      onTap: () {
        Get.toNamed(
          AppRoutes.category,
          arguments: CategoryDetailArgs(
            title: title,
            query: query,
            color: color,
            imageUrl: imageUrl,
          ),
        );
      },
      borderRadius: BorderRadius.circular(6.r),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6.r),
        child: Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6.r),
          ),
          child: Stack(
            children: [
              // Category Title
              Padding(
                padding: EdgeInsets.all(12.w),
                child: Text(
                  title,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              // Spotify-Style Rotated Artwork in Bottom-Right Corner
              Positioned(
                bottom: -5.h,
                right: -14.w,
                child: Transform.rotate(
                  angle: 25 * 3.1415926535 / 180, // 25 degree tilt
                  child: Container(
                    width: 66.w,
                    height: 66.w,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4.r),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 8.r,
                          offset: Offset(0, 4.h),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4.r),
                      child: Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, _) => Container(
                          color: Colors.black26,
                          child: Icon(
                            Icons.music_note_rounded,
                            color: Colors.white54,
                            size: 24.sp,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tab 2: Your Library View
}
