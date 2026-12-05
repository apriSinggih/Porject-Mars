import 'package:flutter/material.dart';

enum AppLanguage { en, id }

class AppLanguageScope extends InheritedWidget {
  const AppLanguageScope({
    super.key,
    required this.language,
    required this.strings,
    this.onToggleLanguage,
    required super.child,
  });

  final AppLanguage language;
  final AppStrings strings;
  final VoidCallback? onToggleLanguage;

  static AppStrings stringsOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppLanguageScope>();
    return scope?.strings ?? AppStrings.en;
  }

  static AppLanguage languageOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppLanguageScope>();
    return scope?.language ?? AppLanguage.en;
  }

  static VoidCallback? toggleOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppLanguageScope>();
    return scope?.onToggleLanguage;
  }

  @override
  bool updateShouldNotify(covariant AppLanguageScope oldWidget) =>
      oldWidget.language != language;
}

extension AppStringsContext on BuildContext {
  AppStrings get l10n => AppLanguageScope.stringsOf(this);
  AppLanguage get appLanguage => AppLanguageScope.languageOf(this);
  VoidCallback? get onToggleLanguage => AppLanguageScope.toggleOf(this);
}

class AppStrings {
  const AppStrings({
    required this.languageCode,
    required this.switchLanguageTooltip,
    required this.switchToLightTooltip,
    required this.switchToDarkTooltip,
    required this.environmentHeader,
    required this.noEnvironment,
    required this.createEnvironmentTooltip,
    required this.editEnvironmentTooltip,
    required this.reloadWorkspaceTooltip,
    required this.collectionsTab,
    required this.historyTab,
    required this.workspaceHeader,
    required this.newButton,
    required this.newRequestButton,
    required this.recentCallsHeader,
    required this.clearButton,
    required this.loadingWorkspace,
    required this.retryButton,
    required this.noCollections,
    required this.noRequestsInCollection,
    required this.noHistoryYet,
    required this.unsavedChangesTooltip,
    required this.untitledRequest,
    required this.unsavedBadge,
    required this.saveButton,
    required this.savingButton,
    required this.sendButton,
    required this.sendingButton,
    required this.urlHint,
    required this.varPlaceholderTooltip,
    required this.tipNoEnv,
    required this.activeEnvHintPrefix,
    required this.activeEnvHintSuffix,
    required this.varsDetectedSelectEnv,
    required this.varsDetectedPrefix,
    required this.paramsTab,
    required this.headersTab,
    required this.bodyTab,
    required this.optionsTab,
    required this.noQueryParams,
    required this.addParamButton,
    required this.paramKeyHint,
    required this.paramValueHint,
    required this.noCustomHeaders,
    required this.addHeaderButton,
    required this.headerNameHint,
    required this.headerValueHint,
    required this.formatJsonButton,
    required this.noBodyMessage,
    required this.plainTextBodyHint,
    required this.requestTimeoutLabel,
    required this.requestTimeoutHelper,
    required this.followRedirectsTitle,
    required this.followRedirectsSubtitle,
    required this.skipTlsTitle,
    required this.skipTlsSubtitle,
    required this.executingRequest,
    required this.engineRecoveringTitle,
    required this.engineRecoveringSubtitle,
    required this.emptyResponsePrompt,
    required this.totalLabel,
    required this.sizeLabel,
    required this.copySummaryButton,
    required this.summaryCopiedMessage,
    required this.bodyCopiedMessage,
    required this.responseBodyTab,
    required this.responseHeadersTab,
    required this.rawLabel,
    required this.copyBodyButton,
    required this.copyFullBodyButton,
    required this.formatAnywayButton,
    required this.showFullBodyButton,
    required this.emptyResponseBody,
    required this.noResponseHeaders,
    required this.retryRequestButton,
    required this.restartEngineButton,
    required this.newEnvironmentTitle,
    required this.editEnvironmentTitle,
    required this.environmentNameLabel,
    required this.variablesTitle,
    required this.addVariableButton,
    required this.noVariablesDefined,
    required this.cancelButton,
    required this.saveYamlButton,
    required this.workspaceReloadedMessage,
    required this.editAction,
    required this.renameAction,
    required this.deleteAction,
    required this.createCollectionButton,
    required this.newCollectionTitle,
    required this.editCollectionTitle,
    required this.renameCollectionTitle,
    required this.collectionNameLabel,
    required this.collectionDescriptionLabel,
    required this.collectionNameRequired,
    required this.deleteCollectionTitle,
    required this.deleteCollectionConfirm,
    required this.renameRequestTitle,
    required this.requestNameLabel,
    required this.requestNameRequired,
    required this.deleteRequestTitle,
    required this.deleteRequestConfirm,
    required this.collectionSavedMessage,
    required this.collectionDeletedMessage,
    required this.requestRenamedMessage,
    required this.requestDeletedMessage,
    required this.moreActionsTooltip,
    required this.renameRequestTooltip,
    required this.addCollectionTooltip,
    required this.addFolderAction,
    required this.addRequestAction,
    required this.newFolderTitle,
    required this.renameFolderTitle,
    required this.folderNameLabel,
    required this.folderNameRequired,
    required this.deleteFolderTitle,
    required this.deleteFolderConfirm,
    required this.newRequestDialogTitle,
    required this.requestUrlLabel,
    required this.requestUrlRequired,
    required this.collectionCreatedMessage,
    required this.folderCreatedMessage,
    required this.folderRenamedMessage,
    required this.folderDeletedMessage,
    required this.requestCreatedMessage,
  });

