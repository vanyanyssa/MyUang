import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../data/services/local_receipt_storage_service.dart';

/// Dialog pratinjau foto bukti transaksi layar penuh dengan dukungan zoom (`InteractiveViewer`).
Future<void> showReceiptPreviewDialog(
  BuildContext context, {
  String? imagePath,
  String? receiptUrl,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 8, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Foto Bukti Transaksi',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 460),
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(24)),
              child: InteractiveViewer(
                child: ReceiptImageView(
                  imagePath: imagePath,
                  receiptUrl: receiptUrl,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Menampilkan gambar bukti dari file lokal terlebih dahulu, atau fallback ke URL cloud.
class ReceiptImageView extends StatelessWidget {
  final String? imagePath;
  final String? receiptUrl;
  final BoxFit fit;
  final double? height;
  final double? width;

  const ReceiptImageView({
    super.key,
    this.imagePath,
    this.receiptUrl,
    this.fit = BoxFit.cover,
    this.height,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    if (imagePath != null && imagePath!.startsWith('data:image/')) {
      try {
        final bytes = UriData.parse(imagePath!).contentAsBytes();
        return Image.memory(
          bytes,
          fit: fit,
          height: height,
          width: width,
          errorBuilder: (_, _, _) => _fallbackPlaceholder(context),
        );
      } catch (_) {
        return _fallbackPlaceholder(context);
      }
    }

    final hasLocalFile =
        !kIsWeb && imagePath != null && imagePath!.isNotEmpty && File(imagePath!).existsSync();

    if (hasLocalFile) {
      return Image.file(
        File(imagePath!),
        fit: fit,
        height: height,
        width: width,
        errorBuilder: (_, _, _) => _fallbackPlaceholder(context),
      );
    }

    if (kIsWeb && imagePath != null && imagePath!.isNotEmpty) {
      return Image.network(
        imagePath!,
        fit: fit,
        height: height,
        width: width,
        errorBuilder: (_, _, _) => _fallbackPlaceholder(context),
      );
    }

    if (receiptUrl != null && receiptUrl!.isNotEmpty) {
      return Image.network(
        receiptUrl!,
        fit: fit,
        height: height,
        width: width,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return SizedBox(
            height: height ?? 160,
            child: const Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          );
        },
        errorBuilder: (_, _, _) => _fallbackPlaceholder(context),
      );
    }

    return _fallbackPlaceholder(context);
  }

  Widget _fallbackPlaceholder(BuildContext context) {
    return Container(
      height: height ?? 160,
      width: width ?? double.infinity,
      color: Colors.grey.withValues(alpha: 0.12),
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_outlined, size: 32, color: Colors.grey),
          SizedBox(height: 6),
          Text(
            'Foto tidak tersedia di perangkat ini',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

/// Widget pemilih, preview, ganti, dan hapus foto bukti transaksi di form.
class ReceiptPickerWidget extends StatefulWidget {
  final String transactionId;
  final String? imagePath;
  final String? receiptUrl;
  final ValueChanged<String?> onImageChanged;
  final VoidCallback onRemoveReceipt;

  const ReceiptPickerWidget({
    super.key,
    required this.transactionId,
    this.imagePath,
    this.receiptUrl,
    required this.onImageChanged,
    required this.onRemoveReceipt,
  });

  @override
  State<ReceiptPickerWidget> createState() => _ReceiptPickerWidgetState();
}

class _ReceiptPickerWidgetState extends State<ReceiptPickerWidget> {
  final ImagePicker _picker = ImagePicker();
  final LocalReceiptStorageService _storageService =
      LocalReceiptStorageService();
  bool _isProcessing = false;

  Future<void> _pickImage(ImageSource source) async {
    setState(() => _isProcessing = true);
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;

      final savedPath = await _storageService.saveReceiptFromXFile(
        file: picked,
        transactionId: widget.transactionId,
      );

      // Hapus file lama bila sebelumnya sudah ada salinan lokal berbeda
      if (widget.imagePath != null && widget.imagePath != savedPath) {
        await _storageService.deleteLocalReceipt(widget.imagePath);
      }

      widget.onImageChanged(savedPath);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto: $e'),
          backgroundColor: AppTheme.expenseColor,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasReceipt = (widget.imagePath != null && widget.imagePath!.isNotEmpty) ||
        (widget.receiptUrl != null && widget.receiptUrl!.isNotEmpty);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canUseCamera = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.receipt_long_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Foto Bukti / Struk (Opsional)',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
                if (_isProcessing)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (hasReceipt) ...[
              GestureDetector(
                onTap: () => showReceiptPreviewDialog(
                  context,
                  imagePath: widget.imagePath,
                  receiptUrl: widget.receiptUrl,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      ReceiptImageView(
                        imagePath: widget.imagePath,
                        receiptUrl: widget.receiptUrl,
                        height: 170,
                        width: double.infinity,
                      ),
                      Container(
                        margin: const EdgeInsets.all(8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.zoom_in_rounded,
                                color: Colors.white, size: 15),
                            SizedBox(width: 4),
                            Text(
                              'Perbesar',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isProcessing
                          ? null
                          : () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_rounded, size: 18),
                      label: const Text('Ganti Foto'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.expenseColor,
                        side: BorderSide(
                          color: AppTheme.expenseColor.withValues(alpha: 0.4),
                        ),
                      ),
                      onPressed: _isProcessing ? null : widget.onRemoveReceipt,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Hapus Foto'),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Text(
                'Simpan foto struk belanja atau bukti transfer biar catatan makin lengkap.',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (canUseCamera) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isProcessing
                            ? null
                            : () => _pickImage(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_rounded, size: 18),
                        label: const Text('Kamera'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isProcessing
                          ? null
                          : () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_rounded, size: 18),
                      label: const Text('Pilih Galeri'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
