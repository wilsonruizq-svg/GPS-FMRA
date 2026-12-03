/// Cadenas de UI en español (Fase 1 — sin gen_l10n todavía).
abstract final class AppStrings {
  static const appName = 'GPS-FMRA';
  static const tagline = 'Protección familiar y localización';

  static const splashLoading = 'Cargando…';
  static const cancel = 'Cancelar';
  static const close = 'Cerrar';
  static const retry = 'Reintentar';

  static const biometricTitle = 'Desbloqueo con huella';
  static const biometricBody =
      'Usa la huella o el desbloqueo del teléfono. '
      'No pedimos la clave mientras tu sesión siga activa.';
  static const biometricReason =
      'Confirma tu identidad para abrir GPS-FMRA';
  static const biometricRetry = 'Usar huella';
  static const biometricFailed =
      'No se pudo verificar. Intenta de nuevo o usa la contraseña.';
  static const biometricUsePassword = 'Usar contraseña';

  static const loginTitle = 'Iniciar sesión';
  static const loginSubtitle =
      'Entra con tu cuenta para ver el mapa familiar.';
  static const emailLabel = 'Correo electrónico';
  static const passwordLabel = 'Contraseña';
  static const passwordShow = 'Mostrar contraseña';
  static const passwordHide = 'Ocultar contraseña';
  static const displayNameLabel = 'Nombre para mostrar';
  static const loginButton = 'Entrar';
  static const loginGoogleButton = 'Continuar con Google';
  static const loginGoogleDivider = 'o';
  static const loginGoogleLaunchError =
      'No se pudo abrir el inicio de sesión con Google.';
  static const loginGoogleCancelled =
      'Inicio con Google cancelado. Intenta de nuevo.';
  static const registerButton = 'Crear cuenta';
  static const registerHint = '¿No tienes cuenta? Regístrate';
  static const loginHint = '¿Ya tienes cuenta? Inicia sesión';
  static const loginForgotHint = 'Olvidé mi contraseña';
  static const loginForgotBack = 'Volver al inicio de sesión';
  static const loginForgotTitle = 'Recuperar contraseña';
  static const loginForgotSubtitle =
      'Escribe el correo electrónico de tu cuenta. '
      'Te enviaremos un enlace por correo; ábrelo en este teléfono '
      'para elegir una clave nueva.';
  static const loginForgotEmailHelper =
      'Usa el mismo correo con el que te registraste.';
  static const loginForgotSend = 'Enviar enlace al correo';
  static const loginForgotSent =
      'Revisa tu correo (bandeja de entrada y spam). '
      'Si existe una cuenta con ese correo, enviamos el enlace de recuperación. '
      'Ábrelo en este teléfono.';
  static const loginRegisterEmailNote =
      'Usa un correo electrónico válido; ahí llegará la recuperación de clave.';
  static const loginResetTitle = 'Nueva contraseña';
  static const loginResetSubtitle =
      'Enlace de recuperación válido. Elige una clave nueva (mínimo 6 caracteres).';
  static const loginResetSave = 'Guardar clave y entrar';
  static const loginShellNote =
      'Usa el correo y contraseña de tu cuenta GPS-FMRA.';
  static const loginValidationError =
      'Ingresa un correo válido y una contraseña de al menos 6 caracteres.';
  static const loginMissingConfig =
      'Falta configurar SUPABASE_URL / SUPABASE_ANON_KEY en el archivo .env.';
  static const loginJwtHint =
      'Clave publishable detectada. Si Auth responde 401/invalid API key: '
      'Supabase → Project Settings → API → anon public (JWT eyJ…). '
      'Un “Connection reset” NO se arregla cambiando la clave.';
  static const loginGenericError =
      'No se pudo autenticar. Revisa credenciales y conexión.';
  static const loginNetworkError =
      'No hay conexión con el servidor (red o firewall). '
      'Prueba Wi‑Fi/datos distintos, desactiva VPN/ahorro de datos o abre '
      'https://dgmzewsxbnwxjpnrtgyb.supabase.co/auth/v1/health en el navegador del teléfono.';
  static const loginConfirmEmail =
      'Cuenta creada. Revisa tu correo y confirma el enlace antes de iniciar sesión. '
      'Para pruebas sin correo: Dashboard → Authentication → Sign In / Providers → '
      'Email → desactiva “Confirm email” → Save.';
  static const loginEmailRateLimit =
      'Supabase limitó el envío de correos de confirmación (demasiados intentos). '
      'Espera unos minutos o, para pruebas: Dashboard → Authentication → '
      'Sign In / Providers → Email → desactiva “Confirm email” → Save '
      '(así el registro no manda email y entra al instante).';

