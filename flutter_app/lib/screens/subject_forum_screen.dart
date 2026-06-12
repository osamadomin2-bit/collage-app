import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/accessibility_provider.dart';
import '../services/api_service.dart';
import '../widgets/accessible_action.dart';
import 'image_viewer_screen.dart';
import 'pdf_viewer_screen.dart';

const int _maxForumAttachmentBytes = 4 * 1024 * 1024;

class LevelForumScreen extends StatefulWidget {
  final String levelId;
  final String levelName;
  final String userId;
  final String userName;
  final String userRole;
  final String teacherId;
  final String teacherName;

  const LevelForumScreen({
    super.key,
    required this.levelId,
    required this.levelName,
    required this.userId,
    required this.userName,
    required this.userRole,
    required this.teacherId,
    required this.teacherName,
  });

  @override
  State<LevelForumScreen> createState() => _LevelForumScreenState();
}

class _LevelForumScreenState extends State<LevelForumScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _sending = false;
  List<Map<String, dynamic>> _messages = [];
  Map<String, dynamic> _forumSettings = const {};
  int _lastSeenMessageCount = 0;
  bool _showNewMessagesCue = false;

  @override
  void initState() {
    super.initState();
    _markAsRead();
    _loadMessages();
    _loadForumSettings();
  }

  Future<void> _markAsRead() async {
    await ApiService.markMessagesAsRead(
      widget.levelId,
      widget.teacherId,
      widget.userRole,
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _formatTime(int timestamp) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _loadMessages() async {
    try {
      final items = await ApiService.getLevelMessages(
        widget.levelId,
        teacherId: widget.teacherId,
      );
      if (!mounted) return;
      setState(() {
        _messages = items;
        _lastSeenMessageCount = items.length;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    } catch (_) {
      if (!mounted) return;
    }
  }

  Future<void> _loadForumSettings() async {
    final settings = await ApiService.getForumSettings(
      widget.levelId,
      widget.teacherId,
    );
    if (!mounted) return;
    setState(() => _forumSettings = settings);
  }

  bool get _isTeacher => widget.userRole == 'teacher';
  List<String> _moderatorIdsFrom(Map<String, dynamic> settings) {
    return (settings['moderatorIds'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
  }

  bool get _isModerator => (_forumSettings['moderatorIds'] as List? ?? const [])
      .map((e) => e.toString())
      .contains(widget.userId);

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
    if (_showNewMessagesCue && mounted) {
      setState(() => _showNewMessagesCue = false);
    }
  }

  Future<void> _sendMessage() async {
    await _sendPayload();
  }

  Future<void> _sendPayload({
    String messageType = 'text',
    Map<String, dynamic>? attachment,
    Map<String, dynamic>? poll,
    String? explicitContent,
  }) async {
    if (_sending) return;
    final content = (explicitContent ?? _messageController.text).trim();
    if (content.isEmpty && attachment == null && poll == null) return;
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final msg = await ApiService.sendLevelMessage(
        widget.levelId,
        widget.teacherId,
        widget.userId,
        widget.userName,
        widget.userRole,
        content,
        messageType: messageType,
        attachment: attachment,
        poll: poll,
      );
      _messageController.clear();
      if (!mounted) return;
      setState(() {
        _messages = [..._messages, msg];
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    } catch (_) {
      final theme = Theme.of(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'تعذر إرسال الرسالة',
            style: GoogleFonts.cairo(color: theme.colorScheme.onError),
          ),
          backgroundColor: theme.colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickAttachment() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowMultiple: false,
      withData: true,
      allowedExtensions: [
        'png',
        'jpg',
        'jpeg',
        'gif',
        'webp',
        'mp4',
        'mov',
        'pdf',
        'doc',
        'docx',
        'ppt',
        'pptx',
        'txt',
      ],
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) return;
    if (bytes.length > _maxForumAttachmentBytes) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'حجم المرفق كبير. أقصى حجم مسموح 4 ميجابايت.',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    final ext = (file.extension ?? '').toLowerCase();
    final type = switch (ext) {
      'png' || 'jpg' || 'jpeg' || 'gif' || 'webp' => 'image',
      'mp4' || 'mov' => 'video',
      _ => 'document',
    };
    String mime = 'application/octet-stream';
    if (type == 'image') {
      mime = ext == 'png'
          ? 'image/png'
          : ext == 'gif'
          ? 'image/gif'
          : ext == 'webp'
          ? 'image/webp'
          : 'image/jpeg';
    } else if (type == 'video') {
      mime = ext == 'mov' ? 'video/quicktime' : 'video/mp4';
    } else if (ext == 'pdf') {
      mime = 'application/pdf';
    }
    final attachment = {
      'name': file.name,
      'type': type,
      'mimeType': mime,
      'fileBytes': bytes,
      'size': file.size,
    };
    await _sendPayload(
      messageType: 'attachment',
      attachment: attachment,
      explicitContent: file.name,
    );
  }

  Future<void> _openAttachment(Map<String, dynamic> attachment) async {
    final type = (attachment['type'] ?? '').toString();
    final name = (attachment['name'] ?? 'مرفق').toString();
    final url =
        (attachment['dataUrl'] ??
                attachment['url'] ??
                attachment['fileUrl'] ??
                '')
            .toString();
    if (type == 'image' && url.isNotEmpty) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ImageViewerScreen(imageUrl: url, title: name),
        ),
      );
      return;
    }
    if (url.startsWith('data:application/pdf')) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PDFViewerScreen(title: name, url: url),
        ),
      );
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _deleteMessage(Map<String, dynamic> msg) async {
    try {
      await ApiService.deleteForumMessage(
        (msg['id'] ?? '').toString(),
        requesterId: widget.userId,
        isTeacher: _isTeacher,
        isModerator: _isModerator,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'ليس لديك صلاحية حذف هذه الرسالة',
            style: GoogleFonts.cairo(),
          ),
        ),
      );
    }
  }

  Future<void> _openPollComposer() async {
    if (!_isTeacher) return;
    final q = TextEditingController();
    final options = List.generate(4, (_) => TextEditingController());
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'إنشاء استبيان',
                  style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: q,
                  decoration: InputDecoration(
                    labelText: 'السؤال',
                    labelStyle: GoogleFonts.cairo(),
                  ),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < options.length; i++) ...[
                  TextField(
                    controller: options[i],
                    decoration: InputDecoration(
                      labelText: 'الخيار ${i + 1}',
                      labelStyle: GoogleFonts.cairo(),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                FilledButton(
                  onPressed: () async {
                    final question = q.text.trim();
                    final opts = options
                        .map((e) => e.text.trim())
                        .where((e) => e.isNotEmpty)
                        .toList();
                    if (question.isEmpty || opts.length < 2) return;
                    Navigator.pop(context);
                    await _sendPayload(
                      messageType: 'poll',
                      explicitContent: question,
                      poll: {
                        'question': question,
                        'options': opts,
                        'votes': <String, dynamic>{},
                      },
                    );
                  },
                  child: Text(
                    'نشر الاستبيان',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openModeratorsSheet() async {
    if (!_isTeacher) return;
    final parts = widget.levelId.split('__');
    final department = parts.isNotEmpty ? parts.first : '';
    final level = parts.length > 1 ? parts.sublist(1).join('__') : '';
    final students = await ApiService.getStudents(
      department: department,
      level: level,
    );
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: StreamBuilder<Map<String, dynamic>>(
          stream: ApiService.getForumSettingsStream(
            widget.levelId,
            widget.teacherId,
          ),
          initialData: _forumSettings,
          builder: (context, settingsSnapshot) {
            final currentSettings = settingsSnapshot.data ?? _forumSettings;
            final mods = _moderatorIdsFrom(currentSettings).toSet();
            return Container(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    'صلاحيات المنتدى',
                    style: GoogleFonts.cairo(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.builder(
                      itemCount: students.length,
                      itemBuilder: (_, index) {
                        final student = students[index];
                        final id =
                            (student['studentCode'] ?? student['code'] ?? '')
                                .toString();
                        final name =
                            (student['fullName'] ?? student['name'] ?? '')
                                .toString();
                        final enabled = mods.contains(id);
                        return SwitchListTile(
                          value: enabled,
                          title: Text(
                            name,
                            style: GoogleFonts.cairo(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            id,
                            style: GoogleFonts.cairo(fontSize: 12),
                          ),
                          onChanged: (value) async {
                            final nextMods = mods.toSet();
                            if (value) {
                              nextMods.add(id);
                            } else {
                              nextMods.remove(id);
                            }
                            setState(() {
                              _forumSettings = {
                                ...currentSettings,
                                'moderatorIds': nextMods.toList(),
                              };
                            });

                            try {
                              await ApiService.setForumModerator(
                                widget.levelId,
                                widget.teacherId,
                                id,
                                value,
                              );
                              final settings =
                                  await ApiService.getForumSettings(
                                    widget.levelId,
                                    widget.teacherId,
                                  );
                              if (!mounted) return;
                              setState(() => _forumSettings = settings);
                            } catch (_) {
                              if (!mounted) return;
                              final restoredMods = mods.toList();
                              setState(() {
                                _forumSettings = {
                                  ...currentSettings,
                                  'moderatorIds': restoredMods,
                                };
                              });
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'تعذر حفظ الصلاحية. حاول مرة أخرى.',
                                    style: GoogleFonts.cairo(),
                                  ),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isMe) {
    final theme = Theme.of(context);
    final senderName = (msg['senderName'] ?? '').toString();
    final role = (msg['role'] ?? '').toString();
    final content = (msg['content'] ?? '').toString();
    final timestamp = (msg['timestamp'] ?? 0) as int;
    final senderId = (msg['senderId'] ?? '').toString();
    final messageType = (msg['messageType'] ?? 'text').toString();
    final attachment = (msg['attachment'] as Map?)?.cast<String, dynamic>();
    final poll = (msg['poll'] as Map?)?.cast<String, dynamic>();
    final canDelete = _isTeacher || _isModerator || senderId == widget.userId;
    final moderatorIds = _moderatorIdsFrom(_forumSettings).toSet();
    final senderIsModerator = moderatorIds.contains(senderId);

    final bubbleColor = isMe
        ? theme.colorScheme.primary
        : theme.colorScheme.surface;
    final textColor = isMe ? Colors.white : theme.textTheme.bodyLarge?.color;
    final metaColor = isMe ? Colors.white70 : theme.textTheme.bodySmall?.color;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: bubbleColor,
              borderRadius: BorderRadius.circular(14),
              border: isMe ? null : Border.all(color: theme.dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isMe)
                  Text(
                    role == 'teacher'
                        ? 'المعلم: $senderName'
                        : senderIsModerator
                        ? 'مشرف طالب: $senderName'
                        : 'طالب: $senderName',
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: metaColor,
                    ),
                  ),
                if (!isMe) const SizedBox(height: 4),
                if (messageType == 'poll' && poll != null)
                  _buildPollCard(msg, poll, isMe, textColor, metaColor)
                else ...[
                  Text(
                    content,
                    style: GoogleFonts.cairo(color: textColor, height: 1.4),
                  ),
                  if (attachment != null) ...[
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () => _openAttachment(attachment),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isMe
                              ? Colors.white.withValues(alpha: 0.18)
                              : theme.colorScheme.surfaceContainerHighest
                                    .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              (attachment['type'] ?? '') == 'image'
                                  ? LucideIcons.image
                                  : (attachment['type'] ?? '') == 'video'
                                  ? LucideIcons.video
                                  : LucideIcons.paperclip,
                              color: textColor,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                (attachment['name'] ?? 'مرفق').toString(),
                                style: GoogleFonts.cairo(
                                  color: textColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              'فتح',
                              style: GoogleFonts.cairo(
                                color: textColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      _formatTime(timestamp),
                      style: GoogleFonts.cairo(fontSize: 11, color: metaColor),
                    ),
                    const Spacer(),
                    if (canDelete)
                      InkWell(
                        onTap: () => _deleteMessage(msg),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(
                            LucideIcons.trash2,
                            size: 14,
                            color: metaColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPollCard(
    Map<String, dynamic> msg,
    Map<String, dynamic> poll,
    bool isMe,
    Color? textColor,
    Color? metaColor,
  ) {
    final question = (poll['question'] ?? '').toString();
    final options = List<String>.from(poll['options'] ?? const []);
    final votes = Map<String, dynamic>.from(poll['votes'] ?? const {});
    final selected = votes[widget.userId] as int?;
    Future<void> submitVote(int optionIndex) async {
      final messageId = (msg['id'] ?? msg['_id'] ?? '').toString();
      if (messageId.isEmpty) return;
      final previousMessages = List<Map<String, dynamic>>.from(_messages);
      final updatedVotes = {...votes, widget.userId: optionIndex};
      final updatedPoll = {...poll, 'votes': updatedVotes};
      setState(() {
        _messages = _messages.map((item) {
          final itemId = (item['id'] ?? item['_id'] ?? '').toString();
          if (itemId != messageId) return item;
          return {...item, 'poll': updatedPoll};
        }).toList();
      });

      try {
        await ApiService.voteInForumPoll(
          messageId,
          voterId: widget.userId,
          optionIndex: optionIndex,
        );
      } catch (_) {
        if (!mounted) return;
        setState(() => _messages = previousMessages);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تعذر تسجيل التصويت. حاول مرة أخرى.',
              style: GoogleFonts.cairo(),
            ),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          question,
          style: GoogleFonts.cairo(
            color: textColor,
            fontWeight: FontWeight.bold,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < options.length; i++) ...[
          InkWell(
            onTap: selected != null ? null : () => submitVote(i),
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: selected == i
                    ? Colors.white.withValues(alpha: isMe ? 0.2 : 0.85)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: metaColor ?? Colors.grey),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      options[i],
                      style: GoogleFonts.cairo(color: textColor),
                    ),
                  ),
                  Text(
                    '${votes.values.where((value) => value == i).length}',
                    style: GoogleFonts.cairo(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenReaderHintsEnabled = context
        .select<AccessibilityProvider, bool>(
          (provider) => provider.screenReaderHintsEnabled,
        );
    final hearingSupportEnabled = context.select<AccessibilityProvider, bool>(
      (provider) => provider.hearingSupportEnabled,
    );
    final visualAlertsEnabled = context.select<AccessibilityProvider, bool>(
      (provider) => provider.visualAlertsEnabled,
    );
    final messageHighlightsEnabled = context
        .select<AccessibilityProvider, bool>(
          (provider) => provider.messageHighlightsEnabled,
        );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            children: [
              Text(
                widget.levelName,
                style: GoogleFonts.cairo(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Text(
                'المعلم: ${widget.teacherName}',
                style: GoogleFonts.cairo(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
          leading: AccessibleAction(
            label: 'العودة من المنتدى',
            child: IconButton(
              icon: const Icon(LucideIcons.arrowRight),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          actions: [
            if (_isTeacher)
              AccessibleAction(
                label: 'إدارة صلاحيات المنتدى والمشرفين',
                child: IconButton(
                  tooltip: 'صلاحيات المنتدى',
                  onPressed: _openModeratorsSheet,
                  icon: const Icon(LucideIcons.shieldCheck),
                ),
              ),
            if (_isTeacher)
              AccessibleAction(
                label: 'إنشاء استبيان جديد داخل المنتدى',
                child: IconButton(
                  tooltip: 'إنشاء استبيان',
                  onPressed: _openPollComposer,
                  icon: const Icon(LucideIcons.barChartBig),
                ),
              ),
            if (screenReaderHintsEnabled)
              AccessibleAction(
                label: 'قراءة ملخص المنتدى الحالي',
                child: IconButton(
                  tooltip: 'قراءة الملخص',
                  onPressed: () => AccessibleAction.announce(
                    context,
                    'منتدى ${widget.levelName}. المعلم ${widget.teacherName}. عدد الرسائل الحالية ${_messages.length}.',
                  ),
                  icon: const Icon(LucideIcons.volume2),
                ),
              ),
          ],
        ),
        body: Column(
          children: [
            StreamBuilder<Map<String, dynamic>>(
              stream: ApiService.getForumSettingsStream(
                widget.levelId,
                widget.teacherId,
              ),
              initialData: _forumSettings,
              builder: (context, snapshot) {
                final settings = snapshot.data;
                if (settings != null) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    final current = _moderatorIdsFrom(_forumSettings).join(',');
                    final incoming = _moderatorIdsFrom(settings).join(',');
                    if (current != incoming ||
                        (_forumSettings['id'] ?? '').toString() !=
                            (settings['id'] ?? '').toString()) {
                      setState(() => _forumSettings = settings);
                    }
                  });
                }
                return const SizedBox.shrink();
              },
            ),
            if (hearingSupportEnabled && visualAlertsEnabled)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.teal.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.teal.withValues(alpha: 0.28),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.messagesSquare, color: Colors.teal),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'يمكنك متابعة المنتدى بالكامل من النصوص والتنبيهات المرئية والمرفقات المكتوبة.',
                        style: GoogleFonts.cairo(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (_showNewMessagesCue &&
                hearingSupportEnabled &&
                visualAlertsEnabled &&
                messageHighlightsEnabled)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: InkWell(
                  onTap: _scrollToBottom,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(
                          alpha: 0.28,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.badgeInfo,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'وصلت رسائل جديدة في المنتدى. اضغط للانتقال إليها.',
                            style: GoogleFonts.cairo(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: ApiService.getLevelMessagesStream(
                  widget.levelId,
                  teacherId: widget.teacherId,
                ),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'خطأ في تحميل الرسائل',
                        style: GoogleFonts.cairo(),
                      ),
                    );
                  }

                  final messages = snapshot.data ?? [];
                  if (messages.length > _lastSeenMessageCount &&
                      hearingSupportEnabled &&
                      visualAlertsEnabled &&
                      messageHighlightsEnabled) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      setState(() {
                        _showNewMessagesCue = true;
                        _lastSeenMessageCount = messages.length;
                      });
                    });
                  } else if (messages.length != _lastSeenMessageCount) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      setState(() => _lastSeenMessageCount = messages.length);
                    });
                  }
                  if (messages.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            LucideIcons.messagesSquare,
                            size: 64,
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.2,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'لا توجد رسائل بعد. ابدأ المحادثة!',
                            style: GoogleFonts.cairo(color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  }

                  final shouldAutoScroll =
                      !(hearingSupportEnabled &&
                          visualAlertsEnabled &&
                          messageHighlightsEnabled &&
                          _showNewMessagesCue);
                  if (shouldAutoScroll) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _scrollToBottom(),
                    );
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      final bool isMe = msg['senderName'] == widget.userName;
                      return _buildMessageBubble(msg, isMe);
                    },
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(top: BorderSide(color: theme.dividerColor)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    AccessibleAction(
                      label: 'إضافة مرفق إلى رسالة المنتدى',
                      child: IconButton(
                        onPressed: _sending ? null : _pickAttachment,
                        icon: Icon(
                          LucideIcons.paperclip,
                          color: _sending
                              ? Colors.grey
                              : theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                        style: GoogleFonts.cairo(
                          color: theme.textTheme.bodyLarge?.color,
                        ),
                        decoration: InputDecoration(
                          hintText: 'اكتب رسالة...',
                          hintStyle: GoogleFonts.cairo(
                            color: theme.textTheme.bodySmall?.color,
                          ),
                          filled: true,
                          fillColor: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.5),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    AccessibleAction(
                      label: 'إرسال الرسالة الحالية إلى المنتدى',
                      child: IconButton(
                        onPressed: _sending ? null : _sendMessage,
                        icon: Icon(
                          LucideIcons.send,
                          color: _sending
                              ? Colors.grey
                              : theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
