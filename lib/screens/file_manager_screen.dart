import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../providers/file_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/tab_provider.dart';
import '../core/app_config.dart';
import 'editor_screen.dart';
import 'webdav_settings_screen.dart';
import 'settings_screen.dart';

class FileManagerScreen extends StatefulWidget {
  const FileManagerScreen({super.key});

  @override
  State<FileManagerScreen> createState() => _FileManagerScreenState();
}

class _FileManagerScreenState extends State<FileManagerScreen> {
  String _searchQuery = '';
  bool _isSearching = false;
  int _searchScope = 0; // 0: 文件名+标签, 1: 文件名, 2: 标签
  DateTime? _lastPressedAt;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeDemoData();
    });
  }

  void _initializeDemoData() {
    if (!mounted) return;
    final fileProvider = context.read<FileProvider>();

    if (fileProvider.files.isEmpty) {
      final demoDir1 = FileItem(
        id: 'dir1',
        name: '工作文档',
        path: '/工作文档',
        isDirectory: true,
        size: 0,
        lastModified: DateTime.now(),
      );

      final demoDir2 = FileItem(
        id: 'dir2',
        name: '个人笔记',
        path: '/个人笔记',
        isDirectory: true,
        size: 0,
        lastModified: DateTime.now(),
      );

      final demoFile1 = FileItem(
        id: 'file1',
        name: '项目计划.md',
        path: '/工作文档/项目计划.md',
        parentId: 'dir1',
        isDirectory: false,
        size: 2048,
        lastModified: DateTime.now().subtract(const Duration(days: 1)),
        tags: ['工作', '计划'],
      );

      final demoFile2 = FileItem(
        id: 'file2',
        name: '读书心得.txt',
        path: '/个人笔记/读书心得.txt',
        parentId: 'dir2',
        isDirectory: false,
        size: 1024,
        lastModified: DateTime.now().subtract(const Duration(days: 3)),
        tags: ['读书', '笔记'],
      );

      final demoFile3 = FileItem(
        id: 'file3',
        name: '欢迎使用.md',
        path: '/欢迎使用.md',
        isDirectory: false,
        size: 512,
        lastModified: DateTime.now(),
        tags: ['示例'],
      );

      fileProvider.addFile(demoDir1);
      fileProvider.addFile(demoDir2);
      fileProvider.addFile(demoFile1);
      fileProvider.addFile(demoFile2);
      fileProvider.addFile(demoFile3);
      fileProvider.addToRecentFiles(demoFile3);
      fileProvider.addToFavorites(demoFile1);
    }
  }

  Future<void> _handlePop() async {
    final fileProvider = context.read<FileProvider>();
    print(
      'FileManager _handlePop called, currentDirectoryId: ${fileProvider.currentDirectoryId}',
    );

    if (fileProvider.currentDirectoryId != null) {
      print('FileManager: Navigating to parent');
      fileProvider.navigateToParent();
      return;
    }

    final now = DateTime.now();
    if (_lastPressedAt == null ||
        now.difference(_lastPressedAt!) > const Duration(seconds: 2)) {
      _lastPressedAt = now;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('再按一次返回键退出'),
            duration: Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    print('FileManager: Exiting app');
    if (mounted) {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final fileProvider = context.watch<FileProvider>();
    final settingsProvider = context.watch<SettingsProvider>();
    final tabProvider = context.watch<TabProvider>();
    final screenWidth = MediaQuery.of(context).size.width;
    final dragWidth =
        screenWidth * (settingsProvider.drawerEdgeDragWidthPercent / 100);

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        await _handlePop();
      },
      child: Scaffold(
        key: _scaffoldKey,
        appBar: _buildAppBar(fileProvider, settingsProvider),
        body: _buildBody(fileProvider),
        floatingActionButton: _buildFloatingActionButton(
          fileProvider,
          settingsProvider,
        ),
        drawer: _buildDrawer(fileProvider),
        drawerEnableOpenDragGesture: true,
        drawerEdgeDragWidth: dragWidth,
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(
    FileProvider fileProvider,
    SettingsProvider settingsProvider,
  ) {
    if (fileProvider.isBatchSelectMode) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            fileProvider.toggleBatchSelectMode();
          },
        ),
        title: Text('已选择 ${fileProvider.selectedFileIds.length} 项'),
        actions: [
          IconButton(
            icon: const Icon(Icons.select_all),
            onPressed: () => fileProvider.selectAll(),
          ),
          if (fileProvider.hasSelection)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () => _showDeleteSelectedDialog(fileProvider),
            ),
        ],
      );
    }

    if (_isSearching) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            setState(() {
              _isSearching = false;
              _searchQuery = '';
            });
          },
        ),
        title: TextField(
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '搜索文件...',
            border: InputBorder.none,
          ),
          onChanged: (query) {
            setState(() {
              _searchQuery = query;
            });
          },
        ),
        actions: [
          PopupMenuButton<int>(
            icon: const Icon(Icons.tune),
            onSelected: (value) {
              setState(() {
                _searchScope = value;
              });
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 0,
                child: ListTile(
                  title: Text('文件名+标签'),
                  trailing: Icon(Icons.check),
                ),
              ),
              const PopupMenuItem(
                value: 1,
                child: ListTile(title: Text('仅文件名')),
              ),
              const PopupMenuItem(
                value: 2,
                child: ListTile(title: Text('仅标签')),
              ),
            ],
          ),
        ],
      );
    }

    return AppBar(
      title: Text(_getCurrentTitle(fileProvider)),
      leading: fileProvider.currentDirectoryId == null
          ? Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            )
          : IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () {
                fileProvider.navigateToParent();
              },
            ),
      actions: [
        IconButton(
          icon: const Icon(Icons.search),
          onPressed: () {
            setState(() {
              _isSearching = true;
            });
          },
        ),
        PopupMenuButton<String>(
          onSelected: (value) =>
              _handleMenuAction(value, fileProvider, settingsProvider),
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'import_folder',
              child: ListTile(
                leading: Icon(Icons.folder_open),
                title: Text('导入文件夹'),
              ),
            ),
            const PopupMenuItem(
              value: 'import_files',
              child: ListTile(
                leading: Icon(Icons.file_open),
                title: Text('导入文件'),
              ),
            ),
            const PopupMenuItem(
              value: 'new_folder',
              child: ListTile(
                leading: Icon(Icons.create_new_folder),
                title: Text('新建文件夹'),
              ),
            ),
            const PopupMenuItem(
              value: 'new_file',
              child: ListTile(
                leading: Icon(Icons.note_add),
                title: Text('新建文件'),
              ),
            ),
            const PopupMenuItem(
              value: 'filter',
              child: ListTile(
                leading: Icon(Icons.filter_list),
                title: Text('按后缀筛选'),
              ),
            ),
            const PopupMenuItem(
              value: 'batch_select',
              child: ListTile(
                leading: Icon(Icons.check_box),
                title: Text('批量选择'),
              ),
            ),
            const PopupMenuItem(
              value: 'recycle_bin',
              child: ListTile(
                leading: Icon(Icons.delete_outline),
                title: Text('回收站'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _getCurrentTitle(FileProvider fileProvider) {
    if (fileProvider.currentDirectoryId == null) {
      return AppConfig.appName;
    }
    final currentDir = fileProvider.files.firstWhere(
      (f) => f.id == fileProvider.currentDirectoryId,
      orElse: () => FileItem(
        id: '',
        name: '',
        path: '',
        isDirectory: true,
        size: 0,
        lastModified: DateTime.now(),
      ),
    );
    return currentDir.name.isNotEmpty ? currentDir.name : AppConfig.appName;
  }

  Widget _buildBody(FileProvider fileProvider) {
    List<FileItem> files;

    if (_isSearching && _searchQuery.isNotEmpty) {
      files = fileProvider.searchFiles(_searchQuery, scope: _searchScope);
    } else {
      if (fileProvider.filterExtension == null) {
        files = fileProvider.getChildren(fileProvider.currentDirectoryId);
      } else {
        files = fileProvider.getFilteredChildren(
          fileProvider.currentDirectoryId,
        );
      }
    }

    print(
      'Building body - currentDirectoryId: ${fileProvider.currentDirectoryId}, files count: ${files.length}, filterExtension: ${fileProvider.filterExtension}',
    );
    for (final f in files) {
      print('  Displaying: ${f.name} (isDir: ${f.isDirectory})');
    }

    if (files.isEmpty) {
      return _buildEmptyState(fileProvider);
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: files.length,
      itemBuilder: (context, index) =>
          _buildFileItem(files[index], fileProvider),
    );
  }

  Widget _buildEmptyState(FileProvider fileProvider) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_open, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            '文件夹为空',
            style: TextStyle(fontSize: 18, color: Colors.grey[600]),
          ),
          const SizedBox(height: 8),
          Text('点击右下角按钮新建文件或文件夹', style: TextStyle(color: Colors.grey[500])),
          if (fileProvider.filterExtension != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.clear),
              label: const Text('清除筛选'),
              onPressed: () => fileProvider.clearFilter(),
            ),
          ],
        ],
      ),
    );
  }

  String? _getMatchType(FileItem file) {
    if (!_isSearching || _searchQuery.isEmpty) return null;

    final lowerQuery = _searchQuery.toLowerCase();
    final nameMatch = file.name.toLowerCase().contains(lowerQuery);
    final tagMatch = file.tags.any(
      (tag) => tag.toLowerCase().contains(lowerQuery),
    );

    if (nameMatch && tagMatch) return '文件名+标签';
    if (nameMatch) return '文件名';
    if (tagMatch) return '标签';
    return null;
  }

  Widget _buildFileItem(FileItem file, FileProvider fileProvider) {
    final isSelected = fileProvider.selectedFileIds.contains(file.id);
    final isFavorite = fileProvider.favorites.any((f) => f.id == file.id);
    final matchType = _getMatchType(file);

    if (fileProvider.isBatchSelectMode) {
      return CheckboxListTile(
        value: isSelected,
        onChanged: (_) => fileProvider.toggleSelection(file.id),
        secondary: Icon(
          file.isDirectory ? Icons.folder : Icons.description,
          color: file.isDirectory
              ? Theme.of(context).colorScheme.primary
              : null,
        ),
        title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          _formatFileInfo(file),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    return ListTile(
      leading: Stack(
        children: [
          Icon(
            file.isDirectory ? Icons.folder : Icons.description,
            color: file.isDirectory
                ? Theme.of(context).colorScheme.primary
                : null,
          ),
          if (isFavorite)
            Positioned(
              top: -4,
              right: -4,
              child: Icon(Icons.star, size: 16, color: Colors.amber),
            ),
        ],
      ),
      title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _formatFileInfo(file),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (matchType != null)
            Text(
              '匹配: $matchType',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
        ],
      ),
      trailing: file.isDirectory
          ? const Icon(Icons.chevron_right)
          : PopupMenuButton<String>(
              onSelected: (value) =>
                  _handleFileAction(value, file, fileProvider),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'open',
                  child: ListTile(leading: Icon(Icons.edit), title: Text('编辑')),
                ),
                const PopupMenuItem(
                  value: 'rename',
                  child: ListTile(
                    leading: Icon(Icons.edit),
                    title: Text('重命名'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'move',
                  child: ListTile(
                    leading: Icon(Icons.drive_file_move),
                    title: Text('移动'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'copy',
                  child: ListTile(
                    leading: Icon(Icons.content_copy),
                    title: Text('复制'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'details',
                  child: ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('详情'),
                  ),
                ),
                PopupMenuItem(
                  value: 'favorite',
                  child: ListTile(
                    leading: Icon(isFavorite ? Icons.star : Icons.star_border),
                    title: Text(isFavorite ? '取消收藏' : '添加收藏'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(Icons.delete_outline, color: Colors.red),
                    title: Text('删除', style: TextStyle(color: Colors.red)),
                  ),
                ),
              ],
            ),
      onTap: () => _handleFileTap(file, fileProvider),
      onLongPress: () => _showFileOptions(file, fileProvider),
    );
  }

  String _formatFileInfo(FileItem file) {
    if (file.isDirectory) {
      return '文件夹';
    }
    final size = file.size < 1024
        ? '${file.size} B'
        : file.size < 1024 * 1024
        ? '${(file.size / 1024).toStringAsFixed(1)} KB'
        : '${(file.size / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '$size · ${_formatDate(file.lastModified)}';
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return '今天 ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays == 1) {
      return '昨天';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} 天前';
    } else {
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    }
  }

  void _handleFileTap(FileItem file, FileProvider fileProvider) {
    if (file.isDirectory) {
      fileProvider.setCurrentDirectory(file.id);
    } else {
      fileProvider.addToRecentFiles(file);
      _openFileInTab(file);
    }
  }

  void _openFileInTab(FileItem file) {
    final tabProvider = context.read<TabProvider>();
    final fileProvider = context.read<FileProvider>();

    if (tabProvider.hasFileTab(file.id)) {
      final existingTab = tabProvider.getTabByFileId(file.id);
      if (existingTab != null) {
        tabProvider.setActiveTab(existingTab.id);
      }
    } else {
      final savedContent = fileProvider.getFileContent(file.id);
      final tab = TabItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        fileId: file.id,
        title: file.name,
        content: savedContent ?? '',
        isModified: false,
        isBlank: false,
      );
      tabProvider.addTab(tab);
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const EditorScreen()),
    );
  }

  void _showFileOptions(FileItem file, FileProvider fileProvider) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                file.isDirectory ? Icons.folder : Icons.description,
              ),
              title: Text(file.name),
              subtitle: Text(_formatFileInfo(file)),
            ),
            const Divider(),
            if (!file.isDirectory)
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('编辑'),
                onTap: () {
                  Navigator.pop(context);
                  fileProvider.addToRecentFiles(file);
                  _openFileInTab(file);
                },
              ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('重命名'),
              onTap: () {
                Navigator.pop(context);
                _showRenameDialog(file, fileProvider);
              },
            ),
            ListTile(
              leading: const Icon(Icons.star_border),
              title: const Text('添加收藏'),
              onTap: () {
                Navigator.pop(context);
                fileProvider.addToFavorites(file);
                if (mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('已添加到收藏')));
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('删除', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _showDeleteDialog(file, fileProvider);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showEditDialog(FileItem file) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(file.name),
        content: const Text('编辑功能开发中...'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  void _showRenameDialog(FileItem file, FileProvider fileProvider) {
    final controller = TextEditingController(text: file.name);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('重命名'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: '新名称',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                fileProvider.updateFile(file.copyWith(name: newName));
                Navigator.pop(context);
                if (mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('已重命名')));
                }
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(FileItem file, FileProvider fileProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除「${file.name}」吗？\n文件将移动到回收站。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              fileProvider.moveToRecycleBin(file);
              Navigator.pop(context);
              if (mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('已移到回收站')));
              }
            },
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  void _showNewFolderDialog(FileProvider fileProvider) {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('新建文件夹'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: '文件夹名称',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                final newFolder = FileItem(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  name: name,
                  path: '/$name',
                  parentId: fileProvider.currentDirectoryId,
                  isDirectory: true,
                  size: 0,
                  lastModified: DateTime.now(),
                );
                fileProvider.addFile(newFolder);
                Navigator.pop(context);
                if (mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('文件夹已创建')));
                }
              }
            },
            child: const Text('创建'),
          ),
        ],
      ),
    );
  }

  void _showNewFileDialog(
    FileProvider fileProvider,
    SettingsProvider settingsProvider,
  ) {
    final nameController = TextEditingController(text: '未命名文件');
    const extensions = ['md', 'markdown', 'mdown', 'mkd', 'mdx', 'txt'];

    showDialog(
      context: context,
      builder: (context) {
        String selectedExtension = settingsProvider.defaultFileExtension;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('新建文件'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: '文件名称',
                    border: OutlineInputBorder(),
                  ),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: selectedExtension,
                  decoration: const InputDecoration(
                    labelText: '文件格式',
                    border: OutlineInputBorder(),
                  ),
                  items: extensions
                      .map(
                        (ext) =>
                            DropdownMenuItem(value: ext, child: Text('.$ext')),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() {
                        selectedExtension = value;
                      });
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () {
                  final name = nameController.text.trim();
                  if (name.isNotEmpty) {
                    final fullName = '$name.$selectedExtension';
                    final newFile = FileItem(
                      id: DateTime.now().millisecondsSinceEpoch.toString(),
                      name: fullName,
                      path: '/$fullName',
                      parentId: fileProvider.currentDirectoryId,
                      isDirectory: false,
                      size: 0,
                      lastModified: DateTime.now(),
                    );
                    fileProvider.addFile(newFile);
                    fileProvider.addToRecentFiles(newFile);
                    Navigator.pop(context);
                    if (mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('文件已创建')));
                    }
                  }
                },
                child: const Text('创建'),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showRecycleBin(FileProvider fileProvider) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Container(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text(
                  '回收站',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing: TextButton(
                  onPressed: fileProvider.recycleBin.isEmpty
                      ? null
                      : () {
                          Navigator.pop(context);
                          _showEmptyRecycleBinDialog(fileProvider);
                        },
                  child: const Text('清空'),
                ),
              ),
              const Divider(),
              if (fileProvider.recycleBin.isEmpty)
                const Padding(padding: EdgeInsets.all(32), child: Text('回收站为空'))
              else
                Expanded(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: fileProvider.recycleBin.length,
                    itemBuilder: (context, index) {
                      final file = fileProvider.recycleBin[index];
                      return ListTile(
                        leading: Icon(
                          file.isDirectory ? Icons.folder : Icons.description,
                        ),
                        title: Text(file.name),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (file.deletedAt != null)
                              Text(
                                '删除时间: ${_formatDateTime(file.deletedAt!)}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            if (file.originalPath != null)
                              Text(
                                '原路径: ${file.originalPath}',
                                style: const TextStyle(fontSize: 11),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.restore),
                          onPressed: () {
                            fileProvider.restoreFromRecycleBin(file.id);
                            Navigator.pop(context);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('已恢复')),
                              );
                            }
                          },
                        ),
                        onTap: () {
                          _showFileDetails(file);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEmptyRecycleBinDialog(FileProvider fileProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认清空'),
        content: const Text('确定要清空回收站吗？此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              fileProvider.clearRecycleBin();
              Navigator.pop(context);
              if (mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('回收站已清空')));
              }
            },
            child: const Text('清空'),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingActionButton(
    FileProvider fileProvider,
    SettingsProvider settingsProvider,
  ) {
    return FloatingActionButton(
      child: const Icon(Icons.add),
      onPressed: () => _showCreateMenu(fileProvider, settingsProvider),
    );
  }

  void _showCreateMenu(
    FileProvider fileProvider,
    SettingsProvider settingsProvider,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.create_new_folder),
              title: const Text('新建文件夹'),
              onTap: () {
                Navigator.pop(context);
                _showNewFolderDialog(fileProvider);
              },
            ),
            ListTile(
              leading: const Icon(Icons.note_add),
              title: const Text('新建文件'),
              onTap: () {
                Navigator.pop(context);
                _showNewFileDialog(fileProvider, settingsProvider);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTreeItem(FileItem item, FileProvider fileProvider, int level) {
    final isExpanded = fileProvider.isFolderExpanded(item.id);
    final hasChildren =
        item.isDirectory && fileProvider.getChildren(item.id).isNotEmpty;

    return Column(
      children: [
        ListTile(
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: level * 16.0),
              if (item.isDirectory)
                IconButton(
                  icon: Icon(
                    isExpanded ? Icons.expand_more : Icons.chevron_right,
                    size: 20,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: hasChildren
                      ? () {
                          fileProvider.toggleFolderExpanded(item.id);
                        }
                      : null,
                )
              else
                SizedBox(width: 20),
              Icon(
                item.isDirectory ? Icons.folder : Icons.description,
                size: 24,
                color: item.isDirectory
                    ? Theme.of(context).colorScheme.primary
                    : null,
              ),
            ],
          ),
          title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () {
            if (item.isDirectory) {
              if (hasChildren && !isExpanded) {
                fileProvider.toggleFolderExpanded(item.id);
              }
              fileProvider.setCurrentDirectory(item.id);
              Navigator.pop(context);
            } else {
              fileProvider.addToRecentFiles(item);
              Navigator.pop(context);
              _openFileInTab(item);
            }
          },
        ),
        if (item.isDirectory && isExpanded)
          ...fileProvider
              .getChildren(item.id)
              .map((child) => _buildTreeItem(child, fileProvider, level + 1)),
      ],
    );
  }

  Widget _buildDrawer(FileProvider fileProvider) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.description_outlined,
                  size: 48,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
                const SizedBox(height: 8),
                Text(
                  AppConfig.appName,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
                Text(
                  '轻量高效的 Markdown 编辑器',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(
                      context,
                    ).colorScheme.onPrimaryContainer.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '目录树',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh, size: 18),
                  onPressed: () {},
                  tooltip: '刷新',
                ),
                IconButton(
                  icon: const Icon(Icons.unfold_less, size: 18),
                  onPressed: () {
                    fileProvider.collapseAllFolders();
                  },
                  tooltip: '折叠全部',
                ),
                IconButton(
                  icon: const Icon(Icons.unfold_more, size: 18),
                  onPressed: () {
                    fileProvider.expandAllFolders();
                  },
                  tooltip: '展开全部',
                ),
              ],
            ),
          ),
          ...fileProvider
              .getChildren(null)
              .map((item) => _buildTreeItem(item, fileProvider, 0)),
          const Divider(),
          if (fileProvider.authorizedPaths.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                '已授权文件夹',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
            ...fileProvider.authorizedPaths.map(
              (path) => ListTile(
                dense: true,
                leading: const Icon(Icons.folder_special, size: 20),
                title: Text(
                  path.split('/').last.isNotEmpty ? path.split('/').last : path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
                subtitle: Text(
                  path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10),
                ),
              ),
            ),
            const Divider(),
          ],
          ListTile(
            leading: const Icon(Icons.star),
            title: const Text('收藏'),
            trailing: Text(
              fileProvider.favorites.length.toString(),
              style: TextStyle(color: Colors.grey[600]),
            ),
            onTap: () {
              Navigator.pop(context);
              _showFavorites(fileProvider);
            },
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('最近文件'),
            trailing: Text(
              fileProvider.recentFiles.length.toString(),
              style: TextStyle(color: Colors.grey[600]),
            ),
            onTap: () {
              Navigator.pop(context);
              _showRecentFiles(fileProvider);
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('回收站'),
            trailing: Text(
              fileProvider.recycleBin.length.toString(),
              style: TextStyle(color: Colors.grey[600]),
            ),
            onTap: () {
              Navigator.pop(context);
              _showRecycleBin(fileProvider);
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.cloud_sync),
            title: const Text('WebDAV同步'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const WebDAVSettingsScreen(),
                ),
              );
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.settings),
            title: const Text('设置'),
            onTap: () {
              Navigator.pop(context);
              _showSettings();
            },
          ),
        ],
      ),
    );
  }

  void _showFavorites(FileProvider fileProvider) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text(
                '收藏',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const Divider(),
            if (fileProvider.favorites.isEmpty)
              const Padding(padding: EdgeInsets.all(32), child: Text('暂无收藏'))
            else
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: fileProvider.favorites.length,
                  itemBuilder: (context, index) {
                    final file = fileProvider.favorites[index];
                    return ListTile(
                      leading: Icon(
                        file.isDirectory ? Icons.folder : Icons.description,
                      ),
                      title: Text(file.name),
                      trailing: IconButton(
                        icon: const Icon(Icons.star, color: Colors.amber),
                        onPressed: () {
                          fileProvider.removeFromFavorites(file.id);
                          if (mounted) {
                            setState(() {});
                          }
                        },
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        _handleFileTap(file, fileProvider);
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showRecentFiles(FileProvider fileProvider) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Container(
          height: MediaQuery.of(context).size.height * 0.7,
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: const Text(
                      '最近文件',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (fileProvider.recentFiles.isNotEmpty)
                          TextButton(
                            onPressed: () {
                              fileProvider.clearRecentFiles();
                              setModalState(() {});
                            },
                            child: const Text('清空'),
                          ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  if (fileProvider.recentFiles.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Text('暂无最近文件'),
                    )
                  else
                    Expanded(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: fileProvider.recentFiles.length,
                        itemBuilder: (context, index) {
                          final file = fileProvider.recentFiles[index];
                          return ListTile(
                            leading: Icon(
                              file.isDirectory
                                  ? Icons.folder
                                  : Icons.description,
                            ),
                            title: Text(file.name),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '打开时间: ${_formatDateTime(file.lastModified)}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                Text(
                                  '路径: ${file.path}',
                                  style: const TextStyle(fontSize: 11),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.close, size: 20),
                              onPressed: () {
                                fileProvider.removeRecentFileAt(index);
                                setModalState(() {});
                              },
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              _handleFileTap(file, fileProvider);
                            },
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _showSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SettingsScreen()),
    );
  }

  void _handleMenuAction(
    String action,
    FileProvider fileProvider,
    SettingsProvider settingsProvider,
  ) {
    switch (action) {
      case 'import_folder':
        _importFolder(fileProvider);
        break;
      case 'import_files':
        _importFiles(fileProvider);
        break;
      case 'new_folder':
        _showNewFolderDialog(fileProvider);
        break;
      case 'new_file':
        _showNewFileDialog(fileProvider, settingsProvider);
        break;
      case 'filter':
        _showFilterDialog(fileProvider);
        break;
      case 'batch_select':
        fileProvider.toggleBatchSelectMode();
        break;
      case 'recycle_bin':
        _showRecycleBin(fileProvider);
        break;
    }
  }

  Future<void> _scanAndImportDirectory(
    String dirPath,
    FileProvider fileProvider,
    String? parentId,
    String basePath,
  ) async {
    print('=== SAF_DEBUG: Starting directory scan ===');
    print('SAF_DEBUG: Scanning directory: $dirPath');

    final dir = Directory(dirPath);
    if (!await dir.exists()) {
      print('SAF_DEBUG: Directory does not exist: $dirPath');
      return;
    }

    try {
      final entities = await dir.list(followLinks: false).toList();
      print('SAF_DEBUG: Found ${entities.length} entities in $dirPath');

      final List<Directory> subDirectories = [];
      int fileCount = 0;
      int dirCount = 0;

      for (int i = 0; i < entities.length; i++) {
        final entity = entities[i];
        final path = entity.path;

        final name = path.split(Platform.pathSeparator).last;
        if (name.startsWith('.')) {
          print('SAF_DEBUG: Skipping hidden file/dir: $name');
          continue;
        }

        print('SAF_DEBUG: Processing entity $i: $path');
        print(
          'SAF_DEBUG: Entity type check - isDirectory: ${entity is Directory}, isFile: ${entity is File}',
        );

        if (entity is Directory) {
          print('SAF_DEBUG:  -> Directory: $name');
          dirCount++;

          final folderId = 'dir_${DateTime.now().millisecondsSinceEpoch}_$i';
          final relativePath = path.substring(basePath.length);
          final folderPath = relativePath.isEmpty
              ? '/$name'
              : relativePath.replaceAll(Platform.pathSeparator, '/');

          final folderItem = FileItem(
            id: folderId,
            name: name,
            path: folderPath,
            parentId: parentId,
            isDirectory: true,
            size: 0,
            lastModified: DateTime.now(),
          );
          fileProvider.addFile(folderItem);
          print('SAF_DEBUG:  Added directory: $name');

          subDirectories.add(Directory(path));
        } else if (entity is File) {
          print('SAF_DEBUG:  -> File: $name');

          final lowerName = name.toLowerCase();
          print('SAF_DEBUG:  Lowercase name: $lowerName');

          bool isSupported = false;
          if (lowerName.endsWith('.md')) {
            isSupported = true;
            print('SAF_DEBUG:  Supported: .md');
          } else if (lowerName.endsWith('.txt')) {
            isSupported = true;
            print('SAF_DEBUG:  Supported: .txt');
          } else if (lowerName.endsWith('.md.txt')) {
            isSupported = true;
            print('SAF_DEBUG:  Supported: .md.txt');
          } else if (lowerName.endsWith('.markdown')) {
            isSupported = true;
            print('SAF_DEBUG:  Supported: .markdown');
          } else if (lowerName.endsWith('.mdown')) {
            isSupported = true;
            print('SAF_DEBUG:  Supported: .mdown');
          } else if (lowerName.endsWith('.mkd')) {
            isSupported = true;
            print('SAF_DEBUG:  Supported: .mkd');
          } else if (lowerName.endsWith('.mdx')) {
            isSupported = true;
            print('SAF_DEBUG:  Supported: .mdx');
          }

          if (isSupported) {
            print('SAF_DEBUG:  -> Supported file, adding...');
            fileCount++;

            try {
              final file = File(path);
              final fileStat = await file.stat();
              final fileId = 'file_${DateTime.now().millisecondsSinceEpoch}_$i';
              final relativePath = path.substring(basePath.length);
              final filePath = relativePath.isEmpty
                  ? '/$name'
                  : relativePath.replaceAll(Platform.pathSeparator, '/');

              String fileContent = '';
              try {
                fileContent = await file.readAsString();
              } catch (e) {
                print('SAF_DEBUG:  Failed to read file: $e');
              }

              final fileItem = FileItem(
                id: fileId,
                name: name,
                path: filePath,
                parentId: parentId,
                isDirectory: false,
                size: fileStat.size,
                lastModified: fileStat.modified,
              );
              fileProvider.addFile(fileItem);
              print('SAF_DEBUG:  Added file: $name');

              await fileProvider.saveFileContent(fileId, fileContent);
            } catch (e) {
              print('SAF_DEBUG:  Error processing file $name: $e');
              print('SAF_DEBUG:  Stack trace: ${StackTrace.current}');
            }
          } else {
            print('SAF_DEBUG:  -> Not supported, skipping');
          }
        } else {
          print('SAF_DEBUG:  -> Unknown entity type, skipping');
        }
      }

      print(
        'SAF_DEBUG: Scan complete - Directories: $dirCount, Files: $fileCount',
      );

      for (final subDir in subDirectories) {
        final subDirPath = subDir.path;
        final subDirName = subDirPath.split(Platform.pathSeparator).last;
        print('Now scanning subdirectory: $subDirName');

        final currentDirFiles = fileProvider.files
            .where((f) => f.isDirectory && f.path.endsWith('/$subDirName'))
            .toList();

        if (currentDirFiles.isNotEmpty) {
          final subDirId = currentDirFiles.first.id;
          await _scanAndImportDirectory(
            subDirPath,
            fileProvider,
            subDirId,
            basePath,
          );
        }
      }
    } catch (e) {
      print('Error scanning directory $dirPath: $e');
      print('Stack trace: ${StackTrace.current}');
    }
  }

  Future<bool> _requestStoragePermissions() async {
    if (Platform.isAndroid) {
      print('SAF_DEBUG: Requesting storage permissions...');

      if (await Permission.manageExternalStorage.isGranted) {
        print('SAF_DEBUG: MANAGE_EXTERNAL_STORAGE already granted');
        return true;
      }

      print('SAF_DEBUG: Requesting permissions...');
      Map<Permission, PermissionStatus> permissions = await [
        Permission.storage,
        Permission.manageExternalStorage,
      ].request();

      print('SAF_DEBUG: Permission results: $permissions');

      final allGranted = permissions.values.every((status) => status.isGranted);
      print('SAF_DEBUG: All permissions granted: $allGranted');
      return allGranted;
    }

    return true;
  }

  Future<void> _importFolder(FileProvider fileProvider) async {
    print('=== SAF_DEBUG: Starting folder import ===');

    final hasPermission = await _requestStoragePermissions();
    if (!hasPermission) {
      print('SAF_DEBUG: Storage permissions not granted');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('需要存储权限才能导入文件夹')));
      }
      return;
    }

    try {
      final directory = await FilePicker.platform.getDirectoryPath();
      print('SAF_DEBUG: Selected directory: $directory');

      if (directory != null && mounted) {
        fileProvider.clearFilter();
        await fileProvider.addAuthorizedPath(directory);

        final dirName = directory.split(Platform.pathSeparator).last;
        print('SAF_DEBUG: Directory name: $dirName');

        final rootFolderId = DateTime.now().millisecondsSinceEpoch.toString();
        final rootFolder = FileItem(
          id: rootFolderId,
          name: dirName,
          path: '/$dirName',
          isDirectory: true,
          size: 0,
          lastModified: DateTime.now(),
        );
        fileProvider.addFile(rootFolder);
        print('SAF_DEBUG: Added root folder: $dirName');

        await _scanAndImportDirectory(
          directory,
          fileProvider,
          rootFolderId,
          directory,
        );

        print('=== SAF_DEBUG: Import complete! All files in provider: ===');
        int totalDirs = 0;
        int totalFiles = 0;
        for (final file in fileProvider.files) {
          print(
            'SAF_DEBUG:  - ${file.name} (isDir: ${file.isDirectory}, parentId: ${file.parentId})',
          );
          if (file.isDirectory) {
            totalDirs++;
          } else {
            totalFiles++;
          }
        }
        print(
          'SAF_DEBUG: Total in provider - Dirs: $totalDirs, Files: $totalFiles',
        );

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('已导入目录: $directory')));
        }
      } else {
        print('SAF_DEBUG: No directory selected or not mounted');
      }
    } catch (e, stackTrace) {
      print('SAF_DEBUG: Error importing folder: $e');
      print('SAF_DEBUG: Stack trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('导入文件夹失败: $e')));
      }
    }
  }

  Future<void> _importFiles(FileProvider fileProvider) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['md', 'markdown', 'mdown', 'mkd', 'mdx', 'txt'],
        allowMultiple: true,
      );

      if (result != null && result.files.isNotEmpty && mounted) {
        fileProvider.clearFilter();

        int importedCount = 0;

        for (final platformFile in result.files) {
          final path = platformFile.path;
          if (path == null) continue;

          final name = platformFile.name;
          print('Importing file: $name');

          try {
            final file = File(path);
            final fileStat = await file.stat();
            final fileId =
                'file_${DateTime.now().millisecondsSinceEpoch}_$importedCount';

            String fileContent = '';
            try {
              fileContent = await file.readAsString();
            } catch (e) {
              print('Failed to read file: $e');
            }

            final fileItem = FileItem(
              id: fileId,
              name: name,
              path: '/$name',
              parentId: fileProvider.currentDirectoryId,
              isDirectory: false,
              size: fileStat.size,
              lastModified: fileStat.modified,
            );
            fileProvider.addFile(fileItem);
            await fileProvider.saveFileContent(fileId, fileContent);
            importedCount++;
          } catch (e) {
            print('Error importing file $name: $e');
          }
        }

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('已导入 $importedCount 个文件')));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('导入文件失败: $e')));
      }
    }
  }

  void _showFilterDialog(FileProvider fileProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('按后缀筛选'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('全部文件'),
              onTap: () {
                fileProvider.clearFilter();
                Navigator.pop(context);
              },
              trailing: fileProvider.filterExtension == null
                  ? const Icon(Icons.check)
                  : null,
            ),
            const Divider(),
            ...['md', 'markdown', 'mdown', 'mkd', 'mdx', 'txt'].map(
              (ext) => ListTile(
                title: Text('.$ext'),
                onTap: () {
                  fileProvider.setFilterExtension(ext);
                  Navigator.pop(context);
                },
                trailing: fileProvider.filterExtension == ext
                    ? const Icon(Icons.check)
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleFileAction(
    String action,
    FileItem file,
    FileProvider fileProvider,
  ) {
    switch (action) {
      case 'open':
        fileProvider.addToRecentFiles(file);
        _showEditDialog(file);
        break;
      case 'rename':
        _showRenameDialog(file, fileProvider);
        break;
      case 'move':
        _showMoveDialog(file, fileProvider);
        break;
      case 'copy':
        _showCopyDialog(file, fileProvider);
        break;
      case 'details':
        _showFileDetails(file);
        break;
      case 'favorite':
        final isFavorite = fileProvider.favorites.any((f) => f.id == file.id);
        if (isFavorite) {
          fileProvider.removeFromFavorites(file.id);
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('已取消收藏')));
          }
        } else {
          fileProvider.addToFavorites(file);
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('已添加到收藏')));
          }
        }
        break;
      case 'delete':
        _showDeleteDialog(file, fileProvider);
        break;
    }
  }

  void _showMoveDialog(FileItem file, FileProvider fileProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择目标文件夹'),
        content: SizedBox(
          width: double.maxFinite,
          child: _buildDirectorySelector(fileProvider, (targetDirId) {
            fileProvider.moveFile(file.id, targetDirId);
            Navigator.pop(context);
            if (mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('已移动')));
            }
          }),
        ),
      ),
    );
  }

  void _showCopyDialog(FileItem file, FileProvider fileProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择目标文件夹'),
        content: SizedBox(
          width: double.maxFinite,
          child: _buildDirectorySelector(fileProvider, (targetDirId) {
            fileProvider.copyFile(file.id, targetDirId);
            Navigator.pop(context);
            if (mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('已复制')));
            }
          }),
        ),
      ),
    );
  }

  Widget _buildDirectorySelector(
    FileProvider fileProvider,
    Function(String?) onSelect,
  ) {
    final directories = fileProvider.files.where((f) => f.isDirectory).toList();
    return ListView.builder(
      shrinkWrap: true,
      itemCount: directories.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return ListTile(
            leading: const Icon(Icons.folder),
            title: const Text('根目录'),
            onTap: () => onSelect(null),
          );
        }
        final dir = directories[index - 1];
        return ListTile(
          leading: const Icon(Icons.folder),
          title: Text(dir.path),
          onTap: () => onSelect(dir.id),
        );
      },
    );
  }

  void _showFileDetails(FileItem file) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(file.name),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailItem('路径', file.path, true),
              _buildDetailItem('类型', file.isDirectory ? '文件夹' : '文件'),
              if (!file.isDirectory) ...[
                _buildDetailItem('大小', _formatSize(file.size)),
                _buildDetailItem('后缀', file.extension),
              ],
              _buildDetailItem('最后修改', _formatDateTime(file.lastModified)),
              if (file.tags.isNotEmpty)
                _buildDetailItem('标签', file.tags.join(', ')),
              if (file.deletedAt != null)
                _buildDetailItem('删除时间', _formatDateTime(file.deletedAt!)),
              if (file.originalPath != null)
                _buildDetailItem('原路径', file.originalPath!, true),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem(String label, String value, [bool copyable = false]) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: TextStyle(color: Theme.of(context).colorScheme.secondary),
            ),
          ),
          Expanded(
            child: copyable
                ? Row(
                    children: [
                      Expanded(
                        child: Text(
                          value,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy, size: 16),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: value));
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('已复制到剪贴板')),
                            );
                          }
                        },
                      ),
                    ],
                  )
                : Text(value),
          ),
        ],
      ),
    );
  }

  String _formatSize(int size) {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024)
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String _formatDateTime(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  void _showDeleteSelectedDialog(FileProvider fileProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text(
          '确定要删除选中的 ${fileProvider.selectedFileIds.length} 项吗？\n文件将移动到回收站。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              fileProvider.deleteSelected();
              Navigator.pop(context);
              if (mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('已删除选中项')));
              }
            },
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}