  // GF-72 / GF-73 — licencia demo / bloqueo
  static const licenseAdminPhone = '+593 0989067887';
  static const licenseExpiredTitle = 'Demo vencida';
  static const licenseExpiredBody =
      'Tu período de prueba de 2 días terminó. '
      'Contacta al administrador para activar tu licencia: '
      '+593 0989067887.';
  static const licenseEmailTitle = 'Confirma tu correo';
  static const licenseEmailBody =
      'Debes validar tu correo electrónico antes de usar GPS-FMRA. '
      'Revisa tu bandeja (y spam) y abre el enlace de confirmación.';
  static const licenseUnavailableTitle = 'Licencia no disponible';
  static const licenseUnavailableBody =
      'No se pudo verificar la licencia. '
      'Si el problema continúa, contacta al administrador: '
      '+593 0989067887.';
  static const licenseSignOut = 'Cerrar sesión';

  static const mapTitle = 'Mapa';
  static const mapExpandTooltip = 'Ampliar mapa';
  static const mapCollapseTooltip = 'Mostrar integrantes';

  static const mapSavePlaceTooltip = 'Guardar lugar';
  static const mapPinActionSheetTitle = 'Ubicación';
  static const mapPinActionRecommendedHint = 'Recomendado';
  static const mapSavePlaceTitle = 'Guarda Ubicacion';
  static const mapSavePlaceNameLabel = 'Título';
  static const mapSavePlaceNameHint = 'Nombre del lugar';
  static const mapSavePlaceDescLabel = 'Detalle';
  static const mapSavePlaceDescHint = 'Notas u observaciones';
  static const mapSavePlacePhoto = 'Foto de referencia';
  static const mapSavePlacePhotoAdd = 'Agregar foto';
  static const mapSavePlacePhotoCamera = 'Cámara';
  static const mapSavePlacePhotoGallery = 'Galería';
  static const mapSavePlacePhotoClear = 'Quitar foto';
  static const mapSavePlaceOnlyMe = 'Solo yo';
  /// Mock GF-70: radio «grupo» (minúscula).
  static const mapSavePlaceShareGroup = 'grupo';
  static const mapSavePlaceGroupLabel = 'Grupo destino';
  static const mapSavePlaceGroupHint =
      'Elige en qué grupo se guarda este lugar';
  static const mapSavePlaceSave = 'Guardar';
  static const mapSavePlaceWhatsApp = 'WhatsApp';
  static const mapSavePlaceNeedGroup =
      'Elige un grupo para compartir el lugar.';
  static const mapSavePlaceSaved = 'Lugar guardado.';
  static const mapSavePlaceShared = 'Lugar compartido con el grupo.';
  static const mapSavePlaceWhatsAppOk = 'Abriendo compartir…';
  static const mapSavePlaceWhatsAppError =
      'No se pudo abrir la hoja de compartir.';
  static const groupsPlacesShare = 'Compartir lugar';
  static const groupsPlacesEdit = 'Editar ubicación';
  static const placeEditTitle = 'Editar ubicación';
  static const placeEditSaved = 'Ubicación actualizada.';
  static const placeEditCoordinates = 'Coordenadas';
  static const placeEditPhotoChange = 'Cambiar foto';
  static const groupsPlacesShareError =
      'No se pudo compartir el lugar.';
  static const mapSavePlaceError =
      'No se pudo guardar el lugar. Revisa la conexión.';
  static const mapSavePlaceApply =
      'Falta APPLY SQL: 20261102284300_named_places_photos.sql '
      '(named_places_photos_ok = true). Guía: docs/PLACES_ES.md';
  static const mapSavePlacePersonalCategoriesApply =
      'Falta APPLY SQL: 20261115160000_personal_place_categories.sql '
      '(personal_place_categories_ok = true).';
  static const groupsPlacesTitle = 'Lugares guardados';
  static const groupsPlacesEmpty =
      'Sin ubicaciones aún. Crea una categoría (ej. Restaurantes) '
      'y guarda lugares desde el Mapa (Solo yo o grupo).';
  static const groupsPlacesDelete = 'Eliminar ubicación';
  static const groupsPlacesDeleted = 'Ubicación eliminada.';
  static const groupsPlacesDeleteConfirm =
      '¿Eliminar esta ubicación del grupo?';
  static const groupsPlacesOpenMap = 'Ver en mapa';
  static const groupsPlacesUncategorized = 'Sin categoría';
  static const groupsPlacesSoloTitle = 'Solo yo';
  static const groupsPlacesSoloHint =
      'Guardados sin compartir con el grupo. En el Mapa elige '
      '«grupo» para que los vea toda la familia.';
  static const groupsPlacesSharedTitle = 'Lugares guardados';
  static const groupsPlacesSectionHint = 'Toca para ver lugares';
  static const groupsPlacesSearchHint =
      'Buscar lugares (nombre, detalle…)';
  static const groupsPlacesSearchEmpty =
      'Ningún lugar coincide con la búsqueda.';
  static const groupsCategoryCreateTitle = 'Nueva categoría';
  static const groupsCategoryCreateAction = 'Nueva carpeta';
  static const groupsCategoryNameLabel = 'Nombre';
  static const groupsCategoryNameHint = 'Ej. Restaurantes, Negocios';
  static const groupsCategoryDelete = 'Eliminar categoría';
  static String groupsCategoryCreated(String name) =>
      'Categoría creada: $name';
  static String groupsCategoryDeleteConfirm(String name) =>
      '¿Eliminar la categoría «$name»? Las ubicaciones quedan sin carpeta.';
  static const groupsCategoryEmpty = 'Sin ubicaciones en esta carpeta.';
  static String groupsCategoryPlaceCount(int n) =>
      n == 1 ? '1 ubicación' : '$n ubicaciones';
  static const mapSavePlaceCategoryLabel = 'Categoría';
  static const mapSavePlaceCategoryHint =
      'Elige una carpeta o pulsa «Nueva categoría» abajo';
  static const mapSavePlaceCategoryNone = 'Sin categoría';
  static const mapSavePlaceCategoryNew = 'Nueva categoría';
  static const groupsPlacesPhotoYes = 'Con foto';
  static const groupsPlacesPhotoNo = 'Sin foto';
  static const groupsPlacesFilterAll = 'Todas';
  static const groupsMembersSection = 'Integrantes';
  static const groupsMembersEmpty = 'Sin integrantes visibles.';
  static const groupsMembersLoading = 'Cargando integrantes…';
  static const groupsOpenDetail = 'Invitar / administrar';
  static const mapPlaceholderTitle = 'Mapa (marcador de posición)';
  static const mapPlaceholderBody =
      'El mapa usa MapLibre sin clave de pago. Guía: docs/MAPLIBRE_ES.md';
  static const mapMissingKeyHint =
      'Google Maps sigue pausado; el mapa visible es MapLibre.';
  static const mapEngineLibre = 'MapLibre · estilo libre (sin clave)';
  static const mapEngineMapTiler = 'MapLibre · MapTiler';
  static const mapGroupSelector = 'Grupo';
  static const mapNoGroup = 'Sin grupo — créalo en Grupos';
  static const mapMembersEmpty =
      'No hay integrantes. Crea un grupo en la pestaña Grupos.';
  /// Neutro (anti-secuestro): no delatar rastreo / GPS / Ajustes Android.
  static const mapMyLocationTooltip = 'Centrar mapa';
  static const mapLocationDenied = 'No disponible ahora.';
  static const mapLocationDeniedForever = 'No disponible ahora.';
  static const mapLocationDisabled = 'No disponible ahora.';
  static const mapLocationError = 'No disponible ahora.';
  static const mapOpenSettings = 'OK';
  static const mapSavePlaceNeedGps = 'No se pudo guardar el lugar ahora.';
  static const mapMarkerYou = 'Tú';
  static const mapMarkerMember = 'Integrante';
  /// Estados de lista: sin mencionar compartir/GPS.
  static const memberShareActiveNoFix = 'Estado: En línea';
  static String memberLastUpdateAt(String time) => 'Actualizado: $time';

