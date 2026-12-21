import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/moment_model.dart';
import '../copy/sarcastic_copy.dart';

/// Gestión de contactos del teléfono, creación de nuevas amistades e invitaciones a Rynk.
class ContactsService {
  ContactsService._();

  static Future<bool> requestPermission() async {
    return FlutterContacts.requestPermission(readonly: false);
  }

  static Future<List<Contact>> loadDeviceContacts() async {
    final granted = await requestPermission();
    if (!granted) {
      throw Exception('Permiso de contactos denegado.');
    }
    return FlutterContacts.getContacts(
      withProperties: true,
      sorted: true,
    );
  }

  /// Crea un contacto real directo en la libreta del teléfono (sincronizado con Google).
  static Future<TaggedPerson> createNewFriend({
    required String firstName,
    String lastName = '',
    String phone = '',
    String email = '',
  }) async {
    final granted = await requestPermission();
    if (!granted) {
      throw Exception(
        'Necesitas otorgar permiso de contactos para guardar nuevas amistades.',
      );
    }

    final newContact = Contact(
      name: Name(first: firstName.trim(), last: lastName.trim()),
      phones: phone.trim().isNotEmpty ? [Phone(phone.trim())] : [],
      emails: email.trim().isNotEmpty ? [Email(email.trim())] : [],
    );

    final inserted = await newContact.insert();
    final fullName = inserted.displayName.isNotEmpty
        ? inserted.displayName
        : '${firstName.trim()} ${lastName.trim()}'.trim();

    return TaggedPerson(
      name: fullName,
      phone: phone.trim().isNotEmpty ? phone.trim() : null,
    );
  }

  /// Invita por WhatsApp directo mediante el esquema nativo de Android, con respaldo al menú compartir.
  static Future<void> inviteViaWhatsApp(TaggedPerson? person) async {
    final cleanPhone = person?.phone?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
    final queryParams = <String, String>{
      'text': SarcasticCopy.inviteContactText(person?.name),
      if (cleanPhone.isNotEmpty) 'phone': cleanPhone,
    };
    final uri = Uri(
      scheme: 'whatsapp',
      host: 'send',
      queryParameters: queryParams,
    );

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      await inviteViaSystemShare(person);
    }
  }

  /// Invita por SMS directo.
  static Future<void> inviteViaSms(TaggedPerson? person) async {
    final body =
        Uri.encodeComponent(SarcasticCopy.inviteContactText(person?.name));
    final phone = person?.phone ?? '';
    final uri = Uri.parse('sms:$phone?body=$body');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      await inviteViaSystemShare(person);
    }
  }

  /// Abre el menú nativo (Instagram DM, WhatsApp, SMS, etc.).
  static Future<void> inviteViaSystemShare(TaggedPerson? person) async {
    await Share.share(
      SarcasticCopy.inviteContactText(person?.name),
      subject: 'Únete a Rynk by ShaMynKet ✦',
    );
  }
}
