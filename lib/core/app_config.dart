class AppConfig {
  static const String appName = '轻写 Markdown';
  static const String appVersion = '1.0.0';
  static const String packageName = 'com.lightwrite.markdown';

  static const List<String> supportedExtensions = [
    '.md',
    '.markdown',
    '.mdown',
    '.mkd',
    '.mdx',
    '.txt',
  ];

  static const String defaultExtension = '.md';

  static const int autoSaveInterval = 300;
  static const int historyVersionLimit = 30;
  static const int recentFilesLimit = 30;

  static const int largeFileThreshold = 10 * 1024 * 1024;
  static const int chunkSize = 1 * 1024 * 1024;

  static const int minSdk = 26;
  static const int targetSdk = 34;

  static const String cacheDir = 'cache';
  static const String crashLogDir = 'crash';
  static const String autoSaveDir = 'auto_save';
  static const String recycleBinDir = 'recycle_bin';
  static const String exportDir = 'export';
}
