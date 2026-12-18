import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/config/firebase_bootstrap.dart';
import '../services/local_receipt_storage_service.dart';

/// Hasil unggahan foto bukti transaksi ke Firebase Storage.
class ReceiptUploadResult {
  final String downloadUrl;
  final String storagePath;

  const ReceiptUploadResult({
    required this.downloadUrl,
    required this.storagePath,
  });
}

/// Sumber data Firebase Storage untuk menyimpan dan menghapus foto bukti transaksi
/// pada path `users/{userId}/receipts/{transactionId}/{fileName}`.
class FirebaseReceiptDataSource {
  FirebaseStorage? _storageInstance;

  FirebaseReceiptDataSource({FirebaseStorage? storage})
      : _storageInstance = storage;

  FirebaseStorage get _storage {
    if (!FirebaseBootstrap.isInitialized && _storageInstance == null) {
      throw StateError('Firebase Storage belum diinisialisasi.');
    }
    return _storageInstance ??= FirebaseStorage.instance;
  }

  Future<ReceiptUploadResult> uploadReceipt({
    required String userId,
    required String transactionId,
    required String localFilePath,
  }) async {
    late Uint8List bytes;
    late String fileName;
    late String contentType;

    if (localFilePath.startsWith('data:')) {
      final uriData = UriData.parse(localFilePath);
      bytes = uriData.contentAsBytes();
      contentType = LocalReceiptStorageService.resolveMimeType(
        mimeType: uriData.mimeType,
      );
      final ext = LocalReceiptStorageService.extensionFromMimeType(contentType);
      fileName = '${transactionId}_${DateTime.now().millisecondsSinceEpoch}$ext';
      LocalReceiptStorageService.validateReceipt(
        byteLength: bytes.length,
        fileName: fileName,
        mimeType: contentType,
      );
    } else if (kIsWeb) {
      throw UnsupportedError(
        'Upload path non-Data-URI di Web tidak didukung. Pilih ulang foto struk.',
      );
    } else {
      final file = File(localFilePath);
      if (!await file.exists()) {
        throw FileSystemException(
          'File bukti transaksi tidak ditemukan',
          localFilePath,
        );
      }
      bytes = await file.readAsBytes();
      fileName = p.basename(localFilePath);
      contentType = LocalReceiptStorageService.resolveMimeType(
        fileName: fileName,
      );
      LocalReceiptStorageService.validateReceipt(
        byteLength: bytes.length,
        fileName: fileName,
        mimeType: contentType,
      );
    }

    final storagePath = 'users/$userId/receipts/$transactionId/$fileName';
    final ref = _storage.ref().child(storagePath);

    await ref.putData(bytes, SettableMetadata(contentType: contentType));
    final downloadUrl = await ref.getDownloadURL();

    return ReceiptUploadResult(
      downloadUrl: downloadUrl,
      storagePath: storagePath,
    );
  }

  Future<void> deleteReceipt(String storagePath) async {
    if (storagePath.isEmpty) return;
    try {
      await _storage.ref().child(storagePath).delete();
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return;
      rethrow;
    }
  }
}
