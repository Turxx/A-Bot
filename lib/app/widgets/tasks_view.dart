import 'package:flutter/material.dart';

import '../../data/database.dart';
import '../bot_controller.dart';
import '../theme.dart';
import 'ui.dart';

/// One line in the List screen.
sealed class _ListItem {
  final String title;
  final String? subtitle;

  const _ListItem(this.title, this.subtitle);
}

class _ReminderItem extends _ListItem {
  final Reminder reminder;

  _ReminderItem(this.reminder)
      : super(reminder.title, formatClock(reminder.fireAt));
}

class _TaskItem extends _ListItem {
  final Task task;

  _TaskItem(this.task) : super(task.title, null);
}

class TasksView extends StatefulWidget {
  final BotController controller;

  const TasksView({super.key, required this.controller});

  @override
  State<TasksView> createState() => _TasksViewState();
}

class _TasksViewState extends State<TasksView> {
  BotController get c => widget.controller;

  Future<void> _add() async {
    final title = await showDialog<String>(
      context: context,
      builder: (_) => const BuffyTextDialog(
        title: 'Add to your list',
        hint: 'Milk, call mom\u2026',
        confirmLabel: 'Add',
      ),
    );
    if (title != null && title.trim().isNotEmpty) {
      await c.addTaskManually(title.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final now = DateTime.now();
          final todayReminders = c.reminderList
              .where((r) => _sameDay(r.fireAt, now))
              .toList();
          final laterReminders = c.reminderList
              .where((r) => !_sameDay(r.fireAt, now) && r.fireAt.isAfter(now))
              .toList();
          final today = <_ListItem>[
            for (final r in todayReminders) _ReminderItem(r),
            for (final t in c.tasks) _TaskItem(t),
          ];
          final upcoming = <_ListItem>[
            for (final r in laterReminders) _ReminderItem(r),
          ];
          final done = <_ListItem>[
            for (final t in c.doneTasks) _TaskItem(t),
          ];
          final empty =
              today.isEmpty && upcoming.isEmpty && done.isEmpty;

          return Column(
            children: [
              BuffyPageHeader(
                title: 'List',
                subtitle: 'Tasks and reminders.',
                trailing: IconButton(
                  tooltip: 'Add item',
                  onPressed: _add,
                  icon: const Icon(Icons.add, size: 26),
                ),
              ),
              Expanded(
                child: empty
                    ? BuffyEmptyState(
                        title: 'Nothing on your list',
                        message:
                            'Add milk or ask: \u201cremind me to call mom at 8 pm\u201d.',
                        actionLabel: 'Add an item',
                        onAction: _add,
                      )
                    : ListView(
                        padding: const EdgeInsets.only(
                            bottom: BuffySpace.lg),
                        children: [
                          if (today.isNotEmpty) ...[
                            const BuffySectionLabel('Today'),
                            for (final item in today) _row(item),
                          ],
                          if (upcoming.isNotEmpty) ...[
                            const BuffySectionLabel('Upcoming'),
                            for (final item in upcoming) _row(item),
                          ],
                          if (done.isNotEmpty) ...[
                            const BuffySectionLabel('Done'),
                            for (final item in done) _row(item),
                          ],
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(_ListItem item) {
    final task = item is _TaskItem ? item.task : null;
    final reminder = item is _ReminderItem ? item.reminder : null;
    final isDone = task != null && c.doneTasks.any((t) => t.id == task.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: BuffySpace.sm),
      child: Dismissible(
        key: ObjectKey(item),
        direction: DismissDirection.endToStart,
        background: Container(
          margin: const EdgeInsets.symmetric(horizontal: BuffySpace.md),
          padding: const EdgeInsets.only(right: BuffySpace.lg),
          alignment: Alignment.centerRight,
          decoration: BoxDecoration(
            color: BuffyColors.danger.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Icon(Icons.delete_outline,
              color: BuffyColors.danger, size: 22),
        ),
        onDismissed: (_) => _remove(item),
        child: BuffyCard(
          padding: const EdgeInsets.symmetric(
              horizontal: 4, vertical: 2),
          child: reminder != null
              ? ListTile(
                  leading: Icon(
                    Icons.alarm,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(reminder.title,
                      style: Theme.of(context).textTheme.titleMedium),
                  subtitle: Text(formatClock(reminder.fireAt),
                      style: Theme.of(context).textTheme.bodySmall),
                  trailing: IconButton(
                    tooltip: 'Delete reminder',
                    onPressed: () => _remove(item),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                )
              : ListTile(
                  leading: Checkbox(
                    value: isDone,
                    onChanged: !isDone && task != null
                        ? (_) => c.completeTaskManually(task)
                        : null,
                  ),
                  title: Text(
                    item.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: isDone
                          ? BuffyColors.secondary
                          : BuffyColors.text,
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete task',
                    onPressed: () => _remove(item),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ),
        ),
      ),
    );
  }

  Future<void> _remove(_ListItem item) async {
    final messenger = ScaffoldMessenger.of(context);
    if (item is _ReminderItem) {
      final reminder = item.reminder;
      await c.deleteReminder(reminder);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
        content: Text('Deleted \u201c${reminder.title}\u201d.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => c.restoreReminder(reminder.title, reminder.fireAt),
        ),
      ));
    } else if (item is _TaskItem) {
      final task = item.task;
      await c.deleteTaskManually(task);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
        content: Text('Deleted \u201c${task.title}\u201d.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => c.restoreTask(task.title),
        ),
      ));
    }
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
