// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Ultimate NTFS';

  @override
  String get refreshStorageTooltip => 'Atualizar armazenamento';

  @override
  String get settingsDiagnosticsTooltip => 'Configurações e diagnósticos';

  @override
  String get storageSectionTitle => 'Armazenamento';

  @override
  String get linkFolderLabel => 'Vincular pasta';

  @override
  String get categoriesSectionTitle => 'Categorias';

  @override
  String get quickAccessSectionTitle => 'Acesso rápido';

  @override
  String get allFilesAccessNeeded => 'Acesso a todos os arquivos necessário';

  @override
  String get allFilesAccessMessage =>
      'Permita o acesso para navegar e gerenciar pastas internas.';

  @override
  String get allowButton => 'Permitir';

  @override
  String get usbUaspOnlyWarning =>
      'Transporte somente UASP detectado (requer BOT)';

  @override
  String get usbCheckingPartitions =>
      'NTFS — Verificando partições e integridade...';

  @override
  String get usbUnmountedHint =>
      'Unidade USB OTG não montada (ex.: NTFS) — toque para acessar';

  @override
  String get mountButton => 'Montar';

  @override
  String get noReadablePartitionsSnack =>
      'Nenhuma partição FAT32 ou NTFS legível encontrada no dispositivo USB.';

  @override
  String get noStorageDetectedTitle => 'Nenhum volume detectado';

  @override
  String get noStorageDetectedSubtitle =>
      'Puxe para atualizar ou vincule uma pasta pelo Storage Access Framework.';

  @override
  String get volumeConnected => 'Conectado';

  @override
  String get volumeTapToGrant => 'Toque para conceder acesso';

  @override
  String get volumeReadOnly => 'Somente leitura';

  @override
  String get volumeUnsupported => 'Não suportado';

  @override
  String get volumeDisconnected => 'Desconectado';

  @override
  String volumeCapacityStatus(
    String used,
    String total,
    String free,
    String status,
  ) {
    return '$used / $total · $free livres · $status';
  }

  @override
  String get viewNtfsHealthLink =>
      'Ver integridade NTFS e guia no Windows (chkdsk /f)';

  @override
  String get safelyEjectingTooltip => 'Ejetando com segurança...';

  @override
  String get safelyEjectUsbTooltip => 'Ejetar USB com segurança';

  @override
  String get categoryImages => 'Imagens';

  @override
  String get categoryVideos => 'Vídeos';

  @override
  String get categoryAudio => 'Áudio';

  @override
  String get categoryDocuments => 'Documentos';

  @override
  String get categoryDownloads => 'Downloads';

  @override
  String get categoryApks => 'APKs';

  @override
  String get categoryArchives => 'Arquivos ZIP';

  @override
  String get categoryRecent => 'Recentes';

  @override
  String get recentFilesTitle => 'Arquivos recentes';

  @override
  String recentCountCached(int count) {
    return '$count em cache';
  }

  @override
  String get favoritesTitle => 'Favoritos';

  @override
  String get largeFilesTitle => 'Arquivos grandes';

  @override
  String largeThresholdLabel(int mb) {
    return '>$mb MB';
  }

  @override
  String get recentlyModifiedTitle => 'Modificados recentemente';

  @override
  String get analyzeStorageTitle => 'Analisar armazenamento';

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
      other: '$count volumes montados',
      one: '1 volume montado',
    );
    return '$used usados de $total ($free disponíveis em $_temp0)';
  }

  @override
  String get ntfsStatusChecking => 'NTFS — Verificando';

  @override
  String get ntfsStatusUnsupported => 'NTFS — Estado não suportado';

  @override
  String get ntfsStatusRecoverableError => 'NTFS — Erro recuperável';

  @override
  String get ntfsStatusReadOnly => 'NTFS — Somente leitura';

  @override
  String get ntfsStatusReadWrite => 'NTFS — Leitura e escrita';

  @override
  String get settingsTitle => 'Configurações e diagnósticos';

  @override
  String get appearanceSection => 'Aparência';

  @override
  String get themeLabel => 'Tema';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Escuro';

  @override
  String get languageLabel => 'Idioma';

  @override
  String get languageSystemDefault => 'Padrão do sistema';

  @override
  String get selectLanguageTitle => 'Escolher idioma';

  @override
  String get securityPrivacySection => 'Segurança e bloqueio';

  @override
  String get appLockTitle => 'Bloqueio do app (PIN)';

  @override
  String get appLockEnabledSubtitle => 'Protegido com PIN';

  @override
  String get appLockEnabledBiometricSubtitle =>
      'Protegido com PIN e impressão digital';

  @override
  String get appLockDisabledSubtitle =>
      'Exigir biometria ou PIN ao abrir o aplicativo';

  @override
  String get fingerprintUnlockTitle => 'Desbloquear com impressão digital';

  @override
  String get fingerprintUnlockSubtitle =>
      'Usar biometria junto com seu PIN reserva';

  @override
  String get fingerprintUnavailableSubtitle =>
      'Nenhuma biometria cadastrada ou sensor indisponível';

  @override
  String get changePinTitle => 'Alterar PIN / Senha';

  @override
  String get changePinSubtitle => 'Atualizar seu PIN de desbloqueio';

  @override
  String get autoLockTimingTitle => 'Tempo de bloqueio automático';

  @override
  String get autoLockImmediate => 'Imediatamente';

  @override
  String get autoLock30s => 'Após 30 segundos';

  @override
  String get autoLockLaunchOnly => 'Somente ao abrir o app';

  @override
  String get fileBrowsingSection => 'Navegação de arquivos';

  @override
  String get showHiddenFilesTitle => 'Mostrar arquivos ocultos';

  @override
  String get showHiddenFilesSubtitle =>
      'Exibir arquivos e pastas iniciados por \".\"';

  @override
  String get largeFileThresholdTitle => 'Limite de arquivo grande';

  @override
  String largeFileThresholdSubtitle(int mb) {
    return 'Destacar arquivos maiores que $mb MB';
  }

  @override
  String mbUnit(int mb) {
    return '$mb MB';
  }

  @override
  String get permissionsUsbSection => 'Permissões Android e USB Host';

  @override
  String get allFilesAccessInternalTitle =>
      'Acesso a todos os arquivos (Interno)';

  @override
  String get grantedLabel => 'Concedido';

  @override
  String get notGrantedInternalSubtitle =>
      'Não concedido — necessário para gerenciar pastas internas';

  @override
  String get grantButton => 'Conceder';

  @override
  String get usbHostOtgTitle => 'Suporte USB Host OTG';

  @override
  String get usbHostSupportedSubtitle =>
      'O hardware suporta USB OTG Mass Storage (BOT)';

  @override
  String get usbHostUnsupportedSubtitle => 'Não detectado no ambiente atual';

  @override
  String get storageEnginesTitle => 'Motores NTFS e FAT32';

  @override
  String get storageEnginesSubtitle =>
      'Unidades montadas pelo sistema usam Android SAF; USB OTG não montado usa libaums (Apache-2.0) para FAT32 e libntfs-3g (GPL-2.0+) para NTFS.';

  @override
  String get appLockScreenTitle => 'Ultimate NTFS bloqueado';

  @override
  String get appLockScreenSubtitle =>
      'Desbloqueie com impressão digital ou digite seu PIN';

  @override
  String get setPinTitle => 'Definir PIN do app';

  @override
  String get setPinSubtitle =>
      'Escolha um PIN de 4 a 8 dígitos para proteger o Ultimate NTFS';

  @override
  String get confirmPinTitle => 'Confirmar PIN';

  @override
  String get confirmPinSubtitle => 'Digite seu PIN novamente para confirmar';

  @override
  String get verifyCurrentPinTitle => 'Digite o PIN atual';

  @override
  String get verifyToDisableLockSubtitle =>
      'Confirme seu PIN para desativar o bloqueio';

  @override
  String get pinDigitRequirementError => 'O PIN deve ter de 4 a 8 dígitos';

  @override
  String get pinsDoNotMatchError => 'Os PINs não coincidem. Tente novamente.';

  @override
  String get wrongPinError => 'PIN incorreto. Tente novamente.';

  @override
  String wrongPinAttemptsRemaining(int remaining) {
    return 'PIN incorreto ($remaining tentativas antes do bloqueio temporário)';
  }

  @override
  String lockoutWaitMessage(int seconds) {
    return 'Muitas tentativas. Tente novamente em ${seconds}s';
  }

  @override
  String get useFingerprintButton => 'Usar impressão digital';

  @override
  String get biometricPromptReason =>
      'Verifique sua identidade para desbloquear o Ultimate NTFS';

  @override
  String get biometricVerifyEnableReason =>
      'Leia sua digital para ativar o desbloqueio biométrico';

  @override
  String get biometricVerifyDisableReason =>
      'Verifique sua identidade para desativar o bloqueio';

  @override
  String get pinCreatedSnack => 'Bloqueio por PIN ativado.';

  @override
  String get pinUpdatedSnack => 'PIN atualizado.';

  @override
  String get appLockDisabledSnack => 'Bloqueio do aplicativo desativado.';

  @override
  String get biometricEnabledSnack => 'Desbloqueio por digital ativado.';

  @override
  String get biometricDisabledSnack => 'Desbloqueio por digital desativado.';

  @override
  String get biometricFailedOrCancelledSnack =>
      'Verificação por digital cancelada ou indisponível.';

  @override
  String get numpadBackspaceTooltip => 'Apagar dígito';

  @override
  String selectedCountLabel(int count) {
    return '$count selecionados';
  }

  @override
  String get selectAllLabel => 'Selecionar tudo';

  @override
  String get searchInFolderHint => 'Pesquisar na pasta...';

  @override
  String itemsCountMeta(String format, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens',
      one: '1 item',
      zero: '0 itens',
    );
    return '$format · $_temp0';
  }

  @override
  String get searchTooltip => 'Pesquisar';

  @override
  String get gridViewTooltip => 'Visualização em grade';

  @override
  String get listViewTooltip => 'Visualização em lista';

  @override
  String get sortByMenu => 'Ordenar por...';

  @override
  String get refreshMenu => 'Atualizar';

  @override
  String get safelyEjectUsbMenu => 'Ejetar USB com segurança';

  @override
  String get usbDisconnectedBanner =>
      'Unidade USB desconectada. Volte ou reconecte o dispositivo.';

  @override
  String mountedReadOnlyBanner(String format) {
    return 'Montado em somente leitura ($format). Copiar funciona; edições estão desativadas.';
  }

  @override
  String get recoveryAction => 'Recuperar';

  @override
  String get noMatchingFilesTitle => 'Nenhum arquivo correspondente';

  @override
  String get folderEmptyTitle => 'Esta pasta está vazia';

  @override
  String get tryDifferentKeyword => 'Tente outra palavra-chave.';

  @override
  String get noFilesInDirectory => 'Nenhum arquivo neste diretório.';

  @override
  String get emptyFolderActionHint =>
      'Toque em + para criar pasta ou colar itens aqui.';

  @override
  String get newFolderButton => 'Nova pasta';

  @override
  String get newButtonTooltip => 'Novo';

  @override
  String get copiedToClipboardMoveSnack =>
      'Pronto para mover. Vá ao destino e toque em Colar aqui.';

  @override
  String get copiedToClipboardCopySnack =>
      'Copiado. Vá ao destino e toque em Colar aqui.';

  @override
  String get sourceDriveDisconnectedSnack =>
      'A unidade de origem não está mais conectada.';

  @override
  String get newFolderMenu => 'Nova pasta';

  @override
  String get newEmptyFileMenu => 'Novo arquivo vazio';

  @override
  String get createFolderTitle => 'Criar pasta';

  @override
  String get folderNameHint => 'Nome da pasta';

  @override
  String get createButton => 'Criar';

  @override
  String get createFileTitle => 'Criar arquivo';

  @override
  String get fileNameHint => 'notas.txt';

  @override
  String get renameTitle => 'Renomear';

  @override
  String get deletePermanentlyTitle => 'Excluir permanentemente?';

  @override
  String deletePermanentlyMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens selecionados',
      one: '1 item selecionado',
    );
    return 'Excluir permanentemente $_temp0? Isso não pode ser desfeito.';
  }

  @override
  String get cancelButton => 'Cancelar';

  @override
  String get deleteButton => 'Excluir';

  @override
  String get compressToZipTitle => 'Compactar em ZIP';

  @override
  String get compressButton => 'Compactar';

  @override
  String get selectFilesToShareSnack =>
      'Selecione um ou mais arquivos para compartilhar.';

  @override
  String get folderLabel => 'Pasta';

  @override
  String get propertiesPreviewMenu => 'Propriedades e visualização';

  @override
  String get moreActionsTooltip => 'Mais ações';

  @override
  String get sortFilesByTitle => 'Ordenar arquivos por';

  @override
  String get sortFieldName => 'Nome';

  @override
  String get sortFieldSize => 'Tamanho';

  @override
  String get sortFieldDateModified => 'Data de modificação';

  @override
  String get sortFieldType => 'Tipo';

  @override
  String get ascendingOrderTitle => 'Ordem crescente';

  @override
  String get copyAction => 'Copiar';

  @override
  String get moveAction => 'Mover';

  @override
  String get zipAction => 'ZIP';

  @override
  String get shareAction => 'Compartilhar';

  @override
  String get detailsAction => 'Detalhes';

  @override
  String get refreshTooltip => 'Atualizar';

  @override
  String noItemsInCategoryTitle(String category) {
    return 'Nenhum item em $category';
  }

  @override
  String get categoryEmptyMessage =>
      'Os itens aparecem aqui quando presentes no Android com permissões.';

  @override
  String get copyToAnotherDriveTooltip => 'Copiar para outra pasta ou USB';

  @override
  String copiedItemReadySnack(String name) {
    return '\"$name\" copiado. Abra o destino e toque em Colar aqui.';
  }

  @override
  String get couldNotLoadStorageTitle =>
      'Não foi possível carregar o armazenamento';

  @override
  String get retryButton => 'Tentar novamente';

  @override
  String get removeFromFavoritesTooltip => 'Remover dos favoritos';

  @override
  String get addToFavoritesTooltip => 'Adicionar aos favoritos';

  @override
  String get editFileContentsLabel => 'Editar conteúdo do arquivo';

  @override
  String get savingLabel => 'Salvando...';

  @override
  String get saveToDriveLabel => 'Salvar na unidade';

  @override
  String savedFileToDriveSnack(String name, String size, String format) {
    return '$name ($size) salvo em $format.';
  }

  @override
  String saveFailedSnack(String error) {
    return 'Falha ao salvar: $error';
  }

  @override
  String couldNotCalculateSizeSnack(String error) {
    return 'Não foi possível calcular o tamanho: $error';
  }

  @override
  String previewUnavailable(String error) {
    return 'Visualização indisponível: $error';
  }

  @override
  String get metadataStorageLabel => 'Unidade';

  @override
  String get metadataPathLabel => 'Caminho';

  @override
  String get metadataTypeLabel => 'Tipo';

  @override
  String get metadataGenericFileType => 'Arquivo';

  @override
  String metadataExtFileType(String ext) {
    return 'Arquivo $ext';
  }

  @override
  String get metadataSizeLabel => 'Tamanho';

  @override
  String metadataSizeBytes(String formatted, int bytes) {
    return '$formatted ($bytes bytes)';
  }

  @override
  String get metadataTapCalculate => 'Toque em Calcular abaixo';

  @override
  String get metadataModifiedLabel => 'Modificado';

  @override
  String get metadataAccessLabel => 'Acesso';

  @override
  String get metadataAccessReadOnly => 'Somente leitura';

  @override
  String get metadataAccessReadWrite => 'Leitura / Escrita';

  @override
  String get editFileButton => 'Editar arquivo';

  @override
  String get calculatingLabel => 'Calculando...';

  @override
  String get calculateSizeButton => 'Calcular tamanho';

  @override
  String get openWithButton => 'Abrir com';

  @override
  String get extractZipButton => 'Extrair ZIP';

  @override
  String get transferInProgressTitle => 'Transferência ou salvamento ativo';

  @override
  String get transferInProgressMessage =>
      'Uma transferência ou salvamento está em andamento. Aguarde a conclusão ou cancele antes de ejetar.';

  @override
  String get keepMountedButton => 'Manter montado';

  @override
  String get cancelTransferButton => 'Cancelar transferência';

  @override
  String safeEjectSuccessSnack(String label) {
    return '\"$label\" desmontado com segurança e cache gravado. Pode desconectar ou tocar em Montar.';
  }

  @override
  String safeEjectFailedSnack(String error) {
    return 'Falha ao ejetar: $error';
  }

  @override
  String driverDiagnosticLabel(String detail) {
    return 'Diagnóstico do driver: $detail';
  }

  @override
  String get windowsChkdskTitle => 'Verificação no Windows (Recomendado)';

  @override
  String get windowsChkdskSteps =>
      'Conecte esta unidade USB a um PC Windows, abra o Prompt de Comando (Admin), execute (substituindo X: pela letra) e use \"Remover hardware com segurança\":';

  @override
  String get windowsFastStartupTitle =>
      'Desativar Inicialização Rápida / Desligamento Completo';

  @override
  String get windowsFastStartupSteps =>
      '1. No Windows: Painel de Controle -> Opções de Energia -> Escolher a função dos botões -> desmarque \"Ligar inicialização rápida\".\n2. Conecte a unidade, reinicie ou desligue totalmente pelo comando abaixo e ejete com segurança:';

  @override
  String get closeButton => 'Fechar';

  @override
  String get ntfsHealthyRwExplanation =>
      'Este volume NTFS passou nas verificações de diário e metadados e está montado com Leitura e Escrita. Use sempre a ejeção segura.';

  @override
  String get ntfsHealthyRoExplanation =>
      'Este volume NTFS está em somente leitura. Ler e copiar arquivos funciona normalmente.';

  @override
  String get ntfsDirtyVolumeExplanation =>
      'O bit dirty de \$Volume no NTFS está ativo. A escrita foi bloqueada para proteger os dados. Copie seus arquivos com segurança.';

  @override
  String get ntfsDirtyLogExplanation =>
      'O diário NTFS \$LogFile indica remoção incorreta no Windows. Montado em somente leitura para evitar corrupção.';

  @override
  String get ntfsFastStartupExplanation =>
      'Hibernação do Windows (hiberfil.sys), Inicialização Rápida ou cache pendente detectados. Montado em somente leitura.';

  @override
  String get ntfsCorruptExplanation =>
      'Erros estruturais no NTFS (\$MFT/\$MFTMirr ou \$LogFile) detectados. Reparos destrutivos automáticos desativados. Copie os arquivos e repare no Windows.';

  @override
  String get ntfsCheckingExplanation =>
      'Verificando integridade do volume NTFS e cabeçalhos...';

  @override
  String get ntfsUnsupportedExplanation =>
      'Este volume NTFS está em estado não suportado ou somente leitura por hardware.';

  @override
  String get copyCommandTooltip => 'Copiar comando';

  @override
  String copiedCommandSnack(String command) {
    return 'Copiado \"$command\"';
  }

  @override
  String get fileExistsTitle => 'O arquivo já existe';

  @override
  String fileExistsMessage(String fileName) {
    return '\"$fileName\" já existe na pasta de destino.';
  }

  @override
  String existingSizeLabel(String size) {
    return 'Tamanho atual: $size';
  }

  @override
  String incomingSizeLabel(String size) {
    return 'Tamanho recebido: $size';
  }

  @override
  String get applyToAllConflictsLabel => 'Aplicar aos próximos conflitos';

  @override
  String get skipButton => 'Ignorar';

  @override
  String get keepBothButton => 'Manter ambos';

  @override
  String get replaceButton => 'Substituir';

  @override
  String get copyingFilesLabel => 'Copiando arquivos';

  @override
  String get movingFilesLabel => 'Movendo arquivos';

  @override
  String get compressingZipLabel => 'Compactando ZIP';

  @override
  String get extractingZipLabel => 'Extraindo ZIP';

  @override
  String clipboardMoveStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens',
      one: '1 item',
    );
    return 'Mover $_temp0 para $target';
  }

  @override
  String clipboardCopyStatus(int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens',
      one: '1 item',
    );
    return 'Copiar $_temp0 para $target';
  }

  @override
  String get readOnlyButton => 'Somente leitura';

  @override
  String get pasteHereButton => 'Colar aqui';

  @override
  String transferMovedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens movidos',
      one: '1 item movido',
    );
    return '$_temp0.';
  }

  @override
  String transferCopiedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens copiados',
      one: '1 item copiado',
    );
    return '$_temp0.';
  }

  @override
  String transferCreatedSnack(String name) {
    return 'Criado $name.';
  }

  @override
  String transferExtractedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count arquivos extraídos',
      one: '1 arquivo extraído',
    );
    return '$_temp0.';
  }

  @override
  String get unavailableLabel => 'Indisponível';

  @override
  String get unknownLabel => 'Desconhecido';
}
