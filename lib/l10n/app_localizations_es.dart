// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Ultimate NTFS';

  @override
  String get refreshStorageTooltip => 'Actualizar almacenamiento';

  @override
  String get settingsDiagnosticsTooltip => 'Ajustes y diagnósticos';

  @override
  String get storageSectionTitle => 'Almacenamiento';

  @override
  String get linkFolderLabel => 'Vincular carpeta';

  @override
  String get categoriesSectionTitle => 'Categorías';

  @override
  String get quickAccessSectionTitle => 'Acceso rápido';

  @override
  String get allFilesAccessNeeded => 'Se necesita acceso a todos los archivos';

  @override
  String get allFilesAccessMessage =>
      'Permite el acceso para explorar y administrar carpetas internas.';

  @override
  String get allowButton => 'Permitir';

  @override
  String get usbUaspOnlyWarning =>
      'Transporte solo UASP detectado (se requiere BOT)';

  @override
  String get usbCheckingPartitions =>
      'NTFS — Comprobando particiones y estado del sistema...';

  @override
  String get usbUnmountedHint =>
      'Unidad USB OTG sin montar (ej. NTFS) — toca para acceder';

  @override
  String get mountButton => 'Montar';

  @override
  String get noReadablePartitionsSnack =>
      'No se encontraron particiones FAT32 o NTFS legibles en la unidad USB.';

  @override
  String get noStorageDetectedTitle =>
      'No se detectaron volúmenes de almacenamiento';

  @override
  String get noStorageDetectedSubtitle =>
      'Desliza hacia abajo para actualizar o vincula una carpeta con Storage Access Framework.';

  @override
  String get volumeConnected => 'Conectado';

  @override
  String get volumeTapToGrant => 'Toca para otorgar acceso';

  @override
  String get volumeReadOnly => 'Solo lectura';

  @override
  String get volumeUnsupported => 'No compatible';

  @override
  String get volumeDisconnected => 'Desconectado';

  @override
  String volumeCapacityStatus(
    String used,
    String total,
    String free,
    String status,
  ) {
    return '$used / $total · $free libres · $status';
  }

  @override
  String get viewNtfsHealthLink =>
      'Ver estado NTFS y guía de recuperación en Windows (chkdsk /f)';

  @override
  String get safelyEjectingTooltip => 'Expulsando de forma segura...';

  @override
  String get safelyEjectUsbTooltip => 'Expulsar USB de forma segura';

  @override
  String get categoryImages => 'Imágenes';

  @override
  String get categoryVideos => 'Vídeos';

  @override
  String get categoryAudio => 'Audio';

  @override
  String get categoryDocuments => 'Documentos';

  @override
  String get categoryDownloads => 'Descargas';

  @override
  String get categoryApks => 'APKs';

  @override
  String get categoryArchives => 'Comprimidos';

  @override
  String get categoryRecent => 'Recientes';

  @override
  String get recentFilesTitle => 'Archivos recientes';

  @override
  String recentCountCached(int count) {
    return '$count en caché';
  }

  @override
  String get favoritesTitle => 'Favoritos';

  @override
  String get largeFilesTitle => 'Archivos grandes';

  @override
  String largeThresholdLabel(int mb) {
    return '>$mb MB';
  }

  @override
  String get recentlyModifiedTitle => 'Modificados recientemente';

  @override
  String get analyzeStorageTitle => 'Analizar almacenamiento';

  @override
  String analyzeStorageSummary(
    String used,
    String total,
    String free,
    int count,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count volúmenes montados',
      one: '1 volumen montado',
    );
    return '$used usados de $total ($free disponibles en $_temp0)';
  }

  @override
  String get ntfsStatusChecking => 'NTFS — Comprobando';

  @override
  String get ntfsStatusUnsupported => 'NTFS — Estado no compatible';

  @override
  String get ntfsStatusRecoverableError => 'NTFS — Error recuperable';

  @override
  String get ntfsStatusReadOnly => 'NTFS — Solo lectura';

  @override
  String get ntfsStatusReadWrite => 'NTFS — Lectura y escritura';

  @override
  String get settingsTitle => 'Ajustes y diagnósticos';

  @override
  String get appearanceSection => 'Apariencia';

  @override
  String get themeLabel => 'Tema';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get languageLabel => 'Idioma';

  @override
  String get languageSystemDefault => 'Predeterminado del sistema';

  @override
  String get selectLanguageTitle => 'Elegir idioma';

  @override
  String get securityPrivacySection => 'Seguridad y bloqueo';

  @override
  String get appLockTitle => 'Bloqueo de aplicación (PIN)';

  @override
  String get appLockEnabledSubtitle => 'Protegido con PIN';

  @override
  String get appLockEnabledBiometricSubtitle =>
      'Protegido con PIN y huella dactilar';

  @override
  String get appLockDisabledSubtitle =>
      'Solicitar huella o PIN al abrir la aplicación';

  @override
  String get fingerprintUnlockTitle => 'Desbloquear con huella';

  @override
  String get fingerprintUnlockSubtitle =>
      'Usar biometría junto con tu PIN de respaldo';

  @override
  String get fingerprintUnavailableSubtitle =>
      'No hay biometría registrada o sensor disponible';

  @override
  String get changePinTitle => 'Cambiar PIN / Contraseña';

  @override
  String get changePinSubtitle => 'Actualizar tu PIN de respaldo';

  @override
  String get autoLockTimingTitle => 'Tiempo de bloqueo automático';

  @override
  String get autoLockImmediate => 'Inmediatamente';

  @override
  String get autoLock30s => 'Después de 30 segundos';

  @override
  String get autoLockLaunchOnly => 'Solo al iniciar la app';

  @override
  String get fileBrowsingSection => 'Exploración de archivos';

  @override
  String get showHiddenFilesTitle => 'Mostrar archivos ocultos';

  @override
  String get showHiddenFilesSubtitle =>
      'Mostrar archivos y carpetas que comienzan con \".\"';

  @override
  String get largeFileThresholdTitle => 'Umbral de archivo grande';

  @override
  String largeFileThresholdSubtitle(int mb) {
    return 'Resaltar archivos mayores de $mb MB';
  }

  @override
  String mbUnit(int mb) {
    return '$mb MB';
  }

  @override
  String get permissionsUsbSection => 'Permisos de Android y estado USB Host';

  @override
  String get allFilesAccessInternalTitle =>
      'Acceso a todos los archivos (Interno)';

  @override
  String get grantedLabel => 'Concedido';

  @override
  String get notGrantedInternalSubtitle =>
      'No concedido — necesario para gestionar carpetas internas';

  @override
  String get grantButton => 'Conceder';

  @override
  String get usbHostOtgTitle => 'Soporte USB Host OTG';

  @override
  String get usbHostSupportedSubtitle =>
      'El hardware admite USB OTG Mass Storage (BOT)';

  @override
  String get usbHostUnsupportedSubtitle => 'No detectado en el entorno actual';

  @override
  String get storageEnginesTitle => 'Motores NTFS y FAT32';

  @override
  String get storageEnginesSubtitle =>
      'Las unidades montadas por el sistema usan Android SAF; USB OTG sin montar usa libaums (Apache-2.0) para FAT32 y libntfs-3g (GPL-2.0+) para NTFS.';

  @override
  String get appLockScreenTitle => 'Ultimate NTFS bloqueado';

  @override
  String get appLockScreenSubtitle => 'Desbloquea con huella o ingresa tu PIN';

  @override
  String get setPinTitle => 'Definir PIN de la app';

  @override
  String get setPinSubtitle =>
      'Elige un PIN de 4 a 8 dígitos para proteger Ultimate NTFS';

  @override
  String get confirmPinTitle => 'Confirmar PIN';

  @override
  String get confirmPinSubtitle => 'Vuelve a ingresar tu PIN para confirmar';

  @override
  String get verifyCurrentPinTitle => 'Ingresa el PIN actual';

  @override
  String get verifyToDisableLockSubtitle =>
      'Confirma tu PIN para desactivar el bloqueo';

  @override
  String get pinDigitRequirementError =>
      'El PIN debe tener entre 4 y 8 dígitos';

  @override
  String get pinsDoNotMatchError => 'Los PIN no coinciden. Inténtalo de nuevo.';

  @override
  String get wrongPinError => 'PIN incorrecto. Inténtalo de nuevo.';

  @override
  String wrongPinAttemptsRemaining(int remaining) {
    return 'PIN incorrecto ($remaining intentos antes de espera)';
  }

  @override
  String lockoutWaitMessage(int seconds) {
    return 'Demasiados intentos. Reintenta en ${seconds}s';
  }

  @override
  String get useFingerprintButton => 'Usar huella dactilar';

  @override
  String get biometricPromptReason =>
      'Verifica tu identidad para abrir Ultimate NTFS';

  @override
  String get biometricVerifyEnableReason =>
      'Escanea tu huella para activar el desbloqueo biométrico';

  @override
  String get biometricVerifyDisableReason =>
      'Verifica tu identidad para desactivar el bloqueo';

  @override
  String get pinCreatedSnack => 'Bloqueo con PIN activado.';

  @override
  String get pinUpdatedSnack => 'PIN de aplicación actualizado.';

  @override
  String get appLockDisabledSnack => 'Bloqueo de aplicación desactivado.';

  @override
  String get biometricEnabledSnack => 'Desbloqueo por huella activado.';

  @override
  String get biometricDisabledSnack => 'Desbloqueo por huella desactivado.';

  @override
  String get biometricFailedOrCancelledSnack =>
      'Verificación de huella cancelada o no disponible.';

  @override
  String get numpadBackspaceTooltip => 'Borrar dígito';

  @override
  String selectedCountLabel(int count) {
    return '$count seleccionados';
  }

  @override
  String get selectAllLabel => 'Seleccionar todo';

  @override
  String get searchInFolderHint => 'Buscar en carpeta...';

  @override
  String itemsCountMeta(String format, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos',
      one: '1 elemento',
      zero: '0 elementos',
    );
    return '$format · $_temp0';
  }

  @override
  String get searchTooltip => 'Buscar';

  @override
  String get gridViewTooltip => 'Vista de cuadrícula';

  @override
  String get listViewTooltip => 'Vista de lista';

  @override
  String get sortByMenu => 'Ordenar por...';

  @override
  String get refreshMenu => 'Actualizar';

  @override
  String get safelyEjectUsbMenu => 'Expulsar USB de forma segura';

  @override
  String get usbDisconnectedBanner =>
      'Unidad USB desconectada. Vuelve al inicio o reconéctala.';

  @override
  String mountedReadOnlyBanner(String format) {
    return 'Montado en solo lectura ($format). Copiar desde la unidad funciona; las ediciones están desactivadas.';
  }

  @override
  String get recoveryAction => 'Recuperar';

  @override
  String get noMatchingFilesTitle => 'No hay archivos coincidentes';

  @override
  String get folderEmptyTitle => 'Esta carpeta está vacía';

  @override
  String get tryDifferentKeyword => 'Prueba con otra palabra clave.';

  @override
  String get noFilesInDirectory => 'No hay archivos en este directorio.';

  @override
  String get emptyFolderActionHint =>
      'Toca + para crear una carpeta o pegar aquí.';

  @override
  String get newFolderButton => 'Nueva carpeta';

  @override
  String get newButtonTooltip => 'Nuevo';

  @override
  String get copiedToClipboardMoveSnack =>
      'Listo para mover. Ve al destino y toca Pegar aquí.';

  @override
  String get copiedToClipboardCopySnack =>
      'Copiado. Ve al destino y toca Pegar aquí.';

  @override
  String get sourceDriveDisconnectedSnack =>
      'La unidad de origen ya no está conectada.';

  @override
  String get newFolderMenu => 'Nueva carpeta';

  @override
  String get newEmptyFileMenu => 'Nuevo archivo vacío';

  @override
  String get createFolderTitle => 'Crear carpeta';

  @override
  String get folderNameHint => 'Nombre de carpeta';

  @override
  String get createButton => 'Crear';

  @override
  String get createFileTitle => 'Crear archivo';

  @override
  String get fileNameHint => 'notas.txt';

  @override
  String get renameTitle => 'Renombrar';

  @override
  String get deletePermanentlyTitle => '¿Eliminar permanentemente?';

  @override
  String deletePermanentlyMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos seleccionados',
      one: '1 elemento seleccionado',
    );
    return '¿Eliminar permanentemente $_temp0? Esta acción no se puede deshacer.';
  }

  @override
  String get cancelButton => 'Cancelar';

  @override
  String get deleteButton => 'Eliminar';

  @override
  String get compressToZipTitle => 'Comprimir a ZIP';

  @override
  String get compressButton => 'Comprimir';

  @override
  String get selectFilesToShareSnack =>
      'Selecciona uno o más archivos para compartir.';

  @override
  String get folderLabel => 'Carpeta';

  @override
  String get propertiesPreviewMenu => 'Propiedades y vista previa';

  @override
  String get moreActionsTooltip => 'Más acciones';

  @override
  String get sortFilesByTitle => 'Ordenar archivos por';

  @override
  String get sortFieldName => 'Nombre';

  @override
  String get sortFieldSize => 'Tamaño';

  @override
  String get sortFieldDateModified => 'Fecha de modificación';

  @override
  String get sortFieldType => 'Tipo';

  @override
  String get ascendingOrderTitle => 'Orden ascendente';

  @override
  String get copyAction => 'Copiar';

  @override
  String get moveAction => 'Mover';

  @override
  String get zipAction => 'ZIP';

  @override
  String get shareAction => 'Compartir';

  @override
  String get detailsAction => 'Detalles';

  @override
  String get refreshTooltip => 'Actualizar';

  @override
  String noItemsInCategoryTitle(String category) {
    return 'Sin elementos en $category';
  }

  @override
  String get categoryEmptyMessage =>
      'Los elementos aparecen aquí cuando existen en Android y tienen permisos.';

  @override
  String get copyToAnotherDriveTooltip => 'Copiar a otra carpeta o USB';

  @override
  String copiedItemReadySnack(String name) {
    return 'Copiado \"$name\". Abre la unidad destino y toca Pegar aquí.';
  }

  @override
  String get couldNotLoadStorageTitle => 'No se pudo cargar el almacenamiento';

  @override
  String get retryButton => 'Reintentar';

  @override
  String get removeFromFavoritesTooltip => 'Quitar de favoritos';

  @override
  String get addToFavoritesTooltip => 'Añadir a favoritos';

  @override
  String get editFileContentsLabel => 'Editar contenido del archivo';

  @override
  String get savingLabel => 'Guardando...';

  @override
  String get saveToDriveLabel => 'Guardar en unidad';

  @override
  String savedFileToDriveSnack(String name, String size, String format) {
    return 'Guardado $name ($size) en $format.';
  }

  @override
  String saveFailedSnack(String error) {
    return 'Error al guardar: $error';
  }

  @override
  String couldNotCalculateSizeSnack(String error) {
    return 'No se pudo calcular el tamaño: $error';
  }

  @override
  String previewUnavailable(String error) {
    return 'Vista previa no disponible: $error';
  }

  @override
  String get metadataStorageLabel => 'Unidad';

  @override
  String get metadataPathLabel => 'Ruta';

  @override
  String get metadataTypeLabel => 'Tipo';

  @override
  String get metadataGenericFileType => 'Archivo';

  @override
  String metadataExtFileType(String ext) {
    return 'Archivo $ext';
  }

  @override
  String get metadataSizeLabel => 'Tamaño';

  @override
  String metadataSizeBytes(String formatted, int bytes) {
    return '$formatted ($bytes bytes)';
  }

  @override
  String get metadataTapCalculate => 'Toca Calcular abajo';

  @override
  String get metadataModifiedLabel => 'Modificado';

  @override
  String get metadataAccessLabel => 'Acceso';

  @override
  String get metadataAccessReadOnly => 'Solo lectura';

  @override
  String get metadataAccessReadWrite => 'Lectura / Escritura';

  @override
  String get editFileButton => 'Editar archivo';

  @override
  String get calculatingLabel => 'Calculando...';

  @override
  String get calculateSizeButton => 'Calcular tamaño';

  @override
  String get openWithButton => 'Abrir con';

  @override
  String get extractZipButton => 'Extraer ZIP';

  @override
  String get transferInProgressTitle => 'Transferencia o guardado en curso';

  @override
  String get transferInProgressMessage =>
      'Hay una transferencia o guardado activo. Espera a que termine o cancélalo antes de expulsar el USB.';

  @override
  String get keepMountedButton => 'Mantener montado';

  @override
  String get cancelTransferButton => 'Cancelar transferencia';

  @override
  String safeEjectSuccessSnack(String label) {
    return '\"$label\" desmontado con seguridad y caché vaciada. Ya puedes desconectar el USB o tocar Montar.';
  }

  @override
  String safeEjectFailedSnack(String error) {
    return 'Error al expulsar: $error';
  }

  @override
  String driverDiagnosticLabel(String detail) {
    return 'Diagnóstico del controlador: $detail';
  }

  @override
  String get windowsChkdskTitle => 'Comprobación en Windows (Recomendado)';

  @override
  String get windowsChkdskSteps =>
      'Conecta esta unidad USB a un PC con Windows, abre Símbolo del sistema (Admin), ejecuta (sustituyendo X: por la letra de unidad) y luego usa \"Quitar hardware con seguridad\":';

  @override
  String get windowsFastStartupTitle =>
      'Desactivar Inicio rápido / Apagado completo';

  @override
  String get windowsFastStartupSteps =>
      '1. En Windows: Panel de control -> Opciones de energía -> Elegir el comportamiento de los botones -> desmarca \"Activar inicio rápido\".\n2. Conecta la unidad, reinicia o apaga por completo con el comando inferior y expulsa con seguridad:';

  @override
  String get closeButton => 'Cerrar';

  @override
  String get ntfsHealthyRwExplanation =>
      'Este volumen NTFS superó las comprobaciones de diario y metadatos y está montado con lectura y escritura completa. Usa siempre Expulsar con seguridad antes de desconectar el cable.';

  @override
  String get ntfsHealthyRoExplanation =>
      'Este volumen NTFS está montado en solo lectura. Leer y copiar archivos funciona de forma segura.';

  @override
  String get ntfsDirtyVolumeExplanation =>
      'El bit dirty de \$Volume en NTFS está activo. Para evitar pérdida de datos, las escrituras están bloqueadas. Puedes copiar archivos desde la unidad con seguridad.';

  @override
  String get ntfsDirtyLogExplanation =>
      'El diario NTFS \$LogFile indica una desconexión incorrecta sin desmontar limpiamente en Windows. Montado en solo lectura para proteger tus datos.';

  @override
  String get ntfsFastStartupExplanation =>
      'Se detectó hibernación de Windows (hiberfil.sys), Inicio rápido o caché NTFS pendiente. Montado en solo lectura para evitar conflictos.';

  @override
  String get ntfsCorruptExplanation =>
      'Se detectaron errores estructurales NTFS (\$MFT/\$MFTMirr o \$LogFile). Las reparaciones destructivas automáticas están desactivadas. Respalda tus archivos y repara la unidad en Windows.';

  @override
  String get ntfsCheckingExplanation =>
      'Comprobando integridad del volumen NTFS y cabeceras de partición...';

  @override
  String get ntfsUnsupportedExplanation =>
      'Este volumen NTFS se encuentra en un estado no compatible o protegido contra escritura por hardware.';

  @override
  String get copyCommandTooltip => 'Copiar comando';

  @override
  String copiedCommandSnack(String command) {
    return 'Copiado \"$command\"';
  }

  @override
  String get fileExistsTitle => 'El archivo ya existe';

  @override
  String fileExistsMessage(String fileName) {
    return '\"$fileName\" ya existe en la carpeta de destino.';
  }

  @override
  String existingSizeLabel(String size) {
    return 'Tamaño existente: $size';
  }

  @override
  String incomingSizeLabel(String size) {
    return 'Tamaño entrante: $size';
  }

  @override
  String get applyToAllConflictsLabel => 'Aplicar a los conflictos restantes';

  @override
  String get skipButton => 'Omitir';

  @override
  String get keepBothButton => 'Mantener ambos';

  @override
  String get replaceButton => 'Reemplazar';

  @override
  String get copyingFilesLabel => 'Copiando archivos';

  @override
  String get movingFilesLabel => 'Moviendo archivos';

  @override
  String get compressingZipLabel => 'Comprimiendo ZIP';

  @override
  String get extractingZipLabel => 'Extrayendo ZIP';

  @override
  String clipboardMoveStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos',
      one: '1 elemento',
    );
    return 'Mover $_temp0 a $target';
  }

  @override
  String clipboardCopyStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos',
      one: '1 elemento',
    );
    return 'Copiar $_temp0 a $target';
  }

  @override
  String get readOnlyButton => 'Solo lectura';

  @override
  String get pasteHereButton => 'Pegar aquí';

  @override
  String transferMovedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos movidos',
      one: '1 elemento movido',
    );
    return '$_temp0.';
  }

  @override
  String transferCopiedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos copiados',
      one: '1 elemento copiado',
    );
    return '$_temp0.';
  }

  @override
  String transferCreatedSnack(String name) {
    return 'Creado $name.';
  }

  @override
  String transferExtractedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos extraídos',
      one: '1 archivo extraído',
    );
    return '$_temp0.';
  }

  @override
  String get unavailableLabel => 'No disponible';

  @override
  String get unknownLabel => 'Desconocido';
}
