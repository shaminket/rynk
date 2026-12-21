import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Paleta curada para los corazones encendidos del Calendario de Racha.
/// REGLA ESTRICTA: Prohibido incluir rojo o tonos rojizos.
enum CalendarHeartColor {
  moradoClasico('morado_clasico', 'Morado clásico', Color(0xFF8B5CF6)),
  azulElectrico('azul_electrico', 'Azul eléctrico', Color(0xFF3B82F6)),
  lavandaBrillante('lavanda_brillante', 'Lavanda brillante', Color(0xFFC4A1FF)),
  cianEspacial('cian_espacial', 'Cian espacial', Color(0xFF22D3EE)),
  blancoEstelar('blanco_estelar', 'Blanco estelar', Color(0xFFF5F3FF)),
  indigoProfundo('indigo_profundo', 'Índigo profundo', Color(0xFF6366F1));

  const CalendarHeartColor(this.id, this.label, this.color);

  final String id;
  final String label;
  final Color color;

  static CalendarHeartColor fromId(String? id) {
    return CalendarHeartColor.values.firstWhere(
      (c) => c.id == id,
      orElse: () => CalendarHeartColor.moradoClasico,
    );
  }
}

class CalendarPrefsService {
  CalendarPrefsService._();

  static const _kHeartColor = 'rynk_calendar_heart_color';

  static Future<CalendarHeartColor> loadColor() async {
    final prefs = await SharedPreferences.getInstance();
    return CalendarHeartColor.fromId(prefs.getString(_kHeartColor));
  }

  static Future<void> saveColor(CalendarHeartColor choice) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kHeartColor, choice.id);
  }
}
