import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'supabase_service.dart';

final storageServiceProvider = Provider<StorageService>((ref) {
  return StorageService(ref.watch(supabaseClientProvider));
});

class StorageService {
  StorageService(this._client);

  final SupabaseClient _client;
  static const _uuid = Uuid();

  Future<String> uploadAvatar({
    required String userId,
    required Uint8List bytes,
    String extension = 'jpg',
  }) async {
    final path = '$userId/avatar_${_uuid.v4()}.$extension';
    await _client.storage.from('avatars').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: _contentType(extension),
            upsert: true,
          ),
        );
    return _client.storage.from('avatars').getPublicUrl(path);
  }

  Future<String> uploadPostImage({
    required Uint8List bytes,
    String extension = 'jpg',
  }) async {
    final path = 'posts/${_uuid.v4()}.$extension';
    await _client.storage.from('post-images').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: _contentType(extension),
          ),
        );
    return _client.storage.from('post-images').getPublicUrl(path);
  }

  Future<String> uploadChatImage({
    required String groupId,
    required Uint8List bytes,
    String extension = 'jpg',
  }) async {
    final path = '$groupId/${_uuid.v4()}.$extension';
    await _client.storage.from('chat-images').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: _contentType(extension),
          ),
        );
    return _client.storage.from('chat-images').getPublicUrl(path);
  }

  String _contentType(String ext) {
    switch (ext.toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }
}
