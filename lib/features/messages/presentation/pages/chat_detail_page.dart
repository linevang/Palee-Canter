import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../shared/models/user_role.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/chat_models.dart';
import '../../data/repositories/messages_repository.dart';

class ChatDetailPage extends ConsumerStatefulWidget {
  const ChatDetailPage({super.key, required this.groupId});
  final String groupId;

  @override
  ConsumerState<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends ConsumerState<ChatDetailPage> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _picker = ImagePicker();

  ChatGroupSummary? _group;
  List<ChatMessageModel> _messages = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _sending = false;
  String? _error;
  RealtimeChannel? _channel;

  static const _pageSize = 30;

  @override
  void initState() {
    super.initState();
    _init();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    _scrollCtrl.dispose();
    _inputCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
            _scrollCtrl.position.maxScrollExtent - 180 &&
        !_loadingMore &&
        _hasMore) {
      _loadOlder();
    }
  }

  Future<void> _init() async {
    final profile = ref.read(authSessionProvider).profile;
    if (profile == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final repo = ref.read(messagesRepositoryProvider);
      final group = await repo.fetchGroupById(
        groupId: widget.groupId,
        userId: profile.id,
        isTeacher: profile.role == UserRole.teacher,
        isAdmin: profile.role == UserRole.admin,
      );
      final msgs = await repo.fetchMessages(
        groupId: widget.groupId,
        limit: _pageSize,
      );
      await repo.markGroupRead(groupId: widget.groupId, userId: profile.id);

      _channel?.unsubscribe();
      _channel = repo.subscribeToGroupMessages(
        groupId: widget.groupId,
        onMessageEvent: _refreshLatest,
      );

      if (mounted) {
        setState(() {
          _group = group;
          _messages = msgs;
          _hasMore = msgs.length >= _pageSize;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ErrorService.message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshLatest() async {
    final profile = ref.read(authSessionProvider).profile;
    if (profile == null) return;
    try {
      final repo = ref.read(messagesRepositoryProvider);
      final msgs = await repo.fetchMessages(
        groupId: widget.groupId,
        limit: _pageSize,
      );
      await repo.markGroupRead(groupId: widget.groupId, userId: profile.id);
      if (mounted) {
        setState(() {
          _messages = msgs;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadOlder() async {
    setState(() => _loadingMore = true);
    try {
      final older = await ref.read(messagesRepositoryProvider).fetchMessages(
            groupId: widget.groupId,
            limit: _pageSize,
            offset: _messages.length,
          );
      if (mounted) {
        setState(() {
          _messages = [..._messages, ...older];
          _hasMore = older.length >= _pageSize;
        });
      }
    } catch (_) {} finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _sendText([String? retryContent, String? failedTempId]) async {
    final text = (retryContent ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    final profile = ref.read(authSessionProvider).profile;
    if (profile == null) return;

    if (retryContent == null) _inputCtrl.clear();

    final tempId = failedTempId ?? 'temp_${DateTime.now().microsecondsSinceEpoch}';
    final pendingMsg = ChatMessageModel(
      id: tempId,
      groupId: widget.groupId,
      senderId: profile.id,
      senderName: profile.fullName,
      senderAvatarUrl: profile.avatarUrl,
      messageType: 'text',
      content: text,
      createdAt: DateTime.now(),
      isPending: true,
    );

    setState(() {
      _messages = [
        pendingMsg,
        ..._messages.where((m) => m.id != tempId),
      ];
    });

    try {
      await ref.read(messagesRepositoryProvider).sendTextMessage(
            groupId: widget.groupId,
            senderId: profile.id,
            content: text,
          );
      await _refreshLatest();
    } catch (_) {
      if (mounted) {
        setState(() {
          _messages = [
            for (final m in _messages)
              if (m.id == tempId)
                ChatMessageModel(
                  id: tempId,
                  groupId: m.groupId,
                  senderId: m.senderId,
                  senderName: m.senderName,
                  senderAvatarUrl: m.senderAvatarUrl,
                  messageType: m.messageType,
                  content: m.content,
                  createdAt: m.createdAt,
                  isFailed: true,
                )
              else
                m,
          ];
        });
      }
    }
  }

  Future<void> _sendImage() async {
    if (_sending) return;
    final profile = ref.read(authSessionProvider).profile;
    if (profile == null) return;

    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1400,
        imageQuality: 82,
      );
      if (picked == null) return;
      setState(() => _sending = true);
      final bytes = await picked.readAsBytes();
      final ext = picked.name.split('.').last.toLowerCase();
      await ref.read(messagesRepositoryProvider).sendImageMessage(
            groupId: widget.groupId,
            senderId: profile.id,
            bytes: bytes,
            extension: ['png', 'webp', 'jpg', 'jpeg'].contains(ext) ? ext : 'jpg',
          );
      await _refreshLatest();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorService.message(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _renameGroup() async {
    if (_group == null) return;
    final ctrl = TextEditingController(text: _group!.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Rename group chat', style: AppTypography.sectionTitle),
        content: TextField(
          controller: ctrl,
          style: AppTypography.body,
          decoration: const InputDecoration(hintText: 'Group name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          AppButton(
            label: 'Save',
            expand: false,
            height: 40,
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (newName == null || newName.isEmpty || newName == _group!.name) return;
    try {
      await ref.read(messagesRepositoryProvider).renameGroup(
            groupId: widget.groupId,
            newName: newName,
          );
      await _init();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorService.message(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = ref.watch(authSessionProvider).profile?.id;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _group?.name ?? 'Group Chat',
          style: AppTypography.sectionTitle.copyWith(fontSize: 18),
        ),
        actions: [
          if (_group?.canRename == true)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Rename group',
              onPressed: _renameGroup,
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.green),
                  )
                : _error != null
                    ? EmptyState(
                        icon: Icons.wifi_off_rounded,
                        title: 'Could not load chat',
                        subtitle: _error,
                        actionLabel: 'Retry',
                        onAction: _init,
                      )
                    : _messages.isEmpty
                        ? const EmptyState(
                            icon: Icons.chat_outlined,
                            title: 'No messages yet',
                            subtitle: 'Send a message to start the conversation.',
                          )
                        : ListView.builder(
                            controller: _scrollCtrl,
                            reverse: true,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.screenHorizontal,
                              vertical: 12,
                            ),
                            itemCount: _messages.length + (_loadingMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == _messages.length) {
                                return const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.green,
                                    ),
                                  ),
                                );
                              }
                              final msg = _messages[index];
                              final isMe = msg.senderId == currentUserId;
                              final showDateSep = index == _messages.length - 1 ||
                                  DateFormatter.formatDateSeparator(
                                          msg.createdAt) !=
                                      DateFormatter.formatDateSeparator(
                                          _messages[index + 1].createdAt);

                              return Column(
                                children: [
                                  if (showDateSep)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 10),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.surface,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          DateFormatter.formatDateSeparator(
                                              msg.createdAt),
                                          style: AppTypography.caption,
                                        ),
                                      ),
                                    ),
                                  _MessageBubble(
                                    message: msg,
                                    isMe: isMe,
                                    onRetry: msg.isFailed && msg.content != null
                                        ? () =>
                                            _sendText(msg.content, msg.id)
                                        : null,
                                  ),
                                ],
                              );
                            },
                          ),
          ),
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.image_outlined,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: _sending ? null : _sendImage,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      style: AppTypography.body,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendText(),
                      decoration: const InputDecoration(
                        hintText: 'Message...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.green,
                      foregroundColor: AppColors.textPrimary,
                    ),
                    onPressed: () => _sendText(),
                    icon: const Icon(Icons.send_rounded, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMe,
    this.onRetry,
  });

  final ChatMessageModel message;
  final bool isMe;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            AppAvatar(
              name: message.senderName,
              imageUrl: message.senderAvatarUrl,
              radius: 15,
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (!isMe)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 3),
                    child: Text(
                      message.senderName,
                      style: AppTypography.caption,
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isMe ? AppColors.green : AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (message.sharedPost != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Shared News Post',
                                style: AppTypography.caption.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (message.sharedPost!.content != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  message.sharedPost!.content!,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (message.content != null) const SizedBox(height: 6),
                      ],
                      if (message.imageUrl != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: CachedNetworkImage(
                            imageUrl: message.imageUrl!,
                            width: 220,
                            fit: BoxFit.cover,
                          ),
                        ),
                        if (message.content != null) const SizedBox(height: 6),
                      ],
                      if (message.content != null)
                        Text(
                          message.content!,
                          style: AppTypography.body.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            DateFormatter.formatChatTimestamp(message.createdAt),
                            style: AppTypography.caption.copyWith(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                          if (message.isFailed) ...[
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: onRetry,
                              child: Text(
                                'Failed · Tap to retry',
                                style: AppTypography.caption.copyWith(
                                  fontSize: 11,
                                  color: AppColors.redLight,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
