import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('pt'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Ultimate NTFS'**
  String get appTitle;

  /// No description provided for @refreshStorageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh storage'**
  String get refreshStorageTooltip;

  /// No description provided for @settingsDiagnosticsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Settings & Diagnostics'**
  String get settingsDiagnosticsTooltip;

  /// No description provided for @storageSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storageSectionTitle;

  /// No description provided for @linkFolderLabel.
  ///
  /// In en, this message translates to:
  /// **'Link folder'**
  String get linkFolderLabel;

  /// No description provided for @categoriesSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categoriesSectionTitle;

  /// No description provided for @quickAccessSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick access'**
  String get quickAccessSectionTitle;

  /// No description provided for @allFilesAccessNeeded.
  ///
  /// In en, this message translates to:
  /// **'All files access needed'**
  String get allFilesAccessNeeded;

  /// No description provided for @allFilesAccessMessage.
  ///
  /// In en, this message translates to:
  /// **'Allow access to browse and manage internal storage folders.'**
  String get allFilesAccessMessage;

  /// No description provided for @allowButton.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get allowButton;

  /// No description provided for @usbUaspOnlyWarning.
  ///
  /// In en, this message translates to:
  /// **'UASP-only transport detected (BOT required)'**
  String get usbUaspOnlyWarning;

  /// No description provided for @usbCheckingPartitions.
  ///
  /// In en, this message translates to:
  /// **'NTFS — Checking partitions & filesystem health...'**
  String get usbCheckingPartitions;

  /// No description provided for @usbUnmountedHint.
  ///
  /// In en, this message translates to:
  /// **'Unmounted USB OTG drive (e.g., NTFS) — tap to access'**
  String get usbUnmountedHint;

  /// No description provided for @mountButton.
  ///
  /// In en, this message translates to:
  /// **'Mount'**
  String get mountButton;

  /// No description provided for @noReadablePartitionsSnack.
  ///
  /// In en, this message translates to:
  /// **'No readable FAT32 or NTFS partitions found on USB drive.'**
  String get noReadablePartitionsSnack;

  /// No description provided for @noStorageDetectedTitle.
  ///
  /// In en, this message translates to:
  /// **'No storage volumes detected'**
  String get noStorageDetectedTitle;

  /// No description provided for @noStorageDetectedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pull down to refresh or link a folder via Storage Access Framework.'**
  String get noStorageDetectedSubtitle;

  /// No description provided for @volumeConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get volumeConnected;

  /// No description provided for @volumeTapToGrant.
  ///
  /// In en, this message translates to:
  /// **'Tap to grant access'**
  String get volumeTapToGrant;

  /// No description provided for @volumeReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read-Only'**
  String get volumeReadOnly;

  /// No description provided for @volumeUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Unsupported'**
  String get volumeUnsupported;

  /// No description provided for @volumeDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get volumeDisconnected;

  /// No description provided for @volumeCapacityStatus.
  ///
  /// In en, this message translates to:
  /// **'{used} / {total} · {free} free · {status}'**
  String volumeCapacityStatus(
    String used,
    String total,
    String free,
    String status,
  );

  /// No description provided for @viewNtfsHealthLink.
  ///
  /// In en, this message translates to:
  /// **'View NTFS health & Windows recovery guide (chkdsk /f)'**
  String get viewNtfsHealthLink;

  /// No description provided for @safelyEjectingTooltip.
  ///
  /// In en, this message translates to:
  /// **'Safely ejecting...'**
  String get safelyEjectingTooltip;

  /// No description provided for @safelyEjectUsbTooltip.
  ///
  /// In en, this message translates to:
  /// **'Safely eject USB'**
  String get safelyEjectUsbTooltip;

  /// No description provided for @categoryImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get categoryImages;

  /// No description provided for @categoryVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get categoryVideos;

  /// No description provided for @categoryAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get categoryAudio;

  /// No description provided for @categoryDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get categoryDocuments;

  /// No description provided for @categoryDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get categoryDownloads;

  /// No description provided for @categoryApks.
  ///
  /// In en, this message translates to:
  /// **'APKs'**
  String get categoryApks;

  /// No description provided for @categoryArchives.
  ///
  /// In en, this message translates to:
  /// **'Archives'**
  String get categoryArchives;

  /// No description provided for @categoryRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get categoryRecent;

  /// No description provided for @recentFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent files'**
  String get recentFilesTitle;

  /// No description provided for @recentCountCached.
  ///
  /// In en, this message translates to:
  /// **'{count} cached'**
  String recentCountCached(int count);

  /// No description provided for @favoritesTitle.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favoritesTitle;

  /// No description provided for @largeFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Large files'**
  String get largeFilesTitle;

  /// No description provided for @largeThresholdLabel.
  ///
  /// In en, this message translates to:
  /// **'>{mb} MB'**
  String largeThresholdLabel(int mb);

  /// No description provided for @recentlyModifiedTitle.
  ///
  /// In en, this message translates to:
  /// **'Recently modified'**
  String get recentlyModifiedTitle;

  /// No description provided for @analyzeStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Analyze storage'**
  String get analyzeStorageTitle;

  /// No description provided for @analyzeStorageSummary.
  ///
  /// In en, this message translates to:
  /// **'{used} used of {total} ({free} available across {count, plural, =1{1 mounted volume} other{{count} mounted volumes}})'**
  String analyzeStorageSummary(
    String used,
    String total,
    String free,
    int count,
  );

  /// No description provided for @ntfsStatusChecking.
  ///
  /// In en, this message translates to:
  /// **'NTFS — Checking'**
  String get ntfsStatusChecking;

  /// No description provided for @ntfsStatusUnsupported.
  ///
  /// In en, this message translates to:
  /// **'NTFS — Unsupported State'**
  String get ntfsStatusUnsupported;

  /// No description provided for @ntfsStatusRecoverableError.
  ///
  /// In en, this message translates to:
  /// **'NTFS — Recoverable Error'**
  String get ntfsStatusRecoverableError;

  /// No description provided for @ntfsStatusReadOnly.
  ///
  /// In en, this message translates to:
  /// **'NTFS — Read Only'**
  String get ntfsStatusReadOnly;

  /// No description provided for @ntfsStatusReadWrite.
  ///
  /// In en, this message translates to:
  /// **'NTFS — Read & Write'**
  String get ntfsStatusReadWrite;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings & Storage Diagnostics'**
  String get settingsTitle;

  /// No description provided for @appearanceSection.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearanceSection;

  /// No description provided for @themeLabel.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get themeLabel;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @languageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLabel;

  /// No description provided for @languageSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystemDefault;

  /// No description provided for @selectLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Language'**
  String get selectLanguageTitle;

  /// No description provided for @securityPrivacySection.
  ///
  /// In en, this message translates to:
  /// **'Security & App Lock'**
  String get securityPrivacySection;

  /// No description provided for @appLockTitle.
  ///
  /// In en, this message translates to:
  /// **'App Lock (PIN / Password)'**
  String get appLockTitle;

  /// No description provided for @appLockEnabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Protected with PIN'**
  String get appLockEnabledSubtitle;

  /// No description provided for @appLockEnabledBiometricSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Protected with PIN & Fingerprint'**
  String get appLockEnabledBiometricSubtitle;

  /// No description provided for @appLockDisabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Require fingerprint or PIN when opening the app'**
  String get appLockDisabledSubtitle;

  /// No description provided for @fingerprintUnlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock with Fingerprint'**
  String get fingerprintUnlockTitle;

  /// No description provided for @fingerprintUnlockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use biometric authentication alongside your backup PIN'**
  String get fingerprintUnlockSubtitle;

  /// No description provided for @fingerprintUnavailableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No enrolled biometrics or sensor available on this device'**
  String get fingerprintUnavailableSubtitle;

  /// No description provided for @changePinTitle.
  ///
  /// In en, this message translates to:
  /// **'Change PIN / Password'**
  String get changePinTitle;

  /// No description provided for @changePinSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Update your backup unlock PIN'**
  String get changePinSubtitle;

  /// No description provided for @autoLockTimingTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-lock timing'**
  String get autoLockTimingTitle;

  /// No description provided for @autoLockImmediate.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get autoLockImmediate;

  /// No description provided for @autoLock30s.
  ///
  /// In en, this message translates to:
  /// **'After 30 seconds'**
  String get autoLock30s;

  /// No description provided for @autoLockLaunchOnly.
  ///
  /// In en, this message translates to:
  /// **'App launch only'**
  String get autoLockLaunchOnly;

  /// No description provided for @fileBrowsingSection.
  ///
  /// In en, this message translates to:
  /// **'File Browsing'**
  String get fileBrowsingSection;

  /// No description provided for @showHiddenFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Show hidden files'**
  String get showHiddenFilesTitle;

  /// No description provided for @showHiddenFilesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Display files and folders starting with \".\"'**
  String get showHiddenFilesSubtitle;

  /// No description provided for @largeFileThresholdTitle.
  ///
  /// In en, this message translates to:
  /// **'Large file threshold'**
  String get largeFileThresholdTitle;

  /// No description provided for @largeFileThresholdSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Highlight files larger than {mb} MB'**
  String largeFileThresholdSubtitle(int mb);

  /// No description provided for @mbUnit.
  ///
  /// In en, this message translates to:
  /// **'{mb} MB'**
  String mbUnit(int mb);

  /// No description provided for @permissionsUsbSection.
  ///
  /// In en, this message translates to:
  /// **'Android Permissions & USB Host Status'**
  String get permissionsUsbSection;

  /// No description provided for @allFilesAccessInternalTitle.
  ///
  /// In en, this message translates to:
  /// **'All Files Access (Internal Storage)'**
  String get allFilesAccessInternalTitle;

  /// No description provided for @grantedLabel.
  ///
  /// In en, this message translates to:
  /// **'Granted'**
  String get grantedLabel;

  /// No description provided for @notGrantedInternalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Not granted — required for full internal folder management'**
  String get notGrantedInternalSubtitle;

  /// No description provided for @grantButton.
  ///
  /// In en, this message translates to:
  /// **'Grant'**
  String get grantButton;

  /// No description provided for @usbHostOtgTitle.
  ///
  /// In en, this message translates to:
  /// **'Android USB Host OTG Support'**
  String get usbHostOtgTitle;

  /// No description provided for @usbHostSupportedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hardware supports USB OTG Mass Storage (BOT)'**
  String get usbHostSupportedSubtitle;

  /// No description provided for @usbHostUnsupportedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Not detected by current environment'**
  String get usbHostUnsupportedSubtitle;

  /// No description provided for @storageEnginesTitle.
  ///
  /// In en, this message translates to:
  /// **'NTFS & FAT32 Storage Engines'**
  String get storageEnginesTitle;

  /// No description provided for @storageEnginesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'OS-mounted drives use Android SAF; unmounted USB OTG drives use libaums (Apache-2.0) for FAT32 and libntfs-3g (GPL-2.0+) for NTFS.'**
  String get storageEnginesSubtitle;

  /// No description provided for @appLockScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Ultimate NTFS Locked'**
  String get appLockScreenTitle;

  /// No description provided for @appLockScreenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock with fingerprint or enter your PIN'**
  String get appLockScreenSubtitle;

  /// No description provided for @setPinTitle.
  ///
  /// In en, this message translates to:
  /// **'Set App PIN'**
  String get setPinTitle;

  /// No description provided for @setPinSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a 4 to 8 digit PIN to protect Ultimate NTFS'**
  String get setPinSubtitle;

  /// No description provided for @confirmPinTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm App PIN'**
  String get confirmPinTitle;

  /// No description provided for @confirmPinSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Re-enter your PIN to confirm'**
  String get confirmPinSubtitle;

  /// No description provided for @verifyCurrentPinTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter Current PIN'**
  String get verifyCurrentPinTitle;

  /// No description provided for @verifyToDisableLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm your PIN to turn off App Lock'**
  String get verifyToDisableLockSubtitle;

  /// No description provided for @pinDigitRequirementError.
  ///
  /// In en, this message translates to:
  /// **'PIN must be 4 to 8 digits'**
  String get pinDigitRequirementError;

  /// No description provided for @pinsDoNotMatchError.
  ///
  /// In en, this message translates to:
  /// **'PINs do not match. Try again.'**
  String get pinsDoNotMatchError;

  /// No description provided for @wrongPinError.
  ///
  /// In en, this message translates to:
  /// **'Incorrect PIN. Please try again.'**
  String get wrongPinError;

  /// No description provided for @wrongPinAttemptsRemaining.
  ///
  /// In en, this message translates to:
  /// **'Incorrect PIN ({remaining} attempts before cooldown)'**
  String wrongPinAttemptsRemaining(int remaining);

  /// No description provided for @lockoutWaitMessage.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in {seconds}s'**
  String lockoutWaitMessage(int seconds);

  /// No description provided for @useFingerprintButton.
  ///
  /// In en, this message translates to:
  /// **'Use Fingerprint'**
  String get useFingerprintButton;

  /// No description provided for @biometricPromptReason.
  ///
  /// In en, this message translates to:
  /// **'Verify your identity to unlock Ultimate NTFS'**
  String get biometricPromptReason;

  /// No description provided for @biometricVerifyEnableReason.
  ///
  /// In en, this message translates to:
  /// **'Scan your fingerprint to enable biometric unlock'**
  String get biometricVerifyEnableReason;

  /// No description provided for @biometricVerifyDisableReason.
  ///
  /// In en, this message translates to:
  /// **'Verify your identity to disable App Lock'**
  String get biometricVerifyDisableReason;

  /// No description provided for @pinCreatedSnack.
  ///
  /// In en, this message translates to:
  /// **'App Lock PIN enabled.'**
  String get pinCreatedSnack;

  /// No description provided for @pinUpdatedSnack.
  ///
  /// In en, this message translates to:
  /// **'App PIN updated.'**
  String get pinUpdatedSnack;

  /// No description provided for @appLockDisabledSnack.
  ///
  /// In en, this message translates to:
  /// **'App Lock disabled.'**
  String get appLockDisabledSnack;

  /// No description provided for @biometricEnabledSnack.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint unlock enabled.'**
  String get biometricEnabledSnack;

  /// No description provided for @biometricDisabledSnack.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint unlock disabled.'**
  String get biometricDisabledSnack;

  /// No description provided for @biometricFailedOrCancelledSnack.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint verification cancelled or unavailable.'**
  String get biometricFailedOrCancelledSnack;

  /// No description provided for @numpadBackspaceTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete digit'**
  String get numpadBackspaceTooltip;

  /// No description provided for @selectedCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCountLabel(int count);

  /// No description provided for @selectAllLabel.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAllLabel;

  /// No description provided for @searchInFolderHint.
  ///
  /// In en, this message translates to:
  /// **'Search in folder...'**
  String get searchInFolderHint;

  /// No description provided for @itemsCountMeta.
  ///
  /// In en, this message translates to:
  /// **'{format} · {count, plural, =0{0 items} =1{1 item} other{{count} items}}'**
  String itemsCountMeta(String format, int count);

  /// No description provided for @searchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchTooltip;

  /// No description provided for @gridViewTooltip.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get gridViewTooltip;

  /// No description provided for @listViewTooltip.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get listViewTooltip;

  /// No description provided for @sortByMenu.
  ///
  /// In en, this message translates to:
  /// **'Sort by...'**
  String get sortByMenu;

  /// No description provided for @refreshMenu.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refreshMenu;

  /// No description provided for @safelyEjectUsbMenu.
  ///
  /// In en, this message translates to:
  /// **'Safely eject USB'**
  String get safelyEjectUsbMenu;

  /// No description provided for @usbDisconnectedBanner.
  ///
  /// In en, this message translates to:
  /// **'USB drive disconnected. Return home or reconnect the drive.'**
  String get usbDisconnectedBanner;

  /// No description provided for @mountedReadOnlyBanner.
  ///
  /// In en, this message translates to:
  /// **'Mounted read-only ({format}). Copy from drive works; modifications are disabled.'**
  String mountedReadOnlyBanner(String format);

  /// No description provided for @recoveryAction.
  ///
  /// In en, this message translates to:
  /// **'Recovery'**
  String get recoveryAction;

  /// No description provided for @noMatchingFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'No matching files'**
  String get noMatchingFilesTitle;

  /// No description provided for @folderEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty'**
  String get folderEmptyTitle;

  /// No description provided for @tryDifferentKeyword.
  ///
  /// In en, this message translates to:
  /// **'Try a different keyword.'**
  String get tryDifferentKeyword;

  /// No description provided for @noFilesInDirectory.
  ///
  /// In en, this message translates to:
  /// **'No files in this directory.'**
  String get noFilesInDirectory;

  /// No description provided for @emptyFolderActionHint.
  ///
  /// In en, this message translates to:
  /// **'Tap + to create a folder or paste copied items here.'**
  String get emptyFolderActionHint;

  /// No description provided for @newFolderButton.
  ///
  /// In en, this message translates to:
  /// **'New Folder'**
  String get newFolderButton;

  /// No description provided for @newButtonTooltip.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newButtonTooltip;

  /// No description provided for @copiedToClipboardMoveSnack.
  ///
  /// In en, this message translates to:
  /// **'Ready to move. Navigate to destination and tap Paste here.'**
  String get copiedToClipboardMoveSnack;

  /// No description provided for @copiedToClipboardCopySnack.
  ///
  /// In en, this message translates to:
  /// **'Copied. Navigate to destination and tap Paste here.'**
  String get copiedToClipboardCopySnack;

  /// No description provided for @sourceDriveDisconnectedSnack.
  ///
  /// In en, this message translates to:
  /// **'Source drive is no longer connected.'**
  String get sourceDriveDisconnectedSnack;

  /// No description provided for @newFolderMenu.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get newFolderMenu;

  /// No description provided for @newEmptyFileMenu.
  ///
  /// In en, this message translates to:
  /// **'New empty file'**
  String get newEmptyFileMenu;

  /// No description provided for @createFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Create folder'**
  String get createFolderTitle;

  /// No description provided for @folderNameHint.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get folderNameHint;

  /// No description provided for @createButton.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get createButton;

  /// No description provided for @createFileTitle.
  ///
  /// In en, this message translates to:
  /// **'Create file'**
  String get createFileTitle;

  /// No description provided for @fileNameHint.
  ///
  /// In en, this message translates to:
  /// **'notes.txt'**
  String get fileNameHint;

  /// No description provided for @renameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get renameTitle;

  /// No description provided for @deletePermanentlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently?'**
  String get deletePermanentlyTitle;

  /// No description provided for @deletePermanentlyMessage.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete {count, plural, =1{1 selected item} other{{count} selected items}}? This cannot be undone.'**
  String deletePermanentlyMessage(int count);

  /// No description provided for @cancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelButton;

  /// No description provided for @deleteButton.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteButton;

  /// No description provided for @compressToZipTitle.
  ///
  /// In en, this message translates to:
  /// **'Compress to ZIP'**
  String get compressToZipTitle;

  /// No description provided for @compressButton.
  ///
  /// In en, this message translates to:
  /// **'Compress'**
  String get compressButton;

  /// No description provided for @selectFilesToShareSnack.
  ///
  /// In en, this message translates to:
  /// **'Select one or more files to share.'**
  String get selectFilesToShareSnack;

  /// No description provided for @folderLabel.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get folderLabel;

  /// No description provided for @propertiesPreviewMenu.
  ///
  /// In en, this message translates to:
  /// **'Properties & Preview'**
  String get propertiesPreviewMenu;

  /// No description provided for @moreActionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get moreActionsTooltip;

  /// No description provided for @sortFilesByTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort files by'**
  String get sortFilesByTitle;

  /// No description provided for @sortFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sortFieldName;

  /// No description provided for @sortFieldSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get sortFieldSize;

  /// No description provided for @sortFieldDateModified.
  ///
  /// In en, this message translates to:
  /// **'Date modified'**
  String get sortFieldDateModified;

  /// No description provided for @sortFieldType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get sortFieldType;

  /// No description provided for @ascendingOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'Ascending order'**
  String get ascendingOrderTitle;

  /// No description provided for @copyAction.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyAction;

  /// No description provided for @moveAction.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get moveAction;

  /// No description provided for @zipAction.
  ///
  /// In en, this message translates to:
  /// **'Zip'**
  String get zipAction;

  /// No description provided for @shareAction.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareAction;

  /// No description provided for @detailsAction.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get detailsAction;

  /// No description provided for @refreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refreshTooltip;

  /// No description provided for @noItemsInCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'No items in {category}'**
  String noItemsInCategoryTitle(String category);

  /// No description provided for @categoryEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Items appear here when present in Android storage and granted permissions.'**
  String get categoryEmptyMessage;

  /// No description provided for @copyToAnotherDriveTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy to another folder or USB'**
  String get copyToAnotherDriveTooltip;

  /// No description provided for @copiedItemReadySnack.
  ///
  /// In en, this message translates to:
  /// **'Copied \"{name}\". Open destination drive and tap Paste here.'**
  String copiedItemReadySnack(String name);

  /// No description provided for @couldNotLoadStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load storage'**
  String get couldNotLoadStorageTitle;

  /// No description provided for @retryButton.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryButton;

  /// No description provided for @removeFromFavoritesTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove from Favorites'**
  String get removeFromFavoritesTooltip;

  /// No description provided for @addToFavoritesTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add to Favorites'**
  String get addToFavoritesTooltip;

  /// No description provided for @editFileContentsLabel.
  ///
  /// In en, this message translates to:
  /// **'Edit file contents'**
  String get editFileContentsLabel;

  /// No description provided for @savingLabel.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get savingLabel;

  /// No description provided for @saveToDriveLabel.
  ///
  /// In en, this message translates to:
  /// **'Save to Drive'**
  String get saveToDriveLabel;

  /// No description provided for @savedFileToDriveSnack.
  ///
  /// In en, this message translates to:
  /// **'Saved {name} ({size}) to {format}.'**
  String savedFileToDriveSnack(String name, String size, String format);

  /// No description provided for @saveFailedSnack.
  ///
  /// In en, this message translates to:
  /// **'Save failed: {error}'**
  String saveFailedSnack(String error);

  /// No description provided for @couldNotCalculateSizeSnack.
  ///
  /// In en, this message translates to:
  /// **'Could not calculate size: {error}'**
  String couldNotCalculateSizeSnack(String error);

  /// No description provided for @previewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Preview unavailable: {error}'**
  String previewUnavailable(String error);

  /// No description provided for @metadataStorageLabel.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get metadataStorageLabel;

  /// No description provided for @metadataPathLabel.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get metadataPathLabel;

  /// No description provided for @metadataTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get metadataTypeLabel;

  /// No description provided for @metadataGenericFileType.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get metadataGenericFileType;

  /// No description provided for @metadataExtFileType.
  ///
  /// In en, this message translates to:
  /// **'{ext} file'**
  String metadataExtFileType(String ext);

  /// No description provided for @metadataSizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get metadataSizeLabel;

  /// No description provided for @metadataSizeBytes.
  ///
  /// In en, this message translates to:
  /// **'{formatted} ({bytes} bytes)'**
  String metadataSizeBytes(String formatted, int bytes);

  /// No description provided for @metadataTapCalculate.
  ///
  /// In en, this message translates to:
  /// **'Tap Calculate below'**
  String get metadataTapCalculate;

  /// No description provided for @metadataModifiedLabel.
  ///
  /// In en, this message translates to:
  /// **'Modified'**
  String get metadataModifiedLabel;

  /// No description provided for @metadataAccessLabel.
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get metadataAccessLabel;

  /// No description provided for @metadataAccessReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read-only'**
  String get metadataAccessReadOnly;

  /// No description provided for @metadataAccessReadWrite.
  ///
  /// In en, this message translates to:
  /// **'Read / Write'**
  String get metadataAccessReadWrite;

  /// No description provided for @editFileButton.
  ///
  /// In en, this message translates to:
  /// **'Edit File'**
  String get editFileButton;

  /// No description provided for @calculatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Calculating...'**
  String get calculatingLabel;

  /// No description provided for @calculateSizeButton.
  ///
  /// In en, this message translates to:
  /// **'Calculate Size'**
  String get calculateSizeButton;

  /// No description provided for @openWithButton.
  ///
  /// In en, this message translates to:
  /// **'Open With'**
  String get openWithButton;

  /// No description provided for @extractZipButton.
  ///
  /// In en, this message translates to:
  /// **'Extract ZIP'**
  String get extractZipButton;

  /// No description provided for @transferInProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Transfer or save in progress'**
  String get transferInProgressTitle;

  /// No description provided for @transferInProgressMessage.
  ///
  /// In en, this message translates to:
  /// **'A file transfer or edit save is currently active. Safely wait for it to finish, or cancel the active transfer before ejecting the USB drive.'**
  String get transferInProgressMessage;

  /// No description provided for @keepMountedButton.
  ///
  /// In en, this message translates to:
  /// **'Keep Mounted'**
  String get keepMountedButton;

  /// No description provided for @cancelTransferButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel Transfer'**
  String get cancelTransferButton;

  /// No description provided for @safeEjectSuccessSnack.
  ///
  /// In en, this message translates to:
  /// **'\"{label}\" safely unmounted & cache flushed. Safe to unplug or tap Mount to reconnect.'**
  String safeEjectSuccessSnack(String label);

  /// No description provided for @safeEjectFailedSnack.
  ///
  /// In en, this message translates to:
  /// **'Safe eject failed: {error}'**
  String safeEjectFailedSnack(String error);

  /// No description provided for @driverDiagnosticLabel.
  ///
  /// In en, this message translates to:
  /// **'Driver diagnostic: {detail}'**
  String driverDiagnosticLabel(String detail);

  /// No description provided for @windowsChkdskTitle.
  ///
  /// In en, this message translates to:
  /// **'Windows Filesystem Check (Recommended)'**
  String get windowsChkdskTitle;

  /// No description provided for @windowsChkdskSteps.
  ///
  /// In en, this message translates to:
  /// **'Connect this USB drive to a Windows PC, open Command Prompt (Admin), and run (replacing X: with your drive letter), then click \"Safely Remove Hardware\":'**
  String get windowsChkdskSteps;

  /// No description provided for @windowsFastStartupTitle.
  ///
  /// In en, this message translates to:
  /// **'Disable Windows Fast Startup / Full Shutdown'**
  String get windowsFastStartupTitle;

  /// No description provided for @windowsFastStartupSteps.
  ///
  /// In en, this message translates to:
  /// **'1. On Windows: Control Panel -> Power Options -> Choose what the power buttons do -> uncheck \"Turn on fast startup\".\n2. Connect the drive, perform a Restart or full shutdown command below, then safely eject:'**
  String get windowsFastStartupSteps;

  /// No description provided for @closeButton.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeButton;

  /// No description provided for @ntfsHealthyRwExplanation.
  ///
  /// In en, this message translates to:
  /// **'This NTFS volume passed journal and metadata checks and is mounted with full Read & Write access. Always use Safely Eject before unplugging the USB cable.'**
  String get ntfsHealthyRwExplanation;

  /// No description provided for @ntfsHealthyRoExplanation.
  ///
  /// In en, this message translates to:
  /// **'This NTFS volume is mounted Read-Only. Reading and copying files off the drive works safely.'**
  String get ntfsHealthyRoExplanation;

  /// No description provided for @ntfsDirtyVolumeExplanation.
  ///
  /// In en, this message translates to:
  /// **'The NTFS \$Volume dirty bit is set. Because userspace drivers cannot perform full structural NTFS repair, writes are blocked to prevent data loss. You can safely read and copy files off this drive now.'**
  String get ntfsDirtyVolumeExplanation;

  /// No description provided for @ntfsDirtyLogExplanation.
  ///
  /// In en, this message translates to:
  /// **'The NTFS \$LogFile journal indicates an improper ejection or unexpected disconnect without a clean Windows dismount. Mounted Read-Only to avoid corrupting uncommitted directory or allocation entries.'**
  String get ntfsDirtyLogExplanation;

  /// No description provided for @ntfsFastStartupExplanation.
  ///
  /// In en, this message translates to:
  /// **'Windows Hibernation (hiberfil.sys), Fast Startup, or an uncheckpointed Windows NTFS metadata cache was detected. Writing from Android could conflict with cached Windows state, so the drive is mounted Read-Only.'**
  String get ntfsFastStartupExplanation;

  /// No description provided for @ntfsCorruptExplanation.
  ///
  /// In en, this message translates to:
  /// **'NTFS filesystem structure errors (\$MFT/\$MFTMirr or \$LogFile inconsistencies) were detected. Automatic destructive repairs are disabled to protect your data. Copy important files off in Read-Only mode, then repair the drive on Windows.'**
  String get ntfsCorruptExplanation;

  /// No description provided for @ntfsCheckingExplanation.
  ///
  /// In en, this message translates to:
  /// **'Checking NTFS volume health and partition headers...'**
  String get ntfsCheckingExplanation;

  /// No description provided for @ntfsUnsupportedExplanation.
  ///
  /// In en, this message translates to:
  /// **'This NTFS volume is in an unsupported or hardware read-only state and cannot be modified safely.'**
  String get ntfsUnsupportedExplanation;

  /// No description provided for @copyCommandTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy command'**
  String get copyCommandTooltip;

  /// No description provided for @copiedCommandSnack.
  ///
  /// In en, this message translates to:
  /// **'Copied \"{command}\"'**
  String copiedCommandSnack(String command);

  /// No description provided for @fileExistsTitle.
  ///
  /// In en, this message translates to:
  /// **'File already exists'**
  String get fileExistsTitle;

  /// No description provided for @fileExistsMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{fileName}\" already exists in the destination folder.'**
  String fileExistsMessage(String fileName);

  /// No description provided for @existingSizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Existing size: {size}'**
  String existingSizeLabel(String size);

  /// No description provided for @incomingSizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Incoming size: {size}'**
  String incomingSizeLabel(String size);

  /// No description provided for @applyToAllConflictsLabel.
  ///
  /// In en, this message translates to:
  /// **'Apply to all remaining conflicts'**
  String get applyToAllConflictsLabel;

  /// No description provided for @skipButton.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skipButton;

  /// No description provided for @keepBothButton.
  ///
  /// In en, this message translates to:
  /// **'Keep Both'**
  String get keepBothButton;

  /// No description provided for @replaceButton.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replaceButton;

  /// No description provided for @copyingFilesLabel.
  ///
  /// In en, this message translates to:
  /// **'Copying files'**
  String get copyingFilesLabel;

  /// No description provided for @movingFilesLabel.
  ///
  /// In en, this message translates to:
  /// **'Moving files'**
  String get movingFilesLabel;

  /// No description provided for @compressingZipLabel.
  ///
  /// In en, this message translates to:
  /// **'Compressing ZIP'**
  String get compressingZipLabel;

  /// No description provided for @extractingZipLabel.
  ///
  /// In en, this message translates to:
  /// **'Extracting ZIP'**
  String get extractingZipLabel;

  /// No description provided for @clipboardMoveStatus.
  ///
  /// In en, this message translates to:
  /// **'Move {count, plural, =1{1 item} other{{count} items}} to {target}'**
  String clipboardMoveStatus(int count, String target);

  /// No description provided for @clipboardCopyStatus.
  ///
  /// In en, this message translates to:
  /// **'Copy {count, plural, =1{1 item} other{{count} items}} to {target}'**
  String clipboardCopyStatus(int count, String target);

  /// No description provided for @readOnlyButton.
  ///
  /// In en, this message translates to:
  /// **'Read-Only'**
  String get readOnlyButton;

  /// No description provided for @pasteHereButton.
  ///
  /// In en, this message translates to:
  /// **'Paste here'**
  String get pasteHereButton;

  /// No description provided for @transferMovedSnack.
  ///
  /// In en, this message translates to:
  /// **'Moved {count, plural, =1{1 item} other{{count} items}}.'**
  String transferMovedSnack(int count);

  /// No description provided for @transferCopiedSnack.
  ///
  /// In en, this message translates to:
  /// **'Copied {count, plural, =1{1 item} other{{count} items}}.'**
  String transferCopiedSnack(int count);

  /// No description provided for @transferCreatedSnack.
  ///
  /// In en, this message translates to:
  /// **'Created {name}.'**
  String transferCreatedSnack(String name);

  /// No description provided for @transferExtractedSnack.
  ///
  /// In en, this message translates to:
  /// **'Extracted {count, plural, =1{1 file} other{{count} files}}.'**
  String transferExtractedSnack(int count);

  /// No description provided for @unavailableLabel.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailableLabel;

  /// No description provided for @unknownLabel.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknownLabel;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'en',
    'es',
    'fr',
    'it',
    'pt',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
