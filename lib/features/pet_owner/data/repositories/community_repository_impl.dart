import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:petconnect_ai/core/error/failures.dart';
import 'package:petconnect_ai/core/utils/typedefs.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/community_post.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/community_post_comment.dart';
import 'package:petconnect_ai/features/pet_owner/domain/repositories/community_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CommunityRepositoryImpl implements CommunityRepository {
  CommunityRepositoryImpl(this._supabase);

  final SupabaseClient _supabase;
  final List<CommunityPost> _localPosts = [];
  final Map<String, List<CommunityPost>> _cachedRemotePosts = {};
  final Map<String, DateTime> _cacheTimestamps = {};

  static const _commentSelect =
      '*, profiles(full_name, avatar_url, email, role)';

  List<CommunityPost> _mergePosts(
    List<CommunityPost> remotePosts,
    String? category,
  ) {
    final allPosts = <CommunityPost>[];
    final seenIds = <String>{};

    for (final post in _localPosts) {
      if (category == null ||
          category == 'All' ||
          category == 'All Topics' ||
          post.category == category) {
        allPosts.add(post);
        seenIds.add(post.id);
      }
    }

    for (final post in remotePosts) {
      if (!seenIds.contains(post.id)) {
        allPosts.add(post);
        seenIds.add(post.id);
      }
    }

    return allPosts;
  }

  @override
  ResultFuture<List<CommunityPost>> getCommunityPosts({
    String? category,
    int limit = 30,
    bool forceRefresh = false,
  }) async {
    final cacheKey = category ?? 'All';
    final cached = _cachedRemotePosts[cacheKey];
    final lastTime = _cacheTimestamps[cacheKey];

    if (!forceRefresh &&
        cached != null &&
        lastTime != null &&
        DateTime.now().difference(lastTime).inMinutes < 2) {
      return Right(_mergePosts(cached, category));
    }

    try {
      var query = _supabase
          .from('community_posts')
          .select('*, profiles:user_id(full_name, avatar_url)');

      if (category != null && category != 'All' && category != 'All Topics') {
        query = query.eq('category', category);
      }

      final data = await query
          .order('created_at', ascending: false)
          .limit(limit)
          .timeout(const Duration(seconds: 12));

      final remotePosts = (data as List<dynamic>)
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (json) => CommunityPost.fromJson(Map<String, dynamic>.from(json)),
          )
          .where((p) => p.id.isNotEmpty)
          .toList();

      _cachedRemotePosts[cacheKey] = remotePosts;
      _cacheTimestamps[cacheKey] = DateTime.now();

      return Right(_mergePosts(remotePosts, category));
    } catch (e, st) {
      debugPrint('getCommunityPosts failed ($cacheKey): $e\n$st');
      if (!forceRefresh && cached != null) {
        return Right(_mergePosts(cached, category));
      }
      return Left(ServerFailure('Failed to load community posts: $e'));
    }
  }

  @override
  ResultFuture<CommunityPost> createPost({
    required String userId,
    String? petId,
    required String category,
    required String title,
    required String content,
    String? imageUrl,
    String? location,
    List<String> tags = const [],
  }) async {
    try {
      final authUser = _supabase.auth.currentUser;
      if (authUser == null) {
        return const Left(AuthFailure('Sign in required to publish a post.'));
      }
      final safeUserId = authUser.id;

      final payload = {
        'user_id': safeUserId,
        'pet_id': petId,
        'category': category,
        'title': title,
        'content': content,
        'image_url': imageUrl,
        'location': location,
        'tags': tags,
        'likes_count': 0,
      };

      final data = await _supabase
          .from('community_posts')
          .insert(payload)
          .select('*, profiles:user_id(full_name, avatar_url)')
          .single();

      final remotePost = CommunityPost.fromJson(data);
      _cachedRemotePosts.clear();
      _cacheTimestamps.clear();
      return Right(remotePost);
    } catch (e) {
      return Left(ServerFailure('Failed to create community post: $e'));
    }
  }

  @override
  ResultFuture<({bool liked, int likesCount})> togglePostLike(
    String postId,
  ) async {
    try {
      final raw = await _supabase.rpc<dynamic>(
        'toggle_post_like',
        params: {'p_post_id': postId},
      );
      final map = raw is Map<dynamic, dynamic>
          ? Map<String, dynamic>.from(raw)
          : <String, dynamic>{};
      final liked = map['liked'] == true;
      final likesCount = (map['likes_count'] as num?)?.toInt() ?? 0;
      _cachedRemotePosts.clear();
      _cacheTimestamps.clear();

      if (liked) {
        try {
          final postData = await _supabase
              .from('community_posts')
              .select('user_id, title')
              .eq('id', postId)
              .maybeSingle();

          final authUser = _supabase.auth.currentUser;
          final currentUserName =
              ((authUser?.userMetadata?['full_name'] as String?)
                      ?.trim()
                      .isNotEmpty ==
                  true)
              ? authUser!.userMetadata!['full_name'] as String
              : ((authUser?.email?.isNotEmpty == true)
                    ? '@${authUser!.email!.split('@').first}'
                    : 'Pet Companion');

          if (postData != null) {
            final postOwnerId = postData['user_id'] as String?;
            final postTitle = postData['title'] as String? ?? 'your post';

            if (postOwnerId != null &&
                postOwnerId.isNotEmpty &&
                postOwnerId != authUser?.id) {
              await _supabase.from('user_notifications').insert({
                'user_id': postOwnerId,
                'title': 'New Like on your post!',
                'body': '$currentUserName liked your post "$postTitle"',
                'notification_type': 'community_like',
                'is_read': false,
                'payload': {'post_id': postId},
              });
            }
          }
        } catch (_) {}
      }

      return Right((liked: liked, likesCount: likesCount));
    } catch (e) {
      return Left(ServerFailure('Failed to update post like: $e'));
    }
  }

  @override
  ResultFuture<void> likePost(String postId) async {
    final res = await togglePostLike(postId);
    return res.fold(Left.new, (_) => const Right(null));
  }

  @override
  ResultFuture<CommunityPost> updatePost({
    required String postId,
    required String title,
    required String content,
    required String category,
    String? location,
    List<String> tags = const [],
  }) async {
    try {
      final rows = await _supabase
          .from('community_posts')
          .update({
            'title': title,
            'content': content,
            'category': category,
            'location': location,
            'tags': tags,
          })
          .eq('id', postId)
          .select('*, profiles:user_id(full_name, avatar_url)');
      final list = rows as List<dynamic>;
      if (list.isEmpty) {
        return const Left(
          AuthFailure('You do not have permission to edit this post.'),
        );
      }
      final remote = CommunityPost.fromJson(
        Map<String, dynamic>.from(list.first as Map<dynamic, dynamic>),
      );
      _cachedRemotePosts.clear();
      _cacheTimestamps.clear();
      return Right(remote);
    } catch (e) {
      return Left(ServerFailure('Failed to update post: $e'));
    }
  }

  @override
  ResultFuture<void> deletePost(String postId) async {
    try {
      final rows = await _supabase
          .from('community_posts')
          .delete()
          .eq('id', postId)
          .select('id');
      if ((rows as List<dynamic>).isEmpty) {
        return const Left(
          AuthFailure('You do not have permission to delete this post.'),
        );
      }
      _localPosts.removeWhere((p) => p.id == postId);
      _cachedRemotePosts.clear();
      _cacheTimestamps.clear();
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure('Failed to delete post: $e'));
    }
  }

  final Map<String, List<CommunityPostComment>> _localCommentsByPost = {};

  @override
  ResultFuture<List<CommunityPostComment>> getPostComments(
    String postId,
  ) async {
    try {
      final data = await _supabase
          .from('community_post_comments')
          .select(_commentSelect)
          .eq('post_id', postId)
          .order('created_at', ascending: true);

      final comments = (data as List<dynamic>)
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (json) => CommunityPostComment.fromJson(
              Map<String, dynamic>.from(json),
            ),
          )
          .toList();

      final topLevel = <CommunityPostComment>[];
      final repliesByParent = <String, List<CommunityPostComment>>{};

      for (final c in comments) {
        if (c.parentCommentId != null && c.parentCommentId!.isNotEmpty) {
          repliesByParent.putIfAbsent(c.parentCommentId!, () => []).add(c);
        } else {
          topLevel.add(c);
        }
      }

      final resolved = topLevel.map((parent) {
        final replies =
            repliesByParent[parent.id] ?? const <CommunityPostComment>[];
        return parent.copyWith(replies: replies);
      }).toList();

      // Float verified veterinarian answers above unhidden peer comments while preserving time order.
      resolved.sort((a, b) {
        if (a.isHidden != b.isHidden) return a.isHidden ? 1 : -1;
        if (a.isVerifiedVet != b.isVerifiedVet) {
          return a.isVerifiedVet ? -1 : 1;
        }
        return a.createdAt.compareTo(b.createdAt);
      });

      _localCommentsByPost[postId] = resolved;
      return Right(resolved);
    } catch (e) {
      final cached = _localCommentsByPost[postId];
      if (cached != null) return Right(cached);
      return Left(ServerFailure('Failed to load comments: $e'));
    }
  }

  @override
  ResultFuture<CommunityPostComment> addComment({
    required String postId,
    required String userId,
    required String content,
    String? parentCommentId,
  }) async {
    try {
      final authUser = _supabase.auth.currentUser;
      if (authUser == null) {
        return const Left(AuthFailure('Sign in required to post a comment.'));
      }
      final safeUserId = authUser.id;

      final payload = {
        'post_id': postId,
        'user_id': safeUserId,
        'content': content,
        if (parentCommentId != null && parentCommentId.isNotEmpty)
          'parent_comment_id': parentCommentId,
        'likes_count': 0,
      };

      final data = await _supabase
          .from('community_post_comments')
          .insert(payload)
          .select(_commentSelect)
          .single();

      final remoteComment = CommunityPostComment.fromJson(data);

      try {
        final authorName =
            authUser.userMetadata?['full_name'] as String? ??
            'Community Member';

        if (parentCommentId != null && parentCommentId.isNotEmpty) {
          try {
            final parentComment = await _supabase
                .from('community_post_comments')
                .select('user_id, content')
                .eq('id', parentCommentId)
                .maybeSingle();

            if (parentComment != null) {
              final parentOwnerId = parentComment['user_id'] as String?;
              if (parentOwnerId != null &&
                  parentOwnerId.isNotEmpty &&
                  parentOwnerId != safeUserId) {
                await _supabase.from('user_notifications').insert({
                  'user_id': parentOwnerId,
                  'title': 'New Reply to your comment',
                  'body': '$authorName replied: "$content"',
                  'notification_type': 'comment_reply',
                  'is_read': false,
                  'payload': {
                    'post_id': postId,
                    'comment_id': remoteComment.id,
                    'parent_comment_id': parentCommentId,
                    'action_type': 'comment_reply',
                  },
                });
              }
            }
          } catch (_) {}
        }

        final postData = await _supabase
            .from('community_posts')
            .select('user_id, title')
            .eq('id', postId)
            .maybeSingle();

        if (postData != null) {
          final postOwnerId = postData['user_id'] as String?;
          final postTitle = postData['title'] as String? ?? 'your post';

          if (postOwnerId != null &&
              postOwnerId.isNotEmpty &&
              postOwnerId != safeUserId) {
            await _supabase.from('user_notifications').insert({
              'user_id': postOwnerId,
              'title': 'New Comment on your post',
              'body': '$authorName commented on "$postTitle": "$content"',
              'notification_type': 'community_comment',
              'is_read': false,
              'payload': {
                'post_id': postId,
                'comment_id': remoteComment.id,
                'action_type': 'post_comment',
              },
            });
          }
        }
      } catch (_) {}

      return Right(remoteComment);
    } catch (e) {
      return Left(ServerFailure('Failed to add comment: $e'));
    }
  }

  @override
  ResultFuture<CommunityPostComment> editComment({
    required String commentId,
    required String content,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) {
      return const Left(ValidationFailure('Comment cannot be empty.'));
    }
    try {
      final rows = await _supabase
          .from('community_post_comments')
          .update({'content': trimmed, 'is_edited': true})
          .eq('id', commentId)
          .select(_commentSelect);
      final list = rows as List<dynamic>;
      if (list.isEmpty) {
        return const Left(
          AuthFailure('Only the comment author can edit this comment.'),
        );
      }
      return Right(
        CommunityPostComment.fromJson(
          Map<String, dynamic>.from(list.first as Map<dynamic, dynamic>),
        ),
      );
    } catch (e) {
      return Left(ServerFailure('Failed to edit comment: $e'));
    }
  }

  @override
  ResultFuture<CommunityPostComment> setCommentHidden({
    required String commentId,
    required bool isHidden,
  }) async {
    try {
      final rows = await _supabase
          .from('community_post_comments')
          .update({'is_hidden': isHidden})
          .eq('id', commentId)
          .select(_commentSelect);
      final list = rows as List<dynamic>;
      if (list.isEmpty) {
        return const Left(
          AuthFailure('Only the post author or an admin can hide comments.'),
        );
      }
      return Right(
        CommunityPostComment.fromJson(
          Map<String, dynamic>.from(list.first as Map<dynamic, dynamic>),
        ),
      );
    } catch (e) {
      return Left(ServerFailure('Failed to update comment visibility: $e'));
    }
  }

  @override
  ResultFuture<void> likeComment(String commentId) async {
    try {
      await _supabase.rpc<dynamic>(
        'increment_comment_likes',
        params: {'p_comment_id': commentId},
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure('Failed to like comment: $e'));
    }
  }

  @override
  ResultFuture<void> deleteComment(String commentId) async {
    try {
      final rows = await _supabase
          .from('community_post_comments')
          .delete()
          .eq('id', commentId)
          .select('id');
      if ((rows as List<dynamic>).isEmpty) {
        return const Left(
          AuthFailure(
            'Only the comment author or an admin can delete this comment.',
          ),
        );
      }
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure('Failed to delete comment: $e'));
    }
  }
}