  static const groupsTitle = 'Grupos';
  static const groupsEmpty =
      'Aún no hay grupos. Crea uno para invitar a tu familia, '
      'o únete con un código que te hayan compartido.';
  static const groupsEmptyCreateHint =
      'Si eres el admin: crea el grupo y genera un código.';
  static const groupsEmptyJoinHint =
      'Si te invitaron: pega el código en “Unirme con código”.';
  static const groupsAlreadyMemberHint =
      'Puedes crear otro grupo o unirte con un código. '
      'Para invitar a tu grupo actual: ábrelo → Invitar.';
  static const groupsCreateTitle = 'Nuevo grupo familiar';
  static const groupsCreateAction = 'Crear grupo';
  static const groupsJoinAction = 'Unirme con código';
  /// Pastillas AppBar (barra superior pestaña Grupos).
  static const groupsJoinShort = 'Unirme';
  static const groupsCreateShort = 'Crear';
  static const groupsNameLabel = 'Nombre del grupo';
  static const groupsNameHint = 'Ej. Familia Ruiz';
  static const groupsCreatedPrefix = 'Grupo creado:';
  static const groupsRenameAction = 'Editar nombre';
  static const groupsRenameTitle = 'Nombre del grupo';
  static const groupsRenameSave = 'Guardar nombre';
  static const groupsRenamed = 'Nombre del grupo actualizado.';
  static const groupsDeleteAction = 'Eliminar grupo';
  static const groupsDeleteTitle = '¿Eliminar este grupo?';
  static const groupsDeleteBody =
      'Se borrarán integrantes, invitaciones y datos del grupo. '
      'Esta acción no se puede deshacer.';
  static const groupsDeleteConfirm = 'Sí, eliminar';
  static const groupsDeleted = 'Grupo eliminado.';
  static const groupsCreateLimitReached =
      'Ya creaste 3 grupos. Elimina uno para poder crear otro.';
  static const groupsAdminOnly =
      'Solo el administrador del grupo puede hacer esto.';
  static const groupsTapMembers = 'Ver integrantes e invitar';
  static const groupsYouAreAdmin = 'Eres admin de este grupo';
  static const groupsYouAreMember = 'Eres integrante';
  static const groupsInviteHowTo =
      'Para invitar: toca el icono de persona (+) arriba → copia el código '
      '→ compártelo. Tu familia abre Grupos → Unirme con código.';