  final String languageCode;
  final String switchLanguageTooltip;
  final String switchToLightTooltip;
  final String switchToDarkTooltip;
  final String environmentHeader;
  final String noEnvironment;
  final String createEnvironmentTooltip;
  final String editEnvironmentTooltip;
  final String reloadWorkspaceTooltip;
  final String collectionsTab;
  final String historyTab;
  final String workspaceHeader;
  final String newButton;
  final String newRequestButton;
  final String recentCallsHeader;
  final String clearButton;
  final String loadingWorkspace;
  final String retryButton;
  final String noCollections;
  final String noRequestsInCollection;
  final String noHistoryYet;
  final String unsavedChangesTooltip;
  final String untitledRequest;
  final String unsavedBadge;
  final String saveButton;
  final String savingButton;
  final String sendButton;
  final String sendingButton;
  final String urlHint;
  final String varPlaceholderTooltip;
  final String tipNoEnv;
  final String activeEnvHintPrefix;
  final String activeEnvHintSuffix;
  final String varsDetectedSelectEnv;
  final String varsDetectedPrefix;
  final String paramsTab;
  final String headersTab;
  final String bodyTab;
  final String optionsTab;
  final String noQueryParams;
  final String addParamButton;
  final String paramKeyHint;
  final String paramValueHint;
  final String noCustomHeaders;
  final String addHeaderButton;
  final String headerNameHint;
  final String headerValueHint;
  final String formatJsonButton;
  final String noBodyMessage;
  final String plainTextBodyHint;
  final String requestTimeoutLabel;
  final String requestTimeoutHelper;
  final String followRedirectsTitle;
  final String followRedirectsSubtitle;
  final String skipTlsTitle;
  final String skipTlsSubtitle;
  final String executingRequest;
  final String engineRecoveringTitle;
  final String engineRecoveringSubtitle;
  final String emptyResponsePrompt;
  final String totalLabel;
  final String sizeLabel;
  final String copySummaryButton;
  final String summaryCopiedMessage;
  final String bodyCopiedMessage;
  final String responseBodyTab;
  final String responseHeadersTab;
  final String rawLabel;
  final String copyBodyButton;
  final String copyFullBodyButton;
  final String formatAnywayButton;
  final String showFullBodyButton;
  final String emptyResponseBody;
  final String noResponseHeaders;
  final String retryRequestButton;
  final String restartEngineButton;
  final String newEnvironmentTitle;
  final String editEnvironmentTitle;
  final String environmentNameLabel;
  final String variablesTitle;
  final String addVariableButton;
  final String noVariablesDefined;
  final String cancelButton;
  final String saveYamlButton;
  final String workspaceReloadedMessage;
  final String editAction;
  final String renameAction;
  final String deleteAction;
  final String createCollectionButton;
  final String newCollectionTitle;
  final String editCollectionTitle;
  final String renameCollectionTitle;
  final String collectionNameLabel;
  final String collectionDescriptionLabel;
  final String collectionNameRequired;
  final String deleteCollectionTitle;
  final String deleteCollectionConfirm;
  final String renameRequestTitle;
  final String requestNameLabel;
  final String requestNameRequired;
  final String deleteRequestTitle;
  final String deleteRequestConfirm;
  final String collectionSavedMessage;
  final String collectionDeletedMessage;
  final String requestRenamedMessage;
  final String requestDeletedMessage;
  final String moreActionsTooltip;
  final String renameRequestTooltip;
  final String addCollectionTooltip;
  final String addFolderAction;
  final String addRequestAction;
  final String newFolderTitle;
  final String renameFolderTitle;
  final String folderNameLabel;
  final String folderNameRequired;
  final String deleteFolderTitle;
  final String deleteFolderConfirm;
  final String newRequestDialogTitle;
  final String requestUrlLabel;
  final String requestUrlRequired;
  final String collectionCreatedMessage;
  final String folderCreatedMessage;
  final String folderRenamedMessage;
  final String folderDeletedMessage;
  final String requestCreatedMessage;

