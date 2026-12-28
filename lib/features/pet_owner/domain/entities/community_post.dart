import 'package:equatable/equatable.dart';

/// Clean Architecture Entity representing a community post created by a pet owner.
class CommunityPost extends Equatable {
  const CommunityPost({
    required this.id,
    required this.userId,
    this.petId,
    required this.category,
    required this.title,
    required this.content,
    this.imageUrl,
    this.location,
    this.tags = const [],
    this.likesCount = 0,
    required this.createdAt,
    this.authorName,
    this.authorAvatarUrl,
  });

  final String id;
  final String userId;
  final String? petId;
  final String category;
  final String title;
  final String content;
  final String? imageUrl;
  final String? location;
  final List<String> tags;
  final int likesCount;
  final DateTime createdAt;
  final String? authorName;
  final String? authorAvatarUrl;

  factory CommunityPost.fromJson(Map<String, dynamic> json) {
    final rawProfiles = json['profiles'];
    Map<String, dynamic>? profiles;
    if (rawProfiles is Map<String, dynamic>) {
      profiles = rawProfiles;
    } else if (rawProfiles is Map) {
      profiles = Map<String, dynamic>.from(rawProfiles);
    } else if (rawProfiles is List && rawProfiles.isNotEmpty) {
      final first = rawProfiles.first;
      if (first is Map) profiles = Map<String, dynamic>.from(first);
    }

    final rawName = profiles?['full_name']?.toString();
    final resolvedAuthorName = (rawName != null && rawName.trim().isNotEmpty)
        ? rawName.trim()
        : null;

    // Support image_url directly plus fallback media_urls / images arrays.
    String? resolvedImageUrl = json['image_url']?.toString();
    if (resolvedImageUrl == null || resolvedImageUrl.trim().isEmpty) {
      final mediaList = json['media_urls'] ?? json['images'];
      if (mediaList is List && mediaList.isNotEmpty) {
        final first = mediaList.first?.toString();
        if (first != null && first.trim().isNotEmpty) {
          resolvedImageUrl = first.trim();
        }
      }
    }

    final rawTags = json['tags'];
    final parsedTags = rawTags is List
        ? rawTags.map((e) => e.toString()).toList()
        : const <String>[];

    final rawCreatedAt = json['created_at']?.toString();
    final parsedCreatedAt = rawCreatedAt != null
        ? (DateTime.tryParse(rawCreatedAt) ?? DateTime.now())
        : DateTime.now();

    return CommunityPost(
      id: json['id']?.toString() ?? '',
      userId: (json['user_id'] ?? json['author_id'])?.toString() ?? '',
      petId: json['pet_id']?.toString(),
      category: json['category']?.toString() ?? 'General',
      title: (json['title'] ?? json['caption'])?.toString() ?? '',
      content: (json['content'] ?? json['body'])?.toString() ?? '',
      imageUrl: (resolvedImageUrl != null && resolvedImageUrl.trim().isNotEmpty)
          ? resolvedImageUrl.trim()
          : null,
      location: json['location']?.toString(),
      tags: parsedTags,
      likesCount: (json['likes_count'] is num)
          ? (json['likes_count'] as num).toInt()
          : (int.tryParse(json['likes_count']?.toString() ?? '') ?? 0),
      createdAt: parsedCreatedAt,
      authorName:
          resolvedAuthorName ??
          json['author_name']?.toString() ??
          'Community Member',
      authorAvatarUrl:
          profiles?['avatar_url']?.toString() ??
          json['author_avatar_url']?.toString(),
    );
  }

  CommunityPost copyWith({
    String? id,
    String? userId,
    String? petId,
    String? category,
    String? title,
    String? content,
    String? imageUrl,
    String? location,
    List<String>? tags,
    int? likesCount,
    DateTime? createdAt,
    String? authorName,
    String? authorAvatarUrl,
  }) {
    return CommunityPost(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      petId: petId ?? this.petId,
      category: category ?? this.category,
      title: title ?? this.title,
      content: content ?? this.content,
      imageUrl: imageUrl ?? this.imageUrl,
      location: location ?? this.location,
      tags: tags ?? this.tags,
      likesCount: likesCount ?? this.likesCount,
      createdAt: createdAt ?? this.createdAt,
      authorName: authorName ?? this.authorName,
      authorAvatarUrl: authorAvatarUrl ?? this.authorAvatarUrl,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'pet_id': petId,
      'category': category,
      'title': title,
      'content': content,
      'image_url': imageUrl,
      'location': location,
      'tags': tags,
      'likes_count': likesCount,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [
    id,
    userId,
    petId,
    category,
    title,
    content,
    imageUrl,
    location,
    tags,
    likesCount,
    createdAt,
  ];
}
