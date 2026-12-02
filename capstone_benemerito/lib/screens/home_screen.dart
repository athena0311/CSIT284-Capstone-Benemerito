import 'dart:async';

import 'package:flutter/material.dart';

import 'package:capstone_benemerito/data/schedule_repository.dart';
import 'package:capstone_benemerito/models/schedule_item.dart';
import 'package:capstone_benemerito/screens/class_form_screen.dart';
import 'package:capstone_benemerito/screens/timetable_screen.dart';
import 'package:capstone_benemerito/services/notification_service.dart';

const _dayNames = [
  '',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _shortDayNames = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthNames = [
  '',
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Spacing scale used across this screen (8 / 16 / 24).
const double _s1 = 8;
const double _s2 = 16;
const double _s3 = 24;

/// Screens at least this wide switch to a two-column layout.
const double _wideBreakpoint = 900;

/// Soft pastel palette tokens.
class _Pastel {
  static const background = Color(0xFFFAF7FC);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSoft = Color(0xFFF3EEFA);
  static const primary = Color(0xFF7B61B8);
  static const primaryContainer = Color(0xFFE5DCFA);
  static const onPrimaryContainer = Color(0xFF2B2144);
  static const secondaryContainer = Color(0xFFD9F0EA);
  static const onSecondaryContainer = Color(0xFF1D3B34);
  static const border = Color(0xFFE6DFF0);
  static const textMain = Color(0xFF2D263B);
  static const textMuted = Color(0xFF6E6580);
}

/// 158 -> "2 h 38 min", 45 -> "45 min", 120 -> "2 h".
String _formatDuration(int minutes) {
  final total = minutes < 0 ? 0 : minutes;
  final h = total ~/ 60;
  final m = total % 60;
  if (h == 0) return '$m min';
  if (m == 0) return '$h h';
  return '$h h $m min';
}

DateTime _dateForWeekday(DateTime reference, int weekday) {
  final monday = DateTime(
    reference.year,
    reference.month,
    reference.day,
  ).subtract(Duration(days: reference.weekday - 1));
  return monday.add(Duration(days: weekday - 1));
}

String _weekRangeLabel(DateTime reference, int weekOffset) {
  final shifted = reference.add(Duration(days: weekOffset * 7));
  final monday = DateTime(
    shifted.year,
    shifted.month,
    shifted.day,
  ).subtract(Duration(days: shifted.weekday - 1));
  final friday = monday.add(const Duration(days: 4));

  final startMonth = _monthNames[monday.month];
  final endMonth = _monthNames[friday.month];
  if (monday.month == friday.month) {
    return '$startMonth ${monday.day} - ${friday.day}';
  }
  return '$startMonth ${monday.day} - $endMonth ${friday.day}';
}

Color _pastelAccent(Color base) => Color.lerp(base, Colors.white, 0.22)!;
Color _pastelTint(Color base) => Color.lerp(base, Colors.white, 0.90)!;
Color _pastelBorder(Color base) => Color.lerp(base, Colors.white, 0.65)!;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _timer;
  StreamSubscription<List<ScheduleItem>>? _sub;
  bool _remind = false;

  /// Classes loaded live from Firestore.
  List<ScheduleItem> _items = [];
  bool _loading = true;
  Object? _error;

  /// Weekday the user navigated to (1 = Mon … 7 = Sun). Null = follow today.
  int? _pickedDay;

  /// Week offset relative to the current calendar week (0 = this week).
  int _weekOffset = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });

    _sub = ScheduleRepository.instance.watchAll().listen(
      (items) {
        if (!mounted) return;
        setState(() {
          _items = items;
          _loading = false;
          _error = null;
        });
        if (_remind) NotificationService.instance.scheduleWeekly(items);
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _error = e;
          _loading = false;
        });
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _toggleReminders(bool on) async {
    final svc = NotificationService.instance;
    if (!on) {
      await svc.cancelAll();
      setState(() => _remind = false);
      return;
    }
    final ok = await svc.requestPermission();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Allow notifications in Settings to get reminders.'),
        ),
      );
      return;
    }
    await svc.scheduleWeekly(_items);
    if (mounted) setState(() => _remind = true);
  }

  void _selectWeekday(int weekday, int todayWeekday) {
    setState(() {
      _pickedDay = (_weekOffset == 0 && weekday == todayWeekday) ? null : weekday;
    });
  }

  void _goToDay(int delta, int shown, int todayWeekday) {
    var nextWeekOffset = _weekOffset;
    var nextDay = shown + delta;

    if (nextDay < 1) {
      nextWeekOffset -= 1;
      nextDay = 7;
    } else if (nextDay > 7) {
      nextWeekOffset += 1;
      nextDay = 1;
    }

    setState(() {
      _weekOffset = nextWeekOffset;
      _pickedDay = (nextWeekOffset == 0 && nextDay == todayWeekday)
          ? null
          : nextDay;
    });
  }

  void _shiftWeek(int delta, int todayWeekday) {
    final nextOffset = _weekOffset + delta;
    setState(() {
      _weekOffset = nextOffset;
      if (nextOffset == 0 && _pickedDay == todayWeekday) {
        _pickedDay = null;
      } else {
        _pickedDay ??= todayWeekday;
      }
    });
  }

  void _jumpToToday() {
    setState(() {
      _weekOffset = 0;
      _pickedDay = null;
    });
  }

  String _nextClassText(int weekday) {
    for (var i = 1; i <= 7; i++) {
      final d = (weekday - 1 + i) % 7 + 1;
      final list = schedulesForDay(_items, d);
      if (list.isNotEmpty) {
        final when = i == 1 ? 'tomorrow' : _dayNames[d];
        return 'Next class: $when at ${ScheduleItem.format(list.first.startMinutes)} (${list.first.subjectCode})';
      }
    }
    return '';
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openForm({ScheduleItem? item}) async {
    final day = _pickedDay ?? DateTime.now().weekday;
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ClassFormScreen(item: item, initialDay: day),
      ),
    );
    if (!mounted || result == null) return;
    _snack(result);
  }

  Future<void> _confirmDelete(ScheduleItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _Pastel.surface,
        title: const Text('Delete class?'),
        content: Text(
          '"${item.subject}" on ${_dayNames[item.dayOfWeek]} will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF3B8C4),
              foregroundColor: const Color(0xFF4A1C28),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ScheduleRepository.instance.delete(item.id);
      if (mounted) _snack('Class deleted');
    } catch (e) {
      if (mounted) _snack("Couldn't delete the class: $e");
    }
  }

  void _showDetails(ScheduleItem item) {
    final textTheme = Theme.of(context).textTheme;
    final accent = _pastelAccent(item.color);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _Pastel.surface,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(_s3, 0, _s3, _s3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _pastelTint(item.color),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  item.subjectCode,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                item.subject,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: _Pastel.textMain,
                ),
              ),
              const SizedBox(height: _s2),
              _InfoRow(
                icon: Icons.event_outlined,
                text: _dayNames[item.dayOfWeek],
              ),
              _InfoRow(
                icon: Icons.schedule,
                text:
                    '${item.timeRange} (${_formatDuration(item.endMinutes - item.startMinutes)})',
              ),
              _InfoRow(icon: Icons.place_outlined, text: item.room),
              _InfoRow(icon: Icons.person_outline, text: item.instructor),
              _InfoRow(
                icon: Icons.notifications_none,
                text: 'Reminder ${item.reminderMinutesBefore} min before class',
              ),
              const SizedBox(height: _s2),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF9E3B52),
                        side: const BorderSide(color: Color(0xFFEAC2CC)),
                      ),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _confirmDelete(item);
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                    ),
                  ),
                  const SizedBox(width: _s1),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _Pastel.primaryContainer,
                        foregroundColor: _Pastel.onPrimaryContainer,
                      ),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _openForm(item: item);
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: _Pastel.background,
        body: Center(
          child: CircularProgressIndicator(color: _Pastel.primary),
        ),
      );
    }
    if (_error != null) {
      return Scaffold(
        backgroundColor: _Pastel.background,
        appBar: AppBar(
          backgroundColor: _Pastel.background,
          title: const Text('BSIT - 3'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(_s3),
            child: Text(
              "Couldn't load the schedule.\n$_error",
              textAlign: TextAlign.center,
              style: const TextStyle(color: _Pastel.textMain),
            ),
          ),
        ),
      );
    }

    final now = DateTime.now();
    final minutes = now.hour * 60 + now.minute;
    final shown = _pickedDay ?? now.weekday;
    final isToday = _weekOffset == 0 && shown == now.weekday;
    final shownDate = _dateForWeekday(
      now.add(Duration(days: _weekOffset * 7)),
      shown,
    );
    final dayItems = schedulesForDay(_items, shown);

    ScheduleItem? current;
    ScheduleItem? next;
    if (isToday) {
      for (final i in dayItems) {
        if (minutes >= i.startMinutes && minutes < i.endMinutes) {
          current = i;
        } else if (minutes < i.startMinutes && next == null) {
          next = i;
        }
      }
    }

    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: _Pastel.background,
      appBar: AppBar(
        backgroundColor: _Pastel.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: _Pastel.textMain,
        title: const Text(
          'BSIT - 3',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: _Pastel.textMain,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Weekly Timetable',
            icon: const Icon(
              Icons.calendar_view_week,
              color: _Pastel.primary,
            ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => TimetableScreen(items: _items)),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= _wideBreakpoint;

          final weekSelector = _WeekSelectorBar(
            weekLabel: _weekRangeLabel(now, _weekOffset),
            referenceDate: now.add(Duration(days: _weekOffset * 7)),
            selectedWeekday: shown,
            todayWeekday: now.weekday,
            isCurrentWeek: _weekOffset == 0,
            items: _items,
            onSelectDay: (day) => _selectWeekday(day, now.weekday),
            onPreviousWeek: () => _shiftWeek(-1, now.weekday),
            onNextWeek: () => _shiftWeek(1, now.weekday),
          );

          final header = Row(
            children: [
              Expanded(
                child: Text(
                  isToday
                      ? '${_dayNames[now.weekday]}, ${_monthNames[now.month]} ${now.day}'
                      : '${_dayNames[shown]}, ${_monthNames[shownDate.month]} ${shownDate.day}',
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: _Pastel.textMain,
                  ),
                ),
              ),
              if (!isToday)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: _Pastel.primary,
                    backgroundColor: _Pastel.surfaceSoft,
                  ),
                  onPressed: _jumpToToday,
                  child: const Text('Today'),
                ),
              IconButton(
                tooltip: 'Previous day',
                icon: const Icon(Icons.chevron_left, color: _Pastel.textMain),
                onPressed: () => _goToDay(-1, shown, now.weekday),
              ),
              IconButton(
                tooltip: 'Next day',
                icon: const Icon(Icons.chevron_right, color: _Pastel.textMain),
                onPressed: () => _goToDay(1, shown, now.weekday),
              ),
            ],
          );

          final hero = isToday
              ? _todayHero(
                  current: current,
                  next: next,
                  minutes: minutes,
                  todayCount: dayItems.length,
                  weekday: now.weekday,
                )
              : _otherDayHero(shown, dayItems);

          final scheduleWidgets = <Widget>[
            Text(
              isToday ? "Today's schedule" : "${_dayNames[shown]}'s schedule",
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: _Pastel.textMain,
              ),
            ),
            const SizedBox(height: _s1),
            if (dayItems.isEmpty)
              _EmptyDay(
                text: isToday
                    ? 'No classes today'
                    : 'No classes on ${_dayNames[shown]}',
                onAdd: () => _openForm(),
              )
            else
              for (final item in dayItems)
                _ClassTile(
                  item: item,
                  isPast: isToday && minutes >= item.endMinutes,
                  isNow: item == current,
                  onTap: () => _showDetails(item),
                ),
          ];

          final Widget content = wide
              ? Padding(
                  padding: const EdgeInsets.all(_s3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      weekSelector,
                      const SizedBox(height: _s3),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 4,
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    header,
                                    const SizedBox(height: _s1),
                                    hero,
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: _s3),
                            Expanded(
                              flex: 6,
                              child: ListView(
                                padding: const EdgeInsets.only(
                                  top: _s1,
                                  bottom: 88,
                                ),
                                children: scheduleWidgets,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(_s2, _s2, _s2, 88),
                  children: [
                    weekSelector,
                    const SizedBox(height: _s2),
                    header,
                    const SizedBox(height: _s1),
                    hero,
                    const SizedBox(height: _s3),
                    ...scheduleWidgets,
                  ],
                );

          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v < -300) _goToDay(1, shown, now.weekday);
              if (v > 300) _goToDay(-1, shown, now.weekday);
            },
            child: content,
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _Pastel.secondaryContainer,
        foregroundColor: _Pastel.onSecondaryContainer,
        elevation: 1,
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text(
          'Add class',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            color: _Pastel.surfaceSoft,
            border: Border(top: BorderSide(color: _Pastel.border)),
          ),
          child: SwitchListTile(
            activeThumbColor: _Pastel.primary,
            activeTrackColor: _Pastel.primaryContainer,
            title: const Text(
              'Class reminders',
              style: TextStyle(
                color: _Pastel.textMain,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: const Text(
              'Notify me 10 minutes before each class',
              style: TextStyle(color: _Pastel.textMuted),
            ),
            value: _remind,
            onChanged: _toggleReminders,
          ),
        ),
      ),
    );
  }

  Widget _todayHero({
    required ScheduleItem? current,
    required ScheduleItem? next,
    required int minutes,
    required int todayCount,
    required int weekday,
  }) {
    if (current != null) {
      final c = current;
      final total = c.endMinutes - c.startMinutes;
      final elapsed = (minutes - c.startMinutes).clamp(0, total);
      return _HeroCard(
        label: 'In class now',
        accent: c.color,
        title: c.subject,
        lines: [
          '${c.timeRange} · ${c.room}',
          '${c.instructor} · ends in ${_formatDuration(c.endMinutes - minutes)}',
        ],
        progress: elapsed / total,
        progressLeft:
            '${_formatDuration(elapsed)} of ${_formatDuration(total)}',
        progressRight: '${(elapsed / total * 100).round()}%',
      );
    }
    if (next != null) {
      final n = next;
      return _HeroCard(
        label: 'Up next · in ${_formatDuration(n.startMinutes - minutes)}',
        accent: n.color,
        title: n.subject,
        lines: ['${n.timeRange} · ${n.room}', n.instructor],
      );
    }
    return _HeroCard(
      label: 'Free',
      title: todayCount == 0 ? 'No classes today' : 'No more classes today',
      lines: [_nextClassText(weekday)],
    );
  }

  Widget _otherDayHero(int day, List<ScheduleItem> items) {
    if (items.isEmpty) {
      return _HeroCard(
        label: _dayNames[day],
        title: 'No classes',
        lines: [_nextClassText(day)],
      );
    }
    final first = items.first;
    final last = items.last;
    return _HeroCard(
      label: _dayNames[day],
      title: items.length == 1 ? '1 class' : '${items.length} classes',
      lines: [
        '${ScheduleItem.format(first.startMinutes)} – ${ScheduleItem.format(last.endMinutes)}',
        'First: ${first.subjectCode} · ${first.room}',
      ],
    );
  }
}

