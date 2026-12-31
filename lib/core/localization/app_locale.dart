import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AppLocaleController extends ChangeNotifier {
  AppLocaleController._();

  static final AppLocaleController instance = AppLocaleController._();
  static const _storage = FlutterSecureStorage();
  static const _storageKey = 'brio_language';

  Locale _locale = const Locale('es', 'MX');

  Locale get locale => _locale;
  bool get isSpanish => _locale.languageCode == 'es';

  Future<void> initialize() async {
    final saved = await _storage.read(key: _storageKey);
    final next = saved == 'en' ? const Locale('en') : const Locale('es', 'MX');
    if (_locale == next) return;
    _locale = next;
    notifyListeners();
  }

  Future<void> setLanguage(String languageCode) async {
    final next = languageCode == 'en'
        ? const Locale('en')
        : const Locale('es', 'MX');
    if (_locale == next) return;
    _locale = next;
    notifyListeners();
    await _storage.write(key: _storageKey, value: next.languageCode);
  }
}

String tr(String english, String spanish) {
  return AppLocaleController.instance.isSpanish ? spanish : english;
}

/// A drop-in replacement for Flutter's [Text] used by BRIO screens.
///
/// It keeps every screen on the same locale source. Existing translated
/// strings pass through unchanged, while legacy English UI strings are
/// translated from the shared catalogue below. User-generated values that
/// are not in the catalogue are never modified.
class BrioText extends StatelessWidget {
  const BrioText(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  });

  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;

  @override
  Widget build(BuildContext context) {
    return Text(
      translateUi(data),
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    );
  }
}

String translateUi(String value) {
  if (!AppLocaleController.instance.isSpanish) return value;

  final cleaned = value.trim();
  final translated = _spanishUi[cleaned];
  if (translated != null) return translated;

  final readable = cleaned
      .replaceAll('_', ' ')
      .toLowerCase()
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
  final normalizedTranslation = _spanishUi[readable];
  if (normalizedTranslation != null) return normalizedTranslation;

  final step = RegExp(r'^Step (\d+) of (\d+)$').firstMatch(value.trim());
  if (step != null) return 'Paso ${step.group(1)} de ${step.group(2)}';

  final ages = RegExp(r'^Ages (.+)$').firstMatch(value.trim());
  if (ages != null) return 'Edades ${ages.group(1)}';

  final registration = RegExp(r'^Registration (.+)$').firstMatch(value.trim());
  if (registration != null) {
    return 'Inscripción ${translateUi(registration.group(1)!)}';
  }

  final years = RegExp(r'^(\d+) years(?: experience)?$').firstMatch(cleaned);
  if (years != null) return '${years.group(1)} años';

  final rounds = RegExp(r'^(\d+) rounds$').firstMatch(cleaned);
  if (rounds != null) return '${rounds.group(1)} asaltos';

  final seconds = RegExp(r'^(\d+) seconds$').firstMatch(cleaned);
  if (seconds != null) return '${seconds.group(1)} segundos';

  final weightRange = RegExp(
    r'^Weight must be between ([\d.]+) and ([\d.]+) (KG|LB)\.$',
  ).firstMatch(cleaned);
  if (weightRange != null) {
    return 'El peso debe estar entre ${weightRange.group(1)} y '
        '${weightRange.group(2)} ${weightRange.group(3)}.';
  }

  final registered = RegExp(r'^(\d+) registered$').firstMatch(cleaned);
  if (registered != null) return '${registered.group(1)} inscritos';

  return value;
}