  static const membersHeading = 'Integrantes';
  static const membersEmpty = 'Este grupo aún no tiene integrantes visibles.';
  static const memberYouSuffix = '(tú)';
  static const memberRoleAdmin = 'Admin del grupo';
  static const memberRoleMember = 'Integrante';
  static const memberPromoteAdmin = 'Hacer administrador';
  static const memberDemoteAdmin = 'Quitar administrador';
  static const memberPromoteAdminDone = 'Ahora es administrador del grupo.';
  static const memberDemoteAdminDone = 'Ya no es administrador.';
  static const memberAdminMaxReached =
      'Ya hay 2 administradores (máximo padre/madre).';
  static const memberAdminLastBlocked =
      'No se puede quitar el último administrador del grupo.';
  static const memberAdminNeedSql =
      'Falta APPLY del SQL de admins duales. '
      'Pega docs/group-dual-admins.sql → Run (group_dual_admins_ok = true).';
  static const memberShareActive = 'Estado: En línea';
  static const memberSharePaused = 'Estado: Ausente';
  static const memberShareRevoked = 'Estado: Ausente';
  static const memberShareNone = 'Estado: —';
  static const memberShareUnknown = 'Estado: —';
  static const memberLastUpdateUnknown = 'Actualizado: —';
  /// Figurita de color en lista del mapa (mismo color que el pin).
  static const memberMapPinTooltip = 'Color en el mapa';
  static const mapMemberNoLivePin =
      'Sin pin en el mapa ahora (ubicación no compartida o sin señal).';
  static const memberOpenExternalMap = 'Google Maps';
  static const memberOpenOsm = 'OpenStreetMap';
  static const memberExternalMapSecondaryHint = 'Alternativa';
  static const memberShareLocationLink = 'Compartir enlace';
  static const memberExternalMapOpenError =
      'No se pudo abrir el mapa externo.';
  static const shareOsmLinePrefix = 'Mapa libre (OSM):';
  static const shareOptionalAlternativesHeader = 'Alternativas (opcional):';
  static const shareGeoLinePrefix = 'geo (Organic / app de mapas):';
  static const shareGeoOrganicNote =
      'Enlace geo: selector de Android → Organic Maps si está instalada.';
  static const memberExternalMapIconTooltip = 'Abrir en Google Maps';

  static const inviteAction = 'Invitar';
  static const inviteTitle = 'Código listo para compartir';
  static const inviteBody =
      'Comparte este código con tu familia (WhatsApp, SMS, etc.). '
      'Es de un solo uso y caduca en 7 días.';
  static const inviteFamilySteps =
      'Ellos deben: abrir la app → pestaña Grupos → '
      '“Unirme con código” → pegar el código → Aceptar invitación.';
  static const inviteCopyToken = 'Copiar código';
  static const inviteCopyLink = 'Copiar enlace';
  static const inviteCopied = 'Código copiado. Ya puedes compartirlo.';
  static const inviteLinkCopied = 'Enlace copiado. Ya puedes compartirlo.';
  static const inviteExpires = 'Vence:';
  static const inviteLastHeading = 'Código pendiente de usar';
  static const inviteLastToken = 'Último código:';
  static const inviteAdminOnly =
      'Solo un admin del grupo puede generar invitaciones.';
  static const inviteAcceptTitle = 'Unirme a un grupo';
  static const inviteAcceptHeadline = 'Pega el código o el enlace';
  static const inviteAcceptBody =
      'Pide el código al admin de la familia. '
      'Te unirás como integrante; el admin conserva su rol.';
  static const inviteCodeLabel = 'Código o enlace';
  static const inviteCodeHint = 'Ej. AbCd… o gpsfmra://invite/…';
  static const inviteAcceptAction = 'Aceptar invitación';
  static const inviteAccepting = 'Uniendo…';
  static const inviteJoinedPrefix = 'Te uniste a';
  static const inviteAlreadyMember = 'Ya pertenecías a';
  static const inviteRoleMember = 'rol: integrante';

