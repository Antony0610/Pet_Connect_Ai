import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/community_post.dart';

/// Persistent user-scoped bookmark entry displayed in [SavedContentScreen].
class SavedBookmarkItem {
  const SavedBookmarkItem({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.timeAgo,
    required this.route,
    this.author,
    this.savedAtIso,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final String timeAgo;
  final String route;
  final String? author;
  final String? savedAtIso;

  IconData get icon {
    switch (category) {
      case 'Lost Pet Alert':
        return Icons.campaign;
      case 'Community Discussion':
        return Icons.forum_outlined;
      case 'Adoption Profile':
        return Icons.pets;
      default:
        return Icons.article_outlined;
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'category': category,
    'timeAgo': timeAgo,
    'route': route,
    'author': author,
    'savedAtIso': savedAtIso ?? DateTime.now().toUtc().toIso8601String(),
  };

  factory SavedBookmarkItem.fromJson(Map<String, dynamic> json) {
    return SavedBookmarkItem(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Saved Item').toString(),
      description: (json['description'] ?? '').toString(),
      category: (json['category'] ?? 'Knowledge Article').toString(),
      timeAgo: (json['timeAgo'] ?? 'Recently').toString(),
      route: (json['route'] ?? '').toString(),
      author: json['author']?.toString(),
      savedAtIso: json['savedAtIso']?.toString(),
    );
  }

  factory SavedBookmarkItem.fromCommunityPost(CommunityPost post) {
    final trimmed = post.content.trim();
    final preview = trimmed.length > 140 ? '${trimmed.substring(0, 140)}…' : trimmed;
    return SavedBookmarkItem(
      id: 'post:${post.id}',
      title: post.title.trim().isNotEmpty ? post.title.trim() : 'Community Post',
      description: preview.isNotEmpty ? preview : 'Saved community discussion',
      category: 'Community Discussion',
      timeAgo: 'Saved',
      route: '/owner/community?postId=${Uri.encodeComponent(post.id)}',
      author: post.authorName,
      savedAtIso: DateTime.now().toUtc().toIso8601String(),
    );
  }
}

/// Manages user-scoped saved bookmarks persisted in SharedPreferences.
class SavedBookmarksNotifier extends Notifier<List<SavedBookmarkItem>> {
  static String storageKeyFor(String? userId) {
    final safeUser = (userId != null && userId.trim().isNotEmpty)
        ? userId.trim()
        : 'guest';
    return 'user_saved_bookmarks_v3_$safeUser';
  }

  String _currentKey() {
    final userId = ref.read(supabaseClientProvider).auth.currentUser?.id;
    return storageKeyFor(userId);
  }

  @override
  List<SavedBookmarkItem> build() {
    ref.watch(sessionEpochProvider);
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(_currentKey());
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => SavedBookmarkItem.fromJson(Map<String, dynamic>.from(e)))
          .where((item) => item.id.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _persist(List<SavedBookmarkItem> items) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(_currentKey(), raw);
  }

  bool isSaved(String id) => state.any((e) => e.id == id);

  Future<bool> toggle(SavedBookmarkItem item) async {
    if (isSaved(item.id)) {
      await remove(item.id);
      return false;
    }
    final next = [item, ...state.where((e) => e.id != item.id)];
    state = next;
    await _persist(next);
    return true;
  }

  Future<void> add(SavedBookmarkItem item) async {
    if (isSaved(item.id)) return;
    final next = [item, ...state];
    state = next;
    await _persist(next);
  }

  Future<void> remove(String id) async {
    final next = state.where((e) => e.id != id).toList();
    state = next;
    await _persist(next);
  }
}

final savedBookmarksProvider =
    NotifierProvider<SavedBookmarksNotifier, List<SavedBookmarkItem>>(
      SavedBookmarksNotifier.new,
    );
