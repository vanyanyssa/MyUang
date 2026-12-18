import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Mengelola penyimpanan permanen dan validasi foto bukti transaksi di perangkat lokal.
class LocalReceiptStorageService {
  static const int maxReceiptSizeBytes = 5 * 1024 * 1024; // < 5 MB sesuai storage.rules
  static const Set<String> allowedExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
  };

  static String resolveMimeType({String? fileName, String? mimeType}) {
    if (mimeType != null && mimeType.startsWith('image/')) {
      return mimeType;
    }
    final ext = p.extension(fileName ?? '').toLowerCase();
    return switch (ext) {
      '.png' => 'image/png',
      '.webp' => 'image/webp',
      '.gif' => 'image/gif',
      _ => 'image/jpeg',
    };
  }

  static String extensionFromMimeType(String mimeType) {
    return switch (mimeType.toLowerCase()) {
      'image/png' => '.png',
      'image/webp' => '.webp',
      'image/gif' => '.gif',
      _ => '.jpg',
    };
  }

  static void validateReceipt({
    required int byteLength,
    String? fileName,
    String? mimeType,
  }) {
    if (byteLength <= 0) {
      throw const FormatException('File gambar kosong atau tidak terbaca.');
    }
    if (byteLength >= maxReceiptSizeBytes) {
      throw const FormatException(
        'Ukuran foto bukti maksimal 5 MB. Pilih gambar yang lebih kecil ya.',
      );
    }
    final hasValidMime = mimeType != null && mimeType.startsWith('image/');
    final ext = p.extension(fileName ?? '').toLowerCase();
    final hasValidExt = ext.isEmpty || allowedExtensions.contains(ext);
    if (!hasValidMime && !hasValidExt) {
      throw const FormatException(
        'Format file harus berupa gambar (JPG, PNG, WEBP, atau GIF).',
      );
    }
  }

  /// Menyimpan foto hasil pemilihan (`XFile`) dengan validasi ukuran & tipe file.
  /// Pada Web, mengembalikan Data URI agar salinan lokal tetap bertahan di SQLite
  /// saat offline dan dapat diunggah ke Firebase Storage.
  Future<String> saveReceiptFromXFile({
    required XFile file,
    required String transactionId,
  }) async {
    final bytes = await file.readAsBytes();
    final mimeType = resolveMimeType(
      fileName: file.name,
      mimeType: file.mimeType,
    );
    validateReceipt(
      byteLength: bytes.length,
      fileName: file.name,
      mimeType: mimeType,
    );

    if (kIsWeb) {
      return 'data:$mimeType;base64,${base64Encode(bytes)}';
    }

    final appDir = await getApplicationDocumentsDirectory();
    final receiptsDir = Directory(p.join(appDir.path, 'receipts'));
    if (!await receiptsDir.exists()) {
      await receiptsDir.create(recursive: true);
    }

    final rawExt = p.extension(file.name).toLowerCase();
    final ext = allowedExtensions.contains(rawExt)
        ? rawExt
        : extensionFromMimeType(mimeType);
    final fileName =
        '${transactionId}_${DateTime.now().millisecondsSinceEpoch}$ext';
    final targetPath = p.join(receiptsDir.path, fileName);

    final saved = await File(targetPath).writeAsBytes(bytes, flush: true);
    return saved.path;
  }

  /// Menyalin foto dari lokasi sementara (hasil kamera/galeri) ke direktori
  /// dokumen aplikasi agar tetap tersedia setelah aplikasi ditutup.
  Future<String> saveReceiptCopy({
    required String sourcePath,
    required String transactionId,
  }) async {
    if (kIsWeb) {
      return sourcePath;
    }

    final sourceFile = File(sourcePath);
    final length = await sourceFile.length();
    validateReceipt(
      byteLength: length,
      fileName: p.basename(sourcePath),
    );

    final appDir = await getApplicationDocumentsDirectory();
    final receiptsDir = Directory(p.join(appDir.path, 'receipts'));
    if (!await receiptsDir.exists()) {
      await receiptsDir.create(recursive: true);
    }

    final rawExt = p.extension(sourcePath).toLowerCase();
    final ext = allowedExtensions.contains(rawExt) ? rawExt : '.jpg';
    final fileName =
        '${transactionId}_${DateTime.now().millisecondsSinceEpoch}$ext';
    final targetPath = p.join(receiptsDir.path, fileName);

    final copied = await sourceFile.copy(targetPath);
    return copied.path;
  }

  /// Menghapus salinan foto bukti transaksi lokal jika ada.
  Future<void> deleteLocalReceipt(String? path) async {
    if (kIsWeb || path == null || path.isEmpty || path.startsWith('data:')) {
      return;
    }
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Abaikan kegagalan hapus file lokal agar transaksi tetap dapat diproses
    }
  }
}
