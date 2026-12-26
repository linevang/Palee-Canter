import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/storage_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../models/chat_models.dart';

final messagesRepositoryProvider = Provider<MessagesRepository>((ref) {
  return MessagesRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(storageServiceProvider),
  );
});

class MessagesRepository {
  MessagesRepository(this._client, this._storage);

  final SupabaseClient _client;
  final StorageService _storage;

  Future<List<ChatGroupSummary>> fetchMyGroups({
    required String userId,
    required bool isTeacher,
    required bool isAdmin,
  }) async {
    final groupRows = await _client
        .from('chat_groups')
        .select('id, group_type, class_id, name, avatar_url, updated_at')
        .order('updated_at', ascending: false);

    final groups = List<Map<String, dynamic>>.from(groupRows);
    if (groups.isEmpty) return [];

    final groupIds = groups.map((g) => g['id'] as String).toList();

    // Teacher-assigned classes so we know which groups they can rename
    final taughtClassIds = <String>{};
    if (isTeacher) {
      final ctRows = await _client
          .from('class_teachers')
          .select('class_id')
          .eq('teacher_id', userId);
      for (final r in List<Map<String, dynamic>>.from(ctRows)) {
        taughtClassIds.add(r['class_id'] as String);
      }
    }

    // Read cursors
    final readRows = await _client
        .from('message_reads')
        .select('group_id, last_read_at')
        .eq('user_id', userId)
        .inFilter('group_id', groupIds);
    final readMap = <String, DateTime>{
      for (final r in List<Map<String, dynamic>>.from(readRows))
        r['group_id'] as String: DateTime.parse(r['last_read_at'] as String),
    };

    final summaries = <ChatGroupSummary>[];
    for (final g in groups) {
      final gid = g['id'] as String;
      final gType = g['group_type'] as String;
      // Students must never see staff group even if queried
      if (gType == 'staff' && !isTeacher && !isAdmin) continue;

      final latestRows = await _client
          .from('messages')
          .select('id, message_type, content, sender_id, created_at')
          .eq('group_id', gid)
          .order('created_at', ascending: false)
          .limit(20);

      final latestList = List<Map<String, dynamic>>.from(latestRows);
      String? preview;
      DateTime? lastAt;
      var unread = 0;

      if (latestList.isNotEmpty) {
        final first = latestList.first;
        lastAt = DateTime.parse(first['created_at'] as String);
        final mType = first['message_type'] as String;
        if (mType == 'image') {
          preview = 'Sent an image';
        } else if (mType == 'post_share') {
          preview = 'Shared a news post';
        } else {
          preview = first['content'] as String?;
        }

        final lastRead = readMap[gid];
        for (final m in latestList) {
          final created = DateTime.parse(m['created_at'] as String);
          final senderId = m['sender_id'] as String;
          if (senderId != userId &&
              (lastRead == null || created.isAfter(lastRead))) {
            unread++;
          }
        }
      }

      final classId = g['class_id'] as String?;
      summaries.add(
        ChatGroupSummary(
          id: gid,
          groupType: gType,
          classId: classId,
          name: g['name'] as String,
          avatarUrl: g['avatar_url'] as String?,
          lastMessagePreview: preview,
          lastMessageAt: lastAt ?? DateTime.tryParse(g['updated_at'] as String),
          unreadCount: unread,
          canRename: isAdmin ||
              (isTeacher &&
                  gType == 'class' &&
                  classId != null &&
                  taughtClassIds.contains(classId)),
        ),
      );
    }

    summaries.sort((a, b) {
      final aT = a.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bT = b.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bT.compareTo(aT);
    });
    return summaries;
  }

  Future<ChatGroupSummary?> fetchGroupById({
    required String groupId,
    required String userId,
    required bool isTeacher,
    required bool isAdmin,
  }) async {
    final row = await _client
        .from('chat_groups')
        .select('id, group_type, class_id, name, avatar_url')
        .eq('id', groupId)
        .maybeSingle();
    if (row == null) return null;

    final classId = row['class_id'] as String?;
    var canRename = isAdmin;
    if (!canRename && isTeacher && classId != null) {
      final ct = await _client
          .from('class_teachers')
          .select('id')
          .eq('class_id', classId)
          .eq('teacher_id', userId)
          .maybeSingle();
      canRename = ct != null;
    }

    return ChatGroupSummary(
      id: row['id'] as String,
      groupType: row['group_type'] as String,
      classId: classId,
      name: row['name'] as String,
      avatarUrl: row['avatar_url'] as String?,
      canRename: canRename,
    );
  }

