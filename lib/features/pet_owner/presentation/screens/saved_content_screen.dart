import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/saved_bookmarks_provider.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_app_bar.dart';
import 'package:petconnect_ai/shared/widgets/widgets.dart';

typedef SavedItem = SavedBookmarkItem;

/// **Saved Content Screen**
///
/// Enables pet owners to view, manage, filter, and organize bookmarked articles,
/// lost pet alerts, community discussions, and saved adoption profiles with
/// user-scoped persistence via [savedBookmarksProvider].
class SavedContentScreen extends ConsumerStatefulWidget {
  const SavedContentScreen({super.key});

  @override
  ConsumerState<SavedContentScreen> createState() => _SavedContentScreenState();
}

class _SavedContentScreenState extends ConsumerState<SavedContentScreen> {
  static const double _maxContentWidth = 1000;

  String _selectedTab = 'Recent';
  String _searchQuery = '';
  bool _isSearching = false;
  String _selectedCategory = 'All';

  final List<String> _tabs = const ['Recent', 'By Category', 'Collections'];
  final List<String> _categories = const [
    'All',
    'Knowledge Article',
    'Lost Pet Alert',
    'Community Discussion',
    'Adoption Profile',
  ];

  void _openItem(SavedBookmarkItem item) {
    final target = item.route.trim();
    if (target.isEmpty) return;
    if (target.startsWith('/')) {
      context.go(target);
    } else {
      context.goNamed(target);
    }
  }

  void _removeBookmark(SavedBookmarkItem item) {
    final notifier = ref.read(savedBookmarksProvider.notifier);
    notifier.remove(item.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "${item.title}" from saved bookmarks.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => notifier.add(item),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final savedItems = ref.watch(savedBookmarksProvider);

    final filteredItems = savedItems.where((item) {
      final matchesQuery =
          _searchQuery.isEmpty ||
          item.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          item.description.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          item.category.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesCategory =
          _selectedTab != 'By Category' ||
          _selectedCategory == 'All' ||
          item.category == _selectedCategory;

      final matchesCollection =
          _selectedTab != 'Collections' ||
          item.category == 'Knowledge Article' ||
          item.category == 'Community Discussion';

      return matchesQuery && matchesCategory && matchesCollection;
    }).toList();

    return Scaffold(
      appBar: OwnerGlassAppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => GoRouter.of(context).pop(),
        ),
        title: _isSearching
            ? TextField(
                autofocus: true,
                style: TextStyle(color: scheme.onSurface),
                decoration: InputDecoration(
                  hintText: 'Search saved items…',
                  hintStyle: TextStyle(color: scheme.onSurfaceVariant),
                  filled: false,
                  fillColor: Colors.transparent,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              )
            : Text(
                'Saved Content',
                style: context.textTheme.headlineSmall?.copyWith(
                  color: scheme.primary,
                  fontWeight: AppTypography.bold,
                  letterSpacing: -0.25,
                ),
              ),
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                if (_isSearching) {
                  _isSearching = false;
                  _searchQuery = '';
                } else {
                  _isSearching = true;
                }
              });
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Filter Tabs Row ────────────────────────────────
                Row(
                  children: _tabs.map((tab) {
                    final isSelected = _selectedTab == tab;
                    return Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: ChoiceChip(
                        label: Text(tab),
                        selected: isSelected,
                        selectedColor: scheme.primary,
                        backgroundColor: scheme.surfaceContainerHigh,
                        labelStyle: TextStyle(
                          color: isSelected
                              ? scheme.onPrimary
                              : scheme.onSurface,
                          fontWeight: AppTypography.semiBold,
                        ),
                        onSelected: (selected) {
                          if (selected) setState(() => _selectedTab = tab);
                        },
                      ),
                    );
                  }).toList(),
                ),
                if (_selectedTab == 'By Category') ...[
                  AppSpacing.vGapSm,
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _categories.map((cat) {
                        final isSel = _selectedCategory == cat;
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.xs),
                          child: FilterChip(
                            label: Text(cat),
                            selected: isSel,
                            onSelected: (val) {
                              if (val) setState(() => _selectedCategory = cat);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                AppSpacing.vGapLg,

                if (filteredItems.isEmpty)
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            Icons.bookmark_border,
                            size: 48,
                            color: scheme.onSurfaceVariant,
                          ),
                          AppSpacing.vGapSm,
                          Text(
                            'No saved items found',
                            style: context.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          AppSpacing.vGapXs,
                          Text(
                            _searchQuery.isNotEmpty
                                ? 'No bookmarks matched "$_searchQuery".'
                                : 'Bookmark articles, alerts, or posts to read them later.',
                            style: context.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  for (final item in filteredItems) ...[
                    AppCard(
                      onTap: () => _openItem(item),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                item.icon,
                                color: item.category == 'Lost Pet Alert'
                                    ? scheme.error
                                    : scheme.primary,
                                size: 18,
                              ),
                              AppSpacing.hGapXs,
                              Text(
                                item.category,
                                style: context.textTheme.labelMedium?.copyWith(
                                  color: item.category == 'Lost Pet Alert'
                                      ? scheme.error
                                      : scheme.primary,
                                  fontWeight: AppTypography.bold,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                icon: Icon(
                                  Icons.bookmark,
                                  color: item.category == 'Lost Pet Alert'
                                      ? scheme.error
                                      : scheme.primary,
                                ),
                                tooltip: 'Remove Bookmark',
                                onPressed: () => _removeBookmark(item),
                              ),
                            ],
                          ),
                          Text(
                            item.title,
                            style: context.textTheme.titleMedium?.copyWith(
                              fontWeight: AppTypography.bold,
                            ),
                          ),
                          AppSpacing.vGapXs,
                          Text(
                            item.description,
                            style: context.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          AppSpacing.vGapSm,
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                item.author != null && item.author!.isNotEmpty
                                    ? '${item.author} • ${item.timeAgo}'
                                    : item.timeAgo,
                                style: context.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              AppButton.outlined(
                                onPressed: () => _openItem(item),
                                size: AppButtonSize.small,
                                borderRadius: AppRadius.brPill,
                                child: const Text('View'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    AppSpacing.vGapSm,
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