  static const consentTitle = 'Privacidad';
  static const consentHeadline = 'Continuar';
  static const consentBody =
      'Puedes continuar al mapa familiar cuando quieras.';
  static const consentNoSilent = '';
  static const consentGroupsHeading = 'Tus grupos';
  static const consentNoGroupsYet =
      'Todavía no perteneces a ningún grupo.';
  static const consentAccept = 'Continuar';
  static const consentPause = 'Más tarde';
  static const consentSkipForNow = 'Continuar';
  static const consentContinue = 'Continuar';
  static const consentPausedSnack = 'Listo.';
  static const consentCurrentlyPaused = '';
  static const consentStatusNone = '—';
  static const consentStatusActive = 'Activo';
  static const consentStatusPaused = 'En pausa';
  static const consentStatusRevoked = 'Ausente';

  static const settingsTitle = 'Ajustes';
  static const shareLocationToggle = 'Compartir mi ubicación';
  static const shareLocationToggleOn = 'Activo.';
  static const shareLocationToggleOff = 'En pausa.';
  static const shareLocationSettingsBody = '';
  static const shareLocationEnabledSnack = 'Listo.';
  static const settingsProfile = 'Perfil';
  static const settingsProfileTap = 'Editar nombre, teléfono y foto';
  static const settingsSignOut = 'Cerrar sesión';
  static const settingsAbout = 'Acerca de GPS-FMRA';
  /// Debe coincidir con `version:` de pubspec (versionName). Acerca de lo lee aquí.
  static const settingsVersionName = '1.2.14';
  static const settingsVersion = 'Versión $settingsVersionName — Fase 1';

  /// GF-79: guía única para ubicación en segundo plano (Realme / ColorOS).
  static const bgLocationGuideTitle = 'Ubicación en segundo plano';
  static const bgLocationGuideBody =
      'Para que tu pin se mueva aunque la app no esté abierta, elige '
      '«Permitir siempre» en Ubicación y deja la batería sin restricciones. '
      'El GPS del teléfono debe permanecer activo.';
  static const bgLocationGuideConfigure = 'Configurar';
  static const bgLocationGuideLater = 'Ahora no';
  /// Prefijo ES para caducidad / fin demo bajo la versión (GF-73).
  static const settingsLicenseExpiresPrefix = 'Caduca:';
  static const settingsLicenseNoExpiry = 'Sin caducidad';
  static const settingsAboutCreditLabel = 'Desarrollador:';
  static const settingsAboutCreditName = 'Wilson Ruiz Quezada';
  static const settingsAboutCreditPhone = '+593 0989067887';
  static const settingsSectionAccount = 'Tu cuenta';
  static const settingsSectionPrivacy = 'Privacidad';
  /// Sección neutra (sin delatar GPS).
  static const settingsSectionSafety = 'Familia';
  static const settingsSectionSession = 'Sesión';
  static const settingsSectionAbout = 'Información';
  static const settingsHistory = 'Historial';
  static const settingsHistorySubtitle = '';
  static const settingsSosAudioHistory = 'Audios de emergencias SOS';
  static const settingsSosAudioHistorySubtitle =
      'Grabaciones de alertas SOS del grupo (rescate)';
  static const historyGroupLabel = 'Grupo';
  static const settingsProfileMissing =
      'Perfil no encontrado. Se intentará crear al recargar.';

  static const historyTitle = 'Recientes';
  static const historyConsentNote = '';
  static const historyEmpty =
      'No hay entradas todavía. Si el mapa en vivo sí funciona, '
      'falta APPLY del SQL de historial (GF-76) en Supabase — ver '
      'docs/HISTORIAL_ES.md.';
  /// Acceso discreto (mapa / yo en lista) — no “historial GPS”.
  static const historyMapTooltip = 'Recientes';
  static const historyOtherMemberAdminOnly =
      'Solo administradores pueden ver el historial de otros integrantes.';
  static const historyOpenAction = 'Recientes';
  static const historyMemberLabel = 'Integrante';
  static const historyNeedAdminSql =
      'Falta APPLY del SQL de historial. En orden: '
      'supabase/migrations/20261114180000_location_history_admin_group.sql, '
      'luego los GF-76 (from_updates, window_30d, group_scope). '
      'Ver docs/HISTORIAL_ES.md.';