  Future<void> renameGroup({
    required String groupId,
    required String newName,
  }) async {
    await _client
        .from('chat_groups')
        .update({'name': newName.trim()})
        .eq('id', groupId);
  }

  Future<List<ChatMessageModel>> fetchMessages({
    required String groupId,
    int limit = 30,
    int offset = 0,
  }) async {
    final rows = await _client
        .from('messages')
        .select('id, group_id, sender_id, message_type, content, image_url, shared_post_id, created_at')
        .eq('group_id', groupId)
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    final list = List<Map<String, dynamic>>.from(rows);
    if (list.isEmpty) return [];

    final senderIds = list.map((e) => e['sender_id'] as String).toSet().toList();
    final profRows = await _client
        .from('public_profiles')
        .select('id, first_name, last_name, avatar_url')
        .inFilter('id', senderIds);
    final profMap = <String, Map<String, dynamic>>{
      for (final p in List<Map<String, dynamic>>.from(profRows))
        p['id'] as String: p,
    };

    final postIds = list
        .map((e) => e['shared_post_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    final postsMap = <String, SharedPostPreview>{};
    if (postIds.isNotEmpty) {
      final postRows = await _client
          .from('posts')
          .select('id, author_id, content, image_url')
          .inFilter('id', postIds);
      for (final p in List<Map<String, dynamic>>.from(postRows)) {
        final pid = p['id'] as String;
        postsMap[pid] = SharedPostPreview(
          id: pid,
          authorName: 'School News',
          content: p['content'] as String?,
          imageUrl: p['image_url'] as String?,
        );
      }
    }

    return list.map((m) {
      final sender = profMap[m['sender_id']];
      final name = sender != null
          ? '${sender['first_name'] ?? ''} ${sender['last_name'] ?? ''}'.trim()
          : 'Member';
      final sharedId = m['shared_post_id'] as String?;
      return ChatMessageModel(
        id: m['id'] as String,
        groupId: m['group_id'] as String,
        senderId: m['sender_id'] as String,
        senderName: name.isEmpty ? 'Member' : name,
        senderAvatarUrl: sender?['avatar_url'] as String?,
        messageType: m['message_type'] as String,
        content: m['content'] as String?,
        imageUrl: m['image_url'] as String?,
        sharedPostId: sharedId,
        sharedPost: sharedId != null ? postsMap[sharedId] : null,
        createdAt: DateTime.parse(m['created_at'] as String),
      );
    }).toList();
  }

  Future<void> sendTextMessage({
    required String groupId,
    required String senderId,
    required String content,
  }) async {
    await _client.from('messages').insert({
      'group_id': groupId,
      'sender_id': senderId,
      'message_type': 'text',
      'content': content.trim(),
    });
  }

  Future<void> sendImageMessage({
    required String groupId,
    required String senderId,
    required Uint8List bytes,
    String extension = 'jpg',
  }) async {
    final url = await _storage.uploadChatImage(
      groupId: groupId,
      bytes: bytes,
      extension: extension,
    );
    await _client.from('messages').insert({
      'group_id': groupId,
      'sender_id': senderId,
      'message_type': 'image',
      'image_url': url,
    });
  }

  Future<void> sharePostToGroup({
    required String groupId,
    required String senderId,
    required String postId,
    String? caption,
  }) async {
    await _client.from('messages').insert({
      'group_id': groupId,
      'sender_id': senderId,
      'message_type': 'post_share',
      'shared_post_id': postId,
      'content': caption?.trim().isEmpty == true ? null : caption?.trim(),
    });
  }

  Future<void> markGroupRead({
    required String groupId,
    required String userId,
  }) async {
    await _client.from('message_reads').upsert(
      {
        'group_id': groupId,
        'user_id': userId,
        'last_read_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'group_id,user_id',
    );
  }

  RealtimeChannel subscribeToGroupMessages({
    required String groupId,
    required void Function() onMessageEvent,
  }) {
    return _client
        .channel('group-messages-$groupId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'group_id',
            value: groupId,
          ),
          callback: (_) => onMessageEvent(),
        )
        .subscribe();
  }
}
