import 'package:flutter/material.dart';

/// Clima Espacial del Día (estado de ánimo en 1 toque).
/// Regla estricta: únicamente iconos y tonos fríos oficiales de Rynk
/// (morado, azul eléctrico, índigo, lavanda y cian; CERO rojo/naranja/amarillo/verde).
enum SpaceWeather {
  epico(
    id: 'epico',
    label: 'Épico',
    subtitle: 'Órbita imparable',
    icon: Icons.auto_awesome_rounded,
    color: Color(0xFF8B5CF6),
  ),
  tranquilo(
    id: 'tranquilo',
    label: 'Tranquilo',
    subtitle: 'Gravedad serena',
    icon: Icons.nights_stay_rounded,
    color: Color(0xFF38BDF8),
  ),
  cansado(
    id: 'cansado',
    label: 'Cansado',
    subtitle: 'Batería espacial baja',
    icon: Icons.bedtime_outlined,
    color: Color(0xFF6366F1),
  ),
  nostalgico(
    id: 'nostalgico',
    label: 'Nostálgico',
    subtitle: 'Eco de otra galaxia',
    icon: Icons.blur_on_rounded,
    color: Color(0xFFA78BFA),
  ),
  caotico(
    id: 'caotico',
    label: 'Caótico',
    subtitle: 'Tormenta de meteoritos',
    icon: Icons.bolt_rounded,
    color: Color(0xFF2563EB),
  );

  const SpaceWeather({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String id;
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;

  static SpaceWeather? fromId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final w in SpaceWeather.values) {
      if (w.id == id) return w;
    }
    return null;
  }
}