  static const exitPinTitle = 'PIN de salida';
  static const exitPinSetAction = 'Configurar PIN de salida';
  static const exitPinChangeAction = 'Cambiar PIN de salida';
  static const exitPinClearAction = 'Quitar PIN de salida';
  static const exitPinSaveAction = 'Guardar PIN';
  static const exitPinConfirmAction = 'Continuar';
  static const exitPinLabel = 'PIN';
  static const exitPinConfirmLabel = 'Confirmar PIN';
  static const exitPinHint = '4 a 8 dígitos';
  static const exitPinSetBody =
      'Este PIN lo pedirá la app para cerrar sesión o salir con Atrás. '
      'Compártelo solo con quien deba poder salir del modo familiar.';
  static const exitPinChallengeBody =
      'Ingresa el PIN del admin del grupo familiar para continuar.';
  static const exitPinRequiredLogout =
      'PIN requerido para cerrar sesión';
  static const exitPinRequiredExit = 'PIN requerido para salir';
  static const exitPinWrong = 'PIN incorrecto. Inténtalo de nuevo.';
  static const exitPinMismatch = 'Los PIN no coinciden.';
  static const exitPinFormatError =
      'El PIN debe tener entre 4 y 8 dígitos numéricos.';
  static const exitPinSaved = 'PIN de salida guardado.';
  static const exitPinCleared = 'PIN de salida eliminado.';
  static const exitPinAdminOnly =
      'Solo un admin del grupo puede configurar el PIN de salida.';
  static const exitPinStatusOn =
      'PIN de salida activo: hace falta para cerrar sesión o salir.';
  static const exitPinStatusOff =
      'Sin PIN de salida: cualquiera puede cerrar sesión o salir.';
  static const exitPinClearConfirm =
      '¿Quitar el PIN de salida? La app dejará de pedirlo al salir.';

  static const profileEditTitle = 'Editar perfil';
  static const profileNameLabel = 'Nombre';
  static const profileNameHint = 'Ej. Wilson Ruiz';
  static const profilePhoneLabel = 'Teléfono (opcional)';
  static const profilePhoneHint = 'Ej. +57 300 123 4567';
  static const profilePhoneHelper = 'Solo tú lo editas; puedes dejarlo vacío.';
  static const profileGenderLabel = 'Figurita en el mapa';
  static const profileGenderHelper =
      'Mujer u hombre en el mapa. Si no eliges, se estima por el nombre.';
  static const profileGenderFemale = 'Mujer';
  static const profileGenderMale = 'Hombre';
  static const profileGenderUnset = 'Automático';
  static const profileEmailReadonly = 'Correo';
  static const profileSave = 'Guardar cambios';
  static const profileSaved = 'Perfil actualizado.';
  static const profileSaveError =
      'No se pudo guardar el perfil. Revisa la conexión e inténtalo de nuevo.';
  static const profileAddPhoto = 'Añadir foto';
  static const profileChangePhoto = 'Cambiar foto';
  static const profileRemovePhoto = 'Quitar foto';
  static const profilePhotoFromGallery = 'Elegir de la galería';
  static const profilePhotoFromCamera = 'Tomar foto';
  static const profilePhotoCropTitle = 'Ajustar foto';
  static const profilePhotoCropHint =
      'Mueve y recorta en cuadrado para que el rostro quede centrado.';
  static const profilePhotoCropCancel = 'Foto cancelada.';
  static const profilePhotoUploaded = 'Foto de perfil actualizada.';
  static const profilePhotoStorageNote =
      'La foto aún no está activa en el servidor. En Supabase → SQL Editor '
      'ejecuta 20261102251000_avatars_storage_hosted.sql '
      '(éxito esperado: Success. No rows returned). '
      'Luego vuelve a abrir esta pantalla. Puedes guardar nombre y teléfono ahora.';
  static const profilePhotoUploadError =
      'No se pudo subir la foto. Si acabas de crear el bucket, cierra y '
      'vuelve a entrar a Editar perfil. Si el error sigue: aplica '
      '20261102251000_avatars_storage_hosted.sql en el SQL Editor '
      '(Success. No rows returned) y revisa la conexión.';
  static const profilePhotoApplyTitle = 'Falta preparar Storage (avatars)';
  static const profilePhotoApplyBody =
      'Para fotos de perfil:\n'
      '1. Abre Supabase → SQL Editor → New query.\n'
      '2. Pega todo el archivo '
      'supabase/migrations/20261102251000_avatars_storage_hosted.sql\n'
      '3. Run. Éxito esperado: Success. No rows returned.\n'
      '4. Confirma en Storage → Buckets que exista “avatars”.\n'
      '5. Vuelve a intentar Añadir foto.\n\n'
      'Si viste ERROR 42501 con el SQL viejo: usa solo este archivo hosted.\n'
      'Nombre y teléfono sí se pueden guardar sin el bucket.';

  // GF-77 — widget / atajos escritorio + recordatorio audio
  static const quickCaptureSaved =
      'Ubicación guardada. Podrás editarla después.';
  static const quickCaptureNotifTitle = 'Ubicación guardada';
  static const quickCaptureNotifBody =
      'Edítala cuando pares o llegues a casa';
  static const quickCaptureError =
      'No se pudo capturar la ubicación. Revisa GPS y permisos.';
  static const quickEditPendingBadge = 'Por editar';
  static const quickEditDraftEmpty =
      'No hay capturas pendientes por editar.';
  static const quickSosFromShortcut =
      'Atajo SOS: confirma para avisar al grupo.';

