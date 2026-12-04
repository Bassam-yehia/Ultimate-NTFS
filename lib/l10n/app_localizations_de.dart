// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Ultimate NTFS';

  @override
  String get refreshStorageTooltip => 'Speicher aktualisieren';

  @override
  String get settingsDiagnosticsTooltip => 'Einstellungen & Diagnose';

  @override
  String get storageSectionTitle => 'Speicher';

  @override
  String get linkFolderLabel => 'Ordner verknüpfen';

  @override
  String get categoriesSectionTitle => 'Kategorien';

  @override
  String get quickAccessSectionTitle => 'Schnellzugriff';

  @override
  String get allFilesAccessNeeded => 'Zugriff auf alle Dateien erforderlich';

  @override
  String get allFilesAccessMessage =>
      'Erlaube den Zugriff zum Durchsuchen und Verwalten interner Ordner.';

  @override
  String get allowButton => 'Erlauben';

  @override
  String get usbUaspOnlyWarning => 'Nur-UASP-Modus erkannt (BOT erforderlich)';

  @override
  String get usbCheckingPartitions =>
      'NTFS — Partitionen & Dateisystem werden geprüft...';

  @override
  String get usbUnmountedHint =>
      'Nicht eingebundenes USB-OTG-Laufwerk (z. B. NTFS) — zum Öffnen tippen';

  @override
  String get mountButton => 'Einbinden';

  @override
  String get noReadablePartitionsSnack =>
      'Keine lesbaren FAT32- oder NTFS-Partitionen auf dem USB-Laufwerk gefunden.';

  @override
  String get noStorageDetectedTitle => 'Keine Speicherlaufwerke erkannt';

  @override
  String get noStorageDetectedSubtitle =>
      'Zum Aktualisieren nach unten ziehen oder einen Ordner per SAF verknüpfen.';

  @override
  String get volumeConnected => 'Verbunden';

  @override
  String get volumeTapToGrant => 'Tippen für Zugriffsfreigabe';

  @override
  String get volumeReadOnly => 'Schreibgeschützt';

  @override
  String get volumeUnsupported => 'Nicht unterstützt';

  @override
  String get volumeDisconnected => 'Getrennt';

  @override
  String volumeCapacityStatus(
    String used,
    String total,
    String free,
    String status,
  ) {
    return '$used / $total · $free frei · $status';
  }

  @override
  String get viewNtfsHealthLink =>
      'NTFS-Zustand & Windows-Reparaturanleitung anzeigen (chkdsk /f)';

  @override
  String get safelyEjectingTooltip => 'Sicher auswerfen...';

  @override
  String get safelyEjectUsbTooltip => 'USB sicher auswerfen';

  @override
  String get categoryImages => 'Bilder';

  @override
  String get categoryVideos => 'Videos';

  @override
  String get categoryAudio => 'Audio';

  @override
  String get categoryDocuments => 'Dokumente';

  @override
  String get categoryDownloads => 'Downloads';

  @override
  String get categoryApks => 'APKs';

  @override
  String get categoryArchives => 'Archive';

  @override
  String get categoryRecent => 'Zuletzt';

  @override
  String get recentFilesTitle => 'Letzte Dateien';

  @override
  String recentCountCached(int count) {
    return '$count zwischengespeichert';
  }

  @override
  String get favoritesTitle => 'Favoriten';

  @override
  String get largeFilesTitle => 'Große Dateien';

  @override
  String largeThresholdLabel(int mb) {
    return '>$mb MB';
  }

  @override
  String get recentlyModifiedTitle => 'Kürzlich geändert';

  @override
  String get analyzeStorageTitle => 'Speicher analysieren';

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
      other: '$count eingebundenen Volumes',
      one: '1 eingebundenen Volume',
    );
    return '$used von $total belegt ($free verfügbar auf $_temp0)';
  }

  @override
  String get ntfsStatusChecking => 'NTFS — Prüfung läuft';

  @override
  String get ntfsStatusUnsupported => 'NTFS — Nicht unterstützter Zustand';

  @override
  String get ntfsStatusRecoverableError => 'NTFS — Behebbarer Fehler';

  @override
  String get ntfsStatusReadOnly => 'NTFS — Schreibgeschützt';

  @override
  String get ntfsStatusReadWrite => 'NTFS — Lesen & Schreiben';

  @override
  String get settingsTitle => 'Einstellungen & Diagnose';

  @override
  String get appearanceSection => 'Erscheinungsbild';

  @override
  String get themeLabel => 'Design';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get languageLabel => 'Sprache';

  @override
  String get languageSystemDefault => 'Systemstandard';

  @override
  String get selectLanguageTitle => 'Sprache wählen';

  @override
  String get securityPrivacySection => 'Sicherheit & App-Sperre';

  @override
  String get appLockTitle => 'App-Sperre (PIN)';

  @override
  String get appLockEnabledSubtitle => 'Mit PIN geschützt';

  @override
  String get appLockEnabledBiometricSubtitle =>
      'Mit PIN & Fingerabdruck geschützt';

  @override
  String get appLockDisabledSubtitle =>
      'Fingerabdruck oder PIN beim Öffnen der App anfordern';

  @override
  String get fingerprintUnlockTitle => 'Mit Fingerabdruck entsperren';

  @override
  String get fingerprintUnlockSubtitle =>
      'Biometrie zusätzlich zu deiner Backup-PIN nutzen';

  @override
  String get fingerprintUnavailableSubtitle =>
      'Kein Fingerabdruck registriert oder Sensor nicht verfügbar';

  @override
  String get changePinTitle => 'PIN / Passwort ändern';

  @override
  String get changePinSubtitle => 'Backup-Entsperr-PIN aktualisieren';

  @override
  String get autoLockTimingTitle => 'Automatische Sperre';

  @override
  String get autoLockImmediate => 'Sofort';

  @override
  String get autoLock30s => 'Nach 30 Sekunden';

  @override
  String get autoLockLaunchOnly => 'Nur beim App-Start';

  @override
  String get fileBrowsingSection => 'Dateibrowser';

  @override
  String get showHiddenFilesTitle => 'Versteckte Dateien anzeigen';

  @override
  String get showHiddenFilesSubtitle =>
      'Dateien und Ordner mit \".\" am Anfang anzeigen';

  @override
  String get largeFileThresholdTitle => 'Schwellenwert für große Dateien';

  @override
  String largeFileThresholdSubtitle(int mb) {
    return 'Dateien größer als $mb MB hervorheben';
  }

  @override
  String mbUnit(int mb) {
    return '$mb MB';
  }

  @override
  String get permissionsUsbSection =>
      'Android-Berechtigungen & USB-Host-Status';

  @override
  String get allFilesAccessInternalTitle => 'Zugriff auf alle Dateien (Intern)';

  @override
  String get grantedLabel => 'Erteilt';

  @override
  String get notGrantedInternalSubtitle =>
      'Nicht erteilt — für vollständige interne Ordnerverwaltung nötig';

  @override
  String get grantButton => 'Erteilen';

  @override
  String get usbHostOtgTitle => 'Android USB-Host-OTG-Unterstützung';

  @override
  String get usbHostSupportedSubtitle =>
      'Hardware unterstützt USB-OTG-Massenspeicher (BOT)';

  @override
  String get usbHostUnsupportedSubtitle =>
      'In aktueller Umgebung nicht erkannt';

  @override
  String get storageEnginesTitle => 'NTFS- & FAT32-Treiber';

  @override
  String get storageEnginesSubtitle =>
      'Vom OS eingebundene Laufwerke nutzen Android SAF; USB OTG nutzt libaums (Apache-2.0) für FAT32 und libntfs-3g (GPL-2.0+) für NTFS.';

  @override
  String get appLockScreenTitle => 'Ultimate NTFS gesperrt';

  @override
  String get appLockScreenSubtitle =>
      'Mit Fingerabdruck entsperren oder PIN eingeben';

  @override
  String get setPinTitle => 'App-PIN festlegen';

  @override
  String get setPinSubtitle =>
      'Wähle eine 4- bis 8-stellige PIN zum Schutz von Ultimate NTFS';

  @override
  String get confirmPinTitle => 'PIN bestätigen';

  @override
  String get confirmPinSubtitle => 'PIN zur Bestätigung erneut eingeben';

  @override
  String get verifyCurrentPinTitle => 'Aktuelle PIN eingeben';

  @override
  String get verifyToDisableLockSubtitle =>
      'PIN bestätigen, um App-Sperre zu deaktivieren';

  @override
  String get pinDigitRequirementError => 'PIN muss 4 bis 8 Ziffern lang sein';

  @override
  String get pinsDoNotMatchError => 'PINs stimmen nicht überein.';

  @override
  String get wrongPinError => 'Falsche PIN. Bitte erneut versuchen.';

  @override
  String wrongPinAttemptsRemaining(int remaining) {
    return 'Falsche PIN (noch $remaining Versuche bis zur Wartezeit)';
  }

  @override
  String lockoutWaitMessage(int seconds) {
    return 'Zu viele Versuche. Erneut in ${seconds}s versuchen';
  }

  @override
  String get useFingerprintButton => 'Fingerabdruck verwenden';

  @override
  String get biometricPromptReason =>
      'Identität bestätigen, um Ultimate NTFS zu entsperren';

  @override
  String get biometricVerifyEnableReason =>
      'Fingerabdruck scannen, um biometrisches Entsperren zu aktivieren';

  @override
  String get biometricVerifyDisableReason =>
      'Identität bestätigen, um App-Sperre zu deaktivieren';

  @override
  String get pinCreatedSnack => 'App-Sperre mit PIN aktiviert.';

  @override
  String get pinUpdatedSnack => 'App-PIN aktualisiert.';

  @override
  String get appLockDisabledSnack => 'App-Sperre deaktiviert.';

  @override
  String get biometricEnabledSnack => 'Fingerabdruck-Entsperrung aktiviert.';

  @override
  String get biometricDisabledSnack => 'Fingerabdruck-Entsperrung deaktiviert.';

  @override
  String get biometricFailedOrCancelledSnack =>
      'Fingerabdruckprüfung abgebrochen oder nicht verfügbar.';

  @override
  String get numpadBackspaceTooltip => 'Ziffer löschen';

  @override
  String selectedCountLabel(int count) {
    return '$count ausgewählt';
  }

  @override
  String get selectAllLabel => 'Alle auswählen';

  @override
  String get searchInFolderHint => 'Im Ordner suchen...';

  @override
  String itemsCountMeta(String format, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Elemente',
      one: '1 Element',
      zero: '0 Elemente',
    );
    return '$format · $_temp0';
  }

  @override
  String get searchTooltip => 'Suchen';

  @override
  String get gridViewTooltip => 'Rasteransicht';

  @override
  String get listViewTooltip => 'Listenansicht';

  @override
  String get sortByMenu => 'Sortieren nach...';

  @override
  String get refreshMenu => 'Aktualisieren';

  @override
  String get safelyEjectUsbMenu => 'USB sicher auswerfen';

  @override
  String get usbDisconnectedBanner =>
      'USB-Laufwerk getrennt. Zur Startseite zurückkehren oder neu verbinden.';

  @override
  String mountedReadOnlyBanner(String format) {
    return 'Schreibgeschützt eingebunden ($format). Kopieren möglich; Änderungen deaktiviert.';
  }

  @override
  String get recoveryAction => 'Wiederherstellung';

  @override
  String get noMatchingFilesTitle => 'Keine passenden Dateien';

  @override
  String get folderEmptyTitle => 'Dieser Ordner ist leer';

  @override
  String get tryDifferentKeyword => 'Versuche ein anderes Suchwort.';

  @override
  String get noFilesInDirectory => 'Keine Dateien in diesem Verzeichnis.';

  @override
  String get emptyFolderActionHint =>
      'Tippe auf +, um einen Ordner zu erstellen oder Elemente einzufügen.';

  @override
  String get newFolderButton => 'Neuer Ordner';

  @override
  String get newButtonTooltip => 'Neu';

  @override
  String get copiedToClipboardMoveSnack =>
      'Bereit zum Verschieben. Zielordner öffnen und Hier einfügen wählen.';

  @override
  String get copiedToClipboardCopySnack =>
      'Kopiert. Zielordner öffnen und Hier einfügen wählen.';

  @override
  String get sourceDriveDisconnectedSnack =>
      'Quelllaufwerk ist nicht mehr verbunden.';

  @override
  String get newFolderMenu => 'Neuer Ordner';

  @override
  String get newEmptyFileMenu => 'Neue leere Datei';

  @override
  String get createFolderTitle => 'Ordner erstellen';

  @override
  String get folderNameHint => 'Ordnername';

  @override
  String get createButton => 'Erstellen';

  @override
  String get createFileTitle => 'Datei erstellen';

  @override
  String get fileNameHint => 'notizen.txt';

  @override
  String get renameTitle => 'Umbenennen';

  @override
  String get deletePermanentlyTitle => 'Endgültig löschen?';

  @override
  String deletePermanentlyMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ausgewählte Elemente',
      one: '1 ausgewähltes Element',
    );
    return '$_temp0 endgültig löschen? Dies kann nicht rückgängig gemacht werden.';
  }

  @override
  String get cancelButton => 'Abbrechen';

  @override
  String get deleteButton => 'Löschen';

  @override
  String get compressToZipTitle => 'Als ZIP komprimieren';

  @override
  String get compressButton => 'Komprimieren';

  @override
  String get selectFilesToShareSnack =>
      'Wähle eine oder mehrere Dateien zum Teilen aus.';

  @override
  String get folderLabel => 'Ordner';

  @override
  String get propertiesPreviewMenu => 'Eigenschaften & Vorschau';

  @override
  String get moreActionsTooltip => 'Weitere Aktionen';

  @override
  String get sortFilesByTitle => 'Dateien sortieren nach';

  @override
  String get sortFieldName => 'Name';

  @override
  String get sortFieldSize => 'Größe';

  @override
  String get sortFieldDateModified => 'Änderungsdatum';

  @override
  String get sortFieldType => 'Typ';

  @override
  String get ascendingOrderTitle => 'Aufsteigend';

  @override
  String get copyAction => 'Kopieren';

  @override
  String get moveAction => 'Verschieben';

  @override
  String get zipAction => 'ZIP';

  @override
  String get shareAction => 'Teilen';

  @override
  String get detailsAction => 'Details';

  @override
  String get refreshTooltip => 'Aktualisieren';

  @override
  String noItemsInCategoryTitle(String category) {
    return 'Keine Elemente in $category';
  }

  @override
  String get categoryEmptyMessage =>
      'Elemente erscheinen hier, wenn sie auf dem Gerät und freigegeben sind.';

  @override
  String get copyToAnotherDriveTooltip => 'In anderen Ordner oder USB kopieren';

  @override
  String copiedItemReadySnack(String name) {
    return '\"$name\" kopiert. Ziel öffnen und Hier einfügen tippen.';
  }

  @override
  String get couldNotLoadStorageTitle => 'Speicher konnte nicht geladen werden';

  @override
  String get retryButton => 'Erneut versuchen';

  @override
  String get removeFromFavoritesTooltip => 'Aus Favoriten entfernen';

  @override
  String get addToFavoritesTooltip => 'Zu Favoriten hinzufügen';

  @override
  String get editFileContentsLabel => 'Dateiinhalt bearbeiten';

  @override
  String get savingLabel => 'Speichern...';

  @override
  String get saveToDriveLabel => 'Auf Laufwerk speichern';

  @override
  String savedFileToDriveSnack(String name, String size, String format) {
    return '$name ($size) auf $format gespeichert.';
  }

  @override
  String saveFailedSnack(String error) {
    return 'Speichern fehlgeschlagen: $error';
  }

  @override
  String couldNotCalculateSizeSnack(String error) {
    return 'Größe konnte nicht berechnet werden: $error';
  }

  @override
  String previewUnavailable(String error) {
    return 'Vorschau nicht verfügbar: $error';
  }

  @override
  String get metadataStorageLabel => 'Speicher';

  @override
  String get metadataPathLabel => 'Pfad';

  @override
  String get metadataTypeLabel => 'Typ';

  @override
  String get metadataGenericFileType => 'Datei';

  @override
  String metadataExtFileType(String ext) {
    return '$ext-Datei';
  }

  @override
  String get metadataSizeLabel => 'Größe';

  @override
  String metadataSizeBytes(String formatted, int bytes) {
    return '$formatted ($bytes Bytes)';
  }

  @override
  String get metadataTapCalculate => 'Unten auf Berechnen tippen';

  @override
  String get metadataModifiedLabel => 'Geändert';

  @override
  String get metadataAccessLabel => 'Zugriff';

  @override
  String get metadataAccessReadOnly => 'Schreibgeschützt';

  @override
  String get metadataAccessReadWrite => 'Lesen / Schreiben';

  @override
  String get editFileButton => 'Datei bearbeiten';

  @override
  String get calculatingLabel => 'Berechne...';

  @override
  String get calculateSizeButton => 'Größe berechnen';

  @override
  String get openWithButton => 'Öffnen mit';

  @override
  String get extractZipButton => 'ZIP entpacken';

  @override
  String get transferInProgressTitle =>
      'Übertragung oder Speichervorgang aktiv';

  @override
  String get transferInProgressMessage =>
      'Eine Dateiübertragung oder Speicherung läuft noch. Warte auf Abschluss oder brich sie vor dem Auswerfen ab.';

  @override
  String get keepMountedButton => 'Eingebunden lassen';

  @override
  String get cancelTransferButton => 'Übertragung abbrechen';

  @override
  String safeEjectSuccessSnack(String label) {
    return '\"$label\" sicher ausgehängt & Cache geleert. Kabel sicher abziehen oder Einbinden tippen.';
  }

  @override
  String safeEjectFailedSnack(String error) {
    return 'Sicheres Auswerfen fehlgeschlagen: $error';
  }

  @override
  String driverDiagnosticLabel(String detail) {
    return 'Treiberdiagnose: $detail';
  }

  @override
  String get windowsChkdskTitle => 'Windows-Dateisystemprüfung (Empfohlen)';

  @override
  String get windowsChkdskSteps =>
      'Schließe das USB-Laufwerk an einen Windows-PC an, öffne Eingabeaufforderung (Admin), führe (X: durch Laufwerksbuchstaben ersetzen) aus und wähle \"Hardware sicher entfernen\":';

  @override
  String get windowsFastStartupTitle =>
      'Windows-Schnellstart deaktivieren / Vollständig herunterfahren';

  @override
  String get windowsFastStartupSteps =>
      '1. Windows: Systemsteuerung -> Energieoptionen -> Auswählen, was beim Drücken von Netzschaltern geschehen soll -> \"Schnellstart aktivieren\" abwählen.\n2. Laufwerk verbinden, neu starten oder unten vollständig herunterfahren und sicher entfernen:';

  @override
  String get closeButton => 'Schließen';

  @override
  String get ntfsHealthyRwExplanation =>
      'Dieses NTFS-Volume hat Journal- und Metadatenprüfungen bestanden und ist mit Lese-/Schreibzugriff eingebunden. Immer sicher auswerfen.';

  @override
  String get ntfsHealthyRoExplanation =>
      'Dieses NTFS-Volume ist schreibgeschützt eingebunden. Lesen und Kopieren sind sicher möglich.';

  @override
  String get ntfsDirtyVolumeExplanation =>
      'Das NTFS-\$Volume-Dirty-Bit ist gesetzt. Schreibvorgänge sind zum Schutz vor Datenverlust blockiert. Kopiere Dateien sicher auf das Gerät.';

  @override
  String get ntfsDirtyLogExplanation =>
      'Das NTFS-\$LogFile-Journal weist auf unsauberes Trennen unter Windows hin. Schreibgeschützt eingebunden.';

  @override
  String get ntfsFastStartupExplanation =>
      'Windows-Ruhezustand (hiberfil.sys), Schnellstart oder offener NTFS-Cache erkannt. Schreibgeschützt eingebunden.';

  @override
  String get ntfsCorruptExplanation =>
      'Strukturelle NTFS-Fehler (\$MFT/\$MFTMirr oder \$LogFile) erkannt. Destruktive Reparaturen sind deaktiviert. Dateien sichern und unter Windows reparieren.';

  @override
  String get ntfsCheckingExplanation =>
      'NTFS-Volumezustand und Partitionstabellen werden geprüft...';

  @override
  String get ntfsUnsupportedExplanation =>
      'Dieses NTFS-Volume befindet sich in einem nicht unterstützten oder hardwareseitig schreibgeschützten Zustand.';

  @override
  String get copyCommandTooltip => 'Befehl kopieren';

  @override
  String copiedCommandSnack(String command) {
    return '\"$command\" kopiert';
  }

  @override
  String get fileExistsTitle => 'Datei existiert bereits';

  @override
  String fileExistsMessage(String fileName) {
    return '\"$fileName\" ist im Zielordner bereits vorhanden.';
  }

  @override
  String existingSizeLabel(String size) {
    return 'Vorhandene Größe: $size';
  }

  @override
  String incomingSizeLabel(String size) {
    return 'Neue Größe: $size';
  }

  @override
  String get applyToAllConflictsLabel => 'Auf alle weiteren Konflikte anwenden';

  @override
  String get skipButton => 'Überspringen';

  @override
  String get keepBothButton => 'Beide behalten';

  @override
  String get replaceButton => 'Ersetzen';

  @override
  String get copyingFilesLabel => 'Dateien werden kopiert';

  @override
  String get movingFilesLabel => 'Dateien werden verschoben';

  @override
  String get compressingZipLabel => 'ZIP wird erstellt';

  @override
  String get extractingZipLabel => 'ZIP wird entpackt';

  @override
  String clipboardMoveStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Elemente',
      one: '1 Element',
    );
    return '$_temp0 nach $target verschieben';
  }

  @override
  String clipboardCopyStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Elemente',
      one: '1 Element',
    );
    return '$_temp0 nach $target kopieren';
  }

  @override
  String get readOnlyButton => 'Schreibgeschützt';

  @override
  String get pasteHereButton => 'Hier einfügen';

  @override
  String transferMovedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Elemente verschoben',
      one: '1 Element verschoben',
    );
    return '$_temp0.';
  }

  @override
  String transferCopiedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Elemente kopiert',
      one: '1 Element kopiert',
    );
    return '$_temp0.';
  }

  @override
  String transferCreatedSnack(String name) {
    return '$name erstellt.';
  }

  @override
  String transferExtractedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dateien entpackt',
      one: '1 Datei entpackt',
    );
    return '$_temp0.';
  }

  @override
  String get unavailableLabel => 'Nicht verfügbar';

  @override
  String get unknownLabel => 'Unbekannt';
}