const Map<String, String> _spanishUi = <String, String>{
  'Home': 'Inicio',
  'Explore': 'Explorar',
  'Requests': 'Solicitudes',
  'Events': 'Eventos',
  'Profile': 'Perfil',
  'Settings': 'Configuración',
  'Back': 'Atrás',
  'Next': 'Siguiente',
  'Continue': 'Continuar',
  'Cancel': 'Cancelar',
  'Close': 'Cerrar',
  'Save': 'Guardar',
  'Update': 'Actualizar',
  'Edit': 'Editar',
  'Delete': 'Eliminar',
  'Remove': 'Eliminar',
  'Retry': 'Reintentar',
  'Refresh': 'Actualizar',
  'Done': 'Listo',
  'Confirm': 'Confirmar',
  'Submit': 'Enviar',
  'Accept': 'Aceptar',
  'Decline': 'Rechazar',
  'Approve': 'Aprobar',
  'Reject': 'Rechazar',
  'Respond': 'Responder',
  'View': 'Ver',
  'Open': 'Abrir',
  'Search': 'Buscar',
  'Filter': 'Filtrar',
  'All': 'Todos',
  'Mine': 'Míos',
  'Received': 'Recibidas',
  'Sent': 'Enviadas',
  'Pending': 'Pendiente',
  'Approved': 'Aprobada',
  'Rejected': 'Rechazada',
  'Cancelled': 'Cancelado',
  'Completed': 'Completado',
  'Published': 'Publicado',
  'Draft': 'Borrador',
  'Live': 'En vivo',
  'Active': 'Activo',
  'Inactive': 'Inactivo',
  'Available': 'Disponible',
  'Unavailable': 'No disponible',
  'Required': 'Obligatorio',
  'Optional': 'Opcional',
  'Automatic': 'Automático',
  'Not required': 'No obligatorio',
  'Not set': 'Sin configurar',
  'Not provided': 'No proporcionado',
  'Unknown': 'Desconocido',
  'Yes': 'Sí',
  'No': 'No',
  'Free': 'Gratis',
  'Paid': 'De pago',
  'Public': 'Público',
  'Private': 'Privado',

  'Welcome to BRIMX': 'Bienvenido a BRIMX',
  'Sign in': 'Iniciar sesión',
  'Sign up': 'Crear cuenta',
  'Sign out': 'Cerrar sesión',
  'Create account': 'Crear cuenta',
  'Verify code': 'Verificar código',
  'Verification code': 'Código de verificación',
  'Email': 'Correo electrónico',
  'Password': 'Contraseña',
  'Full name': 'Nombre completo',
  'Phone number': 'Número de teléfono',
  'Choose your role': 'Elige tu rol',
  'Boxer': 'Boxeador',
  'Trainer': 'Entrenador',
  'Organizer': 'Organizador',
  'Continue as boxer': 'Continuar como boxeador',
  'Continue as trainer': 'Continuar como entrenador',
  'Continue as organizer': 'Continuar como organizador',
  'Already have an account?': '¿Ya tienes una cuenta?',
  "Don't have an account?": '¿No tienes una cuenta?',

  'Quick actions': 'Acciones rápidas',
  'Match requests': 'Solicitudes de combate',
  'Trainer status': 'Estado del entrenador',
  'Find trainers': 'Buscar entrenadores',
  'Explore opponents': 'Explorar oponentes',
  'View requests': 'Ver solicitudes',
  'View status': 'Ver estado',
  'My payments': 'Mis pagos',
  'Event payments': 'Pagos de eventos',
  'Upcoming events': 'Próximos eventos',
  'Explore events and register to compete.':
      'Explora eventos e inscríbete para competir.',
  'See all': 'Ver todos',
  'Your boxing journey': 'Tu trayectoria en el boxeo',
  'Wins': 'Victorias',
  'Losses': 'Derrotas',
  'Draws': 'Empates',
  'Knockouts': 'Nocauts',
  'Record': 'Récord',
  'Weight class': 'Categoría de peso',
  'Stance': 'Guardia',
  'Experience': 'Experiencia',
  'Location': 'Ubicación',
  'Bio': 'Biografía',
  'Age': 'Edad',
  'Gender': 'Género',
  'Height': 'Altura',
  'Weight': 'Peso',
  'Male': 'Masculino',
  'Female': 'Femenino',
  'Both': 'Ambos',
  'Mixed': 'Mixto',
  'Amateur': 'Amateur',
  'Professional': 'Profesional',
  'Sparring': 'Sparring',
  'Profile details': 'Detalles del perfil',
  'Edit profile': 'Editar perfil',
  'Availability': 'Disponibilidad',
  'Available for matches': 'Disponible para combates',

  'Event details': 'Detalles del evento',
  'Manage event': 'Administrar evento',
  'Create event': 'Crear evento',
  'Create event draft': 'Crear borrador del evento',
  'Event draft created successfully.':
      'Borrador del evento creado correctamente.',
  'Event management': 'Gestión del evento',
  'Schedule': 'Horario',
  'Schedule and venue': 'Horario y sede',
  'Date': 'Fecha',
  'Time': 'Hora',
  'Venue': 'Sede',
  'Address': 'Dirección',
  'Event type': 'Tipo de evento',
  'Boxing level': 'Nivel de boxeo',
  'Registration': 'Inscripción',
  'Registration fee': 'Tarifa de inscripción',
  'Registration open': 'Inscripción abierta',
  'Registration closed': 'Inscripción cerrada',
  'Registration deadline': 'Fecha límite de inscripción',
  'Deadline': 'Fecha límite',
  'Fee': 'Tarifa',
  'Organizer approval': 'Aprobación del organizador',
  'Record upload': 'Carga del récord',
  'Eligible divisions': 'Divisiones elegibles',
  'Age groups': 'Grupos de edad',
  'Weight classes': 'Categorías de peso',
  'About this event': 'Acerca de este evento',
  'Organized by': 'Organizado por',
  'Register for event': 'Inscribirme al evento',
  'Register securely': 'Inscribirme y pagar',
  'Withdraw registration': 'Retirar inscripción',
  'Fight card': 'Cartelera',
  'Registrations': 'Inscripciones',
  'Official weigh-ins': 'Pesajes oficiales',
  'Weigh-ins': 'Pesajes',
  'Achievements': 'Logros',
  'Virtual bell': 'Campana virtual',
  'External display': 'Pantalla externa',
  'Matches': 'Combates',
  'Generate matches': 'Generar combates',
  'Publish event': 'Publicar evento',
  'Start event': 'Iniciar evento',
  'Complete event': 'Completar evento',
  'Cancel event': 'Cancelar evento',
  'Close registration': 'Cerrar inscripción',
  'Ring and timer': 'Ring y temporizador',
  'Rings': 'Rings',
  'Rounds': 'Asaltos',
  'Round duration': 'Duración del asalto',
  'Rest duration': 'Duración del descanso',
  'Event date': 'Fecha del evento',
  'Start time': 'Hora de inicio',
  'End time': 'Hora de finalización',
  'Timezone': 'Zona horaria',
  'Event name': 'Nombre del evento',
  'Description': 'Descripción',
  'Country': 'País',
  'State': 'Estado',
  'City': 'Ciudad',
  'Number of rings': 'Número de rings',
  'Promotion name': 'Nombre de la promotora',
  'Review event': 'Revisar evento',
  'Event overview': 'Resumen del evento',
  'Event is live': 'El evento está en vivo',
  'No events found': 'No se encontraron eventos',
  'No upcoming events': 'No hay próximos eventos',

  'Opponent discovery': 'Descubrir oponentes',
  'Find opponents': 'Buscar oponentes',
  'Send match request': 'Enviar solicitud de combate',
  'Match request': 'Solicitud de combate',
  'Request details': 'Detalles de la solicitud',
  'Accept request': 'Aceptar solicitud',
  'Decline request': 'Rechazar solicitud',
  'Cancel request': 'Cancelar solicitud',
  'Revise request': 'Modificar solicitud',
  'No match requests yet': 'Aún no hay solicitudes de combate',
  'Trainer relationships': 'Relaciones con entrenadores',
  'My boxers': 'Mis boxeadores',
  'Connect with trainer': 'Conectar con entrenador',
  'Disconnect trainer': 'Desconectar entrenador',
  'Connection request': 'Solicitud de conexión',
  'Connected': 'Conectado',
  'No trainer connected': 'No hay entrenador conectado',

  'Digital trophy gallery': 'Galería digital de trofeos',
  'My achievements': 'Mis logros',
  'Issue achievement': 'Emitir logro',
  'Issue BRIMX Verified achievement': 'Emitir logro verificado por BRIMX',
  'Achievement type': 'Tipo de logro',
  'Official title': 'Título oficial',
  'Issuing organization': 'Organización emisora',
  'Certifying organization': 'Organización certificadora',
  'Official notes': 'Notas oficiales',
  'Date won': 'Fecha obtenida',
  'Real award photo': 'Foto del premio real',
  'Choose image': 'Elegir imagen',
  'View official record': 'Ver registro oficial',
  'View official event': 'Ver evento oficial',
  'BRIMX VERIFIED': 'VERIFICADO POR BRIMX',
  'YOUR OFFICIAL COLLECTION': 'TU COLECCIÓN OFICIAL',

  'Payment': 'Pago',
  'Payments': 'Pagos',
  'Payment status': 'Estado del pago',
  'Registration payment': 'Pago de inscripción',
  'Pay securely': 'Pagar de forma segura',
  'Continue to Stripe': 'Continuar a Stripe',
  'Cancel checkout': 'Cancelar pago',
  'Return to event': 'Volver al evento',
  'Try again': 'Intentar de nuevo',
  'Payment successful': 'Pago exitoso',
  'Payment pending': 'Pago pendiente',
  'Payment cancelled': 'Pago cancelado',
  'Amount': 'Importe',
  'Currency': 'Moneda',
  'Transactions': 'Transacciones',
  'No payments yet': 'Aún no hay pagos',

  'Something went wrong. Please try again.':
      'Algo salió mal. Inténtalo de nuevo.',
  'No internet connection. Check your network and try again.':
      'Sin conexión a Internet. Revisa tu red e inténtalo de nuevo.',
  'Your session has expired. Please sign in again.':
      'Tu sesión ha caducado. Inicia sesión de nuevo.',
  'Loading...': 'Cargando...',
  'Preparing...': 'Preparando...',
  'Saving...': 'Guardando...',
  'Updating...': 'Actualizando...',
  'Submitting...': 'Enviando...',
  'No results found': 'No se encontraron resultados',
  'Nothing here yet': 'Aún no hay nada aquí',
  'Basic information': 'Información básica',
  'Divisions & registration': 'Divisiones e inscripción',
  'Rounds & timer': 'Asaltos y temporizador',
  'Location & promotion': 'Ubicación y promoción',
  'Review': 'Revisar',
  'Overview': 'Resumen',
  'Details': 'Detalles',
  'Personal information': 'Información personal',
  'Personal details': 'Datos personales',
  'Physical details': 'Datos físicos',
  'Boxing details': 'Datos de boxeo',
  'Training information': 'Información de entrenamiento',
  'Service details': 'Detalles del servicio',
  'Services': 'Servicios',
  'Career': 'Carrera',
  'Account': 'Cuenta',
  'Notifications': 'Notificaciones',
  'Privacy & security': 'Privacidad y seguridad',
  'Account and security settings': 'Configuración de cuenta y seguridad',
  'Save changes': 'Guardar cambios',
  'Complete these details': 'Completa estos datos',
  'Create profile': 'Crear perfil',
  'Create boxer profile': 'Crear perfil de boxeador',
  'Create trainer profile': 'Crear perfil de entrenador',
  'Create organizer profile': 'Crear perfil de organizador',
  'Organizer profile': 'Perfil del organizador',
  'Trainer profile': 'Perfil del entrenador',
  'Trainer dashboard': 'Panel del entrenador',
  'Approvals': 'Aprobaciones',
  'Pending approvals': 'Aprobaciones pendientes',
  'Match approvals': 'Aprobaciones de combate',
  'Trainer approvals': 'Aprobaciones del entrenador',
  'Event match approvals': 'Aprobaciones de combates del evento',
  'Connected boxers': 'Boxeadores conectados',
  'Active boxers': 'Boxeadores activos',
  'Active trainers': 'Entrenadores activos',
  'Boxers': 'Boxeadores',
  'Trainers': 'Entrenadores',
  'Opponents': 'Oponentes',
  'Opponent': 'Oponente',
  'Challenger': 'Retador',
  'Defender': 'Defensor',
  'Recommended for you': 'Recomendado para ti',
  'Compatibility': 'Compatibilidad',
  'Why you match': 'Por qué son compatibles',
  'Age difference': 'Diferencia de edad',
  'Weight difference': 'Diferencia de peso',
  'Same age division': 'Misma división de edad',
  'Same gender': 'Mismo género',
  'Same level': 'Mismo nivel',
  'Message': 'Mensaje',
  'Message (optional)': 'Mensaje (opcional)',
  'Additional message': 'Mensaje adicional',
  'Reason': 'Motivo',
  'Reason (optional)': 'Motivo (opcional)',
  'Rejection reason': 'Motivo del rechazo',
  'Request changes': 'Solicitar cambios',
  'Suggest changes': 'Sugerir cambios',
  'Changes requested': 'Cambios solicitados',
  'Send changes': 'Enviar cambios',
  'Send request': 'Enviar solicitud',
  'Request match': 'Solicitar combate',
  'Request sparring': 'Solicitar sparring',
  'Review and send proposal': 'Revisar y enviar propuesta',
  'Match details': 'Detalles del combate',
  'Match comparison': 'Comparación del combate',
  'Match proposal': 'Propuesta de combate',
  'Match suggestions': 'Sugerencias de combate',
  'Match assigned': 'Combate asignado',
  'Match confirmed': 'Combate confirmado',
  'Match ready': 'Combate listo',
  'Scheduled': 'Programado',
  'Schedule match': 'Programar combate',
  'Reschedule': 'Reprogramar',
  'Record result': 'Registrar resultado',
  'Result': 'Resultado',
  'Result type': 'Tipo de resultado',
  'Result method': 'Método del resultado',
  'Result notes': 'Notas del resultado',
  'Winner': 'Ganador',
  'Draw': 'Empate',
  'No contest': 'Sin resultado',
  'Knockout': 'Nocaut',
  'Technical knockout': 'Nocaut técnico',
  'Disqualification': 'Descalificación',
  'Doctor stoppage': 'Detención médica',
  'Referee stoppage': 'Detención del árbitro',
  'Walkover': 'Victoria por incomparecencia',
  'Retirement': 'Retiro',
  'Unanimous decision': 'Decisión unánime',
  'Split decision': 'Decisión dividida',
  'Majority decision': 'Decisión mayoritaria',
  'Move up': 'Subir',
  'Move down': 'Bajar',
  'Remove match': 'Eliminar combate',
  'Start match': 'Iniciar combate',
  'End match': 'Finalizar combate',
  'Next match': 'Siguiente combate',
  'Load next match': 'Cargar siguiente combate',
  'Ring': 'Ring',
  'All rings': 'Todos los rings',
  'Unassigned ring': 'Ring sin asignar',
  'Round': 'Asalto',
  'Next round': 'Siguiente asalto',
  'End round': 'Finalizar asalto',
  'Pause': 'Pausar',
  'Resume': 'Reanudar',
  'Reset timer': 'Reiniciar temporizador',
  'Add time': 'Añadir tiempo',
  'Skip rest': 'Omitir descanso',
  'Sound bell': 'Hacer sonar la campana',
  'Bell sound': 'Sonido de campana',
  'Warning time': 'Tiempo de aviso',
  'Timer summary': 'Resumen del temporizador',
  'Connect display': 'Conectar pantalla',
  'Scan display QR code': 'Escanear QR de la pantalla',
  'Toggle torch': 'Alternar linterna',
  'Select a ring': 'Selecciona un ring',
  'Registered fighters': 'Boxeadores inscritos',
  'Approve fighter': 'Aprobar boxeador',
  'Reject registration': 'Rechazar inscripción',
  'Submit registration': 'Enviar inscripción',
  'My registrations': 'Mis inscripciones',
  'Event registrations': 'Inscripciones del evento',
  'Record fighter weights': 'Registrar pesos de boxeadores',
  'Record weigh-in': 'Registrar pesaje',
  'Save weigh-in': 'Guardar pesaje',
  'Measured weight': 'Peso medido',
  'Competition weight': 'Peso de competencia',
  'Correct weigh-in': 'Corregir pesaje',
  'Pre-event': 'Previo al evento',
  'Event day': 'Día del evento',
  'Event day only': 'Solo el día del evento',
  'Two weigh-ins': 'Dos pesajes',
  'Starts': 'Inicia',
  'Ends': 'Finaliza',
  'Minimum age': 'Edad mínima',
  'Maximum age': 'Edad máxima',
  'Age range': 'Rango de edad',
  'Age division': 'División de edad',
  'Participants per division': 'Participantes por división',
  'Maximum participants per division': 'Máximo de participantes por división',
  'Distance radius': 'Radio de distancia',
  'Promotion radius': 'Radio de promoción',
  'Nearby cities': 'Ciudades cercanas',
  'Custom regions': 'Regiones personalizadas',
  'Ring names': 'Nombres de los rings',
  'Ring name': 'Nombre del ring',
  'Round seconds': 'Segundos del asalto',
  'Rest seconds': 'Segundos de descanso',
  'Round length': 'Duración del asalto',
  'Rest period': 'Periodo de descanso',
  'Entire event': 'Todo el evento',
  'Per match': 'Por combate',
  'Timer scope': 'Alcance del temporizador',
  'Select date': 'Seleccionar fecha',
  'Select time': 'Seleccionar hora',
  'Select duration': 'Seleccionar duración',
  'Select age group': 'Seleccionar grupo de edad',
  'Select a weight class': 'Seleccionar categoría de peso',
  'Search events or locations': 'Buscar eventos o ubicaciones',
  'Search name, gym or location': 'Buscar nombre, gimnasio o ubicación',
  'Apply filters': 'Aplicar filtros',
  'Change filters': 'Cambiar filtros',
  'All types': 'Todos los tipos',
  'All levels': 'Todos los niveles',
  'My events': 'Mis eventos',
  'No events yet': 'Aún no hay eventos',
  'No events available': 'No hay eventos disponibles',
  'No matching events': 'No hay eventos coincidentes',
  'No event registrations': 'No hay inscripciones al evento',
  'No registrations yet': 'Aún no hay inscripciones',
  'No matches found': 'No se encontraron combates',
  'No match suggestions yet': 'Aún no hay sugerencias de combate',
  'No pending approvals': 'No hay aprobaciones pendientes',
  'No trainers available': 'No hay entrenadores disponibles',
  'No boxers available': 'No hay boxeadores disponibles',
  'No achievements issued': 'No se emitieron logros',
  'No verified achievements yet': 'Aún no hay logros verificados',
  'Upload Photo': 'Subir foto',
  'Choose photo': 'Elegir foto',
  'Remove photo': 'Eliminar foto',
  'Replace photo': 'Reemplazar foto',
  'Upload record proof': 'Subir comprobante del récord',
  'Record proof': 'Comprobante del récord',
  'View proof': 'Ver comprobante',
  'Award photo': 'Foto del premio',
  'Real award': 'Premio real',
  'Certified by': 'Certificado por',
  'Issued by': 'Emitido por',
  'Recipient fighter': 'Boxeador destinatario',
  'Official achievement': 'Logro oficial',
  'Verification': 'Verificación',
  'Verification ID': 'ID de verificación',
  'Verified achievements': 'Logros verificados',
  'Verified revenue': 'Ingresos verificados',
  'Price': 'Precio',
  'Pricing': 'Precios',
  'Price (MXN)': 'Precio (MXN)',
  'Session price': 'Precio de la sesión',
  'Rounds included': 'Asaltos incluidos',
  'Paid sparring': 'Sparring de pago',
  'Paid sparring available': 'Sparring de pago disponible',
  'Sparring settings': 'Configuración de sparring',
  'Sparring availability': 'Disponibilidad para sparring',
  'Sparring price': 'Precio del sparring',
  'Session details': 'Detalles de la sesión',
  'Offer paid sparring': 'Ofrecer sparring de pago',
  'Website (optional)': 'Sitio web (opcional)',
  'Organization': 'Organización',
  'Organization name': 'Nombre de la organización',
  'Organization type': 'Tipo de organización',
  'Representative name': 'Nombre del representante',
  'Contact': 'Contacto',
  'Gym': 'Gimnasio',
  'Boxing club': 'Club de boxeo',
  'Years of experience': 'Años de experiencia',
  'Specializations': 'Especialidades',
  'Trainer bio': 'Biografía del entrenador',
  'About': 'Acerca de',
  'Payment reference': 'Referencia de pago',
  'Pending checkout': 'Pago pendiente',
  'Continue secure payment': 'Continuar pago seguro',
  'Open Stripe': 'Abrir Stripe',
  'Opening Stripe...': 'Abriendo Stripe...',
  'No event payments yet': 'Aún no hay pagos del evento',
  'No payments for this event yet.': 'Aún no hay pagos para este evento.',
  'Paid event registrations will appear here.':
      'Las inscripciones pagadas aparecerán aquí.',
  'Language': 'Idioma',
  'Choose your language': 'Elige tu idioma',
  'You can change this at any time.': 'Puedes cambiarlo en cualquier momento.',
  'Update a published event?': '¿Actualizar un evento publicado?',
  'Fighters may already be planning around these details. BRIMX will record this change in the event history. Confirm that the new date, time, timezone and registration information are correct.':
      'Es posible que los boxeadores ya estén planificando con estos datos. BRIMX registrará este cambio en el historial del evento. Confirma que la nueva fecha, hora, zona horaria y datos de inscripción sean correctos.',
  'Keep current details': 'Conservar datos actuales',
  'Confirm changes': 'Confirmar cambios',
  'Edit event': 'Editar evento',
  'This event is public. Every saved change will be recorded for accountability.':
      'Este evento es público. Cada cambio guardado se registrará para mantener la transparencia.',
  'Kilograms (kg)': 'Kilogramos (kg)',
  'Pounds (lb)': 'Libras (lb)',
  'Event date (YYYY-MM-DD)': 'Fecha del evento (AAAA-MM-DD)',
  'Start (HH:mm)': 'Inicio (HH:mm)',
  'End (HH:mm)': 'Fin (HH:mm)',
  'Event timezone': 'Zona horaria del evento',
  'Notes (optional)': 'Notas (opcional)',
  'Enter a reason': 'Escribe un motivo',
  'Contracted fight weight (kg) *': 'Peso acordado de la pelea (kg) *',
  'Example: 50': 'Ejemplo: 50',
  'Example: 50 kg': 'Ejemplo: 50 kg',
  'Message to trainers (optional)': 'Mensaje para entrenadores (opcional)',
  'Add rules or important match information':
      'Agrega reglas o información importante de la pelea',
  'Explain why this pairing is unsuitable':
      'Explica por qué este emparejamiento no es adecuado',
  'Explain why the event is being cancelled':
      'Explica por qué se cancela el evento',
  'Published change history': 'Historial de cambios publicados',
  'Event documents': 'Documentos del evento',
  'Refresh event': 'Actualizar evento',
  'Fight order': 'Orden de peleas',
  'Enter 1 for the first fight, 2 for the second, and so on.':
      'Escribe 1 para la primera pelea, 2 para la segunda y así sucesivamente.',
  'Filter events': 'Filtrar eventos',
  'Guardian approval is required because this boxer is under 18.':
      'Se requiere la aprobación del tutor porque este boxeador es menor de 18 años.',
  'The guardian consents to this event registration and document review.':
      'El tutor autoriza la inscripción al evento y la revisión de documentos.',
  'Age group': 'Grupo de edad',
  'Share anything the organizer should know':
      'Comparte cualquier dato que deba conocer el organizador',
  'Record document URL': 'URL del documento de récord',
  'Guardian full name': 'Nombre completo del tutor',
  'Relationship to boxer': 'Relación con el boxeador',
  'Guardian phone': 'Teléfono del tutor',
  'Guardian email (optional)': 'Correo del tutor (opcional)',
  'Explanation': 'Explicación',
  'Enter your reason': 'Escribe tu motivo',
  'What should the organizer change?': '¿Qué debe cambiar el organizador?',
  'This rule applies to every bout unless a bout has its own allowance.':
      'Esta regla aplica a cada combate, salvo que uno tenga una tolerancia específica.',
  'Example: Technical sparring. Bring your own gloves.':
      'Ejemplo: Sparring técnico. Trae tus propios guantes.',
  'Guardian verification': 'Verificación del tutor',
  'Protecting young fighters': 'Protección de boxeadores jóvenes',
  'Guardian consent and identification are stored privately and reviewed only for event safety.':
      'El consentimiento y la identificación del tutor se guardan de forma privada y solo se revisan para la seguridad del evento.',
  'Guardian ID status': 'Estado de identificación del tutor',
  'View private ID': 'Ver identificación privada',
  'Request again': 'Solicitar de nuevo',
  'Messages': 'Mensajes',
  'Your corner conversations will appear here.':
      'Las conversaciones de tu esquina aparecerán aquí.',
  'Message…': 'Mensaje…',
  'Add event document': 'Agregar documento del evento',
  'Required for registration': 'Obligatorio para la inscripción',
  'Choose file': 'Elegir archivo',
  'Add document': 'Agregar documento',
  'Open / download original form': 'Abrir o descargar formulario original',
  'Review file': 'Revisar archivo',
  'Document title': 'Título del documento',
  'Instructions': 'Instrucciones',
  'Explain what must be corrected': 'Explica qué debe corregirse',
  'Completed fight': 'Pelea completada',
  'Certifying organization (optional)': 'Organización certificadora (opcional)',
  'Official notes (optional)': 'Notas oficiales (opcional)',
  'Match type': 'Tipo de pelea',
  'Proposed date': 'Fecha propuesta',
  'Proposed time': 'Hora propuesta',
  'Proposed venue': 'Sede propuesta',
  'Gym or venue name': 'Nombre del gimnasio o sede',
  'Number of rounds': 'Número de asaltos',
  'Share any details the opponent and trainers should know.':
      'Comparte cualquier dato que deban conocer el oponente y los entrenadores.',
  'What’s happening in your corner?': '¿Qué está pasando en tu esquina?',
  'Photo': 'Foto',
  'Video': 'Video',
  'View event': 'Ver evento',
  'Delete post?': '¿Eliminar publicación?',
  'This removes the post from the BRIMX feed.':
      'Esto elimina la publicación del feed de BRIMX.',
  'Reposted to your BRIMX feed.': 'Se volvió a publicar en tu feed de BRIMX.',
  'Delete post': 'Eliminar publicación',
  'New post': 'Nueva publicación',
  'Share': 'Compartir',
  'Public • BRIMX community': 'Público • Comunidad BRIMX',
  'Add photo or video': 'Agregar foto o video',
  'Bring your training, fight night or boxing story to life.':
      'Dale vida a tu entrenamiento, noche de pelea o historia de boxeo.',
  'Corner talk': 'Conversación de esquina',
  'Delete comment': 'Eliminar comentario',
  'Dashboard': 'Panel',
  'Add a caption…': 'Agrega un texto…',
  'Join the corner talk…': 'Únete a la conversación…',
  'Explain the required changes': 'Explica los cambios requeridos',
  'Round minutes': 'Minutos por asalto',
  'Report to BRIMX': 'Reportar a BRIMX',
  'Submit report': 'Enviar reporte',
  'Block account': 'Bloquear cuenta',
  'Unblock account': 'Desbloquear cuenta',
  'Safety review': 'Revisión de seguridad',
  'No open reports': 'No hay reportes abiertos',
  'Hide content': 'Ocultar contenido',
  'Warn account': 'Advertir a la cuenta',
  'Could not load reports': 'No se pudieron cargar los reportes',
  'Unauthorized': 'No autorizado',
  'Invalid report target': 'Destino del reporte no válido',
  'Invalid report reason': 'Motivo del reporte no válido',
  'You cannot report your own content':
      'No puedes reportar tu propio contenido',
  'Content not found': 'Contenido no encontrado',
  'This account is not available.': 'Esta cuenta no está disponible.',
  'You cannot comment on this post': 'No puedes comentar en esta publicación',
  'Moderator access required': 'Se requiere acceso de moderador',
  'Report not found': 'Reporte no encontrado',
  'Only a moderator can suspend an account':
      'Solo un moderador puede suspender una cuenta',
  'Could not complete safety request':
      'No se pudo completar la solicitud de seguridad',
  'Mark all read': 'Marcar todo como leído',
  'You’re all caught up': 'Estás al día',
  'Important BRIMX updates will appear here.':
      'Las actualizaciones importantes de BRIMX aparecerán aquí.',
  'New corner message': 'Nuevo mensaje de esquina',
  'Guardian verification approved': 'Verificación del tutor aprobada',
  'Guardian verification needs attention':
      'La verificación del tutor requiere atención',
  'Your guardian document was approved.':
      'El documento de tu tutor fue aprobado.',
  'Open the event to review the organizer response.':
      'Abre el evento para revisar la respuesta del organizador.',
  'Event document approved': 'Documento del evento aprobado',
  'Event document needs attention': 'El documento del evento requiere atención',
  'Your event document was approved.': 'Tu documento del evento fue aprobado.',
  'BRIMX safety warning': 'Advertencia de seguridad de BRIMX',
  'BRIMX moderation update': 'Actualización de moderación de BRIMX',
  'A safety action was applied to your BRIMX content or account.':
      'Se aplicó una acción de seguridad a tu contenido o cuenta de BRIMX.',
  'Registration payment confirmed': 'Pago de inscripción confirmado',
  'Your payment was confirmed and your event registration is approved.':
      'Tu pago fue confirmado y tu inscripción al evento está aprobada.',
  'Your payment was confirmed. Continue with the remaining registration steps.':
      'Tu pago fue confirmado. Continúa con los pasos restantes de la inscripción.',
  'Registration payment failed': 'El pago de inscripción falló',
  'Your payment was not completed. Open the event to try again.':
      'Tu pago no se completó. Abre el evento para intentarlo de nuevo.',
  'Notification ID is required': 'Se requiere el ID de la notificación',
  'Notification not found': 'Notificación no encontrada',
  'Could not load notifications': 'No se pudieron cargar las notificaciones',
  // UAT localization pass (Nov 2026).
  '1 minute': '1 minuto',
  '1 minute 30 seconds': '1 minuto 30 segundos',
  '2 minutes': '2 minutos',
  '3 minutes': '3 minutos',
  '30 seconds': '30 segundos',
  '45 seconds': '45 segundos',
  'A match only becomes confirmed after every required trainer approves it.':
      'Un combate solo se confirma cuando todos los entrenadores requeridos lo aprueban.',
  'A new verification code has been sent.':
      'Se envió un nuevo código de verificación.',
  'A pending request already exists.': 'Ya existe una solicitud pendiente.',
  'Accept match': 'Aceptar combate',
  'Accept this match?': '¿Aceptar este combate?',
  'Accepted and trainer-approved matches will appear here.':
      'Aquí aparecerán los combates aceptados y aprobados por el entrenador.',
  'Add': 'Agregar',
  'Add a clear photo of the actual trophy, belt, medal or certificate that was awarded.':
      'Agrega una foto clara del trofeo, cinturón, medalla o certificado otorgado.',
  'Add any important conditions or notes.':
      'Agrega condiciones o notas importantes.',
  'Add any important information about the result.':
      'Agrega información importante sobre el resultado.',
  'Add cities where the event should be promoted.':
      'Agrega ciudades donde se debe promocionar el evento.',
  'Add extra time': 'Agregar tiempo extra',
  'Add states, provinces, regions or countries.':
      'Agrega estados, provincias, regiones o países.',
  'Add the event venue and choose where fighters can discover the event.':
      'Agrega la sede y elige dónde pueden descubrir el evento los peleadores.',
  'Add your age, location and gym information.':
      'Agrega tu edad, ubicación y gimnasio.',
  'Add your amateur boxing history.': 'Agrega tu historial de boxeo amateur.',
  'Add your professional history and optional record proof.':
      'Agrega tu historial profesional y, si quieres, un comprobante de récord.',
  'Age and age division are important for matching and eligibility checks.':
      'La edad y la división de edad son importantes para emparejar y verificar elegibilidad.',
  'Age divisions differ. This discovery result is not an eligibility approval.':
      'Las divisiones de edad son diferentes. Este resultado no es una aprobación de elegibilidad.',
  'Alert the timekeeper shortly before a round ends.':
      'Avisa al cronometrista poco antes de que termine el round.',
  'All required event information has been completed.':
      'Toda la información requerida del evento está completa.',
  'Allow the organizer to adjust individual matches.':
      'Permite al organizador ajustar combates individuales.',
  'Allowed weight difference (kg)': 'Diferencia de peso permitida (kg)',
  'Amateur record': 'Récord amateur',
  'Approve eligible fighters, then let BRIMX automatically suggest compatible matches.':
      'Aprueba a los peleadores elegibles y deja que BRIMX sugiera combates compatibles.',
  'Approve fighter?': '¿Aprobar peleador?',
  'Approve match?': '¿Aprobar combate?',
  'Approve this match?': '¿Aprobar este combate?',
  'Assigned to a match': 'Asignado a un combate',
  'Audience': 'Audiencia',
  'Award photo must be 10 MB or smaller.':
      'La foto del premio debe pesar 10 MB o menos.',
  'BOXING COMMUNITY': 'COMUNIDAD DE BOXEO',
  'Be the first to share training, a fight update or a proud moment.':
      'Sé el primero en compartir un entrenamiento, una pelea o un logro.',
  'Beginner': 'Principiante',
  'Best: square, clear face, no filters':
      'Ideal: cuadrada, rostro claro, sin filtros',
  'Bio (optional)': 'Biografía (opcional)',
  'Boxers will use this information to learn about your experience and request you as their trainer.':
      'Los boxeadores usarán esta información para conocer tu experiencia y solicitarte como entrenador.',
  'Boxing record proof': 'Comprobante de récord',
  'Boxing record upload required': 'Se requiere subir el récord',
  'BRIMX could not prepare the upload.': 'BRIMX no pudo preparar la carga.',
  'BRIMX could not reach the server. Please try again.':
      'BRIMX no pudo conectar con el servidor. Inténtalo de nuevo.',
  'BRIMX did not return a valid session. Please try again.':
      'BRIMX no devolvió una sesión válida. Inténtalo de nuevo.',
  'BRIMX returned an invalid boxer profile.':
      'BRIMX devolvió un perfil de boxeador no válido.',
  'BRIMX returned an invalid display session.':
      'BRIMX devolvió una sesión de pantalla no válida.',
  'BRIMX returned an invalid event match.':
      'BRIMX devolvió un combate no válido.',
  'BRIMX returned an invalid event registration.':
      'BRIMX devolvió una inscripción no válida.',
  'BRIMX returned an invalid event.': 'BRIMX devolvió un evento no válido.',
  'BRIMX returned an invalid file URL.':
      'BRIMX devolvió una URL de archivo no válida.',
  'BRIMX returned an invalid live ring state.':
      'BRIMX devolvió un estado de ring no válido.',
  'BRIMX returned an invalid match approval.':
      'BRIMX devolvió una aprobación no válida.',
  'BRIMX returned an invalid organizer profile.':
      'BRIMX devolvió un perfil de organizador no válido.',
  'BRIMX returned an invalid payment.': 'BRIMX devolvió un pago no válido.',
  'BRIMX returned an invalid trainer profile.':
      'BRIMX devolvió un perfil de entrenador no válido.',
  'BRIMX returned an invalid trainer relationship.':
      'BRIMX devolvió una relación con entrenador no válida.',
  'BRIMX returned an invalid weigh-in.': 'BRIMX devolvió un pesaje no válido.',
  'BRIMX will compare approved fighters using age, weight, boxing level, gender, location and fight records.':
      'BRIMX comparará a los peleadores aprobados por edad, peso, nivel, género, ubicación y récord.',
  'CHOOSE ROLE': 'ELIGE TU ROL',
  'Camera access is required to scan the display QR code.':
      'Se necesita acceso a la cámara para escanear el código QR.',
  'Cancel event?': '¿Cancelar evento?',
  'Cancel match request?': '¿Cancelar solicitud de combate?',
  'Cancel trainer request?': '¿Cancelar solicitud al entrenador?',
  'Cancellation reason cannot exceed 300 characters.':
      'El motivo de cancelación no puede superar 300 caracteres.',
  'Changes apply to new sparring requests. Existing accepted agreements keep their original terms.':
      'Los cambios aplican a nuevas solicitudes de sparring. Los acuerdos aceptados conservan sus términos.',
  'Check the event details before creating it. You can still update the event before publishing.':
      'Revisa los detalles antes de crear el evento. Puedes actualizarlo antes de publicarlo.',
  'Check your details': 'Revisa tus datos',
  'Check your inbox': 'Revisa tu correo',
  'Choose additional cities where fighters can discover it.':
      'Elige más ciudades donde los peleadores puedan descubrirlo.',
  'Choose specific states, regions or countries.':
      'Elige estados, regiones o países específicos.',
  'Choose the type, date and time.': 'Elige el tipo, la fecha y la hora.',
  'Choose when the event starts, ends and when registration closes.':
      'Elige cuándo empieza y termina el evento y cuándo cierran las inscripciones.',
  'Choose where this event should appear when fighters explore available events.':
      'Elige dónde aparecerá este evento cuando los peleadores exploren eventos.',
  'Choose whether every match shares these settings.':
      'Elige si todos los combates comparten esta configuración.',
  'Choose whether you want to charge for sparring sessions.':
      'Elige si quieres cobrar por las sesiones de sparring.',
  'Choose which fighters can register and how registrations should be handled.':
      'Elige quién puede inscribirse y cómo se gestionan las inscripciones.',
  'City is required.': 'La ciudad es obligatoria.',
  'Classic boxing bell': 'Campana clásica de boxeo',
  'Clean electronic bell sound': 'Sonido de campana electrónica',
  'Clear': 'Limpiar',
  'Close registration?': '¿Cerrar inscripciones?',
  'Community standard': 'Norma de la comunidad',
  'Competitive bout': 'Combate competitivo',
  'Complete a fight and record its official result first.':
      'Primero completa un combate y registra su resultado oficial.',
  'Complete event?': '¿Finalizar evento?',
  'Complete your trainer profile': 'Completa tu perfil de entrenador',
  'Configure the default round structure and virtual bell for this event.':
      'Configura los rounds y la campana virtual de este evento.',
  'Configure when official weights are recorded and the permitted difference.':
      'Configura cuándo se registran los pesos oficiales y la diferencia permitida.',
  'Confirm and schedule a fight before recording official weights.':
      'Confirma y programa un combate antes de registrar pesos oficiales.',
  'Confirmed': 'Confirmado',
  'Control your availability, price and session terms shown to other boxers.':
      'Controla tu disponibilidad, precio y condiciones que ven otros boxeadores.',
  'Controls how many fighters can enter each division.':
      'Controla cuántos peleadores pueden entrar en cada división.',
  'Could not access the selected file.':
      'No se pudo acceder al archivo seleccionado.',
  'Could not access the selected photo.':
      'No se pudo acceder a la foto seleccionada.',
  'Could not create the event. Please try again.':
      'No se pudo crear el evento. Inténtalo de nuevo.',
  'Could not load achievements': 'No se pudieron cargar los logros',
  'Could not load approvals': 'No se pudieron cargar las aprobaciones',
  'Could not load events': 'No se pudieron cargar los eventos',
  'Could not load fight card': 'No se pudo cargar la cartelera',
  'Could not load fighters': 'No se pudieron cargar los peleadores',
  'Could not load matches': 'No se pudieron cargar los combates',
  'Could not load registrations': 'No se pudieron cargar las inscripciones',
  'Could not load the ring': 'No se pudo cargar el ring',
  'Could not load your BRIMX feed': 'No se pudo cargar tu inicio de BRIMX',
  'Could not save': 'No se pudo guardar',
  'Could not upload profile photo.': 'No se pudo subir la foto de perfil.',
  'Could not upload record proof.':
      'No se pudo subir el comprobante de récord.',
  'Could not upload the award photo. ': 'No se pudo subir la foto del premio. ',
  'Create Boxer': 'Crear boxeador',
  'Create first post': 'Crear la primera publicación',
  'Create match proposal': 'Crear propuesta de combate',
  'Create your first boxing event and begin accepting fighter registrations.':
      'Crea tu primer evento de boxeo y empieza a recibir inscripciones.',
  'Create your organizer profile before publishing events and managing fighters.':
      'Crea tu perfil de organizador antes de publicar eventos y gestionar peleadores.',
  'Create your profile': 'Crea tu perfil',
  'Created': 'Creado',
  'Created as draft': 'Creado como borrador',
  'Creating the event does not immediately make it public. You can review it again and publish it from the organizer dashboard.':
      'Crear el evento no lo hace público de inmediato. Puedes revisarlo y publicarlo desde tus eventos.',
  'Current offer': 'Oferta actual',
  'Date and time': 'Fecha y hora',
  'Date of birth': 'Fecha de nacimiento',
  'Deadline date': 'Fecha límite',
  'Deadline time': 'Hora límite',
  'Decision': 'Decisión',
  'Decline match': 'Rechazar combate',
  'Describe the event, rules and what participants should expect.':
      'Describe el evento, las reglas y qué deben esperar los participantes.',
  'Description cannot exceed 2000 characters.':
      'La descripción no puede superar 2000 caracteres.',
  'Digital bell': 'Campana digital',
  'Direct match requests': 'Solicitudes directas de combate',
  'Disconnect': 'Desconectar',
  'Disconnection reason cannot exceed 300 characters.':
      'El motivo no puede superar 300 caracteres.',
  'Discover every boxer and see your strongest matches first.':
      'Descubre a todos los boxeadores y ve primero tus mejores rivales.',
  'Discover tournaments, sparring sessions and training opportunities.':
      'Descubre torneos, sesiones de sparring y oportunidades de entrenamiento.',
  'Distance from the event venue.': 'Distancia desde la sede del evento.',
  'Divisions': 'Divisiones',
  'Document upload failed.': 'Falló la carga del documento.',
  'Drafts': 'Borradores',
  'Drag horizontally for 360° • Drag vertically to inspect • Pinch to zoom':
      'Arrastra horizontalmente para 360° • Arrastra verticalmente para inspeccionar • Pellizca para acercar',
  'Durations are entered in seconds.':
      'Las duraciones se ingresan en segundos.',
  'Edit amount': 'Editar monto',
  'Enable final warning': 'Activar aviso final',
  'End': 'Fin',
  'End this match?': '¿Terminar este combate?',
  'End trainer relationship?': '¿Terminar relación con el entrenador?',
  'Enter a contracted weight from 20 to 300 kg.':
      'Ingresa un peso pactado entre 20 y 300 kg.',
  'Enter a registration fee greater than zero.':
      'Ingresa una cuota de inscripción mayor que cero.',
  'Enter a valid price and number of rounds.':
      'Ingresa un precio y número de rounds válidos.',
  'Enter a valid result time.': 'Ingresa un tiempo de resultado válido.',
  'Enter a valid sparring price.': 'Ingresa un precio de sparring válido.',
  'Enter an event name and select an event type.':
      'Ingresa un nombre y elige un tipo de evento.',
  'Enter city': 'Ingresa la ciudad',
  'Enter region': 'Ingresa la región',
  'Enter the main information fighters and trainers will see.':
      'Ingresa la información principal que verán peleadores y entrenadores.',
  'Enter the number of rounds included.':
      'Ingresa el número de rounds incluidos.',
  'Enter the venue, city, state and country.':
      'Ingresa la sede, ciudad, estado y país.',
  'Enter when the match ended.': 'Ingresa cuándo terminó el combate.',
  'Enter your full name': 'Ingresa tu nombre completo',
  'Enter your gym or boxing club': 'Ingresa tu gimnasio o club',
  'Enter zero for any record field that does not apply.':
      'Ingresa cero en los campos del récord que no apliquen.',
  'Event actions': 'Acciones del evento',
  'Event date and time': 'Fecha y hora del evento',
  'Event location': 'Ubicación del evento',
  'Event name cannot exceed 120 characters.':
      'El nombre del evento no puede superar 120 caracteres.',
  'Event promotion': 'Promoción del evento',
  'Event rings': 'Rings del evento',
  'Event time': 'Hora del evento',
  'Example: Tecate Boxing Arena': 'Ejemplo: Arena de Box Tecate',
  'Example: Tecate Boxing Club': 'Ejemplo: Club de Box Tecate',
  'Example: Tecate Sparring Day': 'Ejemplo: Día de Sparring Tecate',
  'Example: Tijuana': 'Ejemplo: Tijuana',
  'Example: technical sparring, gloves required':
      'Ejemplo: sparring técnico, guantes obligatorios',
  'Exhibition': 'Exhibición',
  'Experience gap': 'Diferencia de experiencia',
  'Explain the changes you are requesting.':
      'Explica los cambios que solicitas.',
  'Explore your BRIMX Verified achievements': 'Explora tus logros BRIMX Verified',
  'Fight card is empty': 'La cartelera está vacía',
  'Fight order must be a positive number.':
      'El orden de pelea debe ser un número positivo.',
  'Fighters cannot register after this date and time.':
      'Los peleadores no pueden inscribirse después de esta fecha y hora.',
  'Fighters must provide supporting boxing record information.':
      'Los peleadores deben proporcionar su récord de boxeo.',
  'Fighters will no longer be able to register for this event.':
      'Los peleadores ya no podrán inscribirse a este evento.',
  'Fights': 'Peleas',
  'Final round warning': 'Aviso de fin de round',
  'Final warning': 'Aviso final',
  'Footwork & Defence Clinic': 'Clínica de juego de piernas y defensa',
  'Full address': 'Dirección completa',
  'Gender division': 'División por género',
  'Generate': 'Generar',
  'Generate match suggestions?': '¿Generar sugerencias de combate?',
  'Guardian ID upload failed.':
      'Falló la carga de la identificación del tutor.',
  'Gym name': 'Nombre del gimnasio',
  'Gym name is required.': 'El nombre del gimnasio es obligatorio.',
  'Height (optional)': 'Estatura (opcional)',
  'How long each active boxing round lasts.': 'Cuánto dura cada round activo.',
  'How many seconds before the round ends.':
      'Cuántos segundos antes de que termine el round.',
  'Invalid trainer action.': 'Acción de entrenador no válida.',
  'JPEG, PNG or WebP • Maximum 10 MB': 'JPEG, PNG o WebP • Máximo 10 MB',
  'Keep event': 'Conservar evento',
  'Keep registration': 'Conservar inscripción',
  'Keep relationship': 'Conservar relación',
  'Keep request': 'Conservar solicitud',
  'Kilograms': 'Kilogramos',
  'Knockout (KO)': 'Nocaut (KO)',
  'Location & gym': 'Ubicación y gimnasio',
  'Location summary': 'Resumen de ubicación',
  'MXN - Peso mexicano': 'MXN - Peso mexicano',
  'Manage matches, trainers and event registrations.':
      'Gestiona combates, entrenadores e inscripciones.',
  'Match request ID is required.': 'Se requiere el ID de la solicitud.',
  'Match request cancelled.': 'Solicitud de combate cancelada.',
  'Match request sent successfully.': 'Solicitud de combate enviada.',
  'Message cannot exceed 500 characters.':
      'El mensaje no puede superar 500 caracteres.',
  'Mexico': 'México',
  'Mexico City': 'Ciudad de México',
  'Minutes': 'Minutos',
  'Most relevant': 'Más relevantes',
  'NOW BOXING': 'PELEANDO AHORA',
  'New match proposals will appear here.':
      'Aquí aparecerán nuevas propuestas de combate.',
  'No boxing record proof was uploaded.': 'No se subió comprobante de récord.',
  'No confirmed fights': 'No hay peleas confirmadas',
  'No fighters found': 'No se encontraron peleadores',
  'No match is loaded in this ring.': 'No hay combate cargado en este ring.',
  'No match requests': 'No hay solicitudes de combate',
  'No proposal information': 'Sin información de la propuesta',
  'No published changes have been recorded yet.':
      'Aún no hay cambios publicados.',
  'No weight classes added yet.': 'Aún no hay categorías de peso.',
  'Number of rounds must be between 1 and 20.':
      'El número de rounds debe estar entre 1 y 20.',
  'Official achievements issued after BRIMX events will appear here automatically.':
      'Los logros oficiales de eventos BRIMX aparecerán aquí automáticamente.',
  'Only JPG, JPEG, PNG and PDF files are supported.':
      'Solo se admiten archivos JPG, JPEG, PNG y PDF.',
  'Only complete the event after all active matches and results have been handled.':
      'Finaliza el evento solo después de gestionar todos los combates y resultados.',
  'Opening your BRIMX conversation…': 'Abriendo tu conversación de BRIMX…',
  'Optional result notes': 'Notas del resultado (opcional)',
  'Optional. Upload supporting proof of your boxing record.':
      'Opcional. Sube un comprobante de tu récord.',
  'Organizer approval required': 'Requiere aprobación del organizador',
  'Organizer-created matches involving your boxers will appear here.':
      'Aquí aparecerán los combates creados por organizadores con tus boxeadores.',
  'Other': 'Otro',
  'Other boxers': 'Otros boxeadores',
  'PDF, JPG, JPEG or PNG': 'PDF, JPG, JPEG o PNG',
  'Paid sparring disabled': 'Sparring pagado desactivado',
  'Paid sparring is disabled': 'El sparring pagado está desactivado',
  'Phone': 'Teléfono',
  'Please select a JPEG, PNG, or WebP image.':
      'Selecciona una imagen JPEG, PNG o WebP.',
  'Please upload your profile photo.': 'Sube tu foto de perfil.',
  'Please wait for the event update to finish.':
      'Espera a que termine la actualización del evento.',
  'Posting as': 'Publicando como',
  'Pounds': 'Libras',
  'Pre-event weigh-in window': 'Horario de pesaje previo',
  'Previous': 'Anterior',
  'Previous requests': 'Solicitudes anteriores',
  'Professional record': 'Récord profesional',
  'Profile photo must be an image.': 'La foto de perfil debe ser una imagen.',
  'Profile photo uploaded.': 'Foto de perfil subida.',
  'Promotion': 'Promoción',
  'Proposal revised and sent back to the opponent.':
      'Propuesta revisada y enviada al rival.',
  'Proposed event': 'Evento propuesto',
  'Proposed rounds must be between 1 and 12.':
      'Los rounds propuestos deben estar entre 1 y 12.',
  'Publish': 'Publicar',
  'Publish event?': '¿Publicar evento?',
  'Publishing makes this event visible to eligible fighters and opens registration.':
      'Publicar hace visible el evento a peleadores elegibles y abre las inscripciones.',
  'Quick add': 'Agregar rápido',
  'Radius': 'Radio',
  'Ready to create': 'Listo para crear',
  'Record proof uploaded.': 'Comprobante de récord subido.',
  'Record this result?': '¿Registrar este resultado?',
  'Recovery time between rounds.': 'Tiempo de descanso entre rounds.',
  'Referee stopped contest': 'El árbitro detuvo el combate',
  'Regions': 'Regiones',
  'Registered': 'Inscrito',
  'Registered fighters will appear here once they apply for this event.':
      'Los peleadores inscritos aparecerán aquí cuando se registren.',
  'Registration payments': 'Pagos de inscripción',
  'Registration requirements': 'Requisitos de inscripción',
  'Reject registration?': '¿Rechazar inscripción?',
  'Reject suggestion?': '¿Rechazar sugerencia?',
  'Relationship ID is required.': 'Se requiere el ID de la relación.',
  'Remove match?': '¿Quitar combate?',
  'Request': 'Solicitar',
  'Request ID': 'ID de solicitud',
  'Request information': 'Información de la solicitud',
  'Request message': 'Mensaje de la solicitud',
  'Request this trainer?': '¿Solicitar a este entrenador?',
  'Rest duration must be between 0 and 3600 seconds.':
      'El descanso debe estar entre 0 y 3600 segundos.',
  'Rest sec.': 'Descanso (s)',
  'Review before requesting': 'Revisa antes de solicitar',
  'Review each registration before accepting the fighter.':
      'Revisa cada inscripción antes de aceptar al peleador.',
  'Review every match involving your connected boxers.':
      'Revisa cada combate de tus boxeadores conectados.',
  'Review matches created by an event organizer for your boxers.':
      'Revisa los combates creados por organizadores para tus boxeadores.',
  'Review matches proposed directly between boxers.':
      'Revisa los combates propuestos directamente entre boxeadores.',
  'Review proposed matches involving your connected boxers.':
      'Revisa los combates propuestos de tus boxeadores conectados.',
  'Review registration documents': 'Revisar documentos de inscripción',
  'Review the price, rounds and session details before requesting sparring.':
      'Revisa el precio, los rounds y los detalles antes de solicitar sparring.',
  'Revise proposal': 'Revisar propuesta',
  'Round and time': 'Round y tiempo',
  'Round duration must be between 1 and 3600 seconds.':
      'La duración del round debe estar entre 1 y 3600 segundos.',
  'Round duration must be between 1 and 5 minutes.':
      'La duración del round debe estar entre 1 y 5 minutos.',
  'Round sec.': 'Round (s)',
  'Rounds and timing': 'Rounds y tiempos',
  'Rules and safety': 'Reglas y seguridad',
  'SECURE ACCESS': 'ACCESO SEGURO',
  'SECURE PASSWORDLESS ACCESS': 'ACCESO SEGURO SIN CONTRASEÑA',
  'Safety notes': 'Notas de seguridad',
  'Saturday Sparring Club': 'Club de Sparring Sabatino',
  'Save schedule': 'Guardar horario',
  'Seconds': 'Segundos',
  'Select an event date today or later first.':
      'Primero elige una fecha de hoy o posterior.',
  'Select rest duration': 'Elige el descanso',
  'Select result method': 'Elige el método del resultado',
  'Select the event date first.': 'Primero elige la fecha del evento.',
  'Select the format that best describes this event.':
      'Elige el formato que mejor describe el evento.',
  'Select the sound used when rounds start and finish.':
      'Elige el sonido al iniciar y terminar los rounds.',
  'Select the winning fighter.': 'Elige al ganador.',
  'Send a coaching request to ': 'Enviar solicitud de entrenamiento a ',
  'Set how many boxing rings will operate during the event.':
      'Indica cuántos rings funcionarán en el evento.',
  'Set the event schedule': 'Define el horario del evento',
  'Set up your organization': 'Configura tu organización',
  'Set your fee and the number of rounds included.':
      'Define tu tarifa y los rounds incluidos.',
  'Set your price and rounds for accepted sparring sessions.':
      'Define tu precio y rounds para sesiones de sparring aceptadas.',
  'Settings saved': 'Configuración guardada',
  'Short referee-style whistle': 'Silbato corto estilo árbitro',
  'Show the event to fighters in the event city.':
      'Muestra el evento a peleadores en la ciudad del evento.',
  'Show the event within a selected distance.':
      'Muestra el evento dentro de una distancia elegida.',
  'Sparring offer': 'Oferta de sparring',
  'Sparring requests are the next step to connect. ':
      'Las solicitudes de sparring son el siguiente paso para conectar. ',
  'Sparring services': 'Servicios de sparring',
  'Start': 'Iniciar',
  'Start event?': '¿Iniciar evento?',
  'Start with your photo and boxing identity.':
      'Empieza con tu foto e identidad de boxeo.',
  'State is required.': 'El estado es obligatorio.',
  'Status': 'Estado',
  'Street, building number and area': 'Calle, número y colonia',
  'Submit changes': 'Enviar cambios',
  'Submit revision': 'Enviar revisión',
  'Suggested': 'Sugerido',
  'Suggestions': 'Sugerencias',
  'Technical knockout (TKO)': 'Nocaut técnico (TKO)',
  'Tell BRIMX about your fighting profile.':
      'Cuéntale a BRIMX sobre tu perfil de pelea.',
  'Tell both teams where to meet.': 'Indica a ambos equipos dónde reunirse.',
  'Tell boxers about your experience, coaching style and achievements':
      'Cuéntales a los boxeadores tu experiencia, estilo y logros',
  'Tell fighters and trainers about your organization':
      'Cuéntales a peleadores y entrenadores sobre tu organización',
  'Tell us about the event': 'Cuéntanos sobre el evento',
  'The 3D award could not be displayed.': 'No se pudo mostrar el premio en 3D.',
  'The code could not be resent. Please try again.':
      'No se pudo reenviar el código. Inténtalo de nuevo.',
  'The code could not be verified. Please try again.':
      'No se pudo verificar el código. Inténtalo de nuevo.',
  'The default number of rounds for each match.':
      'Número de rounds predeterminado por combate.',
  'The event action succeeded, but the updated details ':
      'La acción se realizó, pero los detalles actualizados ',
  'The event must have at least one ring.':
      'El evento debe tener al menos un ring.',
  'The event will become live and the virtual bell can be used for assigned rings.':
      'El evento estará en vivo y se podrá usar la campana virtual en los rings asignados.',
  'The file could not be uploaded.': 'No se pudo subir el archivo.',
  'The match request could not be cancelled.':
      'No se pudo cancelar la solicitud de combate.',
  'The match request could not be sent.':
      'No se pudo enviar la solicitud de combate.',
  'The match request could not be updated.':
      'No se pudo actualizar la solicitud de combate.',
  'The match will be sent to any required trainers for approval.':
      'El combate se enviará a los entrenadores requeridos para su aprobación.',
  'The organizer profile could not be loaded.':
      'No se pudo cargar el perfil de organizador.',
  'The proposal could not be revised.': 'No se pudo revisar la propuesta.',
  'The record image could not be loaded.':
      'No se pudo cargar la imagen del récord.',
  'The request could not be updated.': 'No se pudo actualizar la solicitud.',
  'The result was recorded, but the updated match could not be loaded. Refresh the fight card.':
      'El resultado se registró, pero no se pudo cargar el combate. Actualiza la cartelera.',
  'The selected award photo could not be found.':
      'No se encontró la foto del premio.',
  'The selected file could not be found.':
      'No se encontró el archivo seleccionado.',
  'The server returned an invalid achievement response.':
      'El servidor devolvió una respuesta de logro no válida.',
  'The server returned an invalid award photo upload response.':
      'El servidor devolvió una respuesta de carga no válida.',
  'The server returned an invalid response.':
      'El servidor devolvió una respuesta no válida.',
  'The sign-in session is missing. Please request a new code.':
      'Falta la sesión de acceso. Solicita un nuevo código.',
  'The timer will stop and the match will wait for its result.':
      'El cronómetro se detendrá y el combate esperará su resultado.',
  'The trainer request could not be sent.':
      'No se pudo enviar la solicitud al entrenador.',
  'The virtual bell displays and sounds a warning.':
      'La campana virtual muestra y suena un aviso.',
  'There are no events in this category.': 'No hay eventos en esta categoría.',
  'There are no matches in this category.':
      'No hay combates en esta categoría.',
  'There are no registrations in this category.':
      'No hay inscripciones en esta categoría.',
  'These details help BRIMX calculate stronger opponent recommendations.':
      'Estos datos ayudan a BRIMX a recomendar mejores rivales.',
  'These names will appear on the fight card and virtual bell.':
      'Estos nombres aparecerán en la cartelera y la campana virtual.',
  'This account role is not supported.': 'Este rol de cuenta no es compatible.',
  'This creates an official, verified record linked to this event, fight, fighter and issuing account.':
      'Esto crea un registro oficial verificado vinculado a este evento, pelea, peleador y cuenta emisora.',
  'This event does not have a configured ring.':
      'Este evento no tiene un ring configurado.',
  'This event has started. Weigh-in records are now read-only.':
      'El evento ya comenzó. Los pesajes son solo de lectura.',
  'This pending request will be cancelled. You can choose another trainer afterward.':
      'Se cancelará esta solicitud pendiente. Después puedes elegir otro entrenador.',
  'This will cancel the event for organizers, trainers and fighters.':
      'Esto cancelará el evento para organizadores, entrenadores y peleadores.',
  'This will stop the current proposal and it cannot continue through trainer approval.':
      'Esto detendrá la propuesta actual y no podrá continuar con la aprobación del entrenador.',
  'Timer settings apply to': 'La configuración del cronómetro aplica a',
  'Total': 'Total',
  'Tournament': 'Torneo',
  'Traditional boxing ring sound': 'Sonido tradicional de ring',
  'Trainer full name is required.':
      'El nombre completo del entrenador es obligatorio.',
  'Trainer name': 'Nombre del entrenador',
  'Trainer relationship disconnected.': 'Relación con el entrenador terminada.',
  'Trainer request cancelled.': 'Solicitud al entrenador cancelada.',
  'Trainer request sent successfully.': 'Solicitud al entrenador enviada.',
  'Trainer review': 'Revisión del entrenador',
  'Trainer user ID is required.': 'Se requiere el ID del entrenador.',
  'UP NEXT': 'SIGUE',
  'Updating event...': 'Actualizando evento...',
  'Use 0 when no payment is required.': 'Usa 0 si no se requiere pago.',
  'Use these settings for every match.':
      'Usar esta configuración en todos los combates.',
  'Venue name': 'Nombre de la sede',
  'View profile': 'Ver perfil',
  'Virtual Bell': 'Campana virtual',
  'Visibility': 'Visibilidad',
  'Warnings': 'Avisos',
  'Weight gap': 'Diferencia de peso',
  'Whistle': 'Silbato',
  'Win': 'Victoria',
  'Withdraw': 'Retirarse',
  'Withdraw registration?': '¿Retirar inscripción?',
  'Withdrawn': 'Retirado',
  'Unlinked': 'Desvinculado',
  'Years of experience cannot be negative.':
      'Los años de experiencia no pueden ser negativos.',
  'You already have a pending trainer request.':
      'Ya tienes una solicitud pendiente con un entrenador.',
  'You already matched with this boxer.':
      'Ya tienes un combate con este boxeador.',
  'You are already connected to a trainer.':
      'Ya estás conectado con un entrenador.',
  'You can enable paid sparring later from your profile settings.':
      'Puedes activar el sparring pagado después en tu configuración.',
  'You can watch this live ring, but only the organizer can control the bell.':
      'Puedes ver este ring en vivo, pero solo el organizador controla la campana.',
  'You confirm that you have reviewed the opponent and proposed match terms.':
      'Confirmas que revisaste al rival y los términos propuestos.',
  'You have already been placed in a match. Contact the organizer to withdraw.':
      'Ya fuiste asignado a un combate. Contacta al organizador para retirarte.',
  'You have withdrawn from the event.': 'Te retiraste del evento.',
  'You will no longer be considered for matches at this event.':
      'Ya no serás considerado para combates en este evento.',
  'You will no longer receive new paid sparring requests.':
      'Ya no recibirás nuevas solicitudes de sparring pagado.',
  'Your boxer profile could not be created.':
      'No se pudo crear tu perfil de boxeador.',
  'Your boxer profile could not be refreshed.':
      'No se pudo actualizar tu perfil de boxeador.',
  'Your feed is ready': 'Tu inicio está listo',
  'Your full name': 'Tu nombre completo',
  'Your organizer has placed you in a match.':
      'Tu organizador te asignó a un combate.',
  'Your paid sparring offer has been updated.':
      'Tu oferta de sparring pagado se actualizó.',
  'Your profile will not display a paid sparring offer until you enable it again.':
      'Tu perfil no mostrará la oferta de sparring pagado hasta que la actives de nuevo.',
  'Your sent and received requests will appear here.':
      'Aquí aparecerán tus solicitudes enviadas y recibidas.',
  'Your session has expired.': 'Tu sesión expiró.',
  'Your sparring settings could not be updated. Please try again.':
      'No se pudo actualizar tu configuración de sparring. Inténtalo de nuevo.',
  'e.g., Benin City': 'ej., Tijuana',
  'e.g., Edo': 'ej., Baja California',
  'fighters': 'peleadores',
  'kilometres': 'kilómetros',
  'seconds left': 'segundos restantes',
  'Nothing from people you follow yet': 'Aún no hay nada de quienes sigues',
  'No events right now': 'No hay eventos por ahora',
  'Follow boxers, trainers and promoters to see their posts here.':
      'Sigue a boxeadores, entrenadores y promotores para ver sus publicaciones aquí.',
  'New events will show here as soon as they are published.':
      'Los nuevos eventos aparecerán aquí en cuanto se publiquen.',
  'EVENT': 'EVENTO',
  // UAT V2: strings that were still showing in English.
  'A qualified coach or organiser should review eligibility before any bout.':
      'Un entrenador u organizador calificado debe revisar la elegibilidad antes de cualquier combate.',
  'A record document URL is required': 'Se requiere el documento del récord',
  'A trainer requested proposal changes':
      'Un entrenador pidió cambios en la propuesta',
  'A verification code has been sent.': 'Se envió un código de verificación.',
  'Achievement': 'Logro',
  'Active boxer profiles will appear here.':
      'Aquí aparecerán los perfiles de boxeadores activos.',
  'Active trainers will appear here.':
      'Aquí aparecerán los entrenadores activos.',
  'Add a name for every event ring.':
      'Agrega un nombre para cada ring del evento.',
  'Add at least one weight class.': 'Agrega al menos una categoría de peso.',
  'After you select a trainer, your request and relationship status will appear here.':
      'Cuando elijas un entrenador, aquí aparecerá el estado de tu solicitud y de la relación.',
  'An explanation is required': 'Se requiere una explicación',
  'An explanation is required.': 'Se requiere una explicación.',
  'Angry': 'Me enoja',
  'Association': 'Asociación',
  'Authentication successful.': 'Autenticación correcta.',
  'Available for paid requests': 'Disponible para solicitudes pagadas',
  'Awaiting the opponent’s response': 'Esperando la respuesta del rival',
  'Awaiting trainer approval': 'Esperando la aprobación del entrenador',
  'Awaiting your response': 'Esperando tu respuesta',
  'Bantamweight': 'Gallo',
  'Bell sounded.': 'Campana sonada.',
  'Bio cannot exceed 1000 characters':
      'La biografía no puede superar los 1000 caracteres',
  'Both boxer profiles use the same age division.':
      'Ambos perfiles usan la misma división de edad.',
  'Bout ID': 'ID del combate',
  'Boxer added successfully.': 'Boxeador agregado correctamente.',
  'Boxer profile not found': 'No se encontró el perfil de boxeador',
  'Boxer requests': 'Solicitudes de boxeadores',
  'Boxing': 'Boxeo',
  'Boxing event': 'Evento de boxeo',
  'BRIMX Verified': 'Verificado por BRIMX',
  'BRIMX Verified achievements issued after official events will appear here automatically.':
      'Los logros verificados por BRIMX emitidos después de eventos oficiales aparecerán aquí automáticamente.',
  'BRIMX is temporarily unavailable. Please try again.':
      'BRIMX no está disponible por el momento. Inténtalo de nuevo.',
  'BRIMX member': 'Miembro de BRIMX',
  'Care': 'Me importa',
  'Change': 'Cambiar',
  'Change your filters to discover more boxing events.':
      'Cambia tus filtros para descubrir más eventos de boxeo.',
  'Changes sent to the challenger.': 'Cambios enviados al retador.',
  'Check the information you entered and try again.':
      'Revisa la información que ingresaste e inténtalo de nuevo.',
  'Choose another status to see your registrations.':
      'Elige otro estado para ver tus inscripciones.',
  'Close reactions': 'Cerrar reacciones',
  'Coaches should confirm that both boxers have suitable experience.':
      'Los entrenadores deben confirmar que ambos boxeadores tengan experiencia adecuada.',
  'Comments could not be loaded.': 'No se pudieron cargar los comentarios.',
  'Complete a fight and record its official result before issuing an achievement.':
      'Completa un combate y registra su resultado oficial antes de emitir un logro.',
  'Complete guardian information and consent':
      'Completa la información y el consentimiento del tutor',
  'Complete the event name and event type.':
      'Completa el nombre y el tipo de evento.',
  'Complete the event venue and location.':
      'Completa la sede y la ubicación del evento.',
  'Confirm this match ended as a no contest.':
      'Confirma que este combate terminó sin decisión.',
  'Confirm this match ended in a draw.':
      'Confirma que este combate terminó en empate.',
  'Confirmed trainer': 'Entrenador confirmado',
  'Could not create your organizer profile. Please try again.':
      'No se pudo crear tu perfil de organizador. Inténtalo de nuevo.',
  'Could not load event registrations.':
      'No se pudieron cargar las inscripciones del evento.',
  'Could not load events.': 'No se pudieron cargar los eventos.',
  'Could not load the fight card.': 'No se pudo cargar la cartelera.',
  'Could not load the virtual bell.': 'No se pudo cargar la campana virtual.',
  'Could not load your event registrations.':
      'No se pudieron cargar tus inscripciones.',
  'Could not load your events.': 'No se pudieron cargar tus eventos.',
  'Could not load your pending approvals.':
      'No se pudieron cargar tus aprobaciones pendientes.',
  'Could not record the match result.':
      'No se pudo registrar el resultado del combate.',
  'Cruiserweight': 'Crucero',
  'Date & time': 'Fecha y hora',
  'Date not set': 'Fecha sin definir',
  'Declined': 'Rechazada',
  'Different age divisions': 'Divisiones de edad diferentes',
  'Disabled': 'Desactivado',
  'Division': 'División',
  'Document could not be removed.': 'No se pudo eliminar el documento.',
  'Enter a realistic number of years.': 'Ingresa un número de años realista.',
  'Enter a valid minimum age.': 'Ingresa una edad mínima válida.',
  'Enter a valid number': 'Ingresa un número válido',
  'Enter a valid number.': 'Ingresa un número válido.',
  'Enter a valid phone number': 'Ingresa un número de teléfono válido',
  'Enter a valid phone number.': 'Ingresa un número de teléfono válido.',
  'Enter a valid positive weight': 'Ingresa un peso válido mayor que cero',
  'Enter a valid price': 'Ingresa un precio válido',
  'Enter a valid price of 0 or more.': 'Ingresa un precio válido de 0 o más.',
  'Enter rounds': 'Ingresa los rounds',
  'Enter the issuing organization.': 'Ingresa la organización emisora.',
  'Enter the official title.': 'Ingresa el título oficial.',
  'Event': 'Evento',
  'Event ID': 'ID del evento',
  'Event cancelled.': 'Evento cancelado.',
  'Event company': 'Empresa de eventos',
  'Event completed successfully.': 'Evento completado correctamente.',
  'Event published successfully.': 'Evento publicado correctamente.',
  'Event registration': 'Inscripción al evento',
  'Event registration closed.': 'Inscripción al evento cerrada.',
  'Event started successfully.': 'Evento iniciado correctamente.',
  'Event-day rules': 'Reglas del día del evento',
  'Events you register for will appear here.':
      'Aquí aparecerán los eventos en los que te inscribas.',
  'Experience cannot be negative.': 'La experiencia no puede ser negativa.',
  'Explain the changes you need': 'Explica los cambios que necesitas',
  'Explain why this match is not suitable for your boxer.':
      'Explica por qué este combate no es adecuado para tu boxeador.',
  'Extra time added.': 'Tiempo extra agregado.',
  'Featherweight': 'Pluma',
  'Federation': 'Federación',
  'Fight order updated.': 'Orden de combates actualizado.',
  'Fighter': 'Peleador',
  'Flyweight': 'Mosca',
  'Free event': 'Evento gratuito',
  'Gallery unavailable': 'Galería no disponible',
  'Generate suggestions': 'Generar sugerencias',
  'Haha': 'Me divierte',
  'Heavyweight': 'Pesado',
  'Invalid price': 'Precio no válido',
  'Issue a BRIMX Verified achievement from a completed official fight.':
      'Emite un logro verificado por BRIMX a partir de un combate oficial completado.',
  'Issue official records': 'Emitir récords oficiales',
  'Issuing…': 'Emitiendo…',
  'Junior': 'Junior',
  'Just now': 'Justo ahora',
  'Level not set': 'Nivel sin definir',
  'Light Heavyweight': 'Semipesado',
  'Lightweight': 'Ligero',
  'Like': 'Me gusta',
  'Location not set': 'Ubicación sin definir',
  'Love': 'Me encanta',
  'Manage your trainer request and confirmed coaching relationship.':
      'Administra tu solicitud de entrenador y tu relación de entrenamiento confirmada.',
  'Match accepted and confirmed.': 'Combate aceptado y confirmado.',
  'Match approvals could not be loaded.':
      'No se pudieron cargar las aprobaciones de combates.',
  'Match approved successfully.': 'Combate aprobado correctamente.',
  'Match approved.': 'Combate aprobado.',
  'Match declined.': 'Combate rechazado.',
  'Match ended.': 'Combate terminado.',
  'Match removed from the fight card.': 'Combate eliminado de la cartelera.',
  'Match request accepted.': 'Solicitud de combate aceptada.',
  'Match request cancelled': 'Solicitud de combate cancelada',
  'Match request declined': 'Solicitud de combate rechazada',
  'Match request declined.': 'Solicitud de combate rechazada.',
  'Match requests could not be loaded.':
      'No se pudieron cargar las solicitudes de combate.',
  'Match scheduled successfully.': 'Combate programado correctamente.',
  'Match sent to trainers for approval.':
      'Combate enviado a los entrenadores para su aprobación.',
  'Match started.': 'Combate iniciado.',
  'Match suggestion rejected.': 'Sugerencia de combate rechazada.',
  'Matched': 'Conectados',
  'Maximum age must be greater than the minimum age.':
      'La edad máxima debe ser mayor que la mínima.',
  'Member': 'Miembro',
  'Middleweight': 'Mediano',
  'Mute': 'Silenciar',
  'My trainer': 'Mi entrenador',
  'Next match loaded.': 'Siguiente combate cargado.',
  'Next round started.': 'Siguiente round iniciado.',
  'No boxer requests': 'No hay solicitudes de boxeadores',
  'No comments yet. Be the first to comment.':
      'Aún no hay comentarios. Sé el primero en comentar.',
  'No compatible new matches were found.':
      'No se encontraron combates compatibles nuevos.',
  'No custom regions added.': 'No se agregaron regiones personalizadas.',
  'No description provided': 'Sin descripción',
  'No nearby cities added.': 'No se agregaron ciudades cercanas.',
  'No next match is currently assigned.':
      'No hay un siguiente combate asignado.',
  'No record proof uploaded': 'No se ha subido comprobante del récord',
  'No rest': 'Sin descanso',
  'No trainer relationship yet': 'Aún no tienes entrenador',
  'None added': 'Ninguno agregado',
  'Not accepting paid requests': 'No acepta solicitudes pagadas',
  'Not available': 'No disponible',
  'Opponent and trainers approved this match':
      'El rival y los entrenadores aprobaron este combate',
  'Opponents could not be loaded.': 'No se pudieron cargar los rivales.',
  'Organizer profile not found': 'No se encontró el perfil de organizador',
  'Orthodox': 'Ortodoxa',
  'Passed': 'Aprobado',
  'Pending opponent': 'Esperando al rival',
  'Pending request': 'Solicitud pendiente',
  'Point the camera at the QR code shown on the venue display.':
      'Apunta la cámara al código QR que aparece en la pantalla de la sede.',
  'Pre-event rules': 'Reglas previas al evento',
  'Pro': 'Pro',
  'Promoter': 'Promotor',
  'Published boxing events will appear here.':
      'Aquí aparecerán los eventos de boxeo publicados.',
  'Recording result...': 'Registrando resultado...',
  'Recreational': 'Recreativo',
  'Registration documents': 'Documentos de inscripción',
  'Registration submitted for organizer approval.':
      'Inscripción enviada para aprobación del organizador.',
  'Reject document': 'Rechazar documento',
  'Reject guardian ID': 'Rechazar identificación del tutor',
  'Replace guardian ID': 'Reemplazar identificación del tutor',
  'Request a clearer document': 'Solicitar un documento más claro',
  'Request resubmission': 'Solicitar reenvío',
  'Requests from boxers who want you in their corner will appear here.':
      'Aquí aparecerán las solicitudes de boxeadores que te quieren en su esquina.',
  'Rest period skipped.': 'Descanso omitido.',
  'Retake': 'Repetir',
  'Review boxers who want you in their corner.':
      'Revisa a los boxeadores que te quieren en su esquina.',
  'Ring 1': 'Ring 1',
  'Ring not set': 'Ring sin definir',
  'Round ended.': 'Round terminado.',
  'Sad': 'Me entristece',
  'Save correction': 'Guardar corrección',
  'Select an age group': 'Selecciona un grupo de edad',
  'Select at least one age group.': 'Selecciona al menos un grupo de edad.',
  'Select the event date and start time.':
      'Selecciona la fecha y la hora de inicio del evento.',
  'Senior (18+)': 'Mayor (18+)',
  'Share with BRIMX': 'Compartir en BRIMX',
  'Sharing…': 'Compartiendo…',
  'Something went wrong.': 'Algo salió mal.',
  'Southpaw': 'Zurda',
  'Sparring settings could not be loaded.':
      'No se pudo cargar la configuración de sparring.',
  'Stance not set': 'Guardia sin definir',
  'Super Lightweight': 'Superligero',
  'Super Middleweight': 'Supermediano',
  'Switch': 'Cambiante',
  'The item could not be deleted.': 'No se pudo eliminar el elemento.',
  'The live ring is unavailable.': 'El ring en vivo no está disponible.',
  'The match was declined by a trainer': 'Un entrenador rechazó el combate',
  'The request could not be completed.': 'No se pudo completar la solicitud.',
  'The requested BRIMX service was not found.':
      'No se encontró el servicio de BRIMX solicitado.',
  'This event has been cancelled.': 'Este evento fue cancelado.',
  'This event has been completed.': 'Este evento ha concluido.',
  'This field is required': 'Este campo es obligatorio',
  'This is not a valid BRIMX display QR code.':
      'Este no es un código QR válido de pantalla de BRIMX.',
  'This older request does not contain complete match terms.':
      'Esta solicitud anterior no contiene los términos completos del combate.',
  'This registration is no longer active.':
      'Esta inscripción ya no está activa.',
  'Time not set': 'Hora sin definir',
  'Timer paused.': 'Temporizador en pausa.',
  'Timer reset.': 'Temporizador reiniciado.',
  'Timer resumed.': 'Temporizador reanudado.',
  'Trainer profile not found': 'No se encontró el perfil de entrenador',
  'Trainer relationships could not be loaded.':
      'No se pudieron cargar las relaciones con entrenadores.',
  'Trainer request declined.': 'Solicitud de entrenador rechazada.',
  'Trainers could not be loaded.': 'No se pudieron cargar los entrenadores.',
  'Training': 'Entrenamiento',
  'Turn sound on': 'Activar sonido',
  'Type': 'Tipo',
  'Untitled event': 'Evento sin título',
  'Unverified': 'No verificado',
  'Upload completed form': 'Subir formulario completado',
  'Upload guardian ID': 'Subir identificación del tutor',
  'Use 3 letters': 'Usa 3 letras',
  'Verified': 'Verificado',
  'View direct approvals': 'Ver aprobaciones directas',
  'View event approvals': 'Ver aprobaciones de eventos',
  'Waiting for the organizer to review your registration.':
      'Esperando a que el organizador revise tu inscripción.',
  'Weigh-in corrected.': 'Pesaje corregido.',
  'Weigh-in recorded.': 'Pesaje registrado.',
  'Weight and weight-class rules should be confirmed before sparring or competition.':
      'Las reglas de peso y categoría deben confirmarse antes del sparring o la competencia.',
  'Weight issue': 'Problema de peso',
  'Welterweight': 'Wélter',
  'Wow': 'Me asombra',
  'Years of experience is required.':
      'Los años de experiencia son obligatorios.',
  'You are eligible to be placed in a match.':
      'Eres elegible para ser asignado a un combate.',
  'You are registered for this event.': 'Estás inscrito en este evento.',
  'You have been placed in a match.': 'Fuiste asignado a un combate.',
  'Your gallery is waiting': 'Tu galería te espera',
  'Your price and rounds will be shown before another user submits a sparring request.':
      'Tu precio y tus rounds se mostrarán antes de que otro usuario envíe una solicitud de sparring.',
  'Your requested changes were submitted.':
      'Se enviaron los cambios que solicitaste.',
  'Your session is invalid or has expired.':
      'Tu sesión no es válida o ha expirado.',
  'Your trainer profile could not be created. Please try again.':
      'No se pudo crear tu perfil de entrenador. Inténtalo de nuevo.',
  'Youth': 'Juvenil',
  'Gallery': 'Galería',
  'Trophies': 'Trofeos',
  'full name': 'nombre completo',
  'date of birth': 'fecha de nacimiento',
  'Belt': 'Cinturón',
  // Backend messages shown while editing boxer details and belts.
  'Belts must be a list.': 'Los cinturones deben ser una lista.',
  'Bio is too long.': 'La biografía es demasiado larga.',
  'Choose KG or LB for your weight.': 'Elige KG o LB para tu peso.',
  'Choose a weight class from the list.':
      'Elige una categoría de peso de la lista.',
  'Choose orthodox, southpaw or switch.': 'Elige ortodoxa, zurda o cambiante.',
  'Create your boxer profile first.': 'Primero crea tu perfil de boxeador.',
  'Currency must be MXN or USD.': 'La moneda debe ser MXN o USD.',
  'Each belt can only be added once.':
      'Cada cinturón solo se puede agregar una vez.',
  'Enter a valid height, or leave it empty.':
      'Ingresa una estatura válida o déjala vacía.',
  'Enter a valid price with up to 2 decimals.':
      'Ingresa un precio válido con hasta 2 decimales.',
  'Enter the year as four digits, for example 2024.':
      'Ingresa el año con cuatro dígitos, por ejemplo 2024.',
  'Enter your weight as a number, for example 85.':
      'Ingresa tu peso como número, por ejemplo 85.',
  'Sparring price must be greater than zero.':
      'El precio del sparring debe ser mayor que cero.',
  'Upload a photo of the belt.': 'Sube una foto del cinturón.',
  'Weight must be greater than zero.': 'El peso debe ser mayor que cero.',
  'You can add up to 30 belts.': 'Puedes agregar hasta 30 cinturones.',
  'gym is too long.': 'El gimnasio es demasiado largo.',
  'trainer is too long.': 'El entrenador es demasiado largo.',
  'city is too long.': 'La ciudad es demasiado larga.',
  'state is too long.': 'El estado es demasiado largo.',
  'country is too long.': 'El país es demasiado largo.',
  'Profile not found.': 'Perfil no encontrado.',
};
