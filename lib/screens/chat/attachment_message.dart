import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme/midnight_teal.dart';
import '../../models/chat_attachment.dart';

/// Turns an upload/download failure into a message a user can act on.

String describeAttachmentError(Object e, {required bool uploading}) {
  if (e is DioException) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return 'Network problem. Check your connection and try again.';
      case DioExceptionType.badResponse:
        if (e.response?.statusCode == 404) {
          return 'This file is no longer available.';
        }
        if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
          return 'You don\'t have permission to open this file.';
        }
        break;
      default:
        break;
    }
  }

  if (e is SocketException) {
    return 'Network problem. Check your connection and try again.';
  }

  if (e is FileSystemException) {
    return 'Could not save the file on your device. Check your free storage.';
  }

  return uploading
      ? 'Failed to upload the file. Please try again.'
      : 'Could not open the file. Please try again.';
}

IconData attachmentIcon(AttachmentKind kind) {
  switch (kind) {
    case AttachmentKind.image:
      return Icons.image_outlined;
    case AttachmentKind.video:
      return Icons.play_circle_outline;
    case AttachmentKind.pdf:
      return Icons.picture_as_pdf_outlined;
    case AttachmentKind.presentation:
      return Icons.slideshow_outlined;
    case AttachmentKind.document:
      return Icons.description_outlined;
    case AttachmentKind.spreadsheet:
      return Icons.table_chart_outlined;
    case AttachmentKind.archive:
      return Icons.folder_zip_outlined;
    case AttachmentKind.text:
      return Icons.article_outlined;
    case AttachmentKind.other:
      return Icons.insert_drive_file_outlined;
  }
}

/// The inside of a chat bubble for a `file` message: an inline image
/// preview, or a file card (icon, name, type) that opens / downloads on tap.
class AttachmentMessage extends StatefulWidget {
  final ChatAttachment attachment;
  final bool isMe;

  const AttachmentMessage({
    super.key,
    required this.attachment,
    required this.isMe,
  });

  @override
  State<AttachmentMessage> createState() => _AttachmentMessageState();
}

class _AttachmentMessageState extends State<AttachmentMessage> {
  bool _busy = false;
  double? _progress;

  // On my (champagne) bubble the content is deep teal; on theirs it is light.
  Color get _foreground => widget.isMe ? MT.bg : MT.text;

  Color get _secondary =>
      widget.isMe ? MT.bg.withValues(alpha: 0.65) : MT.textSecondary;

  @override
  Widget build(BuildContext context) {
    if (widget.attachment.isImage) return _buildImagePreview();
    return _buildFileCard();
  }

  // ── Image ────────────────────────────────────────────────────────────────

  Widget _buildImagePreview() {
    final a = widget.attachment;
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => AttachmentImageViewer(attachment: a)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 200,
          height: 200,
          child: Image.network(
            a.url,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              final total = progress.expectedTotalBytes;
              return Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: MT.champagne,
                  value: total != null
                      ? progress.cumulativeBytesLoaded / total
                      : null,
                ),
              );
            },
            errorBuilder: (context, error, stack) => Container(
              color: MT.elevated,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.broken_image_outlined,
                    size: 36,
                    color: MT.textSecondary,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Preview unavailable\nTap to open',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: MT.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Everything else (video, PDF, PPT/PPTX, Word, Excel, ZIP, …) ──────────

  Widget _buildFileCard() {
    final a = widget.attachment;
    final subtitle = _busy
        ? (_progress != null
              ? 'Downloading ${(_progress! * 100).round()}%'
              : 'Opening…')
        : (a.isVideo
              ? '${a.typeLabel} · Tap to play'
              : '${a.typeLabel} · Tap to open');

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _busy ? null : _open,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: widget.isMe
              ? MT.bg.withValues(alpha: 0.10)
              : MT.elevated,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              attachmentIcon(a.kind),
              color: widget.isMe ? MT.bg : MT.champagne,
              size: 30,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.fileName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _foreground,
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: _secondary, fontSize: 11),
                  ),
                  if (_busy) ...[
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: _progress,
                      minHeight: 3,
                      color: widget.isMe ? MT.bg : MT.champagne,
                      backgroundColor: Colors.transparent,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Download',
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(),
              icon: Icon(Icons.download_rounded, size: 20, color: _foreground),
              onPressed: _busy ? null : _launchExternally,
            ),
          ],
        ),
      ),
    );
  }

  // ── Actions ──────────────────────────────────────────────────────────────

  /// Hands the download URL to the system (browser / downloader / player).
  Future<bool> _tryLaunch() async {
    final uri = Uri.tryParse(widget.attachment.url);
    if (uri == null) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Attachment launch error: $e');
      return false;
    }
  }

  Future<void> _launchExternally() async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _tryLaunch();
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the download link.')),
      );
    }
  }

  /// Downloads the file into the app's temp folder (once) and returns it.
  Future<File> _downloadToTemp() async {
    final a = widget.attachment;

    final dir = Directory('${Directory.systemTemp.path}/arah_attachments');

    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final safeName = a.fileName.replaceAll(RegExp(r'[^\w.\- ]'), '_');

    final target = File('${dir.path}/${a.url.hashCode.abs()}_$safeName');

    if (await target.exists() && await target.length() > 0) {
      return target;
    }

    final part = File('${target.path}.part');

    try {
      await Dio().download(
        a.url,
        part.path,
        onReceiveProgress: (received, total) {
          if (!mounted || total <= 0) return;

          setState(() {
            _progress = received / total;
          });
        },
      );

      if (!await part.exists() || await part.length() == 0) {
        throw Exception('Downloaded file is empty.');
      }

      await part.rename(target.path);

      return target;
    } catch (_) {
      if (await part.exists()) {
        await part.delete();
      }
      rethrow;
    }
  }

  Future<void> _open() async {
    final a = widget.attachment;
    final messenger = ScaffoldMessenger.of(context);

    // Videos: open externally without downloading.
    if (a.isVideo) {
      await _launchExternally();
      return;
    }

    setState(() {
      _busy = true;
      _progress = null;
    });

    try {
      final file = await _downloadToTemp();
      final result = await OpenFile.open(file.path);

      if (result.type != ResultType.done) {
        final launched = await _tryLaunch();

        if (!launched) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                'No app found to open ${a.typeLabel} files. '
                'Try the download button.',
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Attachment open error: $e');

      messenger.showSnackBar(
        SnackBar(
          content: Text(describeAttachmentError(e, uploading: false)),
          action: SnackBarAction(label: 'Retry', onPressed: _open),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }
}

/// Full-screen, pinch-to-zoom viewer for image attachments.
class AttachmentImageViewer extends StatelessWidget {
  final ChatAttachment attachment;
  const AttachmentImageViewer({super.key, required this.attachment});

  Future<void> _download(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.tryParse(attachment.url);
    bool ok = false;
    if (uri != null) {
      try {
        ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        ok = false;
      }
    }
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the download link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          attachment.fileName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          IconButton(
            tooltip: 'Download',
            icon: const Icon(Icons.download_rounded),
            onPressed: () => _download(context),
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Image.network(
            attachment.url,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              final total = progress.expectedTotalBytes;
              return Center(
                child: CircularProgressIndicator(
                  color: Colors.white,
                  value: total != null
                      ? progress.cumulativeBytesLoaded / total
                      : null,
                ),
              );
            },
            errorBuilder: (context, error, stack) => const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'This image could not be loaded.',
                style: TextStyle(color: Colors.white70),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
