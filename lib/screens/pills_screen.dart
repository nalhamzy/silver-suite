import 'package:silver_suite/core/analytics/event_logger.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:silver_suite/core/constants/theme.dart';
import 'package:silver_suite/core/models/pill.dart';
import 'package:silver_suite/core/reminders/reminder_plan.dart';
import 'package:silver_suite/core/reminders/reminder_service.dart';
import 'package:silver_suite/core/utils/responsive.dart';
import 'package:silver_suite/providers/iap_provider.dart';
import 'package:silver_suite/providers/pills_provider.dart';
import 'package:silver_suite/providers/reminders_provider.dart';
import 'package:silver_suite/screens/paywall_screen.dart';

class PillsScreen extends ConsumerStatefulWidget {
  const PillsScreen({super.key});
  static const freePillLimit = 3;

  @override
  ConsumerState<PillsScreen> createState() => _PillsScreenState();
}

class _PillsScreenState extends ConsumerState<PillsScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Coming back from the phone's Settings: re-check notification access.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(remindersEnabledProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pills = ref.watch(pillsProvider);
    final isPremium = ref.watch(isPremiumProvider);
    ref.watch(pillLogsProvider);
    final logsNotifier = ref.read(pillLogsProvider.notifier);
    final focused = ref.watch(focusedDoseProvider);
    final anyReminders = pills.any((p) => p.remind && p.timesOfDay.isNotEmpty);
    final enabled = ref.watch(remindersEnabledProvider).value;

    final todaySchedule = _buildSchedule(pills);

    return SafeArea(
      child: ResponsiveContentBox(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  context.s(20),
                  context.s(18),
                  context.s(20),
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'TODAY',
                            style: TextStyle(
                              fontSize: 12,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.mute,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pills',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ],
                      ),
                    ),
                    _AddBtn(
                      onTap: () {
                        if (!isPremium &&
                            pills.length >= PillsScreen.freePillLimit) {
                          _showPremiumLimit(context);
                          return;
                        }
                        _openEditor(context);
                      },
                    ),
                  ],
                ),
              ),
            ),
            if (anyReminders && enabled != null)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                sliver: SliverToBoxAdapter(
                  child: enabled
                      ? const _RemindersOnLine()
                      : _RemindersOffCard(onTurnOn: _turnOnReminders),
                ),
              ),
            if (pills.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyPills(),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
                sliver: SliverList.separated(
                  itemCount: todaySchedule.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final slot = todaySchedule[i];
                    final taken = logsNotifier.takenToday(
                      slot.pill.id,
                      slot.timeOfDay,
                    );
                    return _PillSlotTile(
                      pill: slot.pill,
                      timeOfDay: slot.timeOfDay,
                      taken: taken,
                      highlighted:
                          focused == doseKey(slot.pill.id, slot.timeOfDay),
                      onToggle: () {
                        HapticFeedback.selectionClick();
                        ref.read(focusedDoseProvider.notifier).focus(null);
                        if (taken) {
                          logsNotifier.undoToday(slot.pill.id, slot.timeOfDay);
                        } else {
                          logsNotifier.markTaken(slot.pill.id, slot.timeOfDay);
                        }
                      },
                      onEdit: () => _openEditor(context, editing: slot.pill),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<_Slot> _buildSchedule(List<PillSchedule> pills) {
    final slots = <_Slot>[];
    for (final p in pills) {
      for (final t in p.timesOfDay) {
        slots.add(_Slot(pill: p, timeOfDay: t));
      }
    }
    slots.sort((a, b) => a.timeOfDay.compareTo(b.timeOfDay));
    return slots;
  }

  Future<void> _turnOnReminders() async {
    final ok = await ref.read(reminderServiceProvider).ensurePermission();
    ref.invalidate(remindersEnabledProvider);
    if (!ok && mounted) {
      await showNotificationsBlockedDialog(
        context,
        ref.read(reminderServiceProvider),
      );
    }
  }

  Future<void> _openEditor(BuildContext context, {PillSchedule? editing}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PillEditor(editing: editing),
    );
  }

  void _showPremiumLimit(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Medication limit reached'),
        content: const Text(
          'The free version keeps 3 medications. Premium unlocks unlimited '
          'medications and reminders, and keeps everything on this phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Not now'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.blue),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const PaywallScreen()));
            },
            child: const Text('See Premium'),
          ),
        ],
      ),
    );
  }
}

/// Explains how to allow notifications when the system prompt can no longer
/// be shown (denied before on iOS, or twice on Android).
Future<void> showNotificationsBlockedDialog(
  BuildContext context,
  ReminderService reminders,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Notifications are off'),
      content: const Text(
        'Your phone is not letting Silver Suite show reminders. To turn them '
        'on, open Settings, then Notifications, then Silver Suite, and '
        'allow notifications.',
        style: TextStyle(fontSize: 17, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Not now', style: TextStyle(fontSize: 16)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppTheme.blue),
          onPressed: () {
            Navigator.pop(ctx);
            reminders.openSettings();
          },
          child: const Text('Open Settings', style: TextStyle(fontSize: 16)),
        ),
      ],
    ),
  );
}

