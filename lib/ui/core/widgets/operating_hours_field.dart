import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

/// Reusable **From** and **To** time-picker selector for daily salon operating
/// hours, keeping a backing [TextEditingController] synced as `"09:00 AM - 08:00 PM"`.
class OperatingHoursField extends StatelessWidget {
  /// Creates an [OperatingHoursField].
  const OperatingHoursField({
    required this.label,
    required this.controller,
    this.defaultFrom = const TimeOfDay(hour: 9, minute: 0),
    this.defaultTo = const TimeOfDay(hour: 20, minute: 0),
    super.key,
  });

  /// Section title rendered above the pickers (e.g., `Mon - Fri Hours`).
  final String label;

  /// Backing text controller storing the formatted range (or `'Closed'`).
  final TextEditingController controller;

  /// Fallback opening time when [controller] cannot be parsed as a time range.
  final TimeOfDay defaultFrom;

  /// Fallback closing time when [controller] cannot be parsed as a time range.
  final TimeOfDay defaultTo;

  /// Formats a [TimeOfDay] consistently into 12-hour `hh:mm AM/PM` notation.
  static String formatTimeOfDay(TimeOfDay time) {
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    final hour12 = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final h = hour12.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m $period';
  }

  /// Parses a `"09:00 AM - 08:00 PM"` string into `from` and `to` [TimeOfDay] values.
  static ({TimeOfDay from, TimeOfDay to}) parseRange(
    String raw, {
    TimeOfDay defaultFrom = const TimeOfDay(hour: 9, minute: 0),
    TimeOfDay defaultTo = const TimeOfDay(hour: 20, minute: 0),
  }) {
    final matches = RegExp(
      r'(\d{1,2}):(\d{2})\s*(AM|PM)',
      caseSensitive: false,
    ).allMatches(raw).toList();

    TimeOfDay? parseMatch(RegExpMatch match) {
      final hourRaw = int.tryParse(match.group(1) ?? '');
      final minuteRaw = int.tryParse(match.group(2) ?? '');
      final meridiem = (match.group(3) ?? '').toUpperCase();
      if (hourRaw == null ||
          minuteRaw == null ||
          hourRaw < 1 ||
          hourRaw > 12 ||
          minuteRaw < 0 ||
          minuteRaw > 59) {
        return null;
      }
      final hour24 = meridiem == 'AM'
          ? (hourRaw == 12 ? 0 : hourRaw)
          : (hourRaw == 12 ? 12 : hourRaw + 12);
      return TimeOfDay(hour: hour24, minute: minuteRaw);
    }

    final parsedFrom =
        matches.isNotEmpty ? (parseMatch(matches[0]) ?? defaultFrom) : defaultFrom;
    final parsedTo =
        matches.length >= 2 ? (parseMatch(matches[1]) ?? defaultTo) : defaultTo;
    return (from: parsedFrom, to: parsedTo);
  }

  Future<void> _pickTime({
    required BuildContext context,
    required bool pickingFrom,
    required TimeOfDay currentFrom,
    required TimeOfDay currentTo,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: pickingFrom ? currentFrom : currentTo,
      helpText: pickingFrom ? '$label • From Time' : '$label • To Time',
    );
    if (picked == null) return;

    final nextFrom = pickingFrom ? picked : currentFrom;
    final nextTo = pickingFrom ? currentTo : picked;
    controller.text =
        '${formatTimeOfDay(nextFrom)} - ${formatTimeOfDay(nextTo)}';
  }

  void _toggleClosed(bool currentlyClosed) {
    if (currentlyClosed) {
      controller.text =
          '${formatTimeOfDay(defaultFrom)} - ${formatTimeOfDay(defaultTo)}';
    } else {
      controller.text = 'Closed';
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final rawText = value.text.trim();
        final isClosed = rawText.toLowerCase().contains('closed');
        final parsed = parseRange(
          rawText,
          defaultFrom: defaultFrom,
          defaultTo: defaultTo,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(label, style: AppTypography.labelMd),
                InkWell(
                  borderRadius: BorderRadius.circular(9999),
                  onTap: () => _toggleClosed(isClosed),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    child: Text(
                      isClosed ? 'Set Hours' : 'Mark Closed',
                      style: AppTypography.labelSm.copyWith(
                        color: isClosed
                            ? AppColors.primary
                            : AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (isClosed)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _toggleClosed(true),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLow,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.event_busy_outlined,
                        size: 18,
                        color: AppColors.outline,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Closed (Tap to set opening hours)',
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Row(
                children: <Widget>[
                  Expanded(
                    child: _TimeSlotButton(
                      caption: 'From',
                      formattedTime: formatTimeOfDay(parsed.from),
                      semanticsLabel: '$label From Time',
                      onTap: () => _pickTime(
                        context: context,
                        pickingFrom: true,
                        currentFrom: parsed.from,
                        currentTo: parsed.to,
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      'to',
                      style: TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Expanded(
                    child: _TimeSlotButton(
                      caption: 'To',
                      formattedTime: formatTimeOfDay(parsed.to),
                      semanticsLabel: '$label To Time',
                      onTap: () => _pickTime(
                        context: context,
                        pickingFrom: false,
                        currentFrom: parsed.from,
                        currentTo: parsed.to,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _TimeSlotButton extends StatelessWidget {
  const _TimeSlotButton({
    required this.caption,
    required this.formattedTime,
    required this.semanticsLabel,
    required this.onTap,
  });

  final String caption;
  final String formattedTime;
  final String semanticsLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: Material(
        color: AppColors.surfaceLow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.access_time_rounded,
                  size: 17,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        caption,
                        style: AppTypography.labelSm.copyWith(
                          fontSize: 10,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        formattedTime,
                        style: AppTypography.bodyMd.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
