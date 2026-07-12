import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

/// A bottom sheet that lets the user pick a document from camera, gallery, or file system.
///
/// Returns the selected [File] or `null` if the user cancelled.
class DocumentUploadSheet extends StatelessWidget {
  const DocumentUploadSheet({super.key});

  /// Shows the upload sheet as a modal bottom sheet.
  ///
  /// Returns the selected [File] or `null`.
  static Future<File?> show(BuildContext context) {
    return showModalBottomSheet<File>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const DocumentUploadSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Adjuntar documento',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Seleccioná el origen del archivo. Formatos permitidos: PDF, JPG, PNG (máx. 10 MB).',
              style: TextStyle(color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 24),
            _OptionTile(
              icon: Icons.camera_alt_rounded,
              label: 'Tomar foto',
              subtitle: 'Usar la cámara',
              onTap: () => _pickFromCamera(context),
            ),
            const SizedBox(height: 12),
            _OptionTile(
              icon: Icons.photo_library_rounded,
              label: 'Galería',
              subtitle: 'Elegir de la galería',
              onTap: () => _pickFromGallery(context),
            ),
            const SizedBox(height: 12),
            _OptionTile(
              icon: Icons.folder_open_rounded,
              label: 'Archivo',
              subtitle: 'Seleccionar del dispositivo (PDF, imágenes)',
              onTap: () => _pickFromFiles(context),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  static Future<void> _pickFromCamera(BuildContext context) async {
    final navigator = Navigator.of(context);
    final status = await Permission.camera.request();
    if (!context.mounted) return;
    if (!status.isGranted) {
      // Fallback to gallery on camera denial.
      await _pickFromGallery(context);
      return;
    }

    final picker = ImagePicker();
    final xFile = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
    );

    if (xFile != null && context.mounted) {
      navigator.pop(File(xFile.path));
    }
  }

  static Future<void> _pickFromGallery(BuildContext context) async {
    final navigator = Navigator.of(context);
    final picker = ImagePicker();
    final xFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (xFile != null && context.mounted) {
      navigator.pop(File(xFile.path));
    }
  }

  static Future<void> _pickFromFiles(BuildContext context) async {
    final navigator = Navigator.of(context);
    final result = await FilePicker.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );

    if (result != null && result.files.isNotEmpty && context.mounted) {
      final platformFile = result.files.first;
      if (platformFile.path != null) {
        navigator.pop(File(platformFile.path!));
      }
    }
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFDCE4F0)),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: const Color(0xFF1D4ED8)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }
}
