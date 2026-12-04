// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Ultimate NTFS';

  @override
  String get refreshStorageTooltip => 'Refresh storage';

  @override
  String get settingsDiagnosticsTooltip => 'Settings & Diagnostics';

  @override
  String get storageSectionTitle => 'Storage';

  @override
  String get linkFolderLabel => 'Link folder';

  @override
  String get categoriesSectionTitle => 'Categories';

  @override
  String get quickAccessSectionTitle => 'Quick access';

  @override
  String get allFilesAccessNeeded => 'All files access needed';

  @override
  String get allFilesAccessMessage =>
      'Allow access to browse and manage internal storage folders.';

  @override
  String get allowButton => 'Allow';

  @override
  String get usbUaspOnlyWarning =>
      'UASP-only transport detected (BOT required)';

  @override
  String get usbCheckingPartitions =>
      'NTFS — Checking partitions & filesystem health...';

  @override
  String get usbUnmountedHint =>
      'Unmounted USB OTG drive (e.g., NTFS) — tap to access';

  @override
  String get mountButton => 'Mount';

  @override
  String get noReadablePartitionsSnack =>
      'No readable FAT32 or NTFS partitions found on USB drive.';

  @override
  String get noStorageDetectedTitle => 'No storage volumes detected';

  @override
  String get noStorageDetectedSubtitle =>
      'Pull down to refresh or link a folder via Storage Access Framework.';

  @override
  String get volumeConnected => 'Connected';

  @override
  String get volumeTapToGrant => 'Tap to grant access';

  @override
  String get volumeReadOnly => 'Read-Only';

  @override
  String get volumeUnsupported => 'Unsupported';

  @override
  String get volumeDisconnected => 'Disconnected';

  @override
  String volumeCapacityStatus(
    String used,
    String total,
    String free,
    String status,
  ) {
    return '$used / $total · $free free · $status';
  }

  @override
  String get viewNtfsHealthLink =>
      'View NTFS health & Windows recovery guide (chkdsk /f)';

  @override
  String get safelyEjectingTooltip => 'Safely ejecting...';

  @override
  String get safelyEjectUsbTooltip => 'Safely eject USB';

  @override
  String get categoryImages => 'Images';

  @override
  String get categoryVideos => 'Videos';

  @override
  String get categoryAudio => 'Audio';

  @override
  String get categoryDocuments => 'Documents';

  @override
  String get categoryDownloads => 'Downloads';

  @override
  String get categoryApks => 'APKs';

  @override
  String get categoryArchives => 'Archives';

  @override
  String get categoryRecent => 'Recent';

  @override
  String get recentFilesTitle => 'Recent files';

  @override
  String recentCountCached(int count) {
    return '$count cached';
  }

  @override
  String get favoritesTitle => 'Favorites';

  @override
  String get largeFilesTitle => 'Large files';

  @override
  String largeThresholdLabel(int mb) {
    return '>$mb MB';
  }

  @override
  String get recentlyModifiedTitle => 'Recently modified';

  @override
  String get analyzeStorageTitle => 'Analyze storage';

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
      other: '$count mounted volumes',
      one: '1 mounted volume',
    );
    return '$used used of $total ($free available across $_temp0)';
  }

  @override
  String get ntfsStatusChecking => 'NTFS — Checking';

  @override
  String get ntfsStatusUnsupported => 'NTFS — Unsupported State';

  @override
  String get ntfsStatusRecoverableError => 'NTFS — Recoverable Error';

  @override
  String get ntfsStatusReadOnly => 'NTFS — Read Only';

  @override
  String get ntfsStatusReadWrite => 'NTFS — Read & Write';

  @override
  String get settingsTitle => 'Settings & Storage Diagnostics';

  @override
  String get appearanceSection => 'Appearance';

  @override
  String get themeLabel => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get languageLabel => 'Language';

  @override
  String get languageSystemDefault => 'System default';

  @override
  String get selectLanguageTitle => 'Choose Language';

  @override
  String get securityPrivacySection => 'Security & App Lock';

  @override
  String get appLockTitle => 'App Lock (PIN / Password)';

  @override
  String get appLockEnabledSubtitle => 'Protected with PIN';

  @override
  String get appLockEnabledBiometricSubtitle =>
      'Protected with PIN & Fingerprint';

  @override
  String get appLockDisabledSubtitle =>
      'Require fingerprint or PIN when opening the app';

  @override
  String get fingerprintUnlockTitle => 'Unlock with Fingerprint';

  @override
  String get fingerprintUnlockSubtitle =>
      'Use biometric authentication alongside your backup PIN';

  @override
  String get fingerprintUnavailableSubtitle =>
      'No enrolled biometrics or sensor available on this device';

  @override
  String get changePinTitle => 'Change PIN / Password';

  @override
  String get changePinSubtitle => 'Update your backup unlock PIN';

  @override
  String get autoLockTimingTitle => 'Auto-lock timing';

  @override
  String get autoLockImmediate => 'Immediately';

  @override
  String get autoLock30s => 'After 30 seconds';

  @override
  String get autoLockLaunchOnly => 'App launch only';

  @override
  String get fileBrowsingSection => 'File Browsing';

  @override
  String get showHiddenFilesTitle => 'Show hidden files';

  @override
  String get showHiddenFilesSubtitle =>
      'Display files and folders starting with \".\"';

  @override
  String get largeFileThresholdTitle => 'Large file threshold';

  @override
  String largeFileThresholdSubtitle(int mb) {
    return 'Highlight files larger than $mb MB';
  }

  @override
  String mbUnit(int mb) {
    return '$mb MB';
  }

  @override
  String get permissionsUsbSection => 'Android Permissions & USB Host Status';

  @override
  String get allFilesAccessInternalTitle =>
      'All Files Access (Internal Storage)';

  @override
  String get grantedLabel => 'Granted';

  @override
  String get notGrantedInternalSubtitle =>
      'Not granted — required for full internal folder management';

  @override
  String get grantButton => 'Grant';

  @override
  String get usbHostOtgTitle => 'Android USB Host OTG Support';

  @override
  String get usbHostSupportedSubtitle =>
      'Hardware supports USB OTG Mass Storage (BOT)';

  @override
  String get usbHostUnsupportedSubtitle =>
      'Not detected by current environment';

  @override
  String get storageEnginesTitle => 'NTFS & FAT32 Storage Engines';

  @override
  String get storageEnginesSubtitle =>
      'OS-mounted drives use Android SAF; unmounted USB OTG drives use libaums (Apache-2.0) for FAT32 and libntfs-3g (GPL-2.0+) for NTFS.';

  @override
  String get appLockScreenTitle => 'Ultimate NTFS Locked';

  @override
  String get appLockScreenSubtitle =>
      'Unlock with fingerprint or enter your PIN';

  @override
  String get setPinTitle => 'Set App PIN';

  @override
  String get setPinSubtitle =>
      'Choose a 4 to 8 digit PIN to protect Ultimate NTFS';

  @override
  String get confirmPinTitle => 'Confirm App PIN';

  @override
  String get confirmPinSubtitle => 'Re-enter your PIN to confirm';

  @override
  String get verifyCurrentPinTitle => 'Enter Current PIN';

  @override
  String get verifyToDisableLockSubtitle =>
      'Confirm your PIN to turn off App Lock';

  @override
  String get pinDigitRequirementError => 'PIN must be 4 to 8 digits';

  @override
  String get pinsDoNotMatchError => 'PINs do not match. Try again.';

  @override
  String get wrongPinError => 'Incorrect PIN. Please try again.';

  @override
  String wrongPinAttemptsRemaining(int remaining) {
    return 'Incorrect PIN ($remaining attempts before cooldown)';
  }

  @override
  String lockoutWaitMessage(int seconds) {
    return 'Too many attempts. Try again in ${seconds}s';
  }

  @override
  String get useFingerprintButton => 'Use Fingerprint';

  @override
  String get biometricPromptReason =>
      'Verify your identity to unlock Ultimate NTFS';

  @override
  String get biometricVerifyEnableReason =>
      'Scan your fingerprint to enable biometric unlock';

  @override
  String get biometricVerifyDisableReason =>
      'Verify your identity to disable App Lock';

  @override
  String get pinCreatedSnack => 'App Lock PIN enabled.';

  @override
  String get pinUpdatedSnack => 'App PIN updated.';

  @override
  String get appLockDisabledSnack => 'App Lock disabled.';

  @override
  String get biometricEnabledSnack => 'Fingerprint unlock enabled.';

  @override
  String get biometricDisabledSnack => 'Fingerprint unlock disabled.';

  @override
  String get biometricFailedOrCancelledSnack =>
      'Fingerprint verification cancelled or unavailable.';

  @override
  String get numpadBackspaceTooltip => 'Delete digit';

  @override
  String selectedCountLabel(int count) {
    return '$count selected';
  }

  @override
  String get selectAllLabel => 'Select all';

  @override
  String get searchInFolderHint => 'Search in folder...';

  @override
  String itemsCountMeta(String format, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
      zero: '0 items',
    );
    return '$format · $_temp0';
  }

  @override
  String get searchTooltip => 'Search';

  @override
  String get gridViewTooltip => 'Grid view';

  @override
  String get listViewTooltip => 'List view';

  @override
  String get sortByMenu => 'Sort by...';

  @override
  String get refreshMenu => 'Refresh';

  @override
  String get safelyEjectUsbMenu => 'Safely eject USB';

  @override
  String get usbDisconnectedBanner =>
      'USB drive disconnected. Return home or reconnect the drive.';

  @override
  String mountedReadOnlyBanner(String format) {
    return 'Mounted read-only ($format). Copy from drive works; modifications are disabled.';
  }

  @override
  String get recoveryAction => 'Recovery';

  @override
  String get noMatchingFilesTitle => 'No matching files';

  @override
  String get folderEmptyTitle => 'This folder is empty';

  @override
  String get tryDifferentKeyword => 'Try a different keyword.';

  @override
  String get noFilesInDirectory => 'No files in this directory.';

  @override
  String get emptyFolderActionHint =>
      'Tap + to create a folder or paste copied items here.';

  @override
  String get newFolderButton => 'New Folder';

  @override
  String get newButtonTooltip => 'New';

  @override
  String get copiedToClipboardMoveSnack =>
      'Ready to move. Navigate to destination and tap Paste here.';

  @override
  String get copiedToClipboardCopySnack =>
      'Copied. Navigate to destination and tap Paste here.';

  @override
  String get sourceDriveDisconnectedSnack =>
      'Source drive is no longer connected.';

  @override
  String get newFolderMenu => 'New folder';

  @override
  String get newEmptyFileMenu => 'New empty file';

  @override
  String get createFolderTitle => 'Create folder';

  @override
  String get folderNameHint => 'Folder name';

  @override
  String get createButton => 'Create';

  @override
  String get createFileTitle => 'Create file';

  @override
  String get fileNameHint => 'notes.txt';

  @override
  String get renameTitle => 'Rename';

  @override
  String get deletePermanentlyTitle => 'Delete permanently?';

  @override
  String deletePermanentlyMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected items',
      one: '1 selected item',
    );
    return 'Permanently delete $_temp0? This cannot be undone.';
  }

  @override
  String get cancelButton => 'Cancel';

  @override
  String get deleteButton => 'Delete';

  @override
  String get compressToZipTitle => 'Compress to ZIP';

  @override
  String get compressButton => 'Compress';

  @override
  String get selectFilesToShareSnack => 'Select one or more files to share.';

  @override
  String get folderLabel => 'Folder';

  @override
  String get propertiesPreviewMenu => 'Properties & Preview';

  @override
  String get moreActionsTooltip => 'More actions';

  @override
  String get sortFilesByTitle => 'Sort files by';

  @override
  String get sortFieldName => 'Name';

  @override
  String get sortFieldSize => 'Size';

  @override
  String get sortFieldDateModified => 'Date modified';

  @override
  String get sortFieldType => 'Type';

  @override
  String get ascendingOrderTitle => 'Ascending order';

  @override
  String get copyAction => 'Copy';

  @override
  String get moveAction => 'Move';

  @override
  String get zipAction => 'Zip';

  @override
  String get shareAction => 'Share';

  @override
  String get detailsAction => 'Details';

  @override
  String get refreshTooltip => 'Refresh';

  @override
  String noItemsInCategoryTitle(String category) {
    return 'No items in $category';
  }

  @override
  String get categoryEmptyMessage =>
      'Items appear here when present in Android storage and granted permissions.';

  @override
  String get copyToAnotherDriveTooltip => 'Copy to another folder or USB';

  @override
  String copiedItemReadySnack(String name) {
    return 'Copied \"$name\". Open destination drive and tap Paste here.';
  }

  @override
  String get couldNotLoadStorageTitle => 'Could not load storage';

  @override
  String get retryButton => 'Retry';

  @override
  String get removeFromFavoritesTooltip => 'Remove from Favorites';

  @override
  String get addToFavoritesTooltip => 'Add to Favorites';

  @override
  String get editFileContentsLabel => 'Edit file contents';

  @override
  String get savingLabel => 'Saving...';

  @override
  String get saveToDriveLabel => 'Save to Drive';

  @override
  String savedFileToDriveSnack(String name, String size, String format) {
    return 'Saved $name ($size) to $format.';
  }

  @override
  String saveFailedSnack(String error) {
    return 'Save failed: $error';
  }

  @override
  String couldNotCalculateSizeSnack(String error) {
    return 'Could not calculate size: $error';
  }

  @override
  String previewUnavailable(String error) {
    return 'Preview unavailable: $error';
  }

  @override
  String get metadataStorageLabel => 'Storage';

  @override
  String get metadataPathLabel => 'Path';

  @override
  String get metadataTypeLabel => 'Type';

  @override
  String get metadataGenericFileType => 'File';

  @override
  String metadataExtFileType(String ext) {
    return '$ext file';
  }

  @override
  String get metadataSizeLabel => 'Size';

  @override
  String metadataSizeBytes(String formatted, int bytes) {
    return '$formatted ($bytes bytes)';
  }

  @override
  String get metadataTapCalculate => 'Tap Calculate below';

  @override
  String get metadataModifiedLabel => 'Modified';

  @override
  String get metadataAccessLabel => 'Access';

  @override
  String get metadataAccessReadOnly => 'Read-only';

  @override
  String get metadataAccessReadWrite => 'Read / Write';

  @override
  String get editFileButton => 'Edit File';

  @override
  String get calculatingLabel => 'Calculating...';

  @override
  String get calculateSizeButton => 'Calculate Size';

  @override
  String get openWithButton => 'Open With';

  @override
  String get extractZipButton => 'Extract ZIP';

  @override
  String get transferInProgressTitle => 'Transfer or save in progress';

  @override
  String get transferInProgressMessage =>
      'A file transfer or edit save is currently active. Safely wait for it to finish, or cancel the active transfer before ejecting the USB drive.';

  @override
  String get keepMountedButton => 'Keep Mounted';

  @override
  String get cancelTransferButton => 'Cancel Transfer';

  @override
  String safeEjectSuccessSnack(String label) {
    return '\"$label\" safely unmounted & cache flushed. Safe to unplug or tap Mount to reconnect.';
  }

  @override
  String safeEjectFailedSnack(String error) {
    return 'Safe eject failed: $error';
  }

  @override
  String driverDiagnosticLabel(String detail) {
    return 'Driver diagnostic: $detail';
  }

  @override
  String get windowsChkdskTitle => 'Windows Filesystem Check (Recommended)';

  @override
  String get windowsChkdskSteps =>
      'Connect this USB drive to a Windows PC, open Command Prompt (Admin), and run (replacing X: with your drive letter), then click \"Safely Remove Hardware\":';

  @override
  String get windowsFastStartupTitle =>
      'Disable Windows Fast Startup / Full Shutdown';

  @override
  String get windowsFastStartupSteps =>
      '1. On Windows: Control Panel -> Power Options -> Choose what the power buttons do -> uncheck \"Turn on fast startup\".\n2. Connect the drive, perform a Restart or full shutdown command below, then safely eject:';

  @override
  String get closeButton => 'Close';

  @override
  String get ntfsHealthyRwExplanation =>
      'This NTFS volume passed journal and metadata checks and is mounted with full Read & Write access. Always use Safely Eject before unplugging the USB cable.';

  @override
  String get ntfsHealthyRoExplanation =>
      'This NTFS volume is mounted Read-Only. Reading and copying files off the drive works safely.';

  @override
  String get ntfsDirtyVolumeExplanation =>
      'The NTFS \$Volume dirty bit is set. Because userspace drivers cannot perform full structural NTFS repair, writes are blocked to prevent data loss. You can safely read and copy files off this drive now.';

  @override
  String get ntfsDirtyLogExplanation =>
      'The NTFS \$LogFile journal indicates an improper ejection or unexpected disconnect without a clean Windows dismount. Mounted Read-Only to avoid corrupting uncommitted directory or allocation entries.';

  @override
  String get ntfsFastStartupExplanation =>
      'Windows Hibernation (hiberfil.sys), Fast Startup, or an uncheckpointed Windows NTFS metadata cache was detected. Writing from Android could conflict with cached Windows state, so the drive is mounted Read-Only.';

  @override
  String get ntfsCorruptExplanation =>
      'NTFS filesystem structure errors (\$MFT/\$MFTMirr or \$LogFile inconsistencies) were detected. Automatic destructive repairs are disabled to protect your data. Copy important files off in Read-Only mode, then repair the drive on Windows.';

  @override
  String get ntfsCheckingExplanation =>
      'Checking NTFS volume health and partition headers...';

  @override
  String get ntfsUnsupportedExplanation =>
      'This NTFS volume is in an unsupported or hardware read-only state and cannot be modified safely.';

  @override
  String get copyCommandTooltip => 'Copy command';

  @override
  String copiedCommandSnack(String command) {
    return 'Copied \"$command\"';
  }

  @override
  String get fileExistsTitle => 'File already exists';

  @override
  String fileExistsMessage(String fileName) {
    return '\"$fileName\" already exists in the destination folder.';
  }

  @override
  String existingSizeLabel(String size) {
    return 'Existing size: $size';
  }

  @override
  String incomingSizeLabel(String size) {
    return 'Incoming size: $size';
  }

  @override
  String get applyToAllConflictsLabel => 'Apply to all remaining conflicts';

  @override
  String get skipButton => 'Skip';

  @override
  String get keepBothButton => 'Keep Both';

  @override
  String get replaceButton => 'Replace';

  @override
  String get copyingFilesLabel => 'Copying files';

  @override
  String get movingFilesLabel => 'Moving files';

  @override
  String get compressingZipLabel => 'Compressing ZIP';

  @override
  String get extractingZipLabel => 'Extracting ZIP';

  @override
  String clipboardMoveStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return 'Move $_temp0 to $target';
  }

  @override
  String clipboardCopyStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return 'Copy $_temp0 to $target';
  }

  @override
  String get readOnlyButton => 'Read-Only';

  @override
  String get pasteHereButton => 'Paste here';

  @override
  String transferMovedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return 'Moved $_temp0.';
  }

  @override
  String transferCopiedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return 'Copied $_temp0.';
  }

  @override
  String transferCreatedSnack(String name) {
    return 'Created $name.';
  }

  @override
  String transferExtractedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return 'Extracted $_temp0.';
  }

  @override
  String get unavailableLabel => 'Unavailable';

  @override
  String get unknownLabel => 'Unknown';
}
