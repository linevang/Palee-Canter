import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/post_model.dart';
import '../../data/repositories/posts_repository.dart';

class PostsFeedState {
  const PostsFeedState({
    this.posts = const [],
    this.isLoading = true,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  final List<PostModel> posts;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? error;

  PostsFeedState copyWith({
    List<PostModel>? posts,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
    bool clearError = false,
  }) {
    return PostsFeedState(
      posts: posts ?? this.posts,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final postsFeedProvider =
    StateNotifierProvider<PostsFeedNotifier, PostsFeedState>((ref) {
  return PostsFeedNotifier(ref);
});

class PostsFeedNotifier extends StateNotifier<PostsFeedState> {
  PostsFeedNotifier(this._ref) : super(const PostsFeedState()) {
    loadInitial();
  }

  final Ref _ref;
  static const _pageSize = 15;

  Future<void> loadInitial({bool keepExisting = false}) async {
    final userId = _ref.read(authSessionProvider).profile?.id;
    if (userId == null || !SupabaseService.isInitialized) {
      state = const PostsFeedState(isLoading: false, posts: []);
      return;
    }

    if (!keepExisting) {
      state = state.copyWith(isLoading: true, clearError: true);
    }

    try {
      final posts = await _ref.read(postsRepositoryProvider).fetchPosts(
            currentUserId: userId,
            limit: _pageSize,
            offset: 0,
          );
      state = PostsFeedState(
        posts: posts,
        isLoading: false,
        hasMore: posts.length >= _pageSize,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: ErrorService.message(e),
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoading) return;
    final userId = _ref.read(authSessionProvider).profile?.id;
    if (userId == null) return;

    state = state.copyWith(isLoadingMore: true);
    try {
      final next = await _ref.read(postsRepositoryProvider).fetchPosts(
            currentUserId: userId,
            limit: _pageSize,
            offset: state.posts.length,
          );
      state = state.copyWith(
        posts: [...state.posts, ...next],
        isLoadingMore: false,
        hasMore: next.length >= _pageSize,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<bool> toggleLike(PostModel post) async {
    final userId = _ref.read(authSessionProvider).profile?.id;
    if (userId == null) return false;

    final wasLiked = post.isLikedByMe;
    final optimistic = post.copyWith(
      isLikedByMe: !wasLiked,
      likeCount: wasLiked ? (post.likeCount - 1).clamp(0, 999999) : post.likeCount + 1,
    );

    state = state.copyWith(
      posts: [
        for (final p in state.posts)
          if (p.id == post.id) optimistic else p,
      ],
    );

    try {
      await _ref.read(postsRepositoryProvider).toggleLike(
            postId: post.id,
            userId: userId,
            currentlyLiked: wasLiked,
          );
      return true;
    } catch (_) {
      // Revert optimistic update on failure
      state = state.copyWith(
        posts: [
          for (final p in state.posts)
            if (p.id == post.id) post else p,
        ],
      );
      return false;
    }
  }

  void incrementCommentCount(String postId, int delta) {
    state = state.copyWith(
      posts: [
        for (final p in state.posts)
          if (p.id == postId)
            p.copyWith(commentCount: (p.commentCount + delta).clamp(0, 999999))
          else
            p,
      ],
    );
  }

  Future<void> deletePost(String postId) async {
    await _ref.read(postsRepositoryProvider).deletePost(postId);
    state = state.copyWith(
      posts: state.posts.where((p) => p.id != postId).toList(),
    );
  }
}