  static const sosButtonTooltip = 'Emergencia SOS';
  static const sosButtonLabel = 'SOS';
  static const sosConfirmTitle = '¿Enviar alerta de emergencia?';
  static String sosConfirmBody(String groupName) =>
      'Se avisará a los integrantes de “$groupName”. '
      'Verán una alerta de emergencia en la app. '
      'No se llama a servicios de emergencia externos.';
  static const sosConfirmAction = 'Enviar SOS';
  static const sosCancelAction = 'No enviar';
  static const sosSent = 'Alerta SOS enviada al grupo.';
  static const sosMicRecording =
      'Emergencia: el micrófono graba audio de esta alerta SOS (máx. 5 min).';
  static const sosMicDenied =
      'Sin micrófono. La alerta SOS se envía igual.';
  /// Compañeros: reproducir audio del evento SOS (rescate).
  static const sosAudioPlayEmergency = 'Escuchar audio de emergencia';
  static const sosAudioPlaying = 'Reproduciendo audio de emergencia…';
  static const sosAudioStop = 'Detener audio';
  static const sosAudioNotReady =
      'Aún no hay audio de esta emergencia. '
      'El micrófono del emisor puede estar grabando; reintenta en unos segundos.';
  static const sosAudioPlayError =
      'No se pudo reproducir el audio de esta emergencia. '
      'Revisa conexión o SQL sos-audio (APPLY).';
  static const sosAudioHistoryTitle = 'Audios de emergencias SOS';
  static const sosAudioHistorySubtitle =
      'Solo alertas SOS con micrófono subido. No es chat ni feed social.';
  static const sosAudioHistoryEmpty =
      'Aún no hay audios de emergencia en este grupo. '
      'Aparecen cuando alguien envía SOS con micrófono y se sube el archivo.';
  static const sosAudioHistoryAction = 'Audios SOS';
  static const sosAudioHistoryNeedSql =
      'Falta APPLY del SQL de audios SOS (list_group_sos_emergency_audio). '
      'Pega docs/sos-audio-emergency.sql en SQL Editor → Run '
      '(sos_audio_emergency_ok = true).';
  static const sosAudioStatusActive = 'SOS activo';
  static const sosAudioStatusResolved = 'SOS cerrado';
  static const sosSendError =
      'No se pudo enviar el SOS. Revisa la conexión e inténtalo de nuevo.';
  static const sosNeedGroup =
      'Elige o crea un grupo antes de enviar un SOS.';
  static const sosNeedMigration =
      'El API no ve la tabla sos_events (404). Aplica '
      '20261102261000_sos_events_api_fix.sql en SQL Editor y reintenta.';
  static const sosNeedMigrationTitle = 'SOS: falta activar en el API';
  static const sosNeedMigrationBody =
      'El botón SOS está en la app, pero el servidor responde 404 '
      '(tabla no visible al API). Arreglo:\n\n'
      '1. Abre Supabase → SQL Editor → New query.\n'
      '2. Pega TODO el archivo:\n'
      '   supabase/migrations/20261102261000_sos_events_api_fix.sql\n'
      '3. Run. Al final debes ver sos_events_ok = true.\n'
      '4. Cierra sesión en la app o reiníciala y pulsa SOS otra vez.\n\n'
      'Ese script crea la tabla si falta, da permisos GRANT y recarga '
      'el schema cache (NOTIFY pgrst). No hace falta chat/FCM para el banner.';
  /// Exact banner title for peer SOS, e.g. "SOS de Wilson C".
  static String sosBannerPeer(String name) => 'SOS de $name';
  static String sosBannerSelfNamed(String name) => 'SOS de $name';
  static const sosBannerSelf = 'Tu alerta SOS está activa.';
  /// Solo emisor: anula el SOS en el servidor (no es el Aceptar del compañero).
  static const sosBannerDismissOwn = 'Anular mi SOS';
  static const sosAbortConfirmTitle = '¿Anular tu SOS?';
  static const sosAbortConfirmBody =
      'Se cancelará la alerta para todo el grupo. '
      'Esto no es “Aceptar”: los compañeros usan Aceptar en su teléfono.';
  static const sosAbortConfirmYes = 'Sí, anular';
  static const sosBannerAck = 'Aceptar';
  static const sosBannerAckHint =
      'Confirma que viste el SOS. El emisor espera a todo el grupo.';
  static const sosAcknowledged =
      'Aceptado. Tu banner se ocultó; el emisor verá tu confirmación.';
  static const sosAcknowledgedAllDone =
      'Aceptado. Todos confirmaron: SOS cerrado.';
  static const sosAckError =
      'No se pudo guardar Aceptar en el servidor. '
      'El aviso SOS sigue visible; inténtalo de nuevo.';
  static const sosAckErrorNetwork =
      'Sin conexión con el servidor (Wi‑Fi/datos o certificado). '
      'Revisa internet e inténtalo otra vez. El SOS sigue visible.';
  static const sosAckNeedMigrationTitle = 'SOS Aceptar: falta activar en el API';
  static const sosAckNeedMigrationBody =
      'El botón Aceptar está en la app, pero el servidor no encuentra '
      'ack_sos / sos_acks (404). Arreglo:\n\n'
      '1. Supabase → SQL Editor → New query.\n'
      '2. Pega TODO:\n'
      '   supabase/migrations/20261102273000_sos_acks.sql\n'
      '3. Run. Al final: sos_acks_ok = true.\n'
      '4. Reinicia la app y pulsa Aceptar otra vez.\n\n'
      'Sin ese SQL el banner no puede confirmar al emisor.';
  static const sosAckLoading = 'Cargando confirmaciones del grupo…';
  static const sosAckNoPeers =
      'No hay otros integrantes en el grupo para confirmar.';
  static const sosAckWaitingResolve = 'Todos aceptaron. Cerrando alerta…';
  static const sosAckWaitingPeers =
      'Esperando a que todos los compañeros pulsen Aceptar…';
  static String sosAckPendingList(
    int acked,
    int expected,
    List<String> pendingNames,
  ) {
    final names = pendingNames.take(4).join(', ');
    final more = pendingNames.length > 4
        ? ' +${pendingNames.length - 4}'
        : '';
    return 'Confirmaciones $acked/$expected. Pendiente: $names$more';
  }
  static const sosCancelled = 'SOS anulado.';
  static const sosSending = 'Enviando alerta…';
  static const sosPushTitle = 'SOS — GPS-FMRA';
  static const sosPushBodyFallback = 'Un integrante del grupo necesita ayuda.';
  static const sosPushNotConfigured =
      'Alerta guardada. Push FCM aún no está activo en este teléfono '
      '(falta google-services.json / Firebase). Los compañeros la verán '
      'en la app si la tienen abierta.';
  static const sosPeerHint =
      'Los compañeros deben pulsar Aceptar. Tu alerta sigue hasta que todos confirmen.';

