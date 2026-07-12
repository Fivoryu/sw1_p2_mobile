import 'package:flutter/material.dart';

import '../../core/models/workflow_models.dart';

/// A vertical stepper that renders ordered [WorkflowTaskSummary] items.
///
/// - Completed tasks: green checkmark, dimmed name with strikethrough
/// - Current task: blue circle with bold name
/// - Pending tasks: grey circle with normal weight
class TaskStepper extends StatelessWidget {
  const TaskStepper({
    super.key,
    required this.tasks,
  });

  final List<WorkflowTaskSummary> tasks;

  /// Returns the index of the first non-completed task, or -1 if all complete.
  int get _currentIndex {
    for (var i = 0; i < tasks.length; i++) {
      final status = tasks[i].status.toLowerCase();
      if (status != 'completed' && status != 'completado' && status != 'done') {
        return i;
      }
    }
    return -1;
  }

  bool _isCompleted(WorkflowTaskSummary task) {
    final status = task.status.toLowerCase();
    return status == 'completed' || status == 'completado' || status == 'done';
  }

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'No hay tareas registradas todavía.',
          style: TextStyle(color: Color(0xFF64748B)),
          textAlign: TextAlign.center,
        ),
      );
    }

    final currentIdx = _currentIndex;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: List.generate(tasks.length, (index) {
        final task = tasks[index];
        final isCompleted = _isCompleted(task);
        final isCurrent = index == currentIdx;
        final isLast = index == tasks.length - 1;

        return _StepTile(
          task: task,
          isCompleted: isCompleted,
          isCurrent: isCurrent,
          isLast: isLast,
        );
      }),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.task,
    required this.isCompleted,
    required this.isCurrent,
    required this.isLast,
  });

  final WorkflowTaskSummary task;
  final bool isCompleted;
  final bool isCurrent;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    // Determine icon and colors
    final IconData icon;
    final Color iconBgColor;
    final Color iconFgColor;
    final Color lineColor;
    final TextStyle nameStyle;
    final Color textColor;

    if (isCompleted) {
      icon = Icons.check_rounded;
      iconBgColor = const Color(0xFFECFDF5);
      iconFgColor = const Color(0xFF059669);
      lineColor = const Color(0xFF059669);
      nameStyle = const TextStyle(
        fontWeight: FontWeight.w600,
        decoration: TextDecoration.lineThrough,
        fontSize: 15,
      );
      textColor = const Color(0xFF94A3B8);
    } else if (isCurrent) {
      icon = Icons.radio_button_checked_rounded;
      iconBgColor = const Color(0xFFEFF6FF);
      iconFgColor = const Color(0xFF1D4ED8);
      lineColor = const Color(0xFFCBD5E1);
      nameStyle = const TextStyle(fontWeight: FontWeight.w800, fontSize: 15);
      textColor = const Color(0xFF0F172A);
    } else {
      icon = Icons.radio_button_unchecked_rounded;
      iconBgColor = const Color(0xFFF1F5F9);
      iconFgColor = const Color(0xFF94A3B8);
      lineColor = const Color(0xFFE2E8F0);
      nameStyle = const TextStyle(fontWeight: FontWeight.w500, fontSize: 15);
      textColor = const Color(0xFF94A3B8);
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Step indicator column
          SizedBox(
            width: 36,
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 18, color: iconFgColor),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: lineColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Content
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(task.taskName, style: nameStyle.copyWith(color: textColor)),
                  if (task.departmentName != null && task.departmentName!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      task.departmentName!,
                      style: TextStyle(
                        color: isCompleted ? const Color(0xFFCBD5E1) : const Color(0xFF64748B),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (task.nextAction.isNotEmpty && isCurrent) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        task.nextAction,
                        style: const TextStyle(
                          color: Color(0xFF1D4ED8),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
