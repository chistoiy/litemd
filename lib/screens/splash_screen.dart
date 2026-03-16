import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../providers/app_provider.dart';
import '../core/app_config.dart';
import '../core/permission_manager.dart';
import '../core/theme_manager.dart';
import 'file_manager_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String _status = '初始化中...';

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    final appProvider = context.read<AppProvider>();
    
    setState(() {
      _status = '检查权限...';
    });
    
    final permissionManager = PermissionManager(context);
    final hasPermission = await permissionManager.checkAndRequestPermissions();
    appProvider.setPermissionGranted(hasPermission);

    setState(() {
      _status = '检查崩溃恢复...';
    });
    
    await appProvider.checkCrashRecovery();

    setState(() {
      _status = '加载配置...';
    });
    
    await appProvider.initialize();

    if (appProvider.hasCrashRecovery && mounted) {
      await _showCrashRecoveryDialog(appProvider);
    }

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const FileManagerScreen()),
      );
    }
  }

  Future<void> _showCrashRecoveryDialog(AppProvider appProvider) async {
    if (!mounted) return;
    
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('检测到异常退出'),
        content: const Text(
          '上次使用时应用异常退出，是否恢复未保存的编辑内容？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('不恢复'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('恢复'),
          ),
        ],
      ),
    );

    if (result == true) {
      await appProvider.recoverFromCrash();
    } else {
      await appProvider.dismissCrashRecovery();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.description_outlined,
              size: 80,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 24),
            Text(
              AppConfig.appName,
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '轻量高效的 Markdown 编辑器',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.6),
                  ),
            ),
            const SizedBox(height: 48),
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              _status,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    _refreshPermissionStatus();
  }

  Future<void> _refreshPermissionStatus() async {
    final appProvider = context.read<AppProvider>();
    Permission permission;
    
    if (await _isAndroid13OrAbove()) {
      permission = Permission.photos;
    } else {
      permission = Permission.storage;
    }

    final status = await permission.status;
    appProvider.setPermissionGranted(status.isGranted);
  }

  Future<bool> _isAndroid13OrAbove() async {
    return true;
  }

  Future<void> _requestPermission() async {
    final appProvider = context.read<AppProvider>();
    final permissionManager = PermissionManager(context);
    final hasPermission = await permissionManager.checkAndRequestPermissions();
    appProvider.setPermissionGranted(hasPermission);
  }

  @override
  Widget build(BuildContext context) {
    final appProvider = context.watch<AppProvider>();
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('轻写 Markdown'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => _showSettings(context),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.edit_note,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              '欢迎使用轻写 Markdown',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              '模块一功能已完善',
              style: TextStyle(
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
            const SizedBox(height: 24),
            _buildStatusCard(appProvider),
            const SizedBox(height: 16),
            if (!appProvider.isPermissionGranted)
              FilledButton.icon(
                icon: const Icon(Icons.security),
                label: const Text('重新申请权限'),
                onPressed: () => _requestPermission(),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.cleaning_services),
              label: const Text('清理缓存'),
              onPressed: () => _clearCache(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(AppProvider appProvider) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 32),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '系统状态',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            _buildStatusItem(
              Icons.storage,
              '存储权限',
              appProvider.isPermissionGranted ? '已授权' : '未授权',
              appProvider.isPermissionGranted,
            ),
            const SizedBox(height: 8),
            _buildStatusItem(
              Icons.restore,
              '崩溃恢复',
              appProvider.hasCrashRecovery ? '有未恢复内容' : '正常',
              !appProvider.hasCrashRecovery,
            ),
            const SizedBox(height: 8),
            FutureBuilder<int>(
              future: appProvider.updateCacheSize().then((_) => appProvider.cacheSize),
              builder: (context, snapshot) {
                final size = snapshot.data ?? 0;
                final sizeText = size < 1024 
                    ? '$size B' 
                    : size < 1024 * 1024 
                        ? '${(size / 1024).toStringAsFixed(2)} KB'
                        : '${(size / (1024 * 1024)).toStringAsFixed(2)} MB';
                return _buildStatusItem(
                  Icons.folder,
                  '缓存大小',
                  sizeText,
                  size < 1024 * 1024,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusItem(IconData icon, String label, String value, bool isGood) {
    return Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(label),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: isGood 
                ? Theme.of(context).colorScheme.primaryContainer
                : Theme.of(context).colorScheme.errorContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12,
              color: isGood
                  ? Theme.of(context).colorScheme.onPrimaryContainer
                  : Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _clearCache(BuildContext context) async {
    final appProvider = context.read<AppProvider>();
    
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认清理'),
        content: const Text('确定要清理缓存吗？这将删除所有临时缓存文件。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确认'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await appProvider.clearCache();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('缓存已清理')),
        );
      }
    }
  }

  void _showSettings(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (context) => const SettingsSheet(),
    );
  }
}

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final themeManager = context.watch<ThemeManager>();
    
    return Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '设置',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 24),
          const Text('主题模式'),
          const SizedBox(height: 8),
          _buildThemeButtons(context, themeManager),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildThemeButtons(BuildContext context, ThemeManager themeManager) {
    return Row(
      children: [
        _buildThemeButton(
          context,
          themeManager,
          ThemeModeType.light,
          Icons.light_mode,
          '浅色',
        ),
        const SizedBox(width: 8),
        _buildThemeButton(
          context,
          themeManager,
          ThemeModeType.dark,
          Icons.dark_mode,
          '深色',
        ),
        const SizedBox(width: 8),
        _buildThemeButton(
          context,
          themeManager,
          ThemeModeType.system,
          Icons.brightness_auto,
          '跟随系统',
        ),
      ],
    );
  }

  Widget _buildThemeButton(
    BuildContext context,
    ThemeManager themeManager,
    ThemeModeType type,
    IconData icon,
    String label,
  ) {
    final isSelected = themeManager.themeModeType == type;
    
    return Expanded(
      child: ElevatedButton.icon(
        icon: Icon(icon),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: isSelected
              ? Theme.of(context).colorScheme.primaryContainer
              : null,
        ),
        onPressed: () => themeManager.setThemeMode(type),
      ),
    );
  }
}
