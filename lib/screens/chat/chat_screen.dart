import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, PlatformException, SystemUiOverlayStyle;
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import '../../app/brand/arah_logo.dart';
import '../../app/theme/midnight_scope.dart';
import '../../app/theme/midnight_teal.dart';
import '../../models/chat_attachment.dart';
import '../../models/message_model.dart';
import 'attachment_message.dart';
import '../../provider/user_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/storage_service.dart';
import '../../utils/payment_wording.dart';
import 'widgets/chat_widgets.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String otherUserId;
  final String otherUserName;
  final String otherUserPhotoUrl; // Optional, only used to draw the avatar
  final String taskId;       // Task being discussed (empty if not task-based)
  final String taskTitle;    // For order creation
  final String taskPrice;    // For order creation
  final bool isBuyer;        // If true, show "Assign to Seller" button

  const ChatScreen({
    super.key,
    this.chatId = '',
    this.otherUserId = '',
    this.otherUserName = 'User',
    this.otherUserPhotoUrl = '',
    this.taskId = '',
    this.taskTitle = '',
    this.taskPrice = '',
    this.isBuyer = false,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  bool _isUploading = false;
  double _uploadProgress = 0;
  String? _pendingUploadPath; // kept so a failed upload can be retried
  bool _isAssigned = false;      // Tracks if already assigned
  bool _isAssigning = false;     // Tracks assignment in progress
  String _resolvedChatId = '';   // Actual chatId (may be created on the fly)

  // --- Block / Report state ---
  // Both flags are driven by LIVE Firestore listeners (see
  // _listenToBlockStatus), so blocking/unblocking — from this screen, the
  // Blocked Users screen, or by the other user — updates an open chat
  // immediately instead of only the next time it is opened.
  bool _iBlockedThem = false;    // Current user blocked the other user
  bool _theyBlockedMe = false;   // Other user blocked the current user
  bool _checkingBlockStatus = true;
  bool get _isChatLocked => _iBlockedThem || _theyBlockedMe;
  StreamSubscription<bool>? _iBlockedSub;
  StreamSubscription<bool>? _theyBlockedSub;
  String _pendingUploadName = '';

  // Created once per chat (not on every rebuild) so upload progress or a
  // keyboard change never re-subscribes and flashes the loading state.
  Stream<List<Message>>? _messagesStream;
  String _messagesStreamFor = '';

  Stream<List<Message>> _messagesFor(String chatId) {
    if (_messagesStream == null || _messagesStreamFor != chatId) {
      _messagesStreamFor = chatId;
      _messagesStream = _firestoreService.fetchMessages(chatId);
    }
    return _messagesStream!;
  }

  @override
  void initState() {
    super.initState();
    _resolvedChatId = widget.chatId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initChat();
    });
  }

  Future<void> _initChat() async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final uid = userProvider.uid;
    if (uid.isEmpty || widget.otherUserId.isEmpty) {
      if (mounted) setState(() => _checkingBlockStatus = false);
      return;
    }

    try {
      // Create or retrieve chat room (task-scoped if taskId provided) only if we don't have one
      String chatId = widget.chatId;
      if (chatId.isEmpty) {
        chatId = await _firestoreService.createOrGetChatRoom(
          uid,
          widget.otherUserId,
          taskId: widget.taskId.isNotEmpty ? widget.taskId : null,
        );
      }

      if (mounted) {
        setState(() {
          _resolvedChatId = chatId;
        });
      }

      // Check if already assigned
      if (widget.taskId.isNotEmpty) {
        final assigned = await _firestoreService.isChatAssigned(chatId);
        if (mounted) {
          setState(() => _isAssigned = assigned);
        }
      }

      // Track block status in both directions (live).
      _listenToBlockStatus(uid);

      // Mark messages as read
      await _firestoreService.markMessagesAsRead(chatId, uid);
    } catch (e) {
      debugPrint('ChatScreen initChat error: $e');
      if (mounted) setState(() => _checkingBlockStatus = false);
    }
  }

  void _listenToBlockStatus(String uid) {
    _iBlockedSub?.cancel();
    _theyBlockedSub?.cancel();

    // Did I block them?
    _iBlockedSub = _firestoreService
        .watchHasUserBlocked(uid, widget.otherUserId)
        .listen(
      (blocked) {
        if (!mounted) return;
        setState(() {
          _iBlockedThem = blocked;
          _checkingBlockStatus = false;
        });
      },
      onError: (e) {
        debugPrint('ChatScreen block status (mine) error: $e');
        if (mounted) setState(() => _checkingBlockStatus = false);
      },
    );

    // Did they block me? Reading another user's block list depends on the
    // backend's security rules; if it is denied we simply can't know, and
    // the backend must still reject the message (see backend notes).
    _theyBlockedSub = _firestoreService
        .watchHasUserBlocked(widget.otherUserId, uid)
        .listen(
      (blocked) {
        if (!mounted) return;
        setState(() => _theyBlockedMe = blocked);
      },
      onError: (e) {
        debugPrint('ChatScreen block status (theirs) unavailable: $e');
      },
    );
  }

  @override
  void dispose() {
    _iBlockedSub?.cancel();
    _theyBlockedSub?.cancel();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    if (_isChatLocked) return; // safety net, UI already hides input
    final text = _messageController.text.trim();
    if (text.isEmpty || _resolvedChatId.isEmpty) return;

    final userProvider = Provider.of<UserProvider>(context, listen: false);

    final message = Message(
      id: '',
      senderId: userProvider.uid,
      content: text,
      type: MessageType.text,
      timestamp: DateTime.now(),
      isRead: false,
    );

    _messageController.clear();
    try {
      await _firestoreService.sendMessage(
          _resolvedChatId, message, widget.otherUserId);
    } catch (e) {
      debugPrint('sendMessage error: $e');
      if (!mounted) return;
      // Give the text back so it isn't lost.
      if (_messageController.text.isEmpty) _messageController.text = text;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Message couldn't be sent. Check your connection and try again."),
        ),
      );
    }
  }

  // =====================================================================
  //  FILE SHARING
  // =====================================================================

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showAttachmentSheet() async {
    if (_isChatLocked || _isUploading) return;

    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: MT.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ChatSheetTile(
              icon: Icons.image_outlined,
              title: 'Photo',
              onTap: () => Navigator.pop(ctx, 'photo'),
            ),
            ChatSheetTile(
              icon: Icons.description_outlined,
              title: 'Document',
              subtitle: 'PDF, PowerPoint, Word',
              onTap: () => Navigator.pop(ctx, 'document'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
              child: Text(
                'Images: up to 5 MB • Documents: up to 25 MB',
                style: MT.caption.copyWith(fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );

    if (choice == null || !mounted) return;
    await _pickAttachment(choice);
  }

Future<void> _pickAttachment(String choice) async {
  if (_isChatLocked) return;

  try {
   final result = await FilePicker.platform.pickFiles(
  type: FileType.custom,
  allowedExtensions: choice == 'photo'
      ? AttachmentRules.imageExtensions
      : AttachmentRules.documentExtensions,
);

    if (result == null || result.files.isEmpty) return;

    final picked = result.files.single;
    final path = picked.path;

    if (path == null) {
      _showSnack(
        "That file couldn't be read from your device. Try choosing it from another location.",
      );
      return;
    }
final error = AttachmentRules.validate(
  fileName: picked.name,
  sizeBytes: picked.size,
);

    if (error != null) {
      _showSnack(error);
      return;
    }

    await _uploadFile(path, displayName: picked.name);
  } on PlatformException catch (e) {
    debugPrint('pickAttachment PlatformException: ${e.code}');

    _showSnack(
      e.code.contains('denied')
          ? 'Permission denied. Allow ARAH to access your files in your device settings.'
          : 'Could not open the file picker. Please try again.',
    );
  } catch (e) {
    debugPrint('pickAttachment error: $e');
    _showSnack('Could not open the file picker. Please try again.');
  }
}

  void _retryUpload() {
    if (_pendingUploadPath != null) {
      _uploadFile(_pendingUploadPath!, displayName: _pendingUploadName);
    }
  }

  Future<void> _uploadFile(String filePath, {String? displayName}) async {
    if (_isChatLocked || _isUploading) return;
    if (_resolvedChatId.isEmpty) {
      _showSnack('The chat is still loading. Please try again in a moment.');
      return;
    }

    setState(() {
      _isUploading = true;
      _uploadProgress = 0;
      _pendingUploadPath = filePath;
      _pendingUploadName =
          displayName ?? filePath.split(RegExp(r'[/\\]')).last;
    });
    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);

      String fileUrl = await _storageService.uploadChatAttachment(
        _resolvedChatId,
        filePath,
        onProgress: (progress) {
          if (mounted) setState(() => _uploadProgress = progress);
        },
      );

      // The chat may have been blocked while the upload was running.
      if (_isChatLocked) {
  _showSnack("This chat was blocked while the file was uploading, so it wasn't sent.");
  return;
}
      final message = Message(
        id: '',
        senderId: userProvider.uid,
        content: fileUrl,
        type: MessageType.file,
        timestamp: DateTime.now(),
        isRead: false,
      );

      await _firestoreService.sendMessage(
          _resolvedChatId, message, widget.otherUserId);

      if (mounted) {
        setState(() => _pendingUploadPath = null);
      }
    } catch (e) {
      debugPrint('uploadFile error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(describeAttachmentError(e, uploading: true)),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: _retryUpload,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  /// Buyer taps "Assign to Seller" — shows confirmation then commits
  void _assignToSeller() async {
    if (_isAssigned || _isAssigning || widget.taskId.isEmpty || _isChatLocked) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Assign Task?',
          style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Theme.of(ctx).textTheme.titleLarge?.color),
        ),
        content: Text(
          'This will assign "${widget.taskTitle}" to ${widget.otherUserName}. '
          'It will move to your Orders page. Payment is not available in the app yet.',
          style: TextStyle(color: MT.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style: TextStyle(color: MT.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: MT.champagne,
              foregroundColor: MT.bg,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Assign'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isAssigning = true);

    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      final buyerName = userProvider.name;
      final buyerId = userProvider.uid;

      // Get seller's name
      final sellerInfo =
          await _firestoreService.getUserBasicInfo(widget.otherUserId);
      final sellerName = sellerInfo['name'] ?? widget.otherUserName;

      await _firestoreService.assignTaskToSeller(
        taskId: widget.taskId,
        sellerId: widget.otherUserId,
        sellerName: sellerName,
        buyerId: buyerId,
        buyerName: buyerName,
        chatId: _resolvedChatId,
        taskTitle: widget.taskTitle,
        taskPrice: widget.taskPrice,
      );

      // Send a system message in chat
      final systemMsg = Message(
        id: '',
        senderId: buyerId,
        content:
            '✅ Task assigned to $sellerName! Track progress on your Orders page. Payment is not available yet.',
        type: MessageType.text,
        timestamp: DateTime.now(),
        isRead: false,
      );
      await _firestoreService.sendMessage(
          _resolvedChatId, systemMsg, widget.otherUserId);

      if (mounted) {
        setState(() {
          _isAssigned = true;
          _isAssigning = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Task assigned to ${widget.otherUserName}! 🎉'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isAssigning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Assignment failed: $e')),
        );
      }
    }
  }

  // =====================================================================
  //  BLOCK USER
  // =====================================================================

  void _handleBlockToggle() {
    if (_iBlockedThem) {
      _confirmUnblockUser();
    } else {
      _confirmBlockUser();
    }
  }

  Future<void> _confirmBlockUser() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Block User?',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
          'You and ${widget.otherUserName} won\'t be able to message each other after this. You can unblock them later from your settings.',
          style: TextStyle(color: MT.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style: TextStyle(color: MT.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: MT.error,
              foregroundColor: MT.bg,
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Block'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final userProvider = Provider.of<UserProvider>(context, listen: false);
    try {
      await _firestoreService.blockUser(
        blockerId: userProvider.uid,
        blockedId: widget.otherUserId,
      );
      if (mounted) {
        setState(() => _iBlockedThem = true);
        await userProvider.refreshBlockedUsers();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${widget.otherUserName} has been blocked')),
          );

          // Offer to also report right after blocking — common flow
          _offerReportAfterBlock();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Block failed: $e')));
      }
    }
  }

  Future<void> _confirmUnblockUser() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Unblock User?',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
          'You\'ll be able to message each other again after unblocking.',
          style: TextStyle(color: MT.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style: TextStyle(color: MT.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: MT.champagne,
              foregroundColor: MT.bg,
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Unblock'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final userProvider = Provider.of<UserProvider>(context, listen: false);
    try {
      await _firestoreService.unblockUser(
        blockerId: userProvider.uid,
        blockedId: widget.otherUserId,
      );
      if (mounted) {
        setState(() => _iBlockedThem = false);
        await userProvider.refreshBlockedUsers();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${widget.otherUserName} has been unblocked')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Unblock failed: $e')));
      }
    }
  }

  void _offerReportAfterBlock() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Also report this user?',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text(
          'If they violated our guidelines, you can also send a report to our support team.',
          style: TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('No, thanks'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _showReportDialog();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: MT.champagne,
              foregroundColor: MT.bg,
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Report'),
          ),
        ],
      ),
    );
  }

  // =====================================================================
  //  REPORT USER
  // =====================================================================

  static const List<String> _reportReasons = [
    'Offensive or inappropriate content',
    'Scam or fraud',
    'Spam / repeated messages',
    'Impersonation',
    'Threats or harassment',
    'Other',
  ];

  Future<void> _showReportDialog() async {
    String selectedReason = _reportReasons.first;
    final detailsController = TextEditingController();

    try {
      await _runReportDialog(selectedReason, detailsController);
    } finally {
      detailsController.dispose();
    }
  }

  Future<void> _runReportDialog(
      String selectedReason, TextEditingController detailsController) async {
    await showDialog(
      context: context,
      builder: (ctx) {
        bool isSubmitting = false;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Report User',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Select a reason for reporting ${widget.otherUserName}:',
                        style: TextStyle(
                            color: MT.textSecondary,
                            fontSize: 13)),
                    const SizedBox(height: 8),
                    ..._reportReasons.map((reason) => RadioListTile<String>(
                          value: reason,
                          groupValue: selectedReason,
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          activeColor: MT.champagne,
                          title: Text(reason, style: const TextStyle(fontSize: 14)),
                          onChanged: (val) {
                            setDialogState(() => selectedReason = val!);
                          },
                        )),
                    const SizedBox(height: 8),
                    TextField(
                      controller: detailsController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Additional details (optional)',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.all(10),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          setDialogState(() => isSubmitting = true);
                          final userProvider = Provider.of<UserProvider>(
                              context,
                              listen: false);
                          try {
                            await _firestoreService.reportUser(
                              reporterId: userProvider.uid,
                              reportedUserId: widget.otherUserId,
                              reason: selectedReason,
                              details: detailsController.text.trim(),
                              chatId: _resolvedChatId,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text(
                                      'Your report has been received. Our support team will review it shortly 🙏'),
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() => isSubmitting = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Failed to send report: $e')),
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MT.champagne,
                    foregroundColor: MT.bg,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              color: MT.bg, strokeWidth: 2))
                      : const Text('Submit Report'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = Provider.of<UserProvider>(context).uid;

    return Theme(
      data: MTScope.theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: MT.overlay,
        child: Scaffold(
          backgroundColor: MT.bg,
          appBar: _buildAppBar(),
          body: Column(
            children: [
              if (widget.taskId.isNotEmpty) _buildTaskStrip(),
              Expanded(child: _buildMessages(currentUserId)),
              if (_isUploading)
                ChatUploadBanner(
                  name: _pendingUploadName,
                  progress: _uploadProgress,
                ),
              if (_checkingBlockStatus)
                const SizedBox.shrink()
              else if (_isChatLocked)
                _buildBlockedPanel()
              else
                _buildMessageInput(),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    // With a task strip below the header the task is already shown there.
    final showSubtitle = widget.taskId.isEmpty && widget.taskTitle.isNotEmpty;
    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: MT.bg,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      leadingWidth: 52,
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: () => Navigator.maybePop(context),
      ),
      titleSpacing: 0,
      title: Row(
        children: [
          ChatAvatar(
            name: widget.otherUserName,
            url: widget.otherUserPhotoUrl,
            size: 40,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.otherUserName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MT.title.copyWith(fontSize: 16.5),
                ),
                if (showSubtitle)
                  Text(
                    widget.taskTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MT.caption.copyWith(fontSize: 12),
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'More options',
          icon: const Icon(Icons.more_vert_rounded),
          color: MT.elevated,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: MT.border),
          ),
          onSelected: (value) {
            switch (value) {
              case 'report':
                _showReportDialog();
                break;
              case 'block':
              case 'unblock':
                _handleBlockToggle();
                break;
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'report',
              child: Row(
                children: [
                  const Icon(Icons.flag_outlined,
                      size: 20, color: MT.textSecondary),
                  const SizedBox(width: 12),
                  Text('Report User', style: MT.label.copyWith(fontSize: 14)),
                ],
              ),
            ),
            PopupMenuItem(
              value: _iBlockedThem ? 'unblock' : 'block',
              child: Row(
                children: [
                  Icon(
                    _iBlockedThem
                        ? Icons.lock_open_rounded
                        : Icons.block_rounded,
                    size: 20,
                    color: _iBlockedThem ? MT.textSecondary : MT.error,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _iBlockedThem ? 'Unblock User' : 'Block User',
                    style: MT.label.copyWith(
                      fontSize: 14,
                      color: _iBlockedThem ? MT.text : MT.error,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(width: 4),
      ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: MT.border),
      ),
    );
  }

  Widget _buildTaskStrip() {
    // BUYER-ONLY: Assign to Seller (same conditions as before).
    final showAssign = widget.isBuyer && !_isChatLocked;
    return ChatTaskStrip(
      title: widget.taskTitle,
      price: widget.taskPrice,
      trailing: showAssign
          ? (_isAssigned
              ? const ChatAssignedChip()
              : ChatAssignButton(
                  loading: _isAssigning,
                  onPressed: _isAssigning ? null : _assignToSeller,
                ))
          : null,
    );
  }

  Widget _buildMessages(String currentUserId) {
    if (_resolvedChatId.isEmpty) return const ChatMessagesSkeleton();

    return StreamBuilder<List<Message>>(
      stream: _messagesFor(_resolvedChatId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const ChatMessagesSkeleton();
        }
        if (snapshot.hasError) {
          return const ChatStateView(
            icon: Icon(Icons.cloud_off_rounded, size: 44, color: MT.sage),
            title: "Couldn't load messages",
            message: 'Check your connection and try again.',
          );
        }

        final messages = snapshot.data ?? [];

        if (messages.isEmpty) {
          return ChatStateView(
            icon: const ArahSymbol(size: 52, color: MT.elevated),
            title: 'Start the conversation!',
            message: 'Say hello to ${widget.otherUserName}.',
          );
        }

        return ListView.builder(
          reverse: true,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            // The list is reversed: index 0 is the newest message.
            final i = messages.length - 1 - index;
            final message = messages[i];
            final isMe = message.senderId == currentUserId;
            final older = i > 0 ? messages[i - 1] : null;
            final newer = i < messages.length - 1 ? messages[i + 1] : null;

            final showDate =
                older == null || !chatSameDay(older.timestamp, message.timestamp);
            final joinsOlder = older != null &&
                !showDate &&
                older.senderId == message.senderId &&
                message.timestamp.difference(older.timestamp).inMinutes.abs() <
                    5;
            final tail = newer == null ||
                newer.senderId != message.senderId ||
                !chatSameDay(newer.timestamp, message.timestamp) ||
                newer.timestamp.difference(message.timestamp).inMinutes.abs() >=
                    5;

            final bubble = message.type == MessageType.file
                ? _buildFileBubble(message, isMe, tail)
                : _buildTextBubble(message, isMe, tail);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showDate)
                  ChatDateChip(label: chatDayLabel(message.timestamp)),
                Padding(
                  padding: EdgeInsets.only(top: joinsOlder ? 2 : 8),
                  child: bubble,
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Long-press menu for text messages.
  ///
  /// There is intentionally NO delete action: sent messages are permanent.
  /// "Edit" is offered to the sender only, and only inside
  /// [Message.editWindow] (1 minute); after that it is shown disabled with
  /// the reason, rather than hidden, so the rule is discoverable.
  void _onBubbleLongPress(Message message, bool isMe) {
    if (message.type != MessageType.text) return;
    final uid = Provider.of<UserProvider>(context, listen: false).uid;
    final canEdit = !_isChatLocked && message.canBeEditedBy(uid);

    String editSubtitle;
    if (_isChatLocked) {
      editSubtitle = 'Unavailable while this chat is blocked';
    } else if (canEdit) {
      editSubtitle =
          '${message.editTimeRemaining().inSeconds}s left to edit';
    } else {
      editSubtitle = 'Messages can only be edited within '
          '${Message.editWindow.inMinutes} minute of sending';
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: MT.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ChatSheetTile(
              icon: Icons.copy_rounded,
              title: 'Copy',
              onTap: () {
                Navigator.pop(ctx);
                Clipboard.setData(ClipboardData(text: message.content));
                _showSnack('Message copied');
              },
            ),
            if (isMe)
              ChatSheetTile(
                icon: Icons.edit_outlined,
                title: 'Edit message',
                subtitle: editSubtitle,
                onTap: canEdit
                    ? () {
                        Navigator.pop(ctx);
                        _showEditMessageSheet(message);
                      }
                    : null,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
              child: Text(
                "Sent messages can't be deleted.",
                style: MT.caption.copyWith(fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditMessageSheet(Message message) async {
    final controller = TextEditingController(text: message.content);
    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Text('Edit Message',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              content: TextField(
                controller: controller,
                maxLines: 4,
                minLines: 1,
                autofocus: true,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.all(10),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final newText = controller.text.trim();
                          if (newText.isEmpty) return;

                          // Re-check the edit window at save time too, in
                          // case the dialog was left open past 1 minute.
                          final editorId = Provider.of<UserProvider>(
                                  context,
                                  listen: false)
                              .uid;
                          if (!message.canBeEditedBy(editorId)) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                      'The 1-minute edit window has expired.'),
                                ),
                              );
                            }
                            return;
                          }

                          if (newText == message.content) {
                            Navigator.pop(ctx);
                            return;
                          }

                          setDialogState(() => isSaving = true);
                          try {
                            await _firestoreService.editMessage(
                              chatId: _resolvedChatId,
                              messageId: message.id,
                              editorId: editorId,
                              newContent: newText,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                          } catch (e) {
                            setDialogState(() => isSaving = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(e
                                      .toString()
                                      .replaceFirst('Exception: ', '')),
                                ),
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MT.champagne,
                    foregroundColor: MT.bg,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              color: MT.bg, strokeWidth: 2))
                      : const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    // `showDialog`'s Future resolves as soon as Navigator.pop() is called,
    // but the AlertDialog (and the TextField bound to `controller`) is
    // still mounted and playing its exit/fade transition for a moment
    // after that. Disposing the controller immediately here would throw
    // "A TextEditingController was used after being disposed." while that
    // last frame renders — which is exactly the red error screen this
    // caused. Give the transition time to finish first.
    Future.delayed(const Duration(milliseconds: 300), () {
      controller.dispose();
    });
  }

  Widget _buildTextBubble(Message message, bool isMe, bool tail) {
    return ChatTextBubble(
      text: displayChatText(message.content),
      timestamp: message.timestamp,
      isMe: isMe,
      isEdited: message.isEdited,
      // Driven purely by the message's own `isRead` field (flipped by
      // FirestoreService.markMessagesAsRead when the recipient opens the
      // chat); nothing here fakes a "read" state.
      isRead: message.isRead,
      tail: tail,
      onLongPress: () => _onBubbleLongPress(message, isMe),
    );
  }

  Widget _buildFileBubble(Message message, bool isMe, bool tail) {
    final attachment = ChatAttachment.fromUrl(message.content);
    return ChatFileBubble(
      isMe: isMe,
      tail: tail,
      timestamp: message.timestamp,
      isRead: message.isRead,
      child: AttachmentMessage(attachment: attachment, isMe: isMe),
    );
  }

  /// Replaces the message box when either side has blocked the other, so the
  /// chat visibly reflects the real block state and can't be used to send.
  Widget _buildBlockedPanel() {
    return ChatBlockedPanel(
      iBlockedThem: _iBlockedThem,
      otherName: widget.otherUserName,
      onUnblock: _confirmUnblockUser,
    );
  }

  Widget _buildMessageInput() {
    return ChatInputBar(
      controller: _messageController,
      onSend: _sendMessage,
      onAttach: _showAttachmentSheet,
      attachEnabled: !_isUploading,
    );
  }
}
