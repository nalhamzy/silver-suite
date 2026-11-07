import 'package:silver_suite/core/analytics/event_logger.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:silver_suite/core/constants/theme.dart';
import 'package:silver_suite/core/emergency/emergency.dart';
import 'package:silver_suite/core/models/contact_entry.dart';
import 'package:silver_suite/providers/contacts_provider.dart';
import 'package:silver_suite/providers/emergency_provider.dart';

class SosScreen extends ConsumerWidget {
  const SosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final number = ref.watch(emergencyNumberProvider);
    final emergency = ref
        .watch(contactsProvider)
        .where((c) => c.isEmergency && c.phone.trim().isNotEmpty)
        .toList();
    final open = ref.read(urlOpenerProvider);

    return Scaffold(
      backgroundColor: AppTheme.red,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final buttonArea = (box.maxHeight * 0.45).clamp(260.0, 340.0);
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      icon: const Icon(
                        Icons.arrow_back,
                        color: Colors.white,
                        size: 28,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: Text(
                        'Emergency',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  height: buttonArea,
                  child: _BigSOSButton(number: number, open: open),
                ),
                const SizedBox(height: 8),
                if (emergency.isNotEmpty) ...[
                  _TextContactsButton(
                    onTap: () => _textContacts(context, open, emergency),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Opens your messages app with a help message ready. You '
                    'can add your location there, then press Send.',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'EMERGENCY CONTACTS',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final c in emergency)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ContactCallCard(
                        contact: c,
                        onTap: () {
                          HapticFeedback.mediumImpact();
                          open(
                            Uri(
                              scheme: 'tel',
                              path: EmergencySms.cleanNumber(c.phone),
                            ),
                          );
                        },
                      ),
                    ),
                ] else
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Tip: mark a family member as an Emergency contact in '
                      'Contacts. You can then call them here, or text them '
                      'all at once.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _textContacts(
    BuildContext context,
    Future<bool> Function(Uri) open,
    List<ContactEntry> contacts,
  ) async {
    HapticFeedback.heavyImpact();
    final uri = EmergencySms.build(
      phones: contacts.map((c) => c.phone),
      isIos: defaultTargetPlatform == TargetPlatform.iOS,
    );
    final ok = await open(uri);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Couldn't open your messages app.",
            style: TextStyle(fontSize: 16),
          ),
        ),
      );
    }
  }
}

class _TextContactsButton extends StatelessWidget {
  final VoidCallback onTap;
  const _TextContactsButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      label: 'Text my emergency contacts',
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.sms_rounded, color: AppTheme.red, size: 28),
                  SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Text my emergency contacts',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.red,
                        fontWeight: FontWeight.w900,
                        fontSize: 19,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ContactCallCard extends StatelessWidget {
  final ContactEntry contact;
  final VoidCallback onTap;
  const _ContactCallCard({required this.contact, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = contact;
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      label: 'Call ${c.name}${c.relation.isEmpty ? '' : ', ${c.relation}'}',
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppTheme.red.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.phone, color: AppTheme.red, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      if (c.relation.isNotEmpty)
                        Text(
                          c.relation,
                          style: const TextStyle(
                            color: AppTheme.mute,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      Text(
                        c.phone,
                        style: const TextStyle(
                          color: AppTheme.red,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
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

class _BigSOSButton extends StatefulWidget {
  final String number;
  final Future<bool> Function(Uri) open;
  const _BigSOSButton({required this.number, required this.open});

  @override
  State<_BigSOSButton> createState() => _BigSOSButtonState();
}

class _BigSOSButtonState extends State<_BigSOSButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    EventLogger.log('sos_open');
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _confirmAndCall() async {
    HapticFeedback.heavyImpact();
    final n = widget.number;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Call $n?'),
        content: Text(
          'This opens your phone to call the emergency number $n.',
          style: const TextStyle(fontSize: 17, height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(fontSize: 17)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Call $n', style: const TextStyle(fontSize: 17)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.open(Uri(scheme: 'tel', path: n));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final d = (box.maxHeight - 40).clamp(180.0, 240.0);
        return Center(
          child: Semantics(
            container: true,
            button: true,
            onTap: _confirmAndCall,
            label:
                'Call emergency number ${widget.number}. '
                'You will be asked to confirm.',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: _confirmAndCall,
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, child) {
                  final v = _ctrl.value;
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: d + 20 + 40 * v,
                        height: d + 20 + 40 * v,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.12 * (1 - v)),
                        ),
                      ),
                      child!,
                    ],
                  );
                },
                child: Container(
                  width: d,
                  height: d,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  // Scales down instead of overflowing at large text sizes.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.call, color: AppTheme.red, size: 56),
                        const SizedBox(height: 12),
                        Text(
                          'CALL ${widget.number}',
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.red,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
