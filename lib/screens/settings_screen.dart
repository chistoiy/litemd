import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:archive/archive.dart';
import 'package:path/path.dart' as path;
import '../core/theme_manager.dart';
import '../providers/settings_provider.dart';
import '../providers/file_provider.dart';
import '../services/backup_service.dart';
import 'webdav_settings_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('设置中心'),
      ),
      body: ListView(
        children: [
          _buildSectionHeader('外观设置'),
          _buildThemeSetting(),
          const Divider(height: 1),
          _buildSectionHeader('编辑设置'),
          _buildEditSettings(),
          const Divider(height: 1),
          _buildSectionHeader('同步设置'),
          _buildSyncSettings(),
          const Divider(height: 1),
          _buildSectionHeader('备份与恢复'),
          _buildBackupSettings(),
          const Divider(height: 1),
          _buildSectionHeader('文件管理'),
          _buildFileManagerSettings(),
          const Divider(height: 1),
          _buildSectionHeader('关于'),
          _buildAboutSection(),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  Widget _buildThemeSetting() {
    return Consumer<ThemeManager>(
      builder: (context, themeManager, child) {
        return ListTile(
          leading: const Icon(Icons.brightness_6),
          title: const Text('主题模式'),
          subtitle: Text(_getThemeModeText(themeManager.themeModeType)),
          onTap: () => _showThemeModeDialog(themeManager),
        );
      },
    );
  }

  String _getThemeModeText(ThemeModeType mode) {
    switch (mode) {
      case ThemeModeType.light:
        return '浅色';
      case ThemeModeType.dark:
        return '深色';
      case ThemeModeType.system:
        return '跟随系统';
    }
  }

  void _showThemeModeDialog(ThemeManager themeManager) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择主题模式'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: ThemeModeType.values.map((mode) {
            return RadioListTile<ThemeModeType>(
              title: Text(_getThemeModeText(mode)),
              value: mode,
              groupValue: themeManager.themeModeType,
              onChanged: (value) {
                if (value != null) {
                  themeManager.setThemeMode(value);
                  Navigator.pop(context);
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildEditSettings() {
    return Consumer<SettingsProvider>(
      builder: (context, settingsProvider, child) {
        return Column(
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.save),
              title: const Text('自动保存'),
              subtitle: const Text('编辑时自动保存'),
              value: settingsProvider.autoSave,
              onChanged: (value) => settingsProvider.setAutoSave(value),
            ),
            ListTile(
              leading: const Icon(Icons.format_size),
              title: const Text('字体大小'),
              subtitle: Text('${settingsProvider.fontSize} px'),
              onTap: () => _showFontSizeDialog(settingsProvider),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.numbers),
              title: const Text('显示行号'),
              value: settingsProvider.showLineNumbers,
              onChanged: (value) => settingsProvider.setShowLineNumbers(value),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.color_lens),
              title: const Text('语法高亮'),
              value: settingsProvider.enableSyntaxHighlight,
              onChanged: (value) => settingsProvider.setEnableSyntaxHighlight(value),
            ),
            ListTile(
              leading: const Icon(Icons.description),
              title: const Text('默认文件后缀'),
              subtitle: Text('.${settingsProvider.defaultFileExtension}'),
              onTap: () => _showDefaultExtensionDialog(settingsProvider),
            ),
          ],
        );
      },
    );
  }

  void _showFontSizeDialog(SettingsProvider settingsProvider) {
    final fontSizeController = TextEditingController(
      text: settingsProvider.fontSize.toString(),
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('设置字体大小'),
        content: TextField(
          controller: fontSizeController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: '字体大小 (12-24)',
            suffixText: 'px',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              final size = double.tryParse(fontSizeController.text);
              if (size != null && size >= 12 && size <= 24) {
                settingsProvider.setFontSize(size);
                Navigator.pop(context);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('请输入12-24之间的数字')),
                );
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _showDefaultExtensionDialog(SettingsProvider settingsProvider) {
    final extensions = ['md', 'markdown', 'mdown', 'mkd', 'mdx', 'txt'];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择默认文件后缀'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: extensions.map((ext) {
            return RadioListTile<String>(
              title: Text('.$ext'),
              value: ext,
              groupValue: settingsProvider.defaultFileExtension,
              onChanged: (value) {
                if (value != null) {
                  settingsProvider.setDefaultFileExtension(value);
                  Navigator.pop(context);
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildSyncSettings() {
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.cloud_sync),
          title: const Text('WebDAV同步'),
          subtitle: const Text('配置WebDAV同步服务'),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const WebDAVSettingsScreen(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBackupSettings() {
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.backup),
          title: const Text('全量备份'),
          subtitle: const Text('备份当前仓库所有数据'),
          onTap: () => _showBackupDialog(),
        ),
        ListTile(
          leading: const Icon(Icons.restore),
          title: const Text('恢复数据'),
          subtitle: const Text('从备份文件恢复数据'),
          onTap: () => _showRestoreDialog(),
        ),
      ],
    );
  }

  void _showBackupDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('全量备份'),
        content: const Text('即将备份当前仓库所有数据（文件、标签、配置），是否继续？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _performBackup();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  Future<void> _performBackup() async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('正在创建备份...')),
      );

      final backupDir = await BackupService.getBackupDirectory();
      final backupFilename = await BackupService.generateBackupFilename();
      final backupPath = path.join(backupDir, backupFilename);

      final fileProvider = Provider.of<FileProvider>(context, listen: false);
      final settingsProvider = Provider.of<SettingsProvider>(context, listen: false);

      final sourceDirectories = <Directory>[];
      for (final authPath in fileProvider.authorizedPaths) {
        final dir = Directory(authPath);
        if (await dir.exists()) {
          sourceDirectories.add(dir);
        }
      }

      final configJson = jsonEncode(settingsProvider.toJson());

      final tagsData = <String, dynamic>{
        'files': fileProvider.files.map((f) => {
          'id': f.id,
          'path': f.path,
          'tags': f.tags,
        }).toList(),
      };
      final tagsJson = jsonEncode(tagsData);

      final backupFile = await BackupService.createBackup(
        sourceDirectories: sourceDirectories,
        configJson: configJson,
        tagsJson: tagsJson,
        backupPath: backupPath,
      );

      await BackupService.deleteOldBackups(5);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('备份成功！文件路径：${backupFile.path}'),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('备份失败：$e')),
        );
      }
    }
  }

  void _showRestoreDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('恢复数据'),
        content: const Text('选择备份文件进行恢复'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _performRestore();
            },
            child: const Text('选择文件'),
          ),
        ],
      ),
    );
  }

  Future<void> _performRestore() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );

      if (result == null || result.files.single.path == null) return;

      final backupFile = File(result.files.single.path!);

      final isValid = await BackupService.validateBackup(backupFile);
      if (!isValid) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('无效的备份文件')),
          );
        }
        return;
      }

      if (!mounted) return;

      final restoreScope = await _showRestoreScopeDialog();
      if (restoreScope == null) return;

      if (!mounted) return;

      final confirmed = await _showConfirmationDialog(
        '恢复数据',
        '恢复将覆盖当前对应数据，是否继续？',
      );

      if (!confirmed) return;

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('正在恢复数据...')),
      );

      final backupData = await BackupService.extractBackup(backupFile);

      int restoredFiles = 0;
      int restoredTags = 0;
      bool restoredConfig = false;

      if (restoreScope == 'all' || restoreScope == 'files') {
        final dataFiles = backupData['dataFiles'] as List<ArchiveFile>;
        if (dataFiles.isNotEmpty) {
          final appDocDir = await BackupService.getBackupDirectory();
          await BackupService.restoreDataFiles(dataFiles, appDocDir);
          restoredFiles = dataFiles.length;
        }
      }

      if (restoreScope == 'all' || restoreScope == 'tags') {
        final tagsJson = backupData['tags'] as String?;
        if (tagsJson != null) {
          final fileProvider = Provider.of<FileProvider>(context, listen: false);
          final tagsData = jsonDecode(tagsJson) as Map<String, dynamic>;
          final filesTags = tagsData['files'] as List;
          for (final fileTag in filesTags) {
            final path = fileTag['path'] as String;
            final tags = (fileTag['tags'] as List).cast<String>();
            final file = fileProvider.files.firstWhere(
              (f) => f.path == path,
              orElse: () => FileItem(
                id: '',
                name: '',
                path: '',
                isDirectory: false,
                size: 0,
                lastModified: DateTime.now(),
              ),
            );
            if (file.id.isNotEmpty) {
              fileProvider.updateFile(file.copyWith(tags: tags));
              restoredTags++;
            }
          }
        }
      }

      if (restoreScope == 'all' || restoreScope == 'config') {
        final configJson = backupData['config'] as String?;
        if (configJson != null) {
          final settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
          final configData = jsonDecode(configJson) as Map<String, dynamic>;
          await settingsProvider.fromJson(configData);
          restoredConfig = true;
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('恢复成功！文件：$restoredFiles，标签：$restoredTags，配置：${restoredConfig ? '是' : '否'}'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('恢复失败：$e')),
        );
      }
    }
  }

  Future<String?> _showRestoreScopeDialog() async {
    String? selectedScope = 'all';
    return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('选择恢复范围'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(
                title: const Text('全部数据'),
                value: 'all',
                groupValue: selectedScope,
                onChanged: (value) {
                  setState(() => selectedScope = value);
                },
              ),
              RadioListTile<String>(
                title: const Text('仅文件'),
                value: 'files',
                groupValue: selectedScope,
                onChanged: (value) {
                  setState(() => selectedScope = value);
                },
              ),
              RadioListTile<String>(
                title: const Text('仅标签'),
                value: 'tags',
                groupValue: selectedScope,
                onChanged: (value) {
                  setState(() => selectedScope = value);
                },
              ),
              RadioListTile<String>(
                title: const Text('仅配置'),
                value: 'config',
                groupValue: selectedScope,
                onChanged: (value) {
                  setState(() => selectedScope = value);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, selectedScope),
              child: const Text('确定'),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _showConfirmationDialog(String title, String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Widget _buildFileManagerSettings() {
    return Consumer<SettingsProvider>(
      builder: (context, settingsProvider, child) {
        return Column(
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.tab),
              title: const Text('启动时恢复页签'),
              value: settingsProvider.restoreTabsOnStartup,
              onChanged: (value) => settingsProvider.setRestoreTabsOnStartup(value),
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('最近文件数量'),
              subtitle: Text('${settingsProvider.recentFilesLimit} 个'),
              onTap: () => _showRecentFilesLimitDialog(settingsProvider),
            ),
            ListTile(
              leading: const Icon(Icons.swipe),
              title: const Text('抽屉滑动区域'),
              subtitle: Text('屏幕宽度的 ${settingsProvider.drawerEdgeDragWidthPercent}%'),
              onTap: () => _showDrawerEdgeDragWidthDialog(settingsProvider),
            ),
          ],
        );
      },
    );
  }

  void _showRecentFilesLimitDialog(SettingsProvider settingsProvider) {
    final limits = [10, 20, 30, 50, 100];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择最近文件数量'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: limits.map((limit) {
            return RadioListTile<int>(
              title: Text('$limit 个'),
              value: limit,
              groupValue: settingsProvider.recentFilesLimit,
              onChanged: (value) {
                if (value != null) {
                  settingsProvider.setRecentFilesLimit(value);
                  Navigator.pop(context);
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showDrawerEdgeDragWidthDialog(SettingsProvider settingsProvider) {
    int selectedPercent = settingsProvider.drawerEdgeDragWidthPercent;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('抽屉滑动区域'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('从左边缘滑动的区域宽度'),
              const SizedBox(height: 16),
              Slider(
                value: selectedPercent.toDouble(),
                min: 10,
                max: 100,
                divisions: 9,
                label: '$selectedPercent%',
                onChanged: (value) {
                  setState(() {
                    selectedPercent = value.round();
                  });
                },
              ),
              const SizedBox(height: 8),
              Text('当前: $selectedPercent%'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () {
                settingsProvider.setDrawerEdgeDragWidthPercent(selectedPercent);
                Navigator.pop(context);
              },
              child: const Text('确定'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAboutSection() {
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.info),
          title: const Text('关于轻写Markdown'),
          subtitle: const Text('版本 1.0.0'),
          onTap: () {
            showAboutDialog(
              context: context,
              applicationName: '轻写Markdown',
              applicationVersion: '1.0.0',
              applicationIcon: const Icon(Icons.edit, size: 48),
              applicationLegalese: '© 2026 轻写Markdown',
              children: const [
                Text('轻量高效的移动端Markdown编辑器'),
              ],
            );
          },
        ),
        ListTile(
          leading: const Icon(Icons.help),
          title: const Text('帮助与反馈'),
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('帮助功能开发中...')),
            );
          },
        ),
      ],
    );
  }
}
