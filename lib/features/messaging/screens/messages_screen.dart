import '../../../core/ui/brio_ui.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/brio_conversation.dart';
import '../services/messaging_service.dart';

import '../../../core/localization/app_locale.dart';
import '../../safety/models/safety_report.dart';
import '../../safety/screens/report_content_sheet.dart';
import '../../safety/services/safety_service.dart';

class DirectChatScreen extends StatefulWidget {
  const DirectChatScreen({
    required this.targetUserId,
    required this.currentUserId,
    required this.displayName,
    required this.role,
    this.avatarUrl,
    super.key,
  });

  final String targetUserId;
  final String currentUserId;
  final String displayName;
  final String role;
  final String? avatarUrl;

  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends State<DirectChatScreen> {
  late final MessagingService _service;
  BrioConversation? _conversation;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _service = MessagingService();
    _start();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _error = null);
    try {
      final conversation = await _service.start(widget.targetUserId);
      if (mounted) setState(() => _conversation = conversation);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final conversation = _conversation;
    if (conversation != null) {
      return ConversationScreen(
        conversation: conversation,
        currentUserId: widget.currentUserId,
        service: _service,
        ownsService: false,
      );
    }
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.goldSoft,
              backgroundImage: widget.avatarUrl == null
                  ? null
                  : NetworkImage(widget.avatarUrl!),
              child: widget.avatarUrl == null
                  ? BrioText(
                      widget.displayName.isEmpty
                          ? 'B'
                          : widget.displayName[0].toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.goldDark,
                        fontWeight: FontWeight.w900,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  widget.displayName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                BrioText(
                  widget.role,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Center(
        child: _error == null
            ? const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ConversationLoadingMark(),
                  SizedBox(height: 18),
                  BrioText(
                    'Opening your BRIO conversation…',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              )
            : Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.forum_outlined,
                      size: 50,
                      color: AppColors.goldDark,
                    ),
                    const SizedBox(height: 16),
                    BrioText(
                      tr(
                        'Could not open this conversation.',
                        'No se pudo abrir esta conversación.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    BrioText(
                      _error.toString(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: _start,
                      icon: const Icon(Icons.refresh_rounded),
                      label: BrioOneLine(tr('Try again', 'Intentar de nuevo')),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _ConversationLoadingMark extends StatelessWidget {
  const _ConversationLoadingMark();
  @override
  Widget build(BuildContext context) => Container(
    width: 72,
    height: 72,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.surfaceMuted,
    ),
    child: const Icon(Icons.forum_rounded, color: AppColors.primary, size: 32),
  );
}

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({required this.currentUserId, super.key});
  final String currentUserId;
  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  late final MessagingService _service;
  late Future<List<BrioConversation>> _future;
  @override
  void initState() {
    super.initState();
    _service = MessagingService();
    _future = _service.conversations();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _future = _service.conversations());
    await _future;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const BrioText(
        'Messages',
        style: TextStyle(fontWeight: FontWeight.w900),
      ),
    ),
    body: RefreshIndicator(
      color: AppColors.goldDark,
      onRefresh: _refresh,
      child: FutureBuilder<List<BrioConversation>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done)
            return const _ConversationSkeleton();
          final conversations = snapshot.data ?? const [];
          if (conversations.isEmpty)
            return ListView(
              children: const [
                SizedBox(height: 180),
                Icon(Icons.forum_outlined, size: 44, color: AppColors.goldDark),
                SizedBox(height: 14),
                Center(
                  child: BrioText(
                    'Your corner conversations will appear here.',
                  ),
                ),
              ],
            );
          return ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: conversations.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final item = conversations[index];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 7,
                  horizontal: 4,
                ),
                leading: CircleAvatar(
                  backgroundColor: AppColors.goldSoft,
                  child: BrioText(
                    item.participant.initials,
                    style: const TextStyle(
                      color: AppColors.goldDark,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                title: BrioText(
                  item.participant.displayName,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: BrioText(
                  item.lastMessage.isEmpty
                      ? item.participant.role
                      : item.lastMessage,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ConversationScreen(
                      conversation: item,
                      currentUserId: widget.currentUserId,
                      service: _service,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    required this.conversation,
    required this.currentUserId,
    required this.service,
    this.ownsService = false,
    super.key,
  });
  final BrioConversation conversation;
  final String currentUserId;
  final MessagingService service;
  final bool ownsService;
  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final _controller = TextEditingController();
  List<BrioMessage>? _messages;
  bool _sending = false;
  bool _loadingMessages = false;
  Object? _loadError;
  Timer? _liveTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _liveTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (_loadingMessages) return;
    _loadingMessages = true;
    try {
      final value = await widget.service.messages(
        widget.conversation.conversationId,
      );
      if (mounted) {
        setState(() {
          _messages = value;
          _loadError = null;
        });
      }
    } catch (error) {
      if (mounted && !silent) setState(() => _loadError = error);
    } finally {
      _loadingMessages = false;
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    _controller.clear();
    setState(() => _sending = true);
    try {
      final sent = await widget.service.send(
        widget.conversation.conversationId,
        text,
      );
      if (!mounted) return;
      setState(() {
        final messages = [...?_messages];
        if (!messages.any((item) => item.messageId == sent.messageId)) {
          messages.add(sent);
        }
        _messages = messages;
      });
    } catch (error) {
      if (!mounted) return;
      if (_controller.text.isEmpty) _controller.text = text;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: BrioText(error.toString())));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _block() async {
    final safety = SafetyService();
    try {
      await safety.block(widget.conversation.participant.userId);
      if (mounted) Navigator.of(context).pop();
    } finally {
      safety.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      titleSpacing: 0,
      title: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.goldSoft,
            backgroundImage: widget.conversation.participant.avatarUrl == null
                ? null
                : NetworkImage(widget.conversation.participant.avatarUrl!),
            child: widget.conversation.participant.avatarUrl == null
                ? BrioText(
                    widget.conversation.participant.initials,
                    style: const TextStyle(
                      color: AppColors.goldDark,
                      fontWeight: FontWeight.w900,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrioText(
                widget.conversation.participant.displayName,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              BrioText(
                tr('BRIO conversation', 'Conversación BRIO'),
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'report') {
              showReportContentSheet(
                context,
                targetType: SafetyTargetType.profile,
                targetId: widget.conversation.participant.userId,
              );
            }
            if (value == 'block') _block();
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'report',
              child: BrioText(tr('Report account', 'Reportar cuenta')),
            ),
            PopupMenuItem(
              value: 'block',
              child: BrioText(tr('Block account', 'Bloquear cuenta')),
            ),
          ],
        ),
      ],
    ),
    body: Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: AppColors.goldSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 14,
                color: AppColors.goldDark,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: BrioText(
                  tr(
                    'Keep the corner respectful and safe.',
                    'Mantén la conversación respetuosa y segura.',
                  ),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.goldDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loadError != null && _messages == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cloud_off_outlined,
                        size: 42,
                        color: AppColors.goldDark,
                      ),
                      const SizedBox(height: 12),
                      BrioText(
                        tr(
                          'Could not load messages.',
                          'No se pudieron cargar los mensajes.',
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => _load(),
                        child: BrioText(tr('Try again', 'Intentar de nuevo')),
                      ),
                    ],
                  ),
                )
              : _messages == null
              ? const _ConversationSkeleton()
              : _messages!.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 70,
                        height: 70,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.white,
                        ),
                        child: const Icon(
                          Icons.waving_hand_rounded,
                          color: AppColors.goldDark,
                          size: 30,
                        ),
                      ),
                      const SizedBox(height: 14),
                      BrioText(
                        tr('Start the corner talk', 'Inicia la conversación'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      BrioText(
                        tr(
                          'Send a message to begin.',
                          'Envía un mensaje para comenzar.',
                        ),
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
                  itemCount: _messages!.length,
                  itemBuilder: (_, reverseIndex) {
                    final item =
                        _messages![_messages!.length - 1 - reverseIndex];
                    final mine = item.senderUserId == widget.currentUserId;
                    return GestureDetector(
                      onLongPress: mine
                          ? null
                          : () => showReportContentSheet(
                              context,
                              targetType: SafetyTargetType.message,
                              targetId: item.messageId,
                              targetContext: {
                                'conversationId':
                                    widget.conversation.conversationId,
                                'messageKey': item.messageKey,
                              },
                            ),
                      child: Align(
                        alignment: mine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * .78,
                          ),
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
                          decoration: BoxDecoration(
                            color: mine ? AppColors.primary : AppColors.white,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(18),
                              topRight: const Radius.circular(18),
                              bottomLeft: Radius.circular(mine ? 18 : 4),
                              bottomRight: Radius.circular(mine ? 4 : 18),
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x10070815),
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              BrioText(
                                item.text,
                                style: TextStyle(
                                  color: mine
                                      ? AppColors.white
                                      : AppColors.textPrimary,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: BrioText(
                                      _chatTime(item.createdAt),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: mine
                                            ? const Color(0xFFCAD8F5)
                                            : AppColors.textMuted,
                                      ),
                                    ),
                                  ),
                                  if (mine) ...[
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.done_all_rounded,
                                      size: 13,
                                      color: AppColors.white,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        Container(
          color: AppColors.white,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      maxLines: 5,
                      minLines: 1,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: translateUi('Message…'),
                        filled: true,
                        fillColor: AppColors.surfaceMuted,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 17,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      minimumSize: const Size(46, 46),
                    ),
                    icon: _sending
                        ? const SizedBox.square(
                            dimension: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

String _chatTime(DateTime? value) {
  if (value == null) return '';
  final local = value.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${local.hour >= 12 ? 'PM' : 'AM'}';
}

class _ConversationSkeleton extends StatelessWidget {
  const _ConversationSkeleton();
  @override
  Widget build(BuildContext context) => ListView.builder(
    itemCount: 7,
    padding: const EdgeInsets.all(16),
    itemBuilder: (_, index) => Container(
      height: 58,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
      ),
    ),
  );
}
