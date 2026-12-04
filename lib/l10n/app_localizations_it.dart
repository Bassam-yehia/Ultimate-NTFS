// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get appTitle => 'Ultimate NTFS';

  @override
  String get refreshStorageTooltip => 'Aggiorna archiviazione';

  @override
  String get settingsDiagnosticsTooltip => 'Impostazioni e diagnostica';

  @override
  String get storageSectionTitle => 'Archiviazione';

  @override
  String get linkFolderLabel => 'Collega cartella';

  @override
  String get categoriesSectionTitle => 'Categorie';

  @override
  String get quickAccessSectionTitle => 'Accesso rapido';

  @override
  String get allFilesAccessNeeded => 'Accesso a tutti i file necessario';

  @override
  String get allFilesAccessMessage =>
      'Consenti l\'accesso per esplorare e gestire le cartelle interne.';

  @override
  String get allowButton => 'Consenti';

  @override
  String get usbUaspOnlyWarning =>
      'Rilevato trasporto solo UASP (BOT richiesto)';

  @override
  String get usbCheckingPartitions =>
      'NTFS — Verifica partizioni e stato filesystem...';

  @override
  String get usbUnmountedHint =>
      'Unità USB OTG non montata (es. NTFS) — tocca per accedere';

  @override
  String get mountButton => 'Monta';

  @override
  String get noReadablePartitionsSnack =>
      'Nessuna partizione FAT32 o NTFS leggibile trovata sull\'unità USB.';

  @override
  String get noStorageDetectedTitle => 'Nessun volume rilevato';

  @override
  String get noStorageDetectedSubtitle =>
      'Trascina giù per aggiornare o collega una cartella con Storage Access Framework.';

  @override
  String get volumeConnected => 'Connesso';

  @override
  String get volumeTapToGrant => 'Tocca per consentire l\'accesso';

  @override
  String get volumeReadOnly => 'Sola lettura';

  @override
  String get volumeUnsupported => 'Non supportato';

  @override
  String get volumeDisconnected => 'Disconnesso';

  @override
  String volumeCapacityStatus(
    String used,
    String total,
    String free,
    String status,
  ) {
    return '$used / $total · $free liberi · $status';
  }

  @override
  String get viewNtfsHealthLink =>
      'Stato NTFS e guida ripristino Windows (chkdsk /f)';

  @override
  String get safelyEjectingTooltip => 'Espulsione sicura...';

  @override
  String get safelyEjectUsbTooltip => 'Espelli USB in sicurezza';

  @override
  String get categoryImages => 'Immagini';

  @override
  String get categoryVideos => 'Video';

  @override
  String get categoryAudio => 'Audio';

  @override
  String get categoryDocuments => 'Documenti';

  @override
  String get categoryDownloads => 'Download';

  @override
  String get categoryApks => 'APK';

  @override
  String get categoryArchives => 'Archivi';

  @override
  String get categoryRecent => 'Recenti';

  @override
  String get recentFilesTitle => 'File recenti';

  @override
  String recentCountCached(int count) {
    return '$count memorizzati';
  }

  @override
  String get favoritesTitle => 'Preferiti';

  @override
  String get largeFilesTitle => 'File grandi';

  @override
  String largeThresholdLabel(int mb) {
    return '>$mb MB';
  }

  @override
  String get recentlyModifiedTitle => 'Modificati di recente';

  @override
  String get analyzeStorageTitle => 'Analizza archiviazione';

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
      other: '$count volumi montati',
      one: '1 volume montato',
    );
    return '$used usati su $total ($free disponibili su $_temp0)';
  }

  @override
  String get ntfsStatusChecking => 'NTFS — Verifica in corso';

  @override
  String get ntfsStatusUnsupported => 'NTFS — Stato non supportato';

  @override
  String get ntfsStatusRecoverableError => 'NTFS — Errore recuperabile';

  @override
  String get ntfsStatusReadOnly => 'NTFS — Sola lettura';

  @override
  String get ntfsStatusReadWrite => 'NTFS — Lettura e scrittura';

  @override
  String get settingsTitle => 'Impostazioni e diagnostica';

  @override
  String get appearanceSection => 'Aspetto';

  @override
  String get themeLabel => 'Tema';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Chiaro';

  @override
  String get themeDark => 'Scuro';

  @override
  String get languageLabel => 'Lingua';

  @override
  String get languageSystemDefault => 'Predefinita di sistema';

  @override
  String get selectLanguageTitle => 'Scegli lingua';

  @override
  String get securityPrivacySection => 'Sicurezza e blocco app';

  @override
  String get appLockTitle => 'Blocco app (PIN)';

  @override
  String get appLockEnabledSubtitle => 'Protetto con PIN';

  @override
  String get appLockEnabledBiometricSubtitle =>
      'Protetto con PIN e impronta digitale';

  @override
  String get appLockDisabledSubtitle =>
      'Richiedi impronta o PIN all\'apertura dell\'app';

  @override
  String get fingerprintUnlockTitle => 'Sblocca con impronta digitale';

  @override
  String get fingerprintUnlockSubtitle =>
      'Usa autenticazione biometrica insieme al PIN di riserva';

  @override
  String get fingerprintUnavailableSubtitle =>
      'Nessuna biometria registrata o sensore non disponibile';

  @override
  String get changePinTitle => 'Cambia PIN / Password';

  @override
  String get changePinSubtitle => 'Aggiorna il tuo PIN di riserva';

  @override
  String get autoLockTimingTitle => 'Blocco automatico';

  @override
  String get autoLockImmediate => 'Immediatamente';

  @override
  String get autoLock30s => 'Dopo 30 secondi';

  @override
  String get autoLockLaunchOnly => 'Solo all\'avvio';

  @override
  String get fileBrowsingSection => 'Navigazione file';

  @override
  String get showHiddenFilesTitle => 'Mostra file nascosti';

  @override
  String get showHiddenFilesSubtitle =>
      'Mostra file e cartelle che iniziano con \".\"';

  @override
  String get largeFileThresholdTitle => 'Soglia file grandi';

  @override
  String largeFileThresholdSubtitle(int mb) {
    return 'Evidenzia i file più grandi di $mb MB';
  }

  @override
  String mbUnit(int mb) {
    return '$mb MB';
  }

  @override
  String get permissionsUsbSection => 'Permessi Android e USB Host';

  @override
  String get allFilesAccessInternalTitle => 'Accesso a tutti i file (Interno)';

  @override
  String get grantedLabel => 'Concesso';

  @override
  String get notGrantedInternalSubtitle =>
      'Non concesso — richiesto per gestire tutte le cartelle interne';

  @override
  String get grantButton => 'Concedi';

  @override
  String get usbHostOtgTitle => 'Supporto USB Host OTG';

  @override
  String get usbHostSupportedSubtitle =>
      'L\'hardware supporta USB OTG Mass Storage (BOT)';

  @override
  String get usbHostUnsupportedSubtitle =>
      'Non rilevato nell\'ambiente attuale';

  @override
  String get storageEnginesTitle => 'Motori NTFS e FAT32';

  @override
  String get storageEnginesSubtitle =>
      'I volumi montati dal sistema usano Android SAF; USB OTG usa libaums (Apache-2.0) per FAT32 e libntfs-3g (GPL-2.0+) per NTFS.';

  @override
  String get appLockScreenTitle => 'Ultimate NTFS bloccato';

  @override
  String get appLockScreenSubtitle =>
      'Sblocca con impronta digitale o inserisci il PIN';

  @override
  String get setPinTitle => 'Imposta PIN app';

  @override
  String get setPinSubtitle =>
      'Scegli un PIN da 4 a 8 cifre per proteggere Ultimate NTFS';

  @override
  String get confirmPinTitle => 'Conferma PIN';

  @override
  String get confirmPinSubtitle => 'Reinserisci il PIN per confermare';

  @override
  String get verifyCurrentPinTitle => 'Inserisci PIN attuale';

  @override
  String get verifyToDisableLockSubtitle =>
      'Conferma il PIN per disattivare il blocco app';

  @override
  String get pinDigitRequirementError => 'Il PIN deve contenere da 4 a 8 cifre';

  @override
  String get pinsDoNotMatchError => 'I PIN non corrispondono. Riprova.';

  @override
  String get wrongPinError => 'PIN errato. Riprova.';

  @override
  String wrongPinAttemptsRemaining(int remaining) {
    return 'PIN errato ($remaining tentativi prima dell\'attesa)';
  }

  @override
  String lockoutWaitMessage(int seconds) {
    return 'Troppi tentativi. Riprova tra ${seconds}s';
  }

  @override
  String get useFingerprintButton => 'Usa impronta digitale';

  @override
  String get biometricPromptReason =>
      'Verifica la tua identità per sbloccare Ultimate NTFS';

  @override
  String get biometricVerifyEnableReason =>
      'Scansiona l\'impronta per attivare lo sblocco biometrico';

  @override
  String get biometricVerifyDisableReason =>
      'Verifica la tua identità per disattivare il blocco';

  @override
  String get pinCreatedSnack => 'Blocco con PIN attivato.';

  @override
  String get pinUpdatedSnack => 'PIN aggiornato.';

  @override
  String get appLockDisabledSnack => 'Blocco app disattivato.';

  @override
  String get biometricEnabledSnack => 'Sblocco con impronta attivato.';

  @override
  String get biometricDisabledSnack => 'Sblocco con impronta disattivato.';

  @override
  String get biometricFailedOrCancelledSnack =>
      'Verifica impronta annullata o non disponibile.';

  @override
  String get numpadBackspaceTooltip => 'Cancella cifra';

  @override
  String selectedCountLabel(int count) {
    return '$count selezionati';
  }

  @override
  String get selectAllLabel => 'Seleziona tutto';

  @override
  String get searchInFolderHint => 'Cerca nella cartella...';

  @override
  String itemsCountMeta(String format, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementi',
      one: '1 elemento',
      zero: '0 elementi',
    );
    return '$format · $_temp0';
  }

  @override
  String get searchTooltip => 'Cerca';

  @override
  String get gridViewTooltip => 'Vista griglia';

  @override
  String get listViewTooltip => 'Vista elenco';

  @override
  String get sortByMenu => 'Ordina per...';

  @override
  String get refreshMenu => 'Aggiorna';

  @override
  String get safelyEjectUsbMenu => 'Espelli USB in sicurezza';

  @override
  String get usbDisconnectedBanner =>
      'Unità USB disconnessa. Torna alla home o ricollega il dispositivo.';

  @override
  String mountedReadOnlyBanner(String format) {
    return 'Montato in sola lettura ($format). La copia funziona; le modifiche sono disabilitate.';
  }

  @override
  String get recoveryAction => 'Ripristino';

  @override
  String get noMatchingFilesTitle => 'Nessun file corrispondente';

  @override
  String get folderEmptyTitle => 'Questa cartella è vuota';

  @override
  String get tryDifferentKeyword => 'Prova una parola chiave diversa.';

  @override
  String get noFilesInDirectory => 'Nessun file in questa directory.';

  @override
  String get emptyFolderActionHint =>
      'Tocca + per creare una cartella o incollare elementi qui.';

  @override
  String get newFolderButton => 'Nuova cartella';

  @override
  String get newButtonTooltip => 'Nuovo';

  @override
  String get copiedToClipboardMoveSnack =>
      'Pronto per spostare. Apri la destinazione e tocca Incolla qui.';

  @override
  String get copiedToClipboardCopySnack =>
      'Copiato. Apri la destinazione e tocca Incolla qui.';

  @override
  String get sourceDriveDisconnectedSnack =>
      'L\'unità di origine non è più connessa.';

  @override
  String get newFolderMenu => 'Nuova cartella';

  @override
  String get newEmptyFileMenu => 'Nuovo file vuoto';

  @override
  String get createFolderTitle => 'Crea cartella';

  @override
  String get folderNameHint => 'Nome cartella';

  @override
  String get createButton => 'Crea';

  @override
  String get createFileTitle => 'Crea file';

  @override
  String get fileNameHint => 'note.txt';

  @override
  String get renameTitle => 'Rinomina';

  @override
  String get deletePermanentlyTitle => 'Eliminare definitivamente?';

  @override
  String deletePermanentlyMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementi selezionati',
      one: '1 elemento selezionato',
    );
    return 'Eliminare definitivamente $_temp0? L\'operazione è irreversibile.';
  }

  @override
  String get cancelButton => 'Annulla';

  @override
  String get deleteButton => 'Elimina';

  @override
  String get compressToZipTitle => 'Comprimi in ZIP';

  @override
  String get compressButton => 'Comprimi';

  @override
  String get selectFilesToShareSnack =>
      'Seleziona uno o più file da condividere.';

  @override
  String get folderLabel => 'Cartella';

  @override
  String get propertiesPreviewMenu => 'Proprietà e anteprima';

  @override
  String get moreActionsTooltip => 'Altre azioni';

  @override
  String get sortFilesByTitle => 'Ordina file per';

  @override
  String get sortFieldName => 'Nome';

  @override
  String get sortFieldSize => 'Dimensione';

  @override
  String get sortFieldDateModified => 'Data modifica';

  @override
  String get sortFieldType => 'Tipo';

  @override
  String get ascendingOrderTitle => 'Ordine crescente';

  @override
  String get copyAction => 'Copia';

  @override
  String get moveAction => 'Sposta';

  @override
  String get zipAction => 'ZIP';

  @override
  String get shareAction => 'Condividi';

  @override
  String get detailsAction => 'Dettagli';

  @override
  String get refreshTooltip => 'Aggiorna';

  @override
  String noItemsInCategoryTitle(String category) {
    return 'Nessun elemento in $category';
  }

  @override
  String get categoryEmptyMessage =>
      'Gli elementi appaiono qui se presenti su Android e con i permessi concessi.';

  @override
  String get copyToAnotherDriveTooltip => 'Copia in altra cartella o USB';

  @override
  String copiedItemReadySnack(String name) {
    return '\"$name\" copiato. Apri la destinazione e tocca Incolla qui.';
  }

  @override
  String get couldNotLoadStorageTitle =>
      'Impossibile caricare l\'archiviazione';

  @override
  String get retryButton => 'Riprova';

  @override
  String get removeFromFavoritesTooltip => 'Rimuovi dai preferiti';

  @override
  String get addToFavoritesTooltip => 'Aggiungi ai preferiti';

  @override
  String get editFileContentsLabel => 'Modifica contenuto file';

  @override
  String get savingLabel => 'Salvataggio...';

  @override
  String get saveToDriveLabel => 'Salva su unità';

  @override
  String savedFileToDriveSnack(String name, String size, String format) {
    return '$name ($size) salvato su $format.';
  }

  @override
  String saveFailedSnack(String error) {
    return 'Salvataggio fallito: $error';
  }

  @override
  String couldNotCalculateSizeSnack(String error) {
    return 'Impossibile calcolare dimensione: $error';
  }

  @override
  String previewUnavailable(String error) {
    return 'Anteprima non disponibile: $error';
  }

  @override
  String get metadataStorageLabel => 'Unità';

  @override
  String get metadataPathLabel => 'Percorso';

  @override
  String get metadataTypeLabel => 'Tipo';

  @override
  String get metadataGenericFileType => 'File';

  @override
  String metadataExtFileType(String ext) {
    return 'File $ext';
  }

  @override
  String get metadataSizeLabel => 'Dimensione';

  @override
  String metadataSizeBytes(String formatted, int bytes) {
    return '$formatted ($bytes byte)';
  }

  @override
  String get metadataTapCalculate => 'Tocca Calcola sotto';

  @override
  String get metadataModifiedLabel => 'Modificato';

  @override
  String get metadataAccessLabel => 'Accesso';

  @override
  String get metadataAccessReadOnly => 'Sola lettura';

  @override
  String get metadataAccessReadWrite => 'Lettura / Scrittura';

  @override
  String get editFileButton => 'Modifica file';

  @override
  String get calculatingLabel => 'Calcolo...';

  @override
  String get calculateSizeButton => 'Calcola dimensione';

  @override
  String get openWithButton => 'Apri con';

  @override
  String get extractZipButton => 'Estrai ZIP';

  @override
  String get transferInProgressTitle => 'Trasferimento o salvataggio in corso';

  @override
  String get transferInProgressMessage =>
      'È in corso un trasferimento o salvataggio. Attendi il completamento o annulla prima di espellere l\'USB.';

  @override
  String get keepMountedButton => 'Mantieni montato';

  @override
  String get cancelTransferButton => 'Annulla trasferimento';

  @override
  String safeEjectSuccessSnack(String label) {
    return '\"$label\" smontato in sicurezza e cache svuotata. Puoi scollegare il cavo o toccare Monta.';
  }

  @override
  String safeEjectFailedSnack(String error) {
    return 'Espulsione fallita: $error';
  }

  @override
  String driverDiagnosticLabel(String detail) {
    return 'Diagnostica driver: $detail';
  }

  @override
  String get windowsChkdskTitle => 'Controllo Windows (Consigliato)';

  @override
  String get windowsChkdskSteps =>
      'Collega questa unità USB a un PC Windows, apri Prompt dei comandi (Admin), esegui (sostituendo X: con la lettera) e usa \"Rimozione sicura dell\'hardware\":';

  @override
  String get windowsFastStartupTitle =>
      'Disattiva Avvio rapido / Arresto completo';

  @override
  String get windowsFastStartupSteps =>
      '1. Su Windows: Pannello di controllo -> Opzioni risparmio energia -> Specifica comportamento pulsanti -> deseleziona \"Attiva avvio rapido\".\n2. Collega il disco, riavvia o esegui l\'arresto completo sotto e poi espelli in sicurezza:';

  @override
  String get closeButton => 'Chiudi';

  @override
  String get ntfsHealthyRwExplanation =>
      'Questo volume NTFS ha superato i controlli ed è montato con Lettura e Scrittura complete. Usa sempre l\'espulsione sicura prima di scollegare il cavo USB.';

  @override
  String get ntfsHealthyRoExplanation =>
      'Questo volume NTFS è montato in sola lettura. Lettura e copia funzionano in sicurezza.';

  @override
  String get ntfsDirtyVolumeExplanation =>
      'Il dirty bit NTFS (\$Volume) è attivo. La scrittura è bloccata per prevenire perdite di dati. Copia i tuoi file in sicurezza.';

  @override
  String get ntfsDirtyLogExplanation =>
      'Il journal NTFS \$LogFile indica una rimozione errata senza smontaggio pulito su Windows. Montato in sola lettura.';

  @override
  String get ntfsFastStartupExplanation =>
      'Rilevata ibernazione Windows (hiberfil.sys), Avvio rapido o cache NTFS pendente. Montato in sola lettura.';

  @override
  String get ntfsCorruptExplanation =>
      'Rilevati errori strutturali NTFS (\$MFT/\$MFTMirr o \$LogFile). Riparazioni automatiche distruttive disattivate. Copia i file e ripara su Windows.';

  @override
  String get ntfsCheckingExplanation =>
      'Verifica integrità volume NTFS e partizioni...';

  @override
  String get ntfsUnsupportedExplanation =>
      'Questo volume NTFS è in uno stato non supportato o bloccato in scrittura da hardware.';

  @override
  String get copyCommandTooltip => 'Copia comando';

  @override
  String copiedCommandSnack(String command) {
    return '\"$command\" copiato';
  }

  @override
  String get fileExistsTitle => 'Il file esiste già';

  @override
  String fileExistsMessage(String fileName) {
    return '\"$fileName\" esiste già nella cartella di destinazione.';
  }

  @override
  String existingSizeLabel(String size) {
    return 'Dimensione attuale: $size';
  }

  @override
  String incomingSizeLabel(String size) {
    return 'Dimensione in arrivo: $size';
  }

  @override
  String get applyToAllConflictsLabel => 'Applica ai conflitti rimanenti';

  @override
  String get skipButton => 'Salta';

  @override
  String get keepBothButton => 'Tieni entrambi';

  @override
  String get replaceButton => 'Sostituisci';

  @override
  String get copyingFilesLabel => 'Copia dei file';

  @override
  String get movingFilesLabel => 'Spostamento file';

  @override
  String get compressingZipLabel => 'Compressione ZIP';

  @override
  String get extractingZipLabel => 'Estrazione ZIP';

  @override
  String clipboardMoveStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementi',
      one: '1 elemento',
    );
    return 'Sposta $_temp0 in $target';
  }

  @override
  String clipboardCopyStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementi',
      one: '1 elemento',
    );
    return 'Copia $_temp0 in $target';
  }

  @override
  String get readOnlyButton => 'Sola lettura';

  @override
  String get pasteHereButton => 'Incolla qui';

  @override
  String transferMovedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementi spostati',
      one: '1 elemento spostato',
    );
    return '$_temp0.';
  }

  @override
  String transferCopiedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementi copiati',
      one: '1 elemento copiato',
    );
    return '$_temp0.';
  }

  @override
  String transferCreatedSnack(String name) {
    return 'Creato $name.';
  }

  @override
  String transferExtractedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count file estratti',
      one: '1 file estratto',
    );
    return '$_temp0.';
  }

  @override
  String get unavailableLabel => 'Non disponibile';

  @override
  String get unknownLabel => 'Sconosciuto';
}
