import 'package:flutter/material.dart';

Color statusColor(String status) {
  switch (status.toLowerCase()) {
    case 'diterima':
      return Colors.orange;
    case 'dicuci':
      return Colors.blue;
    case 'dikeringkan':
      return Colors.purple;
    case 'dicek':
      return Colors.teal;
    case 'selesai':
      return Colors.green;
    default:
      return Colors.grey;
  }
}

String statusLabel(String status) {
  if (status.isEmpty) return '-';
  return status[0].toUpperCase() + status.substring(1);
}

class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }
}
