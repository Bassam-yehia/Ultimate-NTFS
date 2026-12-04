// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Ultimate NTFS';

  @override
  String get refreshStorageTooltip => 'Actualiser le stockage';

  @override
  String get settingsDiagnosticsTooltip => 'Paramètres et diagnostics';

  @override
  String get storageSectionTitle => 'Stockage';

  @override
  String get linkFolderLabel => 'Lier un dossier';

  @override
  String get categoriesSectionTitle => 'Catégories';

  @override
  String get quickAccessSectionTitle => 'Accès rapide';

  @override
  String get allFilesAccessNeeded => 'Accès à tous les fichiers requis';

  @override
  String get allFilesAccessMessage =>
      'Autorisez l\'accès pour parcourir et gérer les dossiers internes.';

  @override
  String get allowButton => 'Autoriser';

  @override
  String get usbUaspOnlyWarning => 'Mode UASP uniquement détecté (BOT requis)';

  @override
  String get usbCheckingPartitions =>
      'NTFS — Vérification des partitions et de l\'intégrité...';

  @override
  String get usbUnmountedHint =>
      'Lecteur USB OTG non monté (ex. NTFS) — appuyez pour accéder';

  @override
  String get mountButton => 'Monter';

  @override
  String get noReadablePartitionsSnack =>
      'Aucune partition FAT32 ou NTFS lisible trouvée sur le lecteur USB.';

  @override
  String get noStorageDetectedTitle => 'Aucun volume de stockage détecté';

  @override
  String get noStorageDetectedSubtitle =>
      'Tirez vers le bas pour actualiser ou liez un dossier via SAF.';

  @override
  String get volumeConnected => 'Connecté';

  @override
  String get volumeTapToGrant => 'Appuyer pour autoriser';

  @override
  String get volumeReadOnly => 'Lecture seule';

  @override
  String get volumeUnsupported => 'Non pris en charge';

  @override
  String get volumeDisconnected => 'Déconnecté';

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
      'Voir l\'état NTFS et le guide Windows (chkdsk /f)';

  @override
  String get safelyEjectingTooltip => 'Éjection sécurisée...';

  @override
  String get safelyEjectUsbTooltip => 'Éjecter l\'USB en toute sécurité';

  @override
  String get categoryImages => 'Images';

  @override
  String get categoryVideos => 'Vidéos';

  @override
  String get categoryAudio => 'Audio';

  @override
  String get categoryDocuments => 'Documents';

  @override
  String get categoryDownloads => 'Téléchargements';

  @override
  String get categoryApks => 'APK';

  @override
  String get categoryArchives => 'Archives';

  @override
  String get categoryRecent => 'Récents';

  @override
  String get recentFilesTitle => 'Fichiers récents';

  @override
  String recentCountCached(int count) {
    return '$count en cache';
  }

  @override
  String get favoritesTitle => 'Favoris';

  @override
  String get largeFilesTitle => 'Fichiers volumineux';

  @override
  String largeThresholdLabel(int mb) {
    return '>$mb Mo';
  }

  @override
  String get recentlyModifiedTitle => 'Modifiés récemment';

  @override
  String get analyzeStorageTitle => 'Analyser le stockage';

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
      other: '$count volumes montés',
      one: '1 volume monté',
    );
    return '$used utilisés sur $total ($free disponibles sur $_temp0)';
  }

  @override
  String get ntfsStatusChecking => 'NTFS — Vérification';

  @override
  String get ntfsStatusUnsupported => 'NTFS — État non pris en charge';

  @override
  String get ntfsStatusRecoverableError => 'NTFS — Erreur récupérable';

  @override
  String get ntfsStatusReadOnly => 'NTFS — Lecture seule';

  @override
  String get ntfsStatusReadWrite => 'NTFS — Lecture et écriture';

  @override
  String get settingsTitle => 'Paramètres et diagnostics';

  @override
  String get appearanceSection => 'Apparence';

  @override
  String get themeLabel => 'Thème';

  @override
  String get themeSystem => 'Système';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeDark => 'Sombre';

  @override
  String get languageLabel => 'Langue';

  @override
  String get languageSystemDefault => 'Par défaut du système';

  @override
  String get selectLanguageTitle => 'Choisir la langue';

  @override
  String get securityPrivacySection => 'Sécurité et verrouillage';

  @override
  String get appLockTitle => 'Verrouillage de l\'app (PIN)';

  @override
  String get appLockEnabledSubtitle => 'Protégé par code PIN';

  @override
  String get appLockEnabledBiometricSubtitle =>
      'Protégé par code PIN et empreinte digitale';

  @override
  String get appLockDisabledSubtitle =>
      'Exiger l\'empreinte ou le PIN à l\'ouverture';

  @override
  String get fingerprintUnlockTitle => 'Déverrouiller par empreinte';

  @override
  String get fingerprintUnlockSubtitle =>
      'Utiliser la biométrie avec votre code PIN de secours';

  @override
  String get fingerprintUnavailableSubtitle =>
      'Aucune empreinte enregistrée ou capteur indisponible';

  @override
  String get changePinTitle => 'Modifier le code PIN / Mot de passe';

  @override
  String get changePinSubtitle => 'Mettre à jour votre code PIN de secours';

  @override
  String get autoLockTimingTitle => 'Délai de verrouillage automatique';

  @override
  String get autoLockImmediate => 'Immédiatement';

  @override
  String get autoLock30s => 'Après 30 secondes';

  @override
  String get autoLockLaunchOnly => 'Au lancement uniquement';

  @override
  String get fileBrowsingSection => 'Navigation';

  @override
  String get showHiddenFilesTitle => 'Afficher les fichiers cachés';

  @override
  String get showHiddenFilesSubtitle =>
      'Afficher les fichiers et dossiers commençant par \".\"';

  @override
  String get largeFileThresholdTitle => 'Seuil de fichier volumineux';

  @override
  String largeFileThresholdSubtitle(int mb) {
    return 'Signaler les fichiers supérieurs à $mb Mo';
  }

  @override
  String mbUnit(int mb) {
    return '$mb Mo';
  }

  @override
  String get permissionsUsbSection => 'Autorisations Android et USB Host';

  @override
  String get allFilesAccessInternalTitle =>
      'Accès complet aux fichiers (Interne)';

  @override
  String get grantedLabel => 'Accordé';

  @override
  String get notGrantedInternalSubtitle =>
      'Non accordé — requis pour gérer les dossiers internes';

  @override
  String get grantButton => 'Accorder';

  @override
  String get usbHostOtgTitle => 'Prise en charge USB Host OTG';

  @override
  String get usbHostSupportedSubtitle =>
      'Le matériel prend en charge USB OTG Mass Storage (BOT)';

  @override
  String get usbHostUnsupportedSubtitle =>
      'Non détecté dans l\'environnement actuel';

  @override
  String get storageEnginesTitle => 'Moteurs NTFS et FAT32';

  @override
  String get storageEnginesSubtitle =>
      'Les lecteurs montés par l\'OS utilisent Android SAF ; l\'USB OTG utilise libaums (Apache-2.0) pour FAT32 et libntfs-3g (GPL-2.0+) pour NTFS.';

  @override
  String get appLockScreenTitle => 'Ultimate NTFS verrouillé';

  @override
  String get appLockScreenSubtitle => 'Déverrouillez par empreinte ou code PIN';

  @override
  String get setPinTitle => 'Définir le code PIN';

  @override
  String get setPinSubtitle =>
      'Choisissez un code PIN de 4 à 8 chiffres pour protéger l\'app';

  @override
  String get confirmPinTitle => 'Confirmer le code PIN';

  @override
  String get confirmPinSubtitle => 'Saisissez de nouveau le code PIN';

  @override
  String get verifyCurrentPinTitle => 'Saisissez le PIN actuel';

  @override
  String get verifyToDisableLockSubtitle =>
      'Confirmez votre PIN pour désactiver le verrouillage';

  @override
  String get pinDigitRequirementError =>
      'Le PIN doit contenir entre 4 et 8 chiffres';

  @override
  String get pinsDoNotMatchError => 'Les codes PIN ne correspondent pas.';

  @override
  String get wrongPinError => 'Code PIN incorrect. Réessayez.';

  @override
  String wrongPinAttemptsRemaining(int remaining) {
    return 'PIN incorrect ($remaining tentatives restantes avant pause)';
  }

  @override
  String lockoutWaitMessage(int seconds) {
    return 'Trop de tentatives. Réessayez dans ${seconds}s';
  }

  @override
  String get useFingerprintButton => 'Utiliser l\'empreinte';

  @override
  String get biometricPromptReason =>
      'Vérifiez votre identité pour déverrouiller Ultimate NTFS';

  @override
  String get biometricVerifyEnableReason =>
      'Scannez votre empreinte pour activer le déverrouillage';

  @override
  String get biometricVerifyDisableReason =>
      'Vérifiez votre identité pour désactiver le verrouillage';

  @override
  String get pinCreatedSnack => 'Verrouillage par PIN activé.';

  @override
  String get pinUpdatedSnack => 'Code PIN mis à jour.';

  @override
  String get appLockDisabledSnack => 'Verrouillage désactivé.';

  @override
  String get biometricEnabledSnack => 'Déverrouillage par empreinte activé.';

  @override
  String get biometricDisabledSnack =>
      'Déverrouillage par empreinte désactivé.';

  @override
  String get biometricFailedOrCancelledSnack =>
      'Vérification par empreinte annulée ou indisponible.';

  @override
  String get numpadBackspaceTooltip => 'Effacer le chiffre';

  @override
  String selectedCountLabel(int count) {
    return '$count sélectionnés';
  }

  @override
  String get selectAllLabel => 'Tout sélectionner';

  @override
  String get searchInFolderHint => 'Rechercher dans le dossier...';

  @override
  String itemsCountMeta(String format, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments',
      one: '1 élément',
      zero: '0 élément',
    );
    return '$format · $_temp0';
  }

  @override
  String get searchTooltip => 'Rechercher';

  @override
  String get gridViewTooltip => 'Vue grille';

  @override
  String get listViewTooltip => 'Vue liste';

  @override
  String get sortByMenu => 'Trier par...';

  @override
  String get refreshMenu => 'Actualiser';

  @override
  String get safelyEjectUsbMenu => 'Éjecter l\'USB en toute sécurité';

  @override
  String get usbDisconnectedBanner =>
      'Lecteur USB déconnecté. Revenez à l\'accueil ou reconnectez-le.';

  @override
  String mountedReadOnlyBanner(String format) {
    return 'Monté en lecture seule ($format). La copie reste possible ; les modifications sont désactivées.';
  }

  @override
  String get recoveryAction => 'Récupération';

  @override
  String get noMatchingFilesTitle => 'Aucun fichier correspondant';

  @override
  String get folderEmptyTitle => 'Ce dossier est vide';

  @override
  String get tryDifferentKeyword => 'Essayez un autre mot-clé.';

  @override
  String get noFilesInDirectory => 'Aucun fichier dans ce répertoire.';

  @override
  String get emptyFolderActionHint =>
      'Appuyez sur + pour créer un dossier ou coller ici.';

  @override
  String get newFolderButton => 'Nouveau dossier';

  @override
  String get newButtonTooltip => 'Nouveau';

  @override
  String get copiedToClipboardMoveSnack =>
      'Prêt à déplacer. Ouvrez la destination et appuyez sur Coller ici.';

  @override
  String get copiedToClipboardCopySnack =>
      'Copié. Ouvrez la destination et appuyez sur Coller ici.';

  @override
  String get sourceDriveDisconnectedSnack =>
      'Le lecteur source n\'est plus connecté.';

  @override
  String get newFolderMenu => 'Nouveau dossier';

  @override
  String get newEmptyFileMenu => 'Nouveau fichier vide';

  @override
  String get createFolderTitle => 'Créer un dossier';

  @override
  String get folderNameHint => 'Nom du dossier';

  @override
  String get createButton => 'Créer';

  @override
  String get createFileTitle => 'Créer un fichier';

  @override
  String get fileNameHint => 'notes.txt';

  @override
  String get renameTitle => 'Renommer';

  @override
  String get deletePermanentlyTitle => 'Supprimer définitivement ?';

  @override
  String deletePermanentlyMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments sélectionnés',
      one: '1 élément sélectionné',
    );
    return 'Supprimer définitivement $_temp0 ? Cette action est irréversible.';
  }

  @override
  String get cancelButton => 'Annuler';

  @override
  String get deleteButton => 'Supprimer';

  @override
  String get compressToZipTitle => 'Compresser en ZIP';

  @override
  String get compressButton => 'Compresser';

  @override
  String get selectFilesToShareSnack =>
      'Sélectionnez un ou plusieurs fichiers à partager.';

  @override
  String get folderLabel => 'Dossier';

  @override
  String get propertiesPreviewMenu => 'Propriétés et aperçu';

  @override
  String get moreActionsTooltip => 'Plus d\'actions';

  @override
  String get sortFilesByTitle => 'Trier les fichiers par';

  @override
  String get sortFieldName => 'Nom';

  @override
  String get sortFieldSize => 'Taille';

  @override
  String get sortFieldDateModified => 'Date de modification';

  @override
  String get sortFieldType => 'Type';

  @override
  String get ascendingOrderTitle => 'Ordre croissant';

  @override
  String get copyAction => 'Copier';

  @override
  String get moveAction => 'Déplacer';

  @override
  String get zipAction => 'ZIP';

  @override
  String get shareAction => 'Partager';

  @override
  String get detailsAction => 'Détails';

  @override
  String get refreshTooltip => 'Actualiser';

  @override
  String noItemsInCategoryTitle(String category) {
    return 'Aucun élément dans $category';
  }

  @override
  String get categoryEmptyMessage =>
      'Les éléments s\'affichent ici lorsqu\'ils sont présents avec les permissions.';

  @override
  String get copyToAnotherDriveTooltip => 'Copier vers un autre dossier ou USB';

  @override
  String copiedItemReadySnack(String name) {
    return '\"$name\" copié. Ouvrez la destination et appuyez sur Coller ici.';
  }

  @override
  String get couldNotLoadStorageTitle => 'Impossible de charger le stockage';

  @override
  String get retryButton => 'Réessayer';

  @override
  String get removeFromFavoritesTooltip => 'Retirer des favoris';

  @override
  String get addToFavoritesTooltip => 'Ajouter aux favoris';

  @override
  String get editFileContentsLabel => 'Modifier le contenu';

  @override
  String get savingLabel => 'Enregistrement...';

  @override
  String get saveToDriveLabel => 'Enregistrer sur le lecteur';

  @override
  String savedFileToDriveSnack(String name, String size, String format) {
    return '$name ($size) enregistré sur $format.';
  }

  @override
  String saveFailedSnack(String error) {
    return 'Échec d\'enregistrement : $error';
  }

  @override
  String couldNotCalculateSizeSnack(String error) {
    return 'Calcul impossible : $error';
  }

  @override
  String previewUnavailable(String error) {
    return 'Aperçu indisponible : $error';
  }

  @override
  String get metadataStorageLabel => 'Stockage';

  @override
  String get metadataPathLabel => 'Chemin';

  @override
  String get metadataTypeLabel => 'Type';

  @override
  String get metadataGenericFileType => 'Fichier';

  @override
  String metadataExtFileType(String ext) {
    return 'Fichier $ext';
  }

  @override
  String get metadataSizeLabel => 'Taille';

  @override
  String metadataSizeBytes(String formatted, int bytes) {
    return '$formatted ($bytes octets)';
  }

  @override
  String get metadataTapCalculate => 'Appuyer sur Calculer ci-dessous';

  @override
  String get metadataModifiedLabel => 'Modifié';

  @override
  String get metadataAccessLabel => 'Accès';

  @override
  String get metadataAccessReadOnly => 'Lecture seule';

  @override
  String get metadataAccessReadWrite => 'Lecture / Écriture';

  @override
  String get editFileButton => 'Modifier';

  @override
  String get calculatingLabel => 'Calcul...';

  @override
  String get calculateSizeButton => 'Calculer la taille';

  @override
  String get openWithButton => 'Ouvrir avec';

  @override
  String get extractZipButton => 'Extraire ZIP';

  @override
  String get transferInProgressTitle => 'Transfert ou sauvegarde en cours';

  @override
  String get transferInProgressMessage =>
      'Un transfert ou une sauvegarde est en cours. Attendez la fin ou annulez avant d\'éjecter l\'USB.';

  @override
  String get keepMountedButton => 'Garder monté';

  @override
  String get cancelTransferButton => 'Annuler le transfert';

  @override
  String safeEjectSuccessSnack(String label) {
    return '\"$label\" démonté en toute sécurité et cache vidé. Vous pouvez débrancher le câble USB.';
  }

  @override
  String safeEjectFailedSnack(String error) {
    return 'Échec de l\'éjection : $error';
  }

  @override
  String driverDiagnosticLabel(String detail) {
    return 'Diagnostic pilote : $detail';
  }

  @override
  String get windowsChkdskTitle => 'Vérification Windows (Recommandé)';

  @override
  String get windowsChkdskSteps =>
      'Connectez ce lecteur USB à un PC Windows, ouvrez l\'invite de commandes (Admin), exécutez (remplacez X: par la lettre) puis cliquez sur \"Retirer le périphérique en toute sécurité\" :';

  @override
  String get windowsFastStartupTitle =>
      'Désactiver le démarrage rapide / arrêt complet';

  @override
  String get windowsFastStartupSteps =>
      '1. Windows : Panneau de config -> Options d\'alimentation -> Comportement des boutons -> décochez \"Activer le démarrage rapide\".\n2. Connectez le disque, redémarrez ou exécutez la commande ci-dessous, puis éjectez :';

  @override
  String get closeButton => 'Fermer';

  @override
  String get ntfsHealthyRwExplanation =>
      'Ce volume NTFS a réussi les contrôles et est monté en lecture/écriture complète. Utilisez toujours l\'éjection sécurisée avant de débrancher.';

  @override
  String get ntfsHealthyRoExplanation =>
      'Ce volume NTFS est monté en lecture seule. La lecture et la copie restent sûres.';

  @override
  String get ntfsDirtyVolumeExplanation =>
      'Le bit dirty NTFS (\$Volume) est activé. L\'écriture est bloquée pour éviter toute perte de données. Copiez vos fichiers en toute sécurité.';

  @override
  String get ntfsDirtyLogExplanation =>
      'Le journal NTFS \$LogFile signale un retrait incorrect sans démontage Windows. Monté en lecture seule pour protéger les données.';

  @override
  String get ntfsFastStartupExplanation =>
      'Mise en veille prolongée Windows (hiberfil.sys), démarrage rapide ou cache NTFS non validé détecté. Monté en lecture seule.';

  @override
  String get ntfsCorruptExplanation =>
      'Des erreurs de structure NTFS (\$MFT/\$MFTMirr ou \$LogFile) ont été détectées. Les réparations destructives sont désactivées. Copiez vos fichiers puis réparez sous Windows.';

  @override
  String get ntfsCheckingExplanation =>
      'Vérification de l\'intégrité du volume NTFS...';

  @override
  String get ntfsUnsupportedExplanation =>
      'Ce volume NTFS est dans un état non pris en charge ou protégé matériellement en écriture.';

  @override
  String get copyCommandTooltip => 'Copier la commande';

  @override
  String copiedCommandSnack(String command) {
    return '\"$command\" copié';
  }

  @override
  String get fileExistsTitle => 'Le fichier existe déjà';

  @override
  String fileExistsMessage(String fileName) {
    return '\"$fileName\" existe déjà dans le dossier de destination.';
  }

  @override
  String existingSizeLabel(String size) {
    return 'Taille existante : $size';
  }

  @override
  String incomingSizeLabel(String size) {
    return 'Taille entrante : $size';
  }

  @override
  String get applyToAllConflictsLabel => 'Appliquer aux conflits restants';

  @override
  String get skipButton => 'Ignorer';

  @override
  String get keepBothButton => 'Garder les deux';

  @override
  String get replaceButton => 'Remplacer';

  @override
  String get copyingFilesLabel => 'Copie en cours';

  @override
  String get movingFilesLabel => 'Déplacement en cours';

  @override
  String get compressingZipLabel => 'Compression ZIP';

  @override
  String get extractingZipLabel => 'Extraction ZIP';

  @override
  String clipboardMoveStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments',
      one: '1 élément',
    );
    return 'Déplacer $_temp0 vers $target';
  }

  @override
  String clipboardCopyStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments',
      one: '1 élément',
    );
    return 'Copier $_temp0 vers $target';
  }

  @override
  String get readOnlyButton => 'Lecture seule';

  @override
  String get pasteHereButton => 'Coller ici';

  @override
  String transferMovedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments déplacés',
      one: '1 élément déplacé',
    );
    return '$_temp0.';
  }

  @override
  String transferCopiedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments copiés',
      one: '1 élément copié',
    );
    return '$_temp0.';
  }

  @override
  String transferCreatedSnack(String name) {
    return '$name créé.';
  }

  @override
  String transferExtractedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fichiers extraits',
      one: '1 fichier extrait',
    );
    return '$_temp0.';
  }

  @override
  String get unavailableLabel => 'Indisponible';

  @override
  String get unknownLabel => 'Inconnu';
}