class _WeekSelectorBar extends StatelessWidget {
  const _WeekSelectorBar({
    required this.weekLabel,
    required this.referenceDate,
    required this.selectedWeekday,
    required this.todayWeekday,
    required this.isCurrentWeek,
    required this.items,
    required this.onSelectDay,
    required this.onPreviousWeek,
    required this.onNextWeek,
  });

  final String weekLabel;
  final DateTime referenceDate;
  final int selectedWeekday;
  final int todayWeekday;
  final bool isCurrentWeek;
  final List<ScheduleItem> items;
  final ValueChanged<int> onSelectDay;
  final VoidCallback onPreviousWeek;
  final VoidCallback onNextWeek;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _Pastel.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Pastel.border),
      ),
      child: Column(
        children: [
          Container(
            color: _Pastel.surfaceSoft,
            padding: const EdgeInsets.symmetric(horizontal: _s2, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    weekLabel,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: _Pastel.textMain,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Previous week',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.chevron_left,
                    size: 20,
                    color: _Pastel.textMain,
                  ),
                  onPressed: onPreviousWeek,
                ),
                IconButton(
                  tooltip: 'Next week',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: _Pastel.textMain,
                  ),
                  onPressed: onNextWeek,
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _Pastel.border),
          Row(
            children: List.generate(5, (index) {
              final weekday = index + 1;
              final date = _dateForWeekday(referenceDate, weekday);
              final isSelected = selectedWeekday == weekday;
              final isActualToday = isCurrentWeek && todayWeekday == weekday;
              final hasClasses = schedulesForDay(items, weekday).isNotEmpty;

              final bgColor = isSelected
                  ? _Pastel.primaryContainer
                  : _Pastel.surface;
              final fgColor = isSelected
                  ? _Pastel.onPrimaryContainer
                  : _Pastel.textMain;
              final subColor = isSelected
                  ? _Pastel.onPrimaryContainer.withValues(alpha: 0.78)
                  : _Pastel.textMuted;

              return Expanded(
                child: InkWell(
                  onTap: () => onSelectDay(weekday),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: bgColor,
                      border: index < 4
                          ? const Border(
                              right: BorderSide(color: _Pastel.border),
                            )
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _shortDayNames[weekday],
                          style: TextStyle(
                            color: fgColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isActualToday ? '(Today)' : '${date.day}',
                          style: TextStyle(
                            color: isActualToday ? _Pastel.primary : subColor,
                            fontWeight: isActualToday
                                ? FontWeight.w800
                                : FontWeight.w500,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: hasClasses
                                ? _Pastel.primary
                                : Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.label,
    required this.title,
    required this.lines,
    this.accent,
    this.progress,
    this.progressLeft,
    this.progressRight,
  });

  final String label;
  final String title;
  final List<String> lines;
  final Color? accent;
  final double? progress;
  final String? progressLeft;
  final String? progressRight;

  @override
  Widget build(BuildContext context) {
    final cardBg = accent != null
        ? _pastelTint(accent!)
        : _Pastel.primaryContainer;
    final cardBorder = accent != null
        ? _pastelBorder(accent!)
        : const Color(0xFFD2C3F5);
    final dotColor = accent != null ? _pastelAccent(accent!) : _Pastel.primary;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: _s1),
                Flexible(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: _Pastel.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: const TextStyle(
                color: _Pastel.onPrimaryContainer,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            for (final l in lines.where((l) => l.isNotEmpty)) ...[
              const SizedBox(height: 4),
              Text(
                l,
                style: TextStyle(
                  color: _Pastel.onPrimaryContainer.withValues(alpha: 0.82),
                ),
              ),
            ],
            if (progress != null) ...[
              const SizedBox(height: _s2),
              LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0),
                color: dotColor,
                backgroundColor: Colors.white.withValues(alpha: 0.7),
                minHeight: 7,
                borderRadius: BorderRadius.circular(6),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    progressLeft ?? '',
                    style: const TextStyle(
                      color: _Pastel.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    progressRight ?? '',
                    style: const TextStyle(
                      color: _Pastel.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: _Pastel.textMuted),
          const SizedBox(width: _s1),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: _Pastel.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyDay extends StatelessWidget {
  const _EmptyDay({required this.text, required this.onAdd});

  final String text;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: _s3, horizontal: _s2),
      decoration: BoxDecoration(
        color: _Pastel.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Pastel.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.event_available_outlined,
            size: 48,
            color: _Pastel.primary,
          ),
          const SizedBox(height: _s1),
          Text(
            text,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: _Pastel.textMain,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Enjoy the free time, or open the weekly view to plan ahead.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _Pastel.textMuted),
          ),
          const SizedBox(height: _s2),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              backgroundColor: _Pastel.primaryContainer,
              foregroundColor: _Pastel.onPrimaryContainer,
            ),
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Add a class'),
          ),
        ],
      ),
    );
  }
}

class _ClassTile extends StatelessWidget {
  const _ClassTile({
    required this.item,
    required this.isPast,
    required this.isNow,
    required this.onTap,
  });

  final ScheduleItem item;
  final bool isPast;
  final bool isNow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = _pastelAccent(item.color);
    final softBg = isNow ? _pastelTint(item.color) : _Pastel.surface;
    final borderColor = isNow ? accent : _pastelBorder(item.color);

    return Card(
      margin: const EdgeInsets.only(bottom: _s1),
      elevation: 0,
      color: softBg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: borderColor,
          width: isNow ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 7, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Opacity(
                          opacity: isPast ? .65 : 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _pastelTint(item.color),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item.subjectCode,
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                item.subject,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                  color: _Pastel.textMain,
                                ),
                              ),
                              _InfoRow(
                                icon: Icons.schedule,
                                text: item.timeRange,
                              ),
                              _InfoRow(
                                icon: Icons.place_outlined,
                                text: item.room,
                              ),
                              _InfoRow(
                                icon: Icons.person_outline,
                                text: item.instructor,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (isPast)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                color: _Pastel.secondaryContainer,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check,
                                size: 16,
                                color: _Pastel.onSecondaryContainer,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Done',
                              style: TextStyle(
                                color: _Pastel.onSecondaryContainer,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}