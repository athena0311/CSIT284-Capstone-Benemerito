import 'package:flutter/material.dart';

import 'package:capstone_benemerito/models/schedule_item.dart';

const _blockGreyBold = Color(0xFF3F3A4A);
const _blockGreyRegular = Color(0xFF5A5468);

/// Weekly Monday–Saturday grid, 7 AM to 6 PM.
class TimetableScreen extends StatelessWidget {
  const TimetableScreen({super.key, required this.items});

  /// Classes to draw (loaded from Firestore by the home screen).
  final List<ScheduleItem> items;

  static const int startHour = 7;
  static const int endHour = 18;
  static const double hourHeight = 56;
  static const double axisWidth = 48;

  /// Extra room above and below the grid so the first and last
  /// hour labels aren't clipped.
  static const double vPad = 10;

  static const _labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  @override
  Widget build(BuildContext context) {
    final todayWeekday = DateTime.now().weekday;
    final gridHeight = (endHour - startHour) * hourHeight;
    final totalHeight = gridHeight + vPad * 2;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Weekly Timetable')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
        child: Column(
          children: [
            Row(
              children: [
                const SizedBox(width: axisWidth),
                for (var d = 1; d <= 6; d++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        _labels[d - 1],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: d == todayWeekday ? scheme.primary : null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: axisWidth,
                  height: totalHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var h = startHour; h <= endHour; h++)
                        Positioned(
                          // vPad shifts everything down; -7 centers the label
                          // on its grid line.
                          top: vPad + (h - startHour) * hourHeight - 7,
                          right: 6,
                          child: Text(
                            ScheduleItem.format(h * 60).replaceAll(':00', ''),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                    ],
                  ),
                ),
                for (var d = 1; d <= 6; d++)
                  Expanded(
                    child: _DayColumn(
                      weekday: d,
                      isToday: d == todayWeekday,
                      height: totalHeight,
                      items: items,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.weekday,
    required this.isToday,
    required this.height,
    required this.items,
  });

  final int weekday;
  final bool isToday;
  final double height;
  final List<ScheduleItem> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dayItems = items.where((x) => x.dayOfWeek == weekday);
    const hh = TimetableScreen.hourHeight;
    const sh = TimetableScreen.startHour;
    const pad = TimetableScreen.vPad;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: isToday ? scheme.primaryContainer.withValues(alpha: 0.35) : null,
        border: Border(left: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Stack(
        children: [
          // Include the final line (endHour) so the grid closes at 6 PM.
          for (var h = 0; h <= TimetableScreen.endHour - sh; h++)
            Positioned(
              top: pad + h * hh,
              left: 0,
              right: 0,
              child: Divider(height: 1, color: Theme.of(context).dividerColor),
            ),
          for (final i in dayItems)
            Positioned(
              top: pad + (i.startMinutes - sh * 60) / 60 * hh,
              left: 2,
              right: 2,
              height: (i.endMinutes - i.startMinutes) / 60 * hh - 2,
              child: Tooltip(
                message: '${i.subject}\n${i.timeRange}\n${i.room}',
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: i.color,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Color.lerp(i.color, Colors.black, 0.14)!,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        i.subjectCode,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _blockGreyBold,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        i.room,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _blockGreyRegular,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}