import 'package:cloud_firestore/cloud_firestore.dart';

enum MessageType { text, image, file }

class Message {
  final String id;
  final String senderId;
  final String content;
  final MessageType type;
  final DateTime timestamp;
  final bool isRead;
  final bool isEdited;

  Message({
    required this.id,
    required this.senderId,
    required this.content,
    required this.type,
    required this.timestamp,
    this.isRead = false,
    this.isEdited = false,
  });

  /// How long after sending the author may still edit a text message.
  /// MUST match the backend rule — the client check is only a UX guard.
  static const Duration editWindow = Duration(minutes: 1);

  /// Whether [userId] may edit this message right now: only the sender, only
  /// text messages, and only inside [editWindow]. Messages can never be
  /// deleted, so there is deliberately no `canDelete`.
  bool canBeEditedBy(String userId, {DateTime? now}) {
    if (userId.isEmpty || senderId != userId) return false;
    if (type != MessageType.text) return false;
    return (now ?? DateTime.now()).difference(timestamp) < editWindow;
  }

  /// Time left to edit (zero once the window has passed).
  Duration editTimeRemaining({DateTime? now}) {
    final left = editWindow - (now ?? DateTime.now()).difference(timestamp);
    return left.isNegative ? Duration.zero : left;
  }

  factory Message.fromMap(Map<String, dynamic> map, String id) {
    final messageType = MessageType.values.firstWhere(
      (e) => e.toString() == 'MessageType.${map['type']}',
      orElse: () => MessageType.text,
    );

    return Message(
      id: id,
      senderId: map['senderId'] ?? '',
      content: messageType == MessageType.text
          ? map['content'] ?? ''
          : map['attachmentUrl'] ?? map['content'] ?? '',
      type: messageType,
      timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isRead: map['isRead'] ?? false,
      isEdited: map['isEdited'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'senderId': senderId,
      if (type == MessageType.text)
        'content': content
      else
        'attachmentUrl': content,
      'type': type.name,
      'timestamp': timestamp,
      'isRead': isRead,
      'isEdited': isEdited,
    };
  }
}