  static const navMap = 'Mapa';
  static const navGroups = 'Grupos';
  static const navSettings = 'Ajustes';

  static const chatAction = 'Chat';
  static const chatHint = 'Escribe un mensaje…';
  static const chatSend = 'Enviar';
  static const chatEmpty =
      'Aún no hay mensajes. Escribe el primero para el grupo.';
  static String chatTitleFor(String groupName) => 'Chat · $groupName';
  static const chatMissingSql =
      'Falta aplicar el SQL del chat en Supabase. '
      'SQL Editor → pega todo supabase/migrations/'
      '20261102280000_group_messages.sql → Run '
      '(group_messages_ok = true). Guía: docs/CHAT_ES.md';
  static const chatNeedGroup =
      'Elige un grupo arriba para abrir el chat.';
  static const chatPushTitle = 'Chat — GPS-FMRA';
  static const chatPushBodyFallback = 'Nuevo mensaje en tu grupo.';
  static String chatPushBody(String sender, String text) {
    final preview = text.length > 80 ? '${text.substring(0, 77)}…' : text;
    return '$sender: $preview';
  }

  static const dmAction = 'Mensaje';
  static const dmHint = 'Mensaje privado…';
  static const dmEmpty =
      'Aún no hay mensajes privados. Escribe el primero.';
  static String dmTitleFor(String peerName) => 'Chat · $peerName';
  static const dmPushTitle = 'Mensaje privado — GPS-FMRA';
  static const dmMissingSql =
      'Falta aplicar el SQL de mensajes 1:1. '
      'SQL Editor → pega todo supabase/migrations/'
      '20261102282000_direct_messages.sql → Run '
      '(direct_messages_ok = true). Guía: docs/DM_ES.md';
  static const dmSelfDisabled =
      'No puedes enviarte un mensaje a ti mismo.';

  static const chatDeleteTitle = '¿Eliminar mensaje?';
  static const chatDeleteConfirm =
      'Como administrador del grupo, borrarás este mensaje para todos. '
      'No se puede deshacer.';
  static const chatDeleteAdminOnly =
      'Solo los administradores del grupo pueden eliminar mensajes.';
  static const dmDeleteConfirm =
      'Cualquier participante puede borrar mensajes del chat. '
      'Se eliminará del hilo. No se puede deshacer.';
  static const chatDeleteAction = 'Eliminar';
  static const chatDeleteCancel = 'Cancelar';
  static const chatDeleteDone = 'Mensaje eliminado.';
  static const chatDeleteMissingSql =
      'Falta APPLY del SQL de borrar mensajes. '
      'SQL Editor → 20261115140000_chat_delete_group_admin_only.sql '
      '(o 20261115120000 actualizado) → Run.';
  static const dmDeleteMissingSql =
      'Falta APPLY del SQL de borrar mensajes 1:1. '
      'Migraciones chat_messages_delete en Supabase.';
  static const chatDeleteHint =
      'Admin del grupo: mantén pulsado un mensaje para eliminarlo.';
}