class _Slot {
  final PillSchedule pill;
  final String timeOfDay;
  _Slot({required this.pill, required this.timeOfDay});
}

class _RemindersOnLine extends StatelessWidget {
  const _RemindersOnLine();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.notifications_active_rounded,
          color: AppTheme.green,
          size: 24,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Reminders are on. Your phone will remind you at each time.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class _RemindersOffCard extends StatelessWidget {
  final VoidCallback onTurnOn;
  const _RemindersOffCard({required this.onTurnOn});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.amber, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.notifications_off_rounded,
                color: AppTheme.amber,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Reminders are off',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Allow notifications so your phone can remind you at each time.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.blue,
                minimumSize: const Size(48, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: onTurnOn,
              icon: const Icon(Icons.notifications_active_rounded),
              label: const Text(
                'Turn on reminders',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddBtn extends StatelessWidget {
  final VoidCallback onTap;
  const _AddBtn({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Add a medication',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: AppTheme.blue,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, color: Colors.white, size: 22),
                SizedBox(width: 6),
                Text(
                  'Add',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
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

class _PillSlotTile extends StatelessWidget {
  final PillSchedule pill;
  final String timeOfDay;
  final bool taken;
  final bool highlighted;
  final VoidCallback onToggle;
  final VoidCallback onEdit;

  const _PillSlotTile({
    required this.pill,
    required this.timeOfDay,
    required this.taken,
    required this.highlighted,
    required this.onToggle,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final color = Color(int.parse('FF${pill.color}', radix: 16));
    final dark = Theme.of(context).brightness == Brightness.dark;
    final t = ReminderPlanner.parseTime(timeOfDay);
    final spoken = t == null
        ? timeOfDay
        : ReminderPlanner.format12h(t.$1, t.$2);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: taken
            ? (dark
                  ? AppTheme.green.withValues(alpha: 0.15)
                  : AppTheme.green.withValues(alpha: 0.10))
            : (dark ? const Color(0xFF161A22) : AppTheme.surface),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: taken
              ? AppTheme.green
              : highlighted
              ? AppTheme.amber
              : (dark ? const Color(0xFF2A2F3B) : AppTheme.outline),
          width: taken || highlighted ? 3 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Container(
                  constraints: const BoxConstraints(minWidth: 68),
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatTime(timeOfDay),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          color: color,
                        ),
                      ),
                      Text(
                        _isPm(timeOfDay) ? 'PM' : 'AM',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: color,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pill.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (pill.dosage?.isNotEmpty ?? false) ...[
                      const SizedBox(height: 2),
                      Text(
                        pill.dosage!,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                    if (!pill.remind) ...[
                      const SizedBox(height: 2),
                      Text(
                        'No reminder',
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: AppTheme.mute),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                iconSize: 26,
                tooltip: 'Edit ${pill.name}',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            container: true,
            button: true,
            onTap: onToggle,
            label: taken
                ? '${pill.name}, $spoken, taken. Tap to undo.'
                : 'Mark ${pill.name}, $spoken, as taken',
            excludeSemantics: true,
            child: _TakeButton(taken: taken, onTap: onToggle),
          ),
        ],
      ),
    );
  }

  String _formatTime(String hhmm) {
    final t = ReminderPlanner.parseTime(hhmm);
    if (t == null) return hhmm;
    final hh = t.$1 == 0 ? 12 : (t.$1 > 12 ? t.$1 - 12 : t.$1);
    return '$hh:${t.$2.toString().padLeft(2, '0')}';
  }

  bool _isPm(String hhmm) => (ReminderPlanner.parseTime(hhmm)?.$1 ?? 0) >= 12;
}

class _TakeButton extends StatelessWidget {
  final bool taken;
  final VoidCallback onTap;

  const _TakeButton({required this.taken, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = taken ? AppTheme.green : AppTheme.blue;
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  taken ? Icons.check_circle : Icons.check,
                  color: Colors.white,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    taken ? 'Taken' : 'Mark as taken',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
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

class _EmptyPills extends StatelessWidget {
  const _EmptyPills();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppTheme.amber.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.medication_liquid_outlined,
                color: AppTheme.amber,
                size: 40,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No medications yet',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              'Tap "Add" to add your first one. Pick the times, and your '
              'phone will remind you.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// Add / edit sheet. Big time rows instead of small chips.
class PillEditor extends ConsumerStatefulWidget {
  final PillSchedule? editing;
  const PillEditor({super.key, this.editing});

  @override
  ConsumerState<PillEditor> createState() => _PillEditorState();
}

class _PillEditorState extends ConsumerState<PillEditor> {
  late final TextEditingController _name;
  late final TextEditingController _dose;
  late List<TimeOfDay> _times;
  late String _color;
  late bool _remind;
  String? _error;
  bool _saving = false;

  static const _colorChoices = [
    'E08900', // amber
    '1864C0', // blue
    '077D83', // teal
    '2F8A3E', // green
    'C02B2B', // red
    '3A3BB7', // indigo
  ];

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.editing?.name ?? '');
    _dose = TextEditingController(text: widget.editing?.dosage ?? '');
    _times = [
      for (final raw in widget.editing?.timesOfDay ?? const ['08:00'])
        if (ReminderPlanner.parseTime(raw) case final t?)
          TimeOfDay(hour: t.$1, minute: t.$2),
    ];
    _color = widget.editing?.color ?? _colorChoices.first;
    _remind = widget.editing?.remind ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _dose.dispose();
    super.dispose();
  }

  List<String> get _hhmm {
    final set = {
      for (final t in _times) ReminderPlanner.formatHhmm(t.hour, t.minute),
    };
    return set.toList()..sort();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Please type the name of the medication.');
      return;
    }
    if (_times.isEmpty) {
      setState(() => _error = 'Please add at least one time.');
      return;
    }
    setState(() => _saving = true);
    final pills = ref.read(pillsProvider.notifier);
    final reminders = ref.read(reminderServiceProvider);
    final hadReminders = ref
        .read(pillsProvider)
        .any((p) => p.remind && p.timesOfDay.isNotEmpty);
    final schedule = PillSchedule(
      id: widget.editing?.id ?? 'p${DateTime.now().microsecondsSinceEpoch}',
      name: _name.text.trim(),
      dosage: _dose.text.trim().isEmpty ? null : _dose.text.trim(),
      timesOfDay: _hhmm,
      color: _color,
      notes: widget.editing?.notes,
      remind: _remind,
    );
    if (widget.editing != null) {
      await pills.update(schedule);
    } else {
      await pills.add(schedule);
      EventLogger.log('pill_added', {'remind': _remind});
    }
    // Ask for notification permission when reminders are first wanted, not
    // at app launch, so the request makes sense to the user.
    var allowed = true;
    if (_remind) {
      allowed = await reminders.ensurePermission();
      ref.invalidate(remindersEnabledProvider);
    }
    if (!mounted) return;
    if (_remind && !allowed && !hadReminders) {
      await showNotificationsBlockedDialog(context, reminders);
      if (!mounted) return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _pickTime({int? index}) async {
    final initial = index == null
        ? const TimeOfDay(hour: 8, minute: 0)
        : _times[index];
    final t = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: index == null ? 'Add a reminder time' : 'Change the time',
    );
    if (t == null || !mounted) return;
    setState(() {
      _error = null;
      if (index == null) {
        _times.add(t);
      } else {
        _times[index] = t;
      }
      _times.sort(
        (a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.viewInsetsOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(bottom: insets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF0C0F15) : AppTheme.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.outline,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.editing == null ? 'New medication' : 'Edit medication',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 18),
              _input('Name (e.g. Atorvastatin 20mg)', _name),
              const SizedBox(height: 12),
              _input('Dose (e.g. 1 tablet)', _dose),
              const SizedBox(height: 22),
              Text(
                'Reminder times',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < _times.length; i++) ...[
                _TimeRow(
                  label: _times[i].format(context),
                  onChange: () => _pickTime(index: i),
                  onRemove: () => setState(() => _times.removeAt(i)),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 56),
                    side: const BorderSide(color: AppTheme.blue, width: 2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => _pickTime(),
                  icon: const Icon(Icons.add_alarm_rounded, size: 26),
                  label: const Text(
                    'Add a time',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _RemindSwitch(
                value: _remind,
                onChanged: (v) => setState(() => _remind = v),
              ),
              const SizedBox(height: 18),
              Text('Color', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in _colorChoices)
                    Semantics(
                      container: true,
                      button: true,
                      onTap: () => setState(() => _color = c),
                      selected: _color == c,
                      label: 'Color ${_colorChoices.indexOf(c) + 1}',
                      child: GestureDetector(
                        onTap: () => setState(() => _color = c),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Color(int.parse('FF$c', radix: 16)),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _color == c
                                  ? AppTheme.ink
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: AppTheme.red,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.blue,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _saving ? null : _save,
                  child: Text(
                    widget.editing == null ? 'Add' : 'Save',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              if (widget.editing != null) ...[
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.red,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () async {
                      await ref
                          .read(pillsProvider.notifier)
                          .remove(widget.editing!.id);
                      if (!context.mounted) return;
                      Navigator.pop(context);
                    },
                    child: const Text(
                      'Remove this medication',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _input(String label, TextEditingController c) {
    return TextField(
      controller: c,
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF161A22)
            : AppTheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.blue, width: 2),
        ),
      ),
    );
  }
}

class _TimeRow extends StatelessWidget {
  final String label;
  final VoidCallback onChange;
  final VoidCallback onRemove;

  const _TimeRow({
    required this.label,
    required this.onChange,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: dark ? const Color(0xFF161A22) : AppTheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onChange,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.outline),
          ),
          child: Row(
            children: [
              const Icon(Icons.alarm_rounded, color: AppTheme.blue, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  container: true,
                  button: true,
                  onTap: onChange,
                  label: 'Reminder at $label. Tap to change.',
                  excludeSemantics: true,
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Remove $label',
                iconSize: 28,
                onPressed: onRemove,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.red,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RemindSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _RemindSwitch({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Remind me at these times',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: AppTheme.blue,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
