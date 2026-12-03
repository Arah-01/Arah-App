import 'dart:io';
import 'package:dio/dio.dart';
import 'package:cloudinary_public/cloudinary_public.dart';
import 'package:flutter/foundation.dart' show debugPrint;

class StorageService {
  static const String _cloudName = 'ylnpvllu';
  static const String _uploadPreset = 'Arah.St';

  static const int _maxImageSize = 5 * 1024 * 1024;
  static const int _maxDocumentSize = 25 * 1024 * 1024;

  final CloudinaryPublic _cloudinary = CloudinaryPublic(
    _cloudName,
    _uploadPreset,
    cache: false,
  );

  static const List<String> _imageExtensions = ['jpg', 'jpeg', 'png', 'webp'];

  static const List<String> _documentExtensions = [
    'pdf',
    'ppt',
    'pptx',
    'doc',
    'docx',
  ];

  String _getExtension(String filePath) {
    return filePath.split(RegExp(r'[/\\]')).last.split('.').last.toLowerCase();
  }

  Future<File> _validateFile(String filePath, {required bool isImage}) async {
    final file = File(filePath);

    if (!await file.exists()) {
      throw Exception('File not found: $filePath');
    }

    final extension = _getExtension(filePath);

    final allowedExtensions = isImage ? _imageExtensions : _documentExtensions;

    if (!allowedExtensions.contains(extension)) {
      throw Exception('Unsupported file format: .$extension');
    }

    final fileSize = await file.length();

    final maxSize = isImage ? _maxImageSize : _maxDocumentSize;

    if (fileSize > maxSize) {
      throw Exception(
        'File size exceeds the maximum allowed size of '
        '${isImage ? 5 : 25} MB.',
      );
    }

    if (fileSize == 0) {
      throw Exception('Cannot upload an empty file.');
    }

    return file;
  }

  Future<String> _uploadFile({
    required String filePath,
    required String folder,
    required bool isImage,
    void Function(double progress)? onProgress,
  }) async {
    final file = await _validateFile(filePath, isImage: isImage);

    final fileName =
        '${DateTime.now().millisecondsSinceEpoch}_'
        '${file.path.split(RegExp(r'[/\\]')).last}';

    final cloudinaryFile = CloudinaryFile.fromFile(
      file.path,
      identifier: fileName,
      folder: folder,
      resourceType: isImage
          ? CloudinaryResourceType.Image
          : CloudinaryResourceType.Auto,
    );

    CloudinaryResponse response;

    try {
      response = await _cloudinary.uploadFile(
        cloudinaryFile,
        onProgress: (count, total) {
          if (total > 0 && onProgress != null) {
            onProgress(count / total);
          }
        },
      );
    } on DioException catch (e) {
      debugPrint('Cloudinary status: ${e.response?.statusCode}');
      debugPrint('Cloudinary response: ${e.response?.data}');
      rethrow;
    }

    if (response.secureUrl.isEmpty) {
      throw Exception('Cloudinary returned an empty URL.');
    }

    return response.secureUrl;
  }

  // Profile picture upload
  Future<String> uploadProfilePicture(String uid, String filePath) async {
    try {
      return await _uploadFile(
        filePath: filePath,
        folder: 'profile_pics/$uid',
        isImage: true,
      );
    } catch (e) {
      debugPrint('uploadProfilePicture error: $e');
      rethrow;
    }
  }

  // Profile cover photo upload
  Future<String> uploadCoverPicture(String uid, String filePath) async {
    try {
      return await _uploadFile(
        filePath: filePath,
        folder: 'cover_pics/$uid',
        isImage: true,
      );
    } catch (e) {
      debugPrint('uploadCoverPicture error: $e');
      rethrow;
    }
  }

  // Chat attachment upload
  Future<String> uploadChatAttachment(
    String chatId,
    String filePath, {
    void Function(double progress)? onProgress,
  }) async {
    try {
      final extension = _getExtension(filePath);

      final isImage = _imageExtensions.contains(extension);
      final isDocument = _documentExtensions.contains(extension);

      if (!isImage && !isDocument) {
        throw Exception('Unsupported chat attachment format: .$extension');
      }

      return await _uploadFile(
        filePath: filePath,
        folder: 'chats/$chatId',
        isImage: isImage,
        onProgress: onProgress,
      );
    } catch (e) {
      debugPrint('uploadChatAttachment error: $e');
      rethrow;
    }
  }

  // Task document upload
  Future<String> uploadTaskAttachment(String taskId, String filePath) async {
    try {
      return await _uploadFile(
        filePath: filePath,
        folder: 'tasks/$taskId',
        isImage: false,
      );
    } catch (e) {
      debugPrint('uploadTaskAttachment error: $e');
      rethrow;
    }
  }
}