  static AppStrings of(AppLanguage language) =>
      language == AppLanguage.id ? id : en;

  static const en = AppStrings(
    languageCode: 'EN',
    switchLanguageTooltip: 'Ganti ke Bahasa Indonesia',
    switchToLightTooltip: 'Switch to Light Mode',
    switchToDarkTooltip: 'Switch to Dark Mode',
    environmentHeader: 'ENVIRONMENT',
    noEnvironment: 'No Environment',
    createEnvironmentTooltip: 'Create environment',
    editEnvironmentTooltip: 'Edit environment variables',
    reloadWorkspaceTooltip: 'Reload workspace',
    collectionsTab: 'Collections',
    historyTab: 'History',
    workspaceHeader: 'WORKSPACE',
    newButton: 'New',
    newRequestButton: 'New Request',
    recentCallsHeader: 'RECENT CALLS',
    clearButton: 'Clear',
    loadingWorkspace: 'Loading workspace...',
    retryButton: 'Retry',
    noCollections: 'No collections found in workspace.',
    noRequestsInCollection: 'No requests in this collection.',
    noHistoryYet:
        'No execution history yet. Send a request to record method, final URL, status, and timing.',
    unsavedChangesTooltip: 'Unsaved changes',
    untitledRequest: 'Untitled Request',
    unsavedBadge: 'Unsaved',
    saveButton: 'Save',
    savingButton: 'Saving...',
    sendButton: 'Send',
    sendingButton: 'Sending...',
    urlHint: 'https://api.example.com/v1/users or {{BASE_URL}}/users',
    varPlaceholderTooltip:
        'Supports environment placeholders like {{BASE_URL}}',
    tipNoEnv:
        'Tip: Wrap placeholders in {{VAR}} and choose an environment on the left.',
    activeEnvHintPrefix: 'Active environment: ',
    activeEnvHintSuffix: ' — use {{VAR}} in URL, params, headers, or body.',
    varsDetectedSelectEnv: 'Variables detected (select an environment):',
    varsDetectedPrefix: 'Variables',
    paramsTab: 'Params',
    headersTab: 'Headers',
    bodyTab: 'Body',
    optionsTab: 'Options',
    noQueryParams: 'No query parameters configured.',
    addParamButton: 'Add Param',
    paramKeyHint: 'Param key',
    paramValueHint: 'Param value (supports {{VAR}})',
    noCustomHeaders: 'No custom headers configured.',
    addHeaderButton: 'Add Header',
    headerNameHint: 'Header name',
    headerValueHint: 'Header value (supports {{VAR}})',
    formatJsonButton: 'Format JSON',
    noBodyMessage: 'This request does not send a body.',
    plainTextBodyHint: 'Enter plain text request body...',
    requestTimeoutLabel: 'Request Timeout',
    requestTimeoutHelper:
        'Uses Go duration syntax (ms, s, m). Leave empty for default.',
    followRedirectsTitle: 'Follow Redirects',
    followRedirectsSubtitle:
        'Automatically follow HTTP 3xx redirect responses.',
    skipTlsTitle: 'Skip TLS Verification',
    skipTlsSubtitle:
        'Allow self-signed or untrusted TLS certificates (for local testing only).',
    executingRequest: 'Executing request via Go engine...',
    engineRecoveringTitle: 'Local Go engine is recovering...',
    engineRecoveringSubtitle: 'Please wait a moment before sending requests.',
    emptyResponsePrompt:
        'Send a request to view status, response headers, body, and network timing.',
    totalLabel: 'Total',
    sizeLabel: 'Size',
    copySummaryButton: 'Copy Summary',
    summaryCopiedMessage: 'Status & timing copied to clipboard',
    bodyCopiedMessage: 'Response body copied to clipboard',
    responseBodyTab: 'Response Body',
    responseHeadersTab: 'Response Headers',
    rawLabel: 'Raw',
    copyBodyButton: 'Copy Body',
    copyFullBodyButton: 'Copy Full Body',
    formatAnywayButton: 'Format Anyway',
    showFullBodyButton: 'Show Full Body',
    emptyResponseBody: '(empty response body)',
    noResponseHeaders: 'No response headers.',
    retryRequestButton: 'Retry Request',
    restartEngineButton: 'Restart Engine',
    newEnvironmentTitle: 'New Environment',
    editEnvironmentTitle: 'Edit Environment',
    environmentNameLabel: 'Environment Name',
    variablesTitle: 'Variables',
    addVariableButton: 'Add Variable',
    noVariablesDefined: 'No variables defined yet.',
    cancelButton: 'Cancel',
    saveYamlButton: 'Save YAML',
    workspaceReloadedMessage: 'Workspace reloaded from disk',
    editAction: 'Edit',
    renameAction: 'Rename',
    deleteAction: 'Delete',
    createCollectionButton: 'Create Collection',
    newCollectionTitle: 'New Collection',
    editCollectionTitle: 'Edit Collection',
    renameCollectionTitle: 'Rename Collection',
    collectionNameLabel: 'Collection Name',
    collectionDescriptionLabel: 'Description (optional)',
    collectionNameRequired: 'Collection name is required.',
    deleteCollectionTitle: 'Delete Collection',
    deleteCollectionConfirm:
        'Delete this collection and all saved requests inside it? Environments will be kept.',
    renameRequestTitle: 'Rename Request',
    requestNameLabel: 'Request Name',
    requestNameRequired: 'Request name is required.',
    deleteRequestTitle: 'Delete Request',
    deleteRequestConfirm:
        'Permanently delete this saved request file from disk?',
    collectionSavedMessage: 'Collection updated',
    collectionDeletedMessage: 'Collection deleted',
    requestRenamedMessage: 'Request renamed',
    requestDeletedMessage: 'Request deleted',
    moreActionsTooltip: 'Actions',
    renameRequestTooltip: 'Rename request',
    addCollectionTooltip: 'New Collection',
    addFolderAction: 'New Folder',
    addRequestAction: 'New Request',
    newFolderTitle: 'New Folder',
    renameFolderTitle: 'Rename Folder',
    folderNameLabel: 'Folder Name',
    folderNameRequired: 'Folder name is required.',
    deleteFolderTitle: 'Delete Folder',
    deleteFolderConfirm:
        'Permanently delete this folder and all requests inside it?',
    newRequestDialogTitle: 'New Request',
    requestUrlLabel: 'URL',
    requestUrlRequired: 'Request URL is required.',
    collectionCreatedMessage: 'Collection created',
    folderCreatedMessage: 'Folder created',
    folderRenamedMessage: 'Folder renamed',
    folderDeletedMessage: 'Folder deleted',
    requestCreatedMessage: 'Request created',
  );

