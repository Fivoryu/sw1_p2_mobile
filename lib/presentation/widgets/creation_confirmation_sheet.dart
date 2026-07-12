import 'package:flutter/material.dart';

/// A bottom sheet shown after a workflow instance is successfully created.
///
/// Displays código, estado, and próximo_paso from the workflow start response,
/// with a "Ver mis trámites" button that pops back home.
class CreationConfirmationSheet extends StatelessWidget {
  const CreationConfirmationSheet({
    super.key,
    required this.caseCode,
    required this.status,
    required this.nextStep,
  });

  final String caseCode;
  final String status;
  final String nextStep;

  /// Shows the confirmation sheet as a modal bottom sheet.
  ///
  /// Returns when the sheet is dismissed.
  static Future<void> show(
    BuildContext context, {
    required String caseCode,
    required String status,
    required String nextStep,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => CreationConfirmationSheet(
        caseCode: caseCode,
        status: status,
        nextStep: nextStep,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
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
            const SizedBox(height: 24),
            // Success icon
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF059669),
                  size: 36,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Text(
                '¡Trámite creado!',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            const SizedBox(height: 20),
            // Details
            _DetailRow(label: 'Código', value: caseCode),
            const SizedBox(height: 12),
            _DetailRow(label: 'Estado', value: status),
            const SizedBox(height: 12),
            _DetailRow(label: 'Próximo paso', value: nextStep),
            const SizedBox(height: 24),
            // Action button
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop(); // Close sheet
                  Navigator.of(context).pop(); // Pop catalog screen → back to home
                },
                icon: const Icon(Icons.list_alt_rounded),
                label: const Text('Ver mis trámites'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
