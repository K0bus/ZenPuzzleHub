import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../feedback/feedback_service.dart';
import '../progress/badges.dart';

/// Annonce discrète d'un succès : une pastille qui glisse en haut de l'écran,
/// une légère vibration, puis qui s'efface d'elle-même.
void showBadgeToast(BuildContext context, List<String> ids) {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  final found = [
    for (final id in ids)
      if (badgeById(id) != null) badgeById(id)!,
  ];
  if (found.isEmpty) return;
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _BadgeToast(badges: found, onDone: () => entry.remove()),
  );
  overlay.insert(entry);
  Haptics.tick();
}

class _BadgeToast extends StatefulWidget {
  const _BadgeToast({required this.badges, required this.onDone});

  final List<Achievement> badges;
  final VoidCallback onDone;

  @override
  State<_BadgeToast> createState() => _BadgeToastState();
}

class _BadgeToastState extends State<_BadgeToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _timer = Timer(const Duration(milliseconds: 3600), () async {
      if (!mounted) return;
      await _c.reverse();
      widget.onDone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeOutBack);
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 12,
      left: 20,
      right: 20,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: _c,
          child: AnimatedBuilder(
            animation: curve,
            builder: (_, child) => Transform.translate(
              offset: Offset(0, reduce ? 0 : (1 - curve.value) * -24),
              child: Transform.scale(
                scale: reduce ? 1 : 0.92 + 0.08 * curve.value,
                child: child,
              ),
            ),
            child: Material(
              color: scheme.surfaceContainerHigh,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: scheme.secondary, width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final b in widget.badges)
                      Row(
                        children: [
                          Icon(b.icon, color: scheme.secondary, size: 30),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Succès · ${b.title}',
                                  style: theme.textTheme.titleMedium,
                                ),
                                Text(
                                  b.description,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
