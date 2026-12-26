import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/storage_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../models/post_model.dart';

final postsRepositoryProvider = Provider<PostsRepository>((ref) {
  return PostsRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(storageServiceProvider),
  );
});

class PostsRepository {
  PostsRepository(this._client, this._storage);

  final SupabaseClient _client;
  final StorageService _storage;

  Future<List<PostModel>> fetchPosts({
    required String currentUserId,
    int limit = 15,
    int offset = 0,
  }) async {
    final rows = await _client
        .from('posts')
        .select('id, author_id, content, image_url, created_at')
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    final list = List<Map<String, dynamic>>.from(rows);
    if (list.isEmpty) return [];

    final postIds = list.map((e) => e['id'] as String).toList();
    final authorIds = list.map((e) => e['author_id'] as String).toSet().toList();

    final authorsRows = await _client
        .from('public_profiles')
        .select('id, first_name, last_name, avatar_url')
        .inFilter('id', authorIds);
    final authorsMap = <String, Map<String, dynamic>>{
      for (final a in List<Map<String, dynamic>>.from(authorsRows))
        a['id'] as String: a,
    };

    final likesRows = await _client
        .from('post_likes')
        .select('post_id, user_id')
        .inFilter('post_id', postIds);
    final likeCounts = <String, int>{};
    final likedByMe = <String>{};
    for (final l in List<Map<String, dynamic>>.from(likesRows)) {
      final pid = l['post_id'] as String;
      likeCounts[pid] = (likeCounts[pid] ?? 0) + 1;
      if (l['user_id'] == currentUserId) {
        likedByMe.add(pid);
      }
    }

    final commentsRows = await _client
        .from('comments')
        .select('post_id')
        .inFilter('post_id', postIds);
    final commentCounts = <String, int>{};
    for (final c in List<Map<String, dynamic>>.from(commentsRows)) {
      final pid = c['post_id'] as String;
      commentCounts[pid] = (commentCounts[pid] ?? 0) + 1;
    }

    return list.map((row) {
      final pid = row['id'] as String;
      final author = authorsMap[row['author_id']];
      final authorName = author != null
          ? '${author['first_name'] ?? ''} ${author['last_name'] ?? ''}'.trim()
          : 'School Admin';
      return PostModel(
        id: pid,
        authorId: row['author_id'] as String,
        authorName: authorName.isEmpty ? 'School Admin' : authorName,
        authorAvatarUrl: author?['avatar_url'] as String?,
        content: row['content'] as String?,
        imageUrl: row['image_url'] as String?,
        createdAt: DateTime.parse(row['created_at'] as String),
        likeCount: likeCounts[pid] ?? 0,
        commentCount: commentCounts[pid] ?? 0,
        isLikedByMe: likedByMe.contains(pid),
      );
    }).toList();
  }

  Future<void> createPost({
    required String authorId,
    String? content,
    Uint8List? imageBytes,
    String imageExtension = 'jpg',
  }) async {
    String? imageUrl;
    if (imageBytes != null) {
      imageUrl = await _storage.uploadPostImage(
        bytes: imageBytes,
        extension: imageExtension,
      );
    }

    await _client.from('posts').insert({
      'author_id': authorId,
      'content': (content?.trim().isEmpty ?? true) ? null : content!.trim(),
      'image_url': imageUrl,
    });
  }

  Future<void> deletePost(String postId) async {
    await _client.from('posts').delete().eq('id', postId);
  }

  Future<void> toggleLike({
    required String postId,
    required String userId,
    required bool currentlyLiked,
  }) async {
    if (currentlyLiked) {
      await _client
          .from('post_likes')
          .delete()
          .eq('post_id', postId)
          .eq('user_id', userId);
    } else {
      await _client.from('post_likes').insert({
        'post_id': postId,
        'user_id': userId,
      });
    }
  }

  Future<List<CommentModel>> fetchComments(String postId) async {
    final rows = await _client
        .from('comments')
        .select('id, post_id, author_id, content, created_at')
        .eq('post_id', postId)
        .order('created_at', ascending: true);

    final list = List<Map<String, dynamic>>.from(rows);
    if (list.isEmpty) return [];

    final authorIds = list.map((e) => e['author_id'] as String).toSet().toList();
    final authorsRows = await _client
        .from('public_profiles')
        .select('id, first_name, last_name, avatar_url')
        .inFilter('id', authorIds);
    final authorsMap = <String, Map<String, dynamic>>{
      for (final a in List<Map<String, dynamic>>.from(authorsRows))
        a['id'] as String: a,
    };

    return list.map((row) {
      final author = authorsMap[row['author_id']];
      final name = author != null
          ? '${author['first_name'] ?? ''} ${author['last_name'] ?? ''}'.trim()
          : 'User';
      return CommentModel(
        id: row['id'] as String,
        postId: row['post_id'] as String,
        authorId: row['author_id'] as String,
        authorName: name.isEmpty ? 'User' : name,
        authorAvatarUrl: author?['avatar_url'] as String?,
        content: row['content'] as String,
        createdAt: DateTime.parse(row['created_at'] as String),
      );
    }).toList();
  }

  Future<void> addComment({
    required String postId,
    required String authorId,
    required String content,
  }) async {
    await _client.from('comments').insert({
      'post_id': postId,
      'author_id': authorId,
      'content': content.trim(),
    });
  }

  Future<void> deleteComment(String commentId) async {
    await _client.from('comments').delete().eq('id', commentId);
  }
}
