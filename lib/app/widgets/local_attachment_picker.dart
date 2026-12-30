import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;

import '../../models/chat_attachment.dart';
import '../../screens/chat/attachment_message.dart' show attachmentIcon;
import '../theme/midnight_teal.dart';
import 'brand/arah_ui.dart';

/// Lets the user choose files and remove them again.
///
/// SELECTION ONLY: nothing is read, uploaded or stored. Delivery files and
/// dispute evidence must not go through the public Cloudinary upload, so the
/// picked files stay in the parent's state until a secure upload exists.
///
/// Type and size limits reuse [AttachmentRules]; the server contract may
/// define different ones.
class LocalAttachmentPicker extends StatefulWidget {
  static const int maxFiles = 5;

  final String label;
  final List<PlatformFile> files;
  final ValueChanged<List<PlatformFile>> onChanged;

  const LocalAttachmentPicker({
    super.key,
    required this.label,
    required this.files,
    required this.onChanged,
  });

  @override
  State<LocalAttachmentPicker> createState() => _LocalAttachmentPickerState();
}

class _LocalAttachmentPickerState extends State<LocalAttachmentPicker> {
  bool _picking = false;
  String? _error;

  Future<void> _pick() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: AttachmentRules.allExtensions,
        allowMultiple: true,
      );
      if (result == null || !mounted) return;

      final files = [...widget.files];
      String? error;
      for (final file in result.files) {
        final invalid =
            AttachmentRules.validate(fileName: file.name, sizeBytes: file.size);
        if (invalid != null) {
          error = '${file.name}: $invalid';
        } else if (files
            .any((f) => f.name == file.name && f.size == file.size)) {
          continue;
        } else if (files.length >= LocalAttachmentPicker.maxFiles) {
          error = 'You can add up to ${LocalAttachmentPicker.maxFiles} files.';
        } else {
          files.add(file);
        }
      }
      widget.onChanged(files);
      setState(() => _error = error);
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.code.contains('denied')
          ? 'Permission denied. Allow ARAH to access your files in your '
              'device settings.'
          : 'Could not open the file picker. Please try again.');
    } catch (e) {
      debugPrint('LocalAttachmentPicker error: $e');
      if (!mounted) return;
      setState(
          () => _error = 'Could not open the file picker. Please try again.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _remove(PlatformFile file) {
    setState(() => _error = null);
    widget.onChanged(widget.files.where((f) => f != file).toList());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: MT.label),
        const SizedBox(height: 4),
        const Text(
          'Images up to 5 MB; PDF, Word or PowerPoint up to 25 MB. '
          'Up to ${LocalAttachmentPicker.maxFiles} files.',
          style: MT.caption,
        ),
        const SizedBox(height: 10),
        for (final file in widget.files) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
            decoration: BoxDecoration(
              color: MT.card,
              borderRadius: BorderRadius.circular(MT.radiusField),
              border: Border.all(color: MT.border),
            ),
            child: Row(
              children: [
                Icon(
                  attachmentIcon(AttachmentRules.kindOfExtension(
                      AttachmentRules.extensionOf(file.name))),
                  color: MT.sage,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(file.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MT.label),
                      Text(AttachmentRules.formatBytes(file.size),
                          style: MT.caption),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove ${file.name}',
                  icon:
                      const Icon(Icons.close_rounded, color: MT.textSecondary),
                  onPressed: () => _remove(file),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_error != null) ...[
          ArahErrorBanner(message: _error!),
          const SizedBox(height: 8),
        ],
        ArahOutlinedButton(
          label: widget.files.isEmpty ? 'Choose files' : 'Add more files',
          icon: Icons.attach_file_rounded,
          loading: _picking,
          onPressed: widget.files.length >= LocalAttachmentPicker.maxFiles
              ? null
              : _pick,
        ),
      ],
    );
  }
}
