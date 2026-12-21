import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/rynk_theme.dart';

class RynkDockItem {
  const RynkDockItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Dock flotante translúcido estilo macOS / iOS (glassmorphism en negro/morado,
/// esquinas muy redondeadas, sombra suave y separado de los bordes).
///
/// En tablet (vertical u horizontal) se orienta verticalmente en el borde lateral
/// e incluye un botón discreto en la parte inferior para expandir o reducir el Dock
/// (a menos que el usuario lo oculte desde Configuración).
class RynkFloatingDock extends StatelessWidget {
  const RynkFloatingDock({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.isVertical,
    required this.isExpanded,
    required this.showToggleButton,
    this.onToggleExpand,
  });

  final List<RynkDockItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool isVertical;
  final bool isExpanded;
  final bool showToggleButton;
  final VoidCallback? onToggleExpand;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(28);

    final children = <Widget>[
      for (int i = 0; i < items.length; i++)
        _DockTile(
          item: items[i],
          selected: i == selectedIndex,
          showLabel: isExpanded,
          isVerticalDock: isVertical,
          onTap: () => onSelected(i),
        ),
      if (isVertical && showToggleButton && onToggleExpand != null) ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
          child: Divider(
            height: 1,
            color: RynkColors.lavenderGlow.withValues(alpha: 0.22),
          ),
        ),
        Tooltip(
          message: isExpanded ? 'Reducir Dock' : 'Ampliar Dock',
          child: InkWell(
            onTap: onToggleExpand,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isExpanded
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                    color: RynkColors.lavenderGlow,
                    size: 20,
                  ),
                  if (isExpanded) ...[
                    const SizedBox(width: 6),
                    const Text(
                      'Reducir',
                      style: TextStyle(
                        color: RynkColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    ];

    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.48),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.22),
            blurRadius: 18,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.symmetric(
              horizontal: isVertical ? 8 : 10,
              vertical: isVertical ? 10 : 8,
            ),
            decoration: BoxDecoration(
              color: Color.lerp(scheme.surface, scheme.primary, 0.12)!
                  .withValues(alpha: 0.78),
              borderRadius: radius,
              border: Border.all(
                color: scheme.secondary.withValues(alpha: 0.30),
              ),
            ),
            child: isVertical
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: isExpanded
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.center,
                    children: children,
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: children,
                  ),
          ),
        ),
      ),
    );
  }
}

class _DockTile extends StatelessWidget {
  const _DockTile({
    required this.item,
    required this.selected,
    required this.showLabel,
    required this.isVerticalDock,
    required this.onTap,
  });

  final RynkDockItem item;
  final bool selected;
  final bool showLabel;
  final bool isVerticalDock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isVerticalDock ? 2 : 3,
        vertical: isVerticalDock ? 3 : 0,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.symmetric(
            horizontal: showLabel ? 14 : 12,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.34)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: selected
                ? Border.all(
                    color: scheme.secondary.withValues(alpha: 0.72),
                  )
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? item.selectedIcon : item.icon,
                color: selected
                    ? scheme.secondary
                    : RynkColors.textSecondary,
                size: 22,
              ),
              if (showLabel) ...[
                const SizedBox(width: 8),
                Text(
                  item.label,
                  style: TextStyle(
                    color: selected
                        ? RynkColors.textPrimary
                        : RynkColors.textSecondary,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
