import 'package:flutter/material.dart';

import '../../data/database.dart';
import '../bot_controller.dart';
import '../theme.dart';
import 'ui.dart';

class LogView extends StatelessWidget {
  final BotController controller;

  const LogView({super.key, required this.controller});

  static IconData _iconFor(String action) {
    switch (action) {
      case 'addTask':
        return Icons.playlist_add;
      case 'addReminder':
        return Icons.notifications_active_outlined;
      case 'completeTask':
        return Icons.check_circle_outline;
      case 'deleteTask':
        return Icons.delete_outline;
      case 'setAlarm':
        return Icons.alarm;
      case 'callContact':
        return Icons.call_outlined;
      case 'sendMessage':
        return Icons.sms_outlined;
      case 'openApp':
        return Icons.open_in_new;
      case 'searchMedia':
        return Icons.search;
      case 'playMedia':
        return Icons.play_circle_outline;
      case 'hideMascot':
        return Icons.visibility_off_outlined;
      case 'listTasks':
        return Icons.checklist;
      default:
        return Icons.bolt_outlined;
    }
  }

  static String _titleFor(String action) {
    switch (action) {
      case 'addTask':
        return 'Added to list';
      case 'addReminder':
        return 'Reminder';
      case 'completeTask':
        return 'Task done';
      case 'deleteTask':
        return 'Task deleted';
      case 'setAlarm':
        return 'Alarm';
      case 'callContact':
        return 'Call';
      case 'sendMessage':
        return 'Message';
      case 'openApp':
        return 'App opened';
      case 'searchMedia':
        return 'Search';
      case 'playMedia':
        return 'Play';
      case 'hideMascot':
        return 'Hidden';
      case 'listTasks':
        return 'List read';
      default:
        return 'Action';
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final logs = controller.logs;
          return Column(
            children: [
              BuffyPageHeader(
                title: 'Log',
                subtitle: 'Every action, and what Buffy decided.',
              ),
              Expanded(
                child: logs.isEmpty
                    ? BuffyEmptyState(
                        title: 'No actions yet',
                        message:
                            'Ask Buffy to add a task or set a reminder. Each action appears here.',
                        actionLabel: null,
                        onAction: null,
                      )
                    : _timeline(context, logs),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _timeline(
    BuildContext context,
    List<ActionLog> logs,
  ) {
    final children = <Widget>[];
    String? lastDay;
    for (final entry in logs) {
      final day = _dayLabel(entry.time);
      if (day != lastDay) {
        if (lastDay != null) {
          children.add(const SizedBox(height: BuffySpace.sm));
        }
        children.add(BuffySectionLabel(day));
        lastDay = day;
      }
      children.add(_entry(context, entry));
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: BuffySpace.xl),
      children: children,
    );
  }

  Widget _entry(BuildContext context, ActionLog entry) {
    final accent = Theme.of(context).colorScheme.primary;
    final (statusColor, statusText) = switch (entry.decision) {
      'run' => (BuffyColors.success, 'Ran'),
      'askFirst' => (BuffyColors.warning, 'Asked first'),
      _ => (BuffyColors.danger, 'Refused'),
    };
    final time = TimeOfDay.fromDateTime(entry.time).format(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: BuffySpace.sm),
      child: BuffyCard(
        padding: const EdgeInsets.symmetric(
            horizontal: BuffySpace.md, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _iconFor(entry.action),
                size: 19,
                color: accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _titleFor(entry.action),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        time,
                        style: const TextStyle(
                            fontSize: 12, color: BuffyColors.secondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.detail,
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _dayLabel(DateTime time) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(time.year, time.month, time.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return '${time.day}/${time.month}/${time.year}';
  }
}