  static const id = AppStrings(
    languageCode: 'ID',
    switchLanguageTooltip: 'Switch to English',
    switchToLightTooltip: 'Ganti ke Mode Terang',
    switchToDarkTooltip: 'Ganti ke Mode Gelap',
    environmentHeader: 'ENVIRONMENT',
    noEnvironment: 'Tanpa Environment',
    createEnvironmentTooltip: 'Buat environment',
    editEnvironmentTooltip: 'Ubah variabel environment',
    reloadWorkspaceTooltip: 'Muat ulang workspace',
    collectionsTab: 'Koleksi',
    historyTab: 'Riwayat',
    workspaceHeader: 'WORKSPACE',
    newButton: 'Baru',
    newRequestButton: 'Request Baru',
    recentCallsHeader: 'PANGGILAN TERAKHIR',
    clearButton: 'Bersihkan',
    loadingWorkspace: 'Memuat workspace...',
    retryButton: 'Coba Lagi',
    noCollections: 'Tidak ada koleksi di workspace.',
    noRequestsInCollection: 'Belum ada request di koleksi ini.',
    noHistoryYet:
        'Belum ada riwayat eksekusi. Kirim request untuk mencatat method, URL final, status, dan waktu.',
    unsavedChangesTooltip: 'Perubahan belum disimpan',
    untitledRequest: 'Request Tanpa Judul',
    unsavedBadge: 'Belum Disimpan',
    saveButton: 'Simpan',
    savingButton: 'Menyimpan...',
    sendButton: 'Kirim',
    sendingButton: 'Mengirim...',
    urlHint: 'https://api.example.com/v1/users atau {{BASE_URL}}/users',
    varPlaceholderTooltip:
        'Mendukung variabel environment seperti {{BASE_URL}}',
    tipNoEnv:
        'Tips: Gunakan {{VAR}} dan pilih environment aktif di panel kiri.',
    activeEnvHintPrefix: 'Environment aktif: ',
    activeEnvHintSuffix: ' — gunakan {{VAR}} pada URL, parameter, header, atau body.',
    varsDetectedSelectEnv: 'Variabel terdeteksi (pilih environment):',
    varsDetectedPrefix: 'Variabel',
    paramsTab: 'Parameter',
    headersTab: 'Header',
    bodyTab: 'Body',
    optionsTab: 'Opsi',
    noQueryParams: 'Belum ada parameter query.',
    addParamButton: 'Tambah Parameter',
    paramKeyHint: 'Nama parameter',
    paramValueHint: 'Nilai parameter (mendukung {{VAR}})',
    noCustomHeaders: 'Belum ada header khusus.',
    addHeaderButton: 'Tambah Header',
    headerNameHint: 'Nama header',
    headerValueHint: 'Nilai header (mendukung {{VAR}})',
    formatJsonButton: 'Format JSON',
    noBodyMessage: 'Request ini tidak mengirim body.',
    plainTextBodyHint: 'Masukkan teks body request...',
    requestTimeoutLabel: 'Batas Waktu Request',
    requestTimeoutHelper:
        'Gunakan format durasi Go (ms, s, m). Kosongkan untuk default.',
    followRedirectsTitle: 'Ikuti Redirect',
    followRedirectsSubtitle: 'Otomatis mengikuti respons redirect HTTP 3xx.',
    skipTlsTitle: 'Lewati Verifikasi TLS',
    skipTlsSubtitle:
        'Izinkan sertifikat TLS self-signed (khusus pengujian lokal).',
    executingRequest: 'Menjalankan request melalui Go engine...',
    engineRecoveringTitle: 'Go engine lokal sedang dipulihkan...',
    engineRecoveringSubtitle: 'Harap tunggu sebentar sebelum mengirim request.',
    emptyResponsePrompt:
        'Kirim request untuk melihat status, header respons, body, dan rincian waktu jaringan.',
    totalLabel: 'Total',
    sizeLabel: 'Ukuran',
    copySummaryButton: 'Salin Ringkasan',
    summaryCopiedMessage: 'Status & waktu disalin ke clipboard',
    bodyCopiedMessage: 'Body respons disalin ke clipboard',
    responseBodyTab: 'Body Respons',
    responseHeadersTab: 'Header Respons',
    rawLabel: 'Mentah',
    copyBodyButton: 'Salin Body',
    copyFullBodyButton: 'Salin Semua Body',
    formatAnywayButton: 'Tetap Format',
    showFullBodyButton: 'Tampilkan Semua',
    emptyResponseBody: '(body respons kosong)',
    noResponseHeaders: 'Tidak ada header respons.',
    retryRequestButton: 'Coba Lagi',
    restartEngineButton: 'Muat Ulang Engine',
    newEnvironmentTitle: 'Environment Baru',
    editEnvironmentTitle: 'Ubah Environment',
    environmentNameLabel: 'Nama Environment',
    variablesTitle: 'Variabel',
    addVariableButton: 'Tambah Variabel',
    noVariablesDefined: 'Belum ada variabel yang diatur.',
    cancelButton: 'Batal',
    saveYamlButton: 'Simpan YAML',
    workspaceReloadedMessage: 'Workspace dimuat ulang dari disk',
    editAction: 'Ubah',
    renameAction: 'Ubah Nama',
    deleteAction: 'Hapus',
    createCollectionButton: 'Buat Koleksi',
    newCollectionTitle: 'Koleksi Baru',
    editCollectionTitle: 'Ubah Koleksi',
    renameCollectionTitle: 'Ubah Nama Koleksi',
    collectionNameLabel: 'Nama Koleksi',
    collectionDescriptionLabel: 'Deskripsi (opsional)',
    collectionNameRequired: 'Nama koleksi wajib diisi.',
    deleteCollectionTitle: 'Hapus Koleksi',
    deleteCollectionConfirm:
        'Hapus koleksi ini beserta semua request tersimpan di dalamnya? Environment tetap disimpan.',
    renameRequestTitle: 'Ubah Nama Request',
    requestNameLabel: 'Nama Request',
    requestNameRequired: 'Nama request wajib diisi.',
    deleteRequestTitle: 'Hapus Request',
    deleteRequestConfirm:
        'Hapus file request tersimpan ini secara permanen dari disk?',
    collectionSavedMessage: 'Koleksi diperbarui',
    collectionDeletedMessage: 'Koleksi dihapus',
    requestRenamedMessage: 'Nama request diubah',
    requestDeletedMessage: 'Request dihapus',
    moreActionsTooltip: 'Aksi',
    renameRequestTooltip: 'Ubah nama request',
    addCollectionTooltip: 'Koleksi Baru',
    addFolderAction: 'Folder Baru',
    addRequestAction: 'Request Baru',
    newFolderTitle: 'Folder Baru',
    renameFolderTitle: 'Ubah Nama Folder',
    folderNameLabel: 'Nama Folder',
    folderNameRequired: 'Nama folder wajib diisi.',
    deleteFolderTitle: 'Hapus Folder',
    deleteFolderConfirm:
        'Hapus folder ini beserta semua request di dalamnya secara permanen?',
    newRequestDialogTitle: 'Request Baru',
    requestUrlLabel: 'URL',
    requestUrlRequired: 'URL request wajib diisi.',
    collectionCreatedMessage: 'Koleksi dibuat',
    folderCreatedMessage: 'Folder dibuat',
    folderRenamedMessage: 'Nama folder diubah',
    folderDeletedMessage: 'Folder dihapus',
    requestCreatedMessage: 'Request dibuat',
  );
}
