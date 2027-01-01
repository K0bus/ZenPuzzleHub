import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'pebble.dart';
import 'pressable.dart';

/// Carte sobre : fond légèrement relevé et fin liseré.
class ZenCard extends StatelessWidget {
  const ZenCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 28,
    this.color,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final card = AnimatedContainer(
      // Sans couleur imposée, la carte suit le thème, déjà animé : une seconde
      // animation la ferait courir après lui, texte clair sur fond clair.
      duration: color == null && borderColor == null
          ? Duration.zero
          : const Duration(milliseconds: 200),
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? scheme.outlineVariant,
          width: 1.5,
        ),
      ),
      child: child,
    );
    return onTap == null ? card : Pressable(onTap: onTap, child: card);
  }
}

/// Texte sur une seule ligne, qui rétrécit plutôt que d'être coupé ou de
/// passer à la ligne (écran étroit, texte agrandi).
class OneLine extends StatelessWidget {
  const OneLine(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(text, style: style, maxLines: 1),
  );
}

/// Bouton carré arrondi (retour, outils de jeu).
class SquareButton extends StatelessWidget {
  const SquareButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 56,
    this.active = false,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final bool active;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    return Pressable(
      onTap: onTap,
      semanticLabel: tooltip,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: active ? scheme.primaryContainer : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(size * 0.32),
          border: Border.all(
            color: active ? scheme.primary : scheme.outlineVariant,
            width: 1.5,
          ),
        ),
        child: Icon(
          icon,
          size: size * 0.42,
          color: !enabled
              ? scheme.outline
              : active
              ? scheme.primary
              : scheme.onSurface,
        ),
      ),
    );
  }
}

/// Outil sous le plateau : bouton carré et son libellé.
class ToolButton extends StatelessWidget {
  const ToolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge,
    this.active = false,
    this.size = 56,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Widget? badge;
  final bool active;
  final double size;

  /// Le même outil, à une autre taille.
  ToolButton sized(double size) => ToolButton(
    key: key,
    icon: icon,
    label: label,
    onTap: onTap,
    badge: badge,
    active: active,
    size: size,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            SquareButton(
              icon: icon,
              onTap: onTap,
              size: size,
              active: active,
              tooltip: label,
            ),
            if (badge != null) Positioned(top: -10, right: -10, child: badge!),
          ],
        ),
        const SizedBox(height: 8),
        // Le libellé rétrécit avec la place laissée à l'outil.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            textScaler: MediaQuery.textScalerOf(context)
                .clamp(maxScaleFactor: 1.2),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: active
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// Pastille ronde posée sur un bouton (indices restants).
class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: scheme.outlineVariant, width: 1.5),
      ),
      alignment: Alignment.center,
      child: DefaultTextStyle.merge(
        style: TextStyle(
          color: scheme.primary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        child: child,
      ),
    );
  }
}

/// Pilule de galets en haut à droite.
class PebblePill extends StatelessWidget {
  const PebblePill({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant, width: 1.5),
      ),
      child: PebbleCount(count, size: 22),
    );
  }
}

/// Barre de progression fine et arrondie, animée.
class ZenBar extends StatelessWidget {
  const ZenBar({super.key, required this.value, this.color, this.height = 6});

  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      // Toute la largeur offerte : sinon le fond suivrait le remplissage, et
      // la barre paraîtrait toujours pleine.
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(color: scheme.surfaceContainerHighest),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(end: value.clamp(0, 1).toDouble()),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => FractionallySizedBox(
                widthFactor: v,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color ?? scheme.primary,
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ligne « libellé ━━━━━ valeur ».
class ProgressLine extends StatelessWidget {
  const ProgressLine({
    super.key,
    required this.label,
    required this.value,
    this.color,
    this.trailing,
  });

  final String label;
  final double value;
  final Color? color;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Row(
      children: [
        Flexible(flex: 3, child: OneLine(label, style: muted)),
        const SizedBox(width: 16),
        Expanded(
          flex: 4,
          child: ZenBar(value: value, color: color),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 16),
          Flexible(
            flex: 2,
            child: Text(
              trailing!,
              style: muted,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}

/// Vies en pastilles jade.
class LivesDots extends StatelessWidget {
  const LivesDots({
    super.key,
    required this.lives,
    required this.max,
    this.label = 'Vies',
    this.errors = false,
  });

  final int lives;
  final int max;
  final String label;

  /// Mode « Erreurs » : des cercles vides qui se remplissent à chaque erreur.
  final bool errors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final used = max - lives;
    return Semantics(
      label: errors ? '$used erreurs sur $max' : '$lives vies sur $max',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 14),
          for (var i = 0; i < max; i++)
            Padding(
              padding: const EdgeInsets.only(left: 9),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                width: 22,
                height: 22,
                decoration: errors
                    ? BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < used ? ZenColors.error : Colors.transparent,
                        border: Border.all(
                          color: i < used ? ZenColors.error : scheme.outline,
                          width: 2,
                        ),
                      )
                    : BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < lives
                            ? ZenColors.jade
                            : scheme.surfaceContainerHighest,
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

/// En-tête des écrans secondaires : retour, titre, galets.
class ZenHeader extends StatelessWidget {
  const ZenHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.pebbles,
    this.onBack,
    this.pillKey,
    this.action,
  });

  final String title;
  final String? subtitle;
  final int pebbles;
  final VoidCallback? onBack;

  /// Repère de la pilule de galets (cible des galets gagnés).
  final Key? pillKey;

  /// Bouton facultatif entre le titre et les galets (ex. « ? »).
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          SquareButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Retour',
            onTap: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OneLine(title, style: theme.textTheme.headlineSmall),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (action != null) ...[action!, const SizedBox(width: 10)],
          PebblePill(key: pillKey, count: pebbles),
        ],
      ),
    );
  }
}

/// Bouton principal plein, ambre.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: onTap == null
              ? scheme.surfaceContainerHighest
              : scheme.primary,
          borderRadius: BorderRadius.circular(32),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, color: scheme.onPrimary, size: 26),
              const SizedBox(width: 12),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bouton secondaire, contour discret.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: scheme.outlineVariant, width: 1.5),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Onglets « Aujourd'hui / Cette semaine ».
class ZenTabs extends StatelessWidget {
  const ZenTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 64,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant, width: 1.5),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Pressable(
                onTap: i == index ? null : () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: i == index
                        ? scheme.primaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: i == index ? scheme.primary : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: OneLine(
                    labels[i],
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                      color: i == index
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Récompense « +15 (galet) ».
class RewardTag extends StatelessWidget {
  const RewardTag(this.amount, {super.key});

  final int amount;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '+$amount',
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
      ),
      const SizedBox(width: 8),
      const Pebble(size: 20),
    ],
  );
}
