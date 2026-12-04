import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../l10n/app_localizations_en.dart';
import '../../features/transfer/transfer_controller.dart';
import '../../storage/domain/storage_volume.dart';

/// Convenient localization and directional layout helpers on [BuildContext].
extension BuildContextL10n on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this) ?? AppLocalizationsEn();

  bool get isRtl => Directionality.of(this) == TextDirection.rtl;
}

/// Supported language codes and their native endonyms for the Settings picker.
abstract final class AppSupportedLocales {
  static const List<({String code, String nativeName})> entries = [
    (code: 'ar', nativeName: 'العربية'),
    (code: 'en', nativeName: 'English'),
    (code: 'es', nativeName: 'Español'),
    (code: 'pt', nativeName: 'Português'),
    (code: 'fr', nativeName: 'Français'),
    (code: 'it', nativeName: 'Italiano'),
    (code: 'de', nativeName: 'Deutsch'),
  ];

  static final Set<String> codes = entries.map((e) => e.code).toSet();

  static String displayName(String? code, AppLocalizations l10n) {
    if (code == null || code.isEmpty) return l10n.languageSystemDefault;
    for (final entry in entries) {
      if (entry.code == code) return entry.nativeName;
    }
    return l10n.languageSystemDefault;
  }
}

/// Localized status label resolution for [StorageVolumeInfo] while keeping
/// the domain model independent of [BuildContext].
extension StorageVolumeL10n on StorageVolumeInfo {
  String localizedNtfsStatus(AppLocalizations l10n) {
    if (healthState == NtfsHealthState.checking) return l10n.ntfsStatusChecking;
    if (healthState == NtfsHealthState.corrupt ||
        healthState == NtfsHealthState.unsupported ||
        status == VolumeConnectionStatus.unsupported) {
      return l10n.ntfsStatusUnsupported;
    }
    if (healthState == NtfsHealthState.dirtyVolume ||
        healthState == NtfsHealthState.dirtyLogFile ||
        healthState == NtfsHealthState.windowsFastStartupOrCache) {
      return l10n.ntfsStatusRecoverableError;
    }
    if (isReadOnly) return l10n.ntfsStatusReadOnly;
    return l10n.ntfsStatusReadWrite;
  }

  String localizedConnectionStatus(AppLocalizations l10n) {
    if (isNtfs) return localizedNtfsStatus(l10n);
    return switch (status) {
      VolumeConnectionStatus.mounted => l10n.volumeConnected,
      VolumeConnectionStatus.requiresPermission => l10n.volumeTapToGrant,
      VolumeConnectionStatus.readOnly => l10n.volumeReadOnly,
      VolumeConnectionStatus.unsupported => l10n.volumeUnsupported,
      VolumeConnectionStatus.disconnected => l10n.volumeDisconnected,
    };
  }
}

/// Localized resolution for structured transfer completion events.
extension TransferFeedbackL10n on TransferStatusFeedback {
  String localize(AppLocalizations l10n) => switch (kind) {
        TransferStatusKind.moved => l10n.transferMovedSnack(count),
        TransferStatusKind.copied => l10n.transferCopiedSnack(count),
        TransferStatusKind.created =>
          l10n.transferCreatedSnack(itemName ?? ''),
        TransferStatusKind.extracted => l10n.transferExtractedSnack(count),
      };
}
