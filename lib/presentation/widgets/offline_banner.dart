import 'package:flutter/material.dart';

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({
    super.key,
    required this.isOnline,
    required this.pendingCount,
  });

  final bool isOnline;
  final int pendingCount;

  @override
  Widget build(BuildContext context) {
    if (isOnline && pendingCount == 0) {
      return const SizedBox.shrink();
    }

    final text = isOnline
        ? 'Sincronizando cambios pendientes: $pendingCount'
        : 'Sin conexión · $pendingCount cambio(s) pendiente(s)';

    return Material(
      color: isOnline ? const Color(0xFFEFF6FF) : const Color(0xFFFFFBEB),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(isOnline ? Icons.sync : Icons.wifi_off, size: 18, color: const Color(0xFF92400E)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF334155)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
