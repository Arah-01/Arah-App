/// Describes a file shared in chat.
///
/// Attachments are stored as Message objects of type `file`.
/// The attachment URL is stored in Firestore using the `attachmentUrl` field.
/// URLs may point to Cloudinary or legacy Firebase Storage files.
///
/// The filename and file type are derived from the URL.
///
/// Kept free of Flutter/Firebase imports so it can be unit-tested directly.
enum AttachmentKind {
  image,
  video,
  pdf,
  presentation,
  document,
  spreadsheet,
  archive,
  text,
  other,
}

class AttachmentRules {
  AttachmentRules._();

  static const List<String> imageExtensions = ['jpg', 'jpeg', 'png', 'webp'];

  static const List<String> videoExtensions = [];

  static const List<String> documentExtensions = [
    'pdf',
    'ppt',
    'pptx',
    'doc',
    'docx',
  ];

  static List<String> get allExtensions => [
    ...imageExtensions,
    ...videoExtensions,
    ...documentExtensions,
  ];

  /// Client-side size cap. Cloudinary upload preset must enforce
  /// the actual upload restrictions.
  static const int maxImageBytes = 5 * 1024 * 1024;
  static const int maxDocumentBytes = 25 * 1024 * 1024;

  static String? extensionOf(String name) {
    final clean = name.split(RegExp(r'[/\\]')).last;
    final dot = clean.lastIndexOf('.');
    if (dot < 0 || dot == clean.length - 1) return null;
    return clean.substring(dot + 1).toLowerCase();
  }

static AttachmentKind kindOfExtension(String? ext) {
  if (imageExtensions.contains(ext)) {
    return AttachmentKind.image;
  }

  if (videoExtensions.contains(ext)) {
    return AttachmentKind.video;
  }

  switch (ext) {
    case 'pdf':
      return AttachmentKind.pdf;
    case 'ppt':
    case 'pptx':
      return AttachmentKind.presentation;
    case 'doc':
    case 'docx':
      return AttachmentKind.document;
    default:
      return AttachmentKind.other;
  }
}

  /// Returns a user-facing error, or null when the file may be sent.
  static String? validate({required String fileName, int? sizeBytes}) {
    final ext = extensionOf(fileName);

    if (ext == null || !allExtensions.contains(ext)) {
      return ext == null
          ? 'This file has no extension, so its type is unknown.'
          : '.$ext files are not supported.';
    }

    if (sizeBytes != null) {
      if (sizeBytes <= 0) {
        return 'That file is empty.';
      }

      final isImage = imageExtensions.contains(ext);
      final maxSize = isImage ? maxImageBytes : maxDocumentBytes;

      if (sizeBytes > maxSize) {
        return 'That file is too large. The limit is ${isImage ? 5 : 25} MB.';
      }
    }

    return null;
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class ChatAttachment {
  final String url;
  final String fileName;
  final String? extension;
  final AttachmentKind kind;

  const ChatAttachment._({
    required this.url,
    required this.fileName,
    required this.extension,
    required this.kind,
  });

  /// Builds an attachment from a message's `content` (the download URL).
  factory ChatAttachment.fromUrl(String url) {
    final name = fileNameFromUrl(url);
    final ext = AttachmentRules.extensionOf(name);

    return ChatAttachment._(
      url: url,
      fileName: name,
      extension: ext,
      kind: AttachmentRules.kindOfExtension(ext),
    );
  }

  bool get isImage => kind == AttachmentKind.image;
  bool get isVideo => kind == AttachmentKind.video;

  /// Short label for the file card, e.g. "PDF", "PowerPoint".
  String get typeLabel {
    switch (kind) {
      case AttachmentKind.image:
        return 'Image';
      case AttachmentKind.video:
        return 'Video';
      case AttachmentKind.pdf:
        return 'PDF';
      case AttachmentKind.presentation:
        return 'PowerPoint';
      case AttachmentKind.document:
        return 'Word document';
      case AttachmentKind.spreadsheet:
        return 'Excel spreadsheet';
      case AttachmentKind.archive:
        return 'ZIP archive';
      case AttachmentKind.text:
        return 'Text file';
      case AttachmentKind.other:
        final e = extension;
        return e == null ? 'File' : '${e.toUpperCase()} file';
    }
  }

  /// "<name> as stored" → original name. The uploader prefixes a
  /// millisecond timestamp (`1712345678901_report.pdf`) to avoid clashes;
  /// strip it for display.
  static String fileNameFromUrl(String url) {
    final uri = Uri.tryParse(url);

    if (uri == null || uri.pathSegments.isEmpty) {
      return 'Attachment';
    }

    // Get the last path segment from Firebase or Cloudinary URL.
    var raw = uri.pathSegments.last;

    // Handle URLs where the object path is encoded.
    if (raw.contains('/')) {
      raw = raw.split('/').last;
    }

    // Decode the filename if needed.
    try {
      raw = Uri.decodeComponent(raw);
    } catch (_) {
      // Keep the original value if decoding fails.
    }

    // Remove the timestamp prefix added by the uploader.
    raw = raw.replaceFirst(RegExp(r'^\d{10,}_'), '');

    return raw.isEmpty ? 'Attachment' : raw;
  }
}
