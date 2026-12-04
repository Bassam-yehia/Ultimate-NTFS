// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'Ultimate NTFS';

  @override
  String get refreshStorageTooltip => 'تحديث وحدات التخزين';

  @override
  String get settingsDiagnosticsTooltip => 'الإعدادات والتشخيص';

  @override
  String get storageSectionTitle => 'التخزين';

  @override
  String get linkFolderLabel => 'ربط مجلد';

  @override
  String get categoriesSectionTitle => 'الفئات';

  @override
  String get quickAccessSectionTitle => 'الوصول السريع';

  @override
  String get allFilesAccessNeeded => 'مطلوب إذن الوصول إلى جميع الملفات';

  @override
  String get allFilesAccessMessage =>
      'اسمح بالوصول لتصفح وإدارة مجلدات التخزين الداخلي.';

  @override
  String get allowButton => 'سماح';

  @override
  String get usbUaspOnlyWarning => 'تم اكتشاف وضع UASP فقط (يلزم دعم BOT)';

  @override
  String get usbCheckingPartitions =>
      'NTFS — جارٍ فحص الأقسام وسلامة نظام الملفات...';

  @override
  String get usbUnmountedHint =>
      'محرك أقراص USB OTG غير موصول (مثل NTFS) — اضغط للوصول';

  @override
  String get mountButton => 'توصيل';

  @override
  String get noReadablePartitionsSnack =>
      'لم يتم العثور على أقسام FAT32 أو NTFS قابلة للقراءة على وحدة USB.';

  @override
  String get noStorageDetectedTitle => 'لم يتم اكتشاف وحدات تخزين';

  @override
  String get noStorageDetectedSubtitle =>
      'اسحب للأسفل للتحديث أو اربط مجلدًا عبر إطار الوصول إلى التخزين.';

  @override
  String get volumeConnected => 'متصل';

  @override
  String get volumeTapToGrant => 'اضغط لمنح الإذن';

  @override
  String get volumeReadOnly => 'للقراءة فقط';

  @override
  String get volumeUnsupported => 'غير مدعوم';

  @override
  String get volumeDisconnected => 'غير متصل';

  @override
  String volumeCapacityStatus(
    String used,
    String total,
    String free,
    String status,
  ) {
    return '$used / $total · $free متاح · $status';
  }

  @override
  String get viewNtfsHealthLink =>
      'عرض حالة NTFS ودليل الإصلاح على ويندوز (chkdsk /f)';

  @override
  String get safelyEjectingTooltip => 'جارٍ الإخراج الآمن...';

  @override
  String get safelyEjectUsbTooltip => 'إخراج USB بأمان';

  @override
  String get categoryImages => 'الصور';

  @override
  String get categoryVideos => 'الفيديو';

  @override
  String get categoryAudio => 'الصوت';

  @override
  String get categoryDocuments => 'المستندات';

  @override
  String get categoryDownloads => 'التنزيلات';

  @override
  String get categoryApks => 'ملفات APK';

  @override
  String get categoryArchives => 'الملفات المضغوطة';

  @override
  String get categoryRecent => 'الأخيرة';

  @override
  String get recentFilesTitle => 'الملفات الأخيرة';

  @override
  String recentCountCached(int count) {
    return '$count محفوظة';
  }

  @override
  String get favoritesTitle => 'المفضلة';

  @override
  String get largeFilesTitle => 'الملفات الكبيرة';

  @override
  String largeThresholdLabel(int mb) {
    return 'أكبر من $mb م.ب';
  }

  @override
  String get recentlyModifiedTitle => 'المعدلة حديثًا';

  @override
  String get analyzeStorageTitle => 'تحليل التخزين';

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
      other: '$count وحدة موصولة',
      many: '$count وحدة موصولة',
      few: '$count وحدات موصولة',
      two: 'وحدتين موصولتين',
      one: 'وحدة موصولة واحدة',
      zero: '0 وحدات موصولة',
    );
    return 'تم استخدام $used من $total ($free متاح عبر $_temp0)';
  }

  @override
  String get ntfsStatusChecking => 'NTFS — جارٍ الفحص';

  @override
  String get ntfsStatusUnsupported => 'NTFS — حالة غير مدعومة';

  @override
  String get ntfsStatusRecoverableError => 'NTFS — خطأ قابل للإصلاح';

  @override
  String get ntfsStatusReadOnly => 'NTFS — للقراءة فقط';

  @override
  String get ntfsStatusReadWrite => 'NTFS — قراءة وكتابة';

  @override
  String get settingsTitle => 'الإعدادات وتشخيص التخزين';

  @override
  String get appearanceSection => 'المظهر';

  @override
  String get themeLabel => 'السمة';

  @override
  String get themeSystem => 'النظام';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'داكن';

  @override
  String get languageLabel => 'اللغة';

  @override
  String get languageSystemDefault => 'لغة النظام الافتراضية';

  @override
  String get selectLanguageTitle => 'اختر اللغة';

  @override
  String get securityPrivacySection => 'الأمان وقفل التطبيق';

  @override
  String get appLockTitle => 'قفل التطبيق (PIN / كلمة مرور)';

  @override
  String get appLockEnabledSubtitle => 'محمي برمز PIN';

  @override
  String get appLockEnabledBiometricSubtitle => 'محمي برمز PIN وبصمة الإصبع';

  @override
  String get appLockDisabledSubtitle =>
      'اطلب البصمة أو رمز PIN عند فتح التطبيق';

  @override
  String get fingerprintUnlockTitle => 'الفتح ببصمة الإصبع';

  @override
  String get fingerprintUnlockSubtitle =>
      'استخدم التحقق الحيوي بجانب رمز PIN الاحتياطي';

  @override
  String get fingerprintUnavailableSubtitle =>
      'لا توجد بصمات مسجلة أو مستشعر متاح على هذا الجهاز';

  @override
  String get changePinTitle => 'تغيير رمز PIN / كلمة المرور';

  @override
  String get changePinSubtitle => 'تحديث رمز الفتح الاحتياطي';

  @override
  String get autoLockTimingTitle => 'توقيت القفل التلقائي';

  @override
  String get autoLockImmediate => 'فورًا';

  @override
  String get autoLock30s => 'بعد 30 ثانية';

  @override
  String get autoLockLaunchOnly => 'عند تشغيل التطبيق فقط';

  @override
  String get fileBrowsingSection => 'تصفح الملفات';

  @override
  String get showHiddenFilesTitle => 'إظهار الملفات المخفية';

  @override
  String get showHiddenFilesSubtitle =>
      'عرض الملفات والمجلدات التي تبدأ بنقطة \".\"';

  @override
  String get largeFileThresholdTitle => 'حد الملفات الكبيرة';

  @override
  String largeFileThresholdSubtitle(int mb) {
    return 'تمييز الملفات الأكبر من $mb ميجابايت';
  }

  @override
  String mbUnit(int mb) {
    return '$mb م.ب';
  }

  @override
  String get permissionsUsbSection => 'أذونات أندرويد وحالة USB Host';

  @override
  String get allFilesAccessInternalTitle =>
      'الوصول إلى جميع الملفات (التخزين الداخلي)';

  @override
  String get grantedLabel => 'ممنوح';

  @override
  String get notGrantedInternalSubtitle =>
      'غير ممنوح — مطلوب لإدارة مجلدات التخزين الداخلي بالكامل';

  @override
  String get grantButton => 'منح';

  @override
  String get usbHostOtgTitle => 'دعم USB Host OTG في أندرويد';

  @override
  String get usbHostSupportedSubtitle =>
      'يدعم الجهاز وحدات تخزين USB OTG (وضع BOT)';

  @override
  String get usbHostUnsupportedSubtitle => 'غير مكتشف في البيئة الحالية';

  @override
  String get storageEnginesTitle => 'محركات تخزين NTFS و FAT32';

  @override
  String get storageEnginesSubtitle =>
      'تستخدم الأقراص الموصولة بالنظام Android SAF؛ وتستخدم وحدات USB OTG غير الموصولة libaums (Apache-2.0) لنظام FAT32 و libntfs-3g (GPL-2.0+) لنظام NTFS.';

  @override
  String get appLockScreenTitle => 'تطبيق Ultimate NTFS مقفل';

  @override
  String get appLockScreenSubtitle => 'افتح بالبصمة أو أدخل رمز PIN';

  @override
  String get setPinTitle => 'تعيين رمز PIN للتطبيق';

  @override
  String get setPinSubtitle =>
      'اختر رمزًا من 4 إلى 8 أرقام لحماية Ultimate NTFS';

  @override
  String get confirmPinTitle => 'تأكيد رمز PIN';

  @override
  String get confirmPinSubtitle => 'أعد إدخال الرمز للتأكيد';

  @override
  String get verifyCurrentPinTitle => 'أدخل رمز PIN الحالي';

  @override
  String get verifyToDisableLockSubtitle => 'أكد رمز PIN لإيقاف قفل التطبيق';

  @override
  String get pinDigitRequirementError => 'يجب أن يتكون الرمز من 4 إلى 8 أرقام';

  @override
  String get pinsDoNotMatchError => 'الرمزان غير متطابقين. حاول مجددًا.';

  @override
  String get wrongPinError => 'رمز PIN غير صحيح. حاول مجددًا.';

  @override
  String wrongPinAttemptsRemaining(int remaining) {
    return 'رمز PIN غير صحيح (متبقي $remaining محاولات قبل التبريد)';
  }

  @override
  String lockoutWaitMessage(int seconds) {
    return 'محاولات كثيرة جدًا. حاول بعد $seconds ث';
  }

  @override
  String get useFingerprintButton => 'استخدام بصمة الإصبع';

  @override
  String get biometricPromptReason => 'تحقق من هويتك لفتح Ultimate NTFS';

  @override
  String get biometricVerifyEnableReason => 'امسح بصمتك لتفعيل الفتح بالبصمة';

  @override
  String get biometricVerifyDisableReason => 'تحقق من هويتك لتعطيل قفل التطبيق';

  @override
  String get pinCreatedSnack => 'تم تفعيل قفل التطبيق برمز PIN.';

  @override
  String get pinUpdatedSnack => 'تم تحديث رمز PIN.';

  @override
  String get appLockDisabledSnack => 'تم تعطيل قفل التطبيق.';

  @override
  String get biometricEnabledSnack => 'تم تفعيل الفتح ببصمة الإصبع.';

  @override
  String get biometricDisabledSnack => 'تم تعطيل الفتح ببصمة الإصبع.';

  @override
  String get biometricFailedOrCancelledSnack =>
      'تم إلغاء التحقق بالبصمة أو أنه غير متاح.';

  @override
  String get numpadBackspaceTooltip => 'مسح رقم';

  @override
  String selectedCountLabel(int count) {
    return 'تم تحديد $count';
  }

  @override
  String get selectAllLabel => 'تحديد الكل';

  @override
  String get searchInFolderHint => 'بحث في المجلد...';

  @override
  String itemsCountMeta(String format, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عنصر',
      many: '$count عنصرًا',
      few: '$count عناصر',
      two: 'عنصران',
      one: 'عنصر واحد',
      zero: '0 عناصر',
    );
    return '$format · $_temp0';
  }

  @override
  String get searchTooltip => 'بحث';

  @override
  String get gridViewTooltip => 'عرض الشبكة';

  @override
  String get listViewTooltip => 'عرض القائمة';

  @override
  String get sortByMenu => 'فرز حسب...';

  @override
  String get refreshMenu => 'تحديث';

  @override
  String get safelyEjectUsbMenu => 'إخراج USB بأمان';

  @override
  String get usbDisconnectedBanner =>
      'تم فصل وحدة USB. عد إلى الرئيسية أو أعد توصيلها.';

  @override
  String mountedReadOnlyBanner(String format) {
    return 'موصول للقراءة فقط ($format). النسخ من القرص يعمل؛ التعديلات معطلة.';
  }

  @override
  String get recoveryAction => 'إصلاح';

  @override
  String get noMatchingFilesTitle => 'لا توجد ملفات مطابقة';

  @override
  String get folderEmptyTitle => 'هذا المجلد فارغ';

  @override
  String get tryDifferentKeyword => 'جرّب كلمة بحث مختلفة.';

  @override
  String get noFilesInDirectory => 'لا توجد ملفات في هذا المجلد.';

  @override
  String get emptyFolderActionHint =>
      'اضغط + لإنشاء مجلد أو لصق العناصر المنسوخة هنا.';

  @override
  String get newFolderButton => 'مجلد جديد';

  @override
  String get newButtonTooltip => 'جديد';

  @override
  String get copiedToClipboardMoveSnack =>
      'جاهز للنقل. انتقل إلى الوجهة واضغط لصق هنا.';

  @override
  String get copiedToClipboardCopySnack =>
      'تم النسخ. انتقل إلى الوجهة واضغط لصق هنا.';

  @override
  String get sourceDriveDisconnectedSnack => 'وحدة المصدر لم تعد متصلة.';

  @override
  String get newFolderMenu => 'مجلد جديد';

  @override
  String get newEmptyFileMenu => 'ملف فارغ جديد';

  @override
  String get createFolderTitle => 'إنشاء مجلد';

  @override
  String get folderNameHint => 'اسم المجلد';

  @override
  String get createButton => 'إنشاء';

  @override
  String get createFileTitle => 'إنشاء ملف';

  @override
  String get fileNameHint => 'notes.txt';

  @override
  String get renameTitle => 'إعادة تسمية';

  @override
  String get deletePermanentlyTitle => 'حذف نهائي؟';

  @override
  String deletePermanentlyMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عنصر محدد',
      many: '$count عنصرًا محددًا',
      few: '$count عناصر محددة',
      two: 'عنصرين محددين',
      one: 'عنصر واحد محدد',
      zero: '0 عناصر',
    );
    return 'هل تريد حذف $_temp0 نهائيًا؟ لا يمكن التراجع عن هذا.';
  }

  @override
  String get cancelButton => 'إلغاء';

  @override
  String get deleteButton => 'حذف';

  @override
  String get compressToZipTitle => 'ضغط إلى ZIP';

  @override
  String get compressButton => 'ضغط';

  @override
  String get selectFilesToShareSnack => 'حدد ملفًا واحدًا أو أكثر للمشاركة.';

  @override
  String get folderLabel => 'مجلد';

  @override
  String get propertiesPreviewMenu => 'الخصائص والمعاينة';

  @override
  String get moreActionsTooltip => 'المزيد من الإجراءات';

  @override
  String get sortFilesByTitle => 'فرز الملفات حسب';

  @override
  String get sortFieldName => 'الاسم';

  @override
  String get sortFieldSize => 'الحجم';

  @override
  String get sortFieldDateModified => 'تاريخ التعديل';

  @override
  String get sortFieldType => 'النوع';

  @override
  String get ascendingOrderTitle => 'ترتيب تصاعدي';

  @override
  String get copyAction => 'نسخ';

  @override
  String get moveAction => 'نقل';

  @override
  String get zipAction => 'ضغط ZIP';

  @override
  String get shareAction => 'مشاركة';

  @override
  String get detailsAction => 'التفاصيل';

  @override
  String get refreshTooltip => 'تحديث';

  @override
  String noItemsInCategoryTitle(String category) {
    return 'لا توجد عناصر في $category';
  }

  @override
  String get categoryEmptyMessage =>
      'تظهر العناصر هنا عندما تتوفر في تخزين أندرويد مع الأذونات الممنوحة.';

  @override
  String get copyToAnotherDriveTooltip => 'نسخ إلى مجلد آخر أو USB';

  @override
  String copiedItemReadySnack(String name) {
    return 'تم نسخ \"$name\". افتح الوجهة واضغط لصق هنا.';
  }

  @override
  String get couldNotLoadStorageTitle => 'تعذر تحميل التخزين';

  @override
  String get retryButton => 'إعادة المحاولة';

  @override
  String get removeFromFavoritesTooltip => 'إزالة من المفضلة';

  @override
  String get addToFavoritesTooltip => 'إضافة إلى المفضلة';

  @override
  String get editFileContentsLabel => 'تعديل محتوى الملف';

  @override
  String get savingLabel => 'جارٍ الحفظ...';

  @override
  String get saveToDriveLabel => 'حفظ على القرص';

  @override
  String savedFileToDriveSnack(String name, String size, String format) {
    return 'تم حفظ $name ($size) على $format.';
  }

  @override
  String saveFailedSnack(String error) {
    return 'فشل الحفظ: $error';
  }

  @override
  String couldNotCalculateSizeSnack(String error) {
    return 'تعذر حساب الحجم: $error';
  }

  @override
  String previewUnavailable(String error) {
    return 'المعاينة غير متاحة: $error';
  }

  @override
  String get metadataStorageLabel => 'التخزين';

  @override
  String get metadataPathLabel => 'المسار';

  @override
  String get metadataTypeLabel => 'النوع';

  @override
  String get metadataGenericFileType => 'ملف';

  @override
  String metadataExtFileType(String ext) {
    return 'ملف $ext';
  }

  @override
  String get metadataSizeLabel => 'الحجم';

  @override
  String metadataSizeBytes(String formatted, int bytes) {
    return '$formatted ($bytes بايت)';
  }

  @override
  String get metadataTapCalculate => 'اضغط حساب الحجم بالأسفل';

  @override
  String get metadataModifiedLabel => 'تاريخ التعديل';

  @override
  String get metadataAccessLabel => 'الوصول';

  @override
  String get metadataAccessReadOnly => 'للقراءة فقط';

  @override
  String get metadataAccessReadWrite => 'قراءة / كتابة';

  @override
  String get editFileButton => 'تعديل الملف';

  @override
  String get calculatingLabel => 'جارٍ الحساب...';

  @override
  String get calculateSizeButton => 'حساب الحجم';

  @override
  String get openWithButton => 'فتح باستخدام';

  @override
  String get extractZipButton => 'استخراج ZIP';

  @override
  String get transferInProgressTitle => 'عملية نقل أو حفظ قيد التشغيل';

  @override
  String get transferInProgressMessage =>
      'يوجد حاليًا نقل ملفات أو حفظ تعديل نشط. انتظر اكتماله أو ألغِ النقل النشط قبل إخراج USB.';

  @override
  String get keepMountedButton => 'الإبقاء موصولًا';

  @override
  String get cancelTransferButton => 'إلغاء النقل';

  @override
  String safeEjectSuccessSnack(String label) {
    return 'تم فصل \"$label\" بأمان ومسح الذاكرة المؤقتة. يمكنك نزع الكابل بأمان أو الضغط على توصيل لإعادة الوصل.';
  }

  @override
  String safeEjectFailedSnack(String error) {
    return 'فشل الإخراج الآمن: $error';
  }

  @override
  String driverDiagnosticLabel(String detail) {
    return 'تشخيص المشغل: $detail';
  }

  @override
  String get windowsChkdskTitle => 'فحص نظام ملفات ويندوز (موصى به)';

  @override
  String get windowsChkdskSteps =>
      'وصّل محرك USB بجهاز ويندوز، افتح موجه الأوامر كمسؤول، وشغّل الأمر التالي (مع استبدال X: بحرف القرص)، ثم اختر \"إزالة الأجهزة بأمان\":';

  @override
  String get windowsFastStartupTitle =>
      'تعطيل بدء التشغيل السريع / الإيقاف الكامل لويندوز';

  @override
  String get windowsFastStartupSteps =>
      '1. في ويندوز: لوحة التحكم -> خيارات الطاقة -> اختيار ما تفعله أزرار الطاقة -> ألغِ تحديد \"تشغيل بدء التشغيل السريع\".\n2. وصّل القرص، ونفّذ إعادة تشغيل أو أمر الإيقاف الكامل أدناه، ثم أخرجه بأمان:';

  @override
  String get closeButton => 'إغلاق';

  @override
  String get ntfsHealthyRwExplanation =>
      'اجتازت وحدة NTFS فحوصات السجل والبيانات الوصفية وتم توصيلها بصلاحية القراءة والكتابة الكاملة. استخدم دائمًا الإخراج الآمن قبل فصل كابل USB.';

  @override
  String get ntfsHealthyRoExplanation =>
      'تم توصيل وحدة NTFS هذه للقراءة فقط. قراءة الملفات ونسخها من القرص تعمل بأمان.';

  @override
  String get ntfsDirtyVolumeExplanation =>
      'علامة الخطأ (\$Volume dirty bit) مفعلة في NTFS. ولأن مشغلات مساحة المستخدم لا تقوم بإصلاح هيكلي كامل لـ NTFS، يتم منع الكتابة لحماية البيانات. يمكنك قراءة ونسخ ملفاتك بأمان الآن.';

  @override
  String get ntfsDirtyLogExplanation =>
      'يشير سجل NTFS (\$LogFile) إلى فصل غير سليم أو انقطاع مفاجئ بدون إخراج نظيف من ويندوز. تم التوصيل للقراءة فقط لتجنب تلف بيانات الدليل غير المثبتة.';

  @override
  String get ntfsFastStartupExplanation =>
      'تم اكتشاف إسبات ويندوز (hiberfil.sys) أو بدء التشغيل السريع أو ذاكرة بيانات NTFS غير محفوظة من ويندوز. قد تتعارض الكتابة من أندرويد مع حالة ويندوز المؤقتة، لذا تم التوصيل للقراءة فقط.';

  @override
  String get ntfsCorruptExplanation =>
      'تم اكتشاف أخطاء في بنية نظام ملفات NTFS (عدم تطابق \$MFT/\$MFTMirr أو \$LogFile). الإصلاح التلقائي الضار معطل لحماية بياناتك. انسخ الملفات المهمة في وضع القراءة فقط ثم أصلح القرص على ويندوز.';

  @override
  String get ntfsCheckingExplanation =>
      'جارٍ فحص سلامة وحدة NTFS وترويسات الأقسام...';

  @override
  String get ntfsUnsupportedExplanation =>
      'وحدة NTFS هذه في حالة غير مدعومة أو محمية ضد الكتابة من العتاد ولا يمكن تعديلها بأمان.';

  @override
  String get copyCommandTooltip => 'نسخ الأمر';

  @override
  String copiedCommandSnack(String command) {
    return 'تم نسخ \"$command\"';
  }

  @override
  String get fileExistsTitle => 'الملف موجود بالفعل';

  @override
  String fileExistsMessage(String fileName) {
    return '\"$fileName\" موجود بالفعل في المجلد الوجهة.';
  }

  @override
  String existingSizeLabel(String size) {
    return 'الحجم الحالي: $size';
  }

  @override
  String incomingSizeLabel(String size) {
    return 'حجم الملف الوارد: $size';
  }

  @override
  String get applyToAllConflictsLabel => 'تطبيق على جميع التعارضات المتبقية';

  @override
  String get skipButton => 'تخطي';

  @override
  String get keepBothButton => 'الاحتفاظ بالاثنين';

  @override
  String get replaceButton => 'استبدال';

  @override
  String get copyingFilesLabel => 'جارٍ نسخ الملفات';

  @override
  String get movingFilesLabel => 'جارٍ نقل الملفات';

  @override
  String get compressingZipLabel => 'جارٍ ضغط ZIP';

  @override
  String get extractingZipLabel => 'جارٍ استخراج ZIP';

  @override
  String clipboardMoveStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عنصر',
      many: '$count عنصرًا',
      few: '$count عناصر',
      two: 'عنصرين',
      one: 'عنصر واحد',
      zero: '0 عناصر',
    );
    return 'نقل $_temp0 إلى $target';
  }

  @override
  String clipboardCopyStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عنصر',
      many: '$count عنصرًا',
      few: '$count عناصر',
      two: 'عنصرين',
      one: 'عنصر واحد',
      zero: '0 عناصر',
    );
    return 'نسخ $_temp0 إلى $target';
  }

  @override
  String get readOnlyButton => 'للقراءة فقط';

  @override
  String get pasteHereButton => 'لصق هنا';

  @override
  String transferMovedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عنصر',
      many: '$count عنصرًا',
      few: '$count عناصر',
      two: 'عنصرين',
      one: 'عنصر واحد',
      zero: '0 عناصر',
    );
    return 'تم نقل $_temp0.';
  }

  @override
  String transferCopiedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عنصر',
      many: '$count عنصرًا',
      few: '$count عناصر',
      two: 'عنصرين',
      one: 'عنصر واحد',
      zero: '0 عناصر',
    );
    return 'تم نسخ $_temp0.';
  }

  @override
  String transferCreatedSnack(String name) {
    return 'تم إنشاء $name.';
  }

  @override
  String transferExtractedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ملف',
      many: '$count ملفًا',
      few: '$count ملفات',
      two: 'ملفين',
      one: 'ملف واحد',
      zero: '0 ملفات',
    );
    return 'تم استخراج $_temp0.';
  }

  @override
  String get unavailableLabel => 'غير متاح';

  @override
  String get unknownLabel => 'غير معروف';
}
