import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

enum BadgeTone { neutral, primary, success, warning, error }

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
  });

  factory StatusBadge.fromStatus(String status) {
    final String upper = status.trim().toUpperCase();
    if (upper.contains('APPROVED') && upper != 'SPV_APPROVED' ||
        upper.contains('DONE') ||
        upper.contains('COMPLETED') ||
        upper.contains('DELIVERED') ||
        upper == 'VALID' ||
        upper == 'LIKELY_VALID' ||
        upper == 'VISITED' ||
        upper == 'REGISTERED_ACTIVE' ||
        upper == 'ACCEPTED' ||
        upper == 'AVAILABLE' ||
        upper == 'PUBLISHED' ||
        upper == 'ACTIVE' ||
        upper == 'RELEASED') {
      return StatusBadge(label: status, tone: BadgeTone.success);
    }
    if (upper.contains('REJECT') && !upper.contains('PARTIAL_REJECT') ||
        upper.contains('CANCEL') ||
        upper.contains('CLOSED') ||
        upper.contains('FAILED') ||
        upper.contains('ANOMALY') ||
        upper == 'BROKEN' ||
        upper == 'SKIPPED' ||
        upper == 'OVERDUE') {
      return StatusBadge(label: status, tone: BadgeTone.error);
    }
    if (upper.contains('PENDING') ||
        upper.contains('DRAFT') ||
        upper.contains('PARTIAL') ||
        upper.contains('WAIT') ||
        upper.contains('LOCKED') ||
        upper == 'SUBMITTED' ||
        upper == 'SPV_APPROVED' ||
        upper == 'IN_SERVICE' ||
        upper == 'OPEN' ||
        upper == 'INCOMPLETE' ||
        upper == 'WARNING') {
      return StatusBadge(label: status, tone: BadgeTone.warning);
    }
    if (upper.contains('IN_TRANSIT') ||
        upper.contains('IN_PROGRESS') ||
        upper.contains('READY') ||
        upper.contains('FINAL') ||
        upper == 'SCHEDULED') {
      return StatusBadge(label: status, tone: BadgeTone.primary);
    }
    return StatusBadge(label: status, tone: BadgeTone.neutral);
  }

  final String label;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (tone) {
      BadgeTone.primary => (const Color(0xFFEFF6FF), AppTheme.primaryDark),
      BadgeTone.success => (AppTheme.successBg, AppTheme.success),
      BadgeTone.warning => (AppTheme.warningBg, AppTheme.warning),
      BadgeTone.error => (AppTheme.errorBg, AppTheme.error),
      BadgeTone.neutral => (AppTheme.surfaceDim, AppTheme.onSurfaceVariant),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
