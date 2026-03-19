import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../providers/tab_provider.dart';
import '../providers/file_provider.dart';
import '../core/app_config.dart';
import '../services/export_service.dart';

enum EditMode { editOnly, previewOnly, splitView }

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen>
    with WidgetsBindingObserver {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  EditMode _editMode = EditMode.editOnly;
  bool _showFindReplace = false;
  final TextEditingController _findController = TextEditingController();
  final TextEditingController _replaceController = TextEditingController();
  int _currentMatchIndex = 0;
  List<int> _matchPositions = [];
  bool _isRegexMode = false;
  bool _caseSensitive = false;
  List<String> _editHistory = [];
  int _historyIndex = -1;
  bool _isPopping = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCurrentTabContent();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      final tabProvider = context.read<TabProvider>();
      tabProvider.saveTabs();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _scrollController.dispose();
    _findController.dispose();
    _replaceController.dispose();
    super.dispose();
  }

  void _loadCurrentTabContent() {
    final tabProvider = context.read<TabProvider>();
    final activeTab = tabProvider.activeTab;
    if (activeTab != null) {
      _controller.text = activeTab.content;
      _controller.selection = TextSelection.fromPosition(
        TextPosition(offset: activeTab.cursorPosition),
      );
      if (_editHistory.isEmpty) {
        _editHistory.add(activeTab.content);
        _historyIndex = 0;
      }
    }
  }

  void _saveToHistory(String content) {
    if (_historyIndex < _editHistory.length - 1) {
      _editHistory = _editHistory.sublist(0, _historyIndex + 1);
    }
    _editHistory.add(content);
    _historyIndex = _editHistory.length - 1;
    if (_editHistory.length > 30) {
      _editHistory.removeAt(0);
      _historyIndex--;
    }
  }

  void _undo() {
    if (_historyIndex > 0) {
      _historyIndex--;
      _controller.text = _editHistory[_historyIndex];
      final tabProvider = context.read<TabProvider>();
      if (tabProvider.activeTab != null) {
        tabProvider.updateTabContent(
          tabProvider.activeTab!.id,
          _controller.text,
        );
      }
    }
  }

  void _redo() {
    if (_historyIndex < _editHistory.length - 1) {
      _historyIndex++;
      _controller.text = _editHistory[_historyIndex];
      final tabProvider = context.read<TabProvider>();
      if (tabProvider.activeTab != null) {
        tabProvider.updateTabContent(
          tabProvider.activeTab!.id,
          _controller.text,
        );
      }
    }
  }

  Future<bool> _handleBackPress() async {
    if (_isPopping) {
      return false;
    }

    final tabProvider = context.read<TabProvider>();
    final activeTab = tabProvider.activeTab;

    if (activeTab != null && activeTab.isModified) {
      final shouldSave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('内容未保存'),
          content: const Text('是否保存修改后再返回？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, null),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('放弃'),
            ),
            FilledButton(
              onPressed: () async {
                if (activeTab.fileId.isNotEmpty) {
                  final fileProvider = context.read<FileProvider>();
                  await fileProvider.saveFileContent(
                    activeTab.fileId,
                    activeTab.content,
                  );
                }
                tabProvider.markTabAsSaved(activeTab.id);
                if (mounted) {
                  Navigator.pop(context, true);
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      );

      if (shouldSave == null) {
        return false;
      }

      if (mounted) {
        setState(() {
          _isPopping = true;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            Navigator.pop(context);
            if (activeTab != null) {
              tabProvider.closeTab(activeTab.id);
            }
          }
        });
      }
      return false;
    }

    if (mounted) {
      setState(() {
        _isPopping = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.pop(context);
          if (activeTab != null) {
            tabProvider.closeTab(activeTab.id);
          }
        }
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tabProvider = context.watch<TabProvider>();
    final activeTab = tabProvider.activeTab;
    final fileProvider = context.watch<FileProvider>();

    if (_isPopping || activeTab == null) {
      return const Scaffold(body: Center());
    }

    if (_controller.text != activeTab.content) {
      _controller.text = activeTab.content;
      _controller.selection = TextSelection.fromPosition(
        TextPosition(offset: activeTab.cursorPosition),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        await _handleBackPress();
      },
      child: Scaffold(
        key: _scaffoldKey,
        appBar: _buildEditorAppBar(tabProvider, activeTab),
        body: Column(
          children: [
            if (_showFindReplace) _buildFindReplaceBar(),
            Expanded(child: _buildEditArea(tabProvider, activeTab)),
            _buildToolbar(),
          ],
        ),
        drawer: _FileManagerDrawer(
          onFileSelected: (file) {
            _openFileInTab(file);
            fileProvider.addToRecentFiles(file);
          },
        ),
      ),
    );
  }

  PreferredSizeWidget _buildEditorAppBar(
    TabProvider tabProvider,
    TabItem activeTab,
  ) {
    String title = activeTab.title;
    if (activeTab.isModified) {
      title += '*';
    }

    return AppBar(
      title: Text(title),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () async {
          await _handleBackPress();
        },
      ),
      actions: [
        PopupMenuButton<EditMode>(
          icon: const Icon(Icons.view_module),
          onSelected: (mode) {
            setState(() {
              _editMode = mode;
            });
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: EditMode.editOnly,
              child: ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('仅编辑'),
                trailing: _editMode == EditMode.editOnly
                    ? const Icon(Icons.check)
                    : null,
              ),
            ),
            PopupMenuItem(
              value: EditMode.previewOnly,
              child: ListTile(
                leading: const Icon(Icons.remove_red_eye),
                title: const Text('仅预览'),
                trailing: _editMode == EditMode.previewOnly
                    ? const Icon(Icons.check)
                    : null,
              ),
            ),
            PopupMenuItem(
              value: EditMode.splitView,
              child: ListTile(
                leading: const Icon(Icons.splitscreen),
                title: const Text('分屏'),
                trailing: _editMode == EditMode.splitView
                    ? const Icon(Icons.check)
                    : null,
              ),
            ),
          ],
        ),
        IconButton(
          icon: const Icon(Icons.save),
          onPressed: activeTab.isModified
              ? () async {
                  if (activeTab.fileId.isNotEmpty) {
                    final fileProvider = context.read<FileProvider>();
                    await fileProvider.saveFileContent(
                      activeTab.fileId,
                      activeTab.content,
                    );
                  }
                  tabProvider.markTabAsSaved(activeTab.id);
                  if (mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('已保存')));
                  }
                }
              : null,
        ),
        PopupMenuButton<String>(
          onSelected: (value) => _handleMenuAction(value, tabProvider),
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'undo',
              child: ListTile(leading: Icon(Icons.undo), title: Text('撤销')),
            ),
            const PopupMenuItem(
              value: 'redo',
              child: ListTile(leading: Icon(Icons.redo), title: Text('重做')),
            ),
            const PopupMenuItem(
              value: 'find_replace',
              child: ListTile(leading: Icon(Icons.search), title: Text('查找替换')),
            ),
            const PopupMenuItem(
              value: 'history',
              child: ListTile(
                leading: Icon(Icons.history),
                title: Text('历史记录'),
              ),
            ),
            const PopupMenuItem(
              value: 'insert_image',
              child: ListTile(leading: Icon(Icons.image), title: Text('插入图片')),
            ),
            const PopupMenuItem(
              value: 'export',
              child: ListTile(leading: Icon(Icons.download), title: Text('导出')),
            ),
            const PopupMenuItem(
              value: 'share',
              child: ListTile(leading: Icon(Icons.share), title: Text('分享')),
            ),
          ],
        ),
      ],
    );
  }

  void _handleMenuAction(String value, TabProvider tabProvider) {
    switch (value) {
      case 'undo':
        _undo();
        break;
      case 'redo':
        _redo();
        break;
      case 'find_replace':
        setState(() {
          _showFindReplace = !_showFindReplace;
        });
        break;
      case 'history':
        _showHistoryDialog();
        break;
      case 'insert_image':
        _showInsertImageDialog();
        break;
      case 'export':
        _showExportDialog(tabProvider);
        break;
      case 'share':
        _showShareDialog(tabProvider);
        break;
    }
  }

  void _showExportDialog(TabProvider tabProvider) {
    final activeTab = tabProvider.activeTab;
    if (activeTab == null) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导出文件'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: const Text('导出为PDF'),
              onTap: () {
                Navigator.pop(context);
                _exportToPdf(activeTab);
              },
            ),
            ListTile(
              leading: const Icon(Icons.html),
              title: const Text('导出为HTML'),
              onTap: () {
                Navigator.pop(context);
                _exportToHtml(activeTab);
              },
            ),
            ListTile(
              leading: const Icon(Icons.description),
              title: const Text('导出为TXT'),
              onTap: () {
                Navigator.pop(context);
                _exportToTxt(activeTab);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportToPdf(TabItem activeTab) async {
    try {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('正在导出PDF...')));

      final filename = activeTab.title.replaceAll(RegExp(r'[^\w\s-]'), '_');
      final file = await ExportService.exportToPdf(
        content: activeTab.content,
        filename: filename,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF导出成功！'),
            action: SnackBarAction(
              label: '打开',
              onPressed: () => _openFile(file),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('PDF导出失败: $e')));
      }
    }
  }

  Future<void> _exportToHtml(TabItem activeTab) async {
    try {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('正在导出HTML...')));

      final filename = activeTab.title.replaceAll(RegExp(r'[^\w\s-]'), '_');
      final file = await ExportService.exportToHtml(
        content: activeTab.content,
        filename: filename,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('HTML导出成功！'),
            action: SnackBarAction(
              label: '打开',
              onPressed: () => _openFile(file),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('HTML导出失败: $e')));
      }
    }
  }

  Future<void> _exportToTxt(TabItem activeTab) async {
    try {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('正在导出TXT...')));

      final filename = activeTab.title.replaceAll(RegExp(r'[^\w\s-]'), '_');
      final file = await ExportService.exportToTxt(
        content: activeTab.content,
        filename: filename,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('TXT导出成功！'),
            action: SnackBarAction(
              label: '打开',
              onPressed: () => _openFile(file),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('TXT导出失败: $e')));
      }
    }
  }

  Future<void> _openFile(File file) async {
    try {
      final uri = Uri.file(file.path);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('无法打开文件')));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('打开文件失败: $e')));
      }
    }
  }

  void _showShareDialog(TabProvider tabProvider) {
    final activeTab = tabProvider.activeTab;
    if (activeTab == null) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('分享文件'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.description),
              title: const Text('分享原文件'),
              subtitle: const Text('Markdown/TXT格式'),
              onTap: () {
                Navigator.pop(context);
                _shareOriginalFile(activeTab);
              },
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: const Text('导出为PDF'),
              subtitle: const Text('先导出再分享'),
              onTap: () {
                Navigator.pop(context);
                _shareAsPdf(activeTab);
              },
            ),
            ListTile(
              leading: const Icon(Icons.html),
              title: const Text('导出为HTML'),
              subtitle: const Text('先导出再分享'),
              onTap: () {
                Navigator.pop(context);
                _shareAsHtml(activeTab);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }

  Future<void> _shareOriginalFile(TabItem activeTab) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/${activeTab.title}');
      await file.writeAsString(activeTab.content);

      await Share.shareXFiles([XFile(file.path)], subject: activeTab.title);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('分享失败: $e')));
      }
    }
  }

  Future<void> _shareAsPdf(TabItem activeTab) async {
    try {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('正在导出PDF...')));

      final filename = activeTab.title.replaceAll(RegExp(r'[^\w\s-]'), '_');
      final file = await ExportService.exportToPdf(
        content: activeTab.content,
        filename: filename,
      );

      await Share.shareXFiles([XFile(file.path)], subject: activeTab.title);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('PDF分享失败: $e')));
      }
    }
  }

  Future<void> _shareAsHtml(TabItem activeTab) async {
    try {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('正在导出HTML...')));

      final filename = activeTab.title.replaceAll(RegExp(r'[^\w\s-]'), '_');
      final file = await ExportService.exportToHtml(
        content: activeTab.content,
        filename: filename,
      );

      await Share.shareXFiles([XFile(file.path)], subject: activeTab.title);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('HTML分享失败: $e')));
      }
    }
  }

  Widget _buildTabBar(TabProvider tabProvider) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: tabProvider.tabs.length,
              itemBuilder: (context, index) {
                final tab = tabProvider.tabs[index];
                final isActive = tab.id == tabProvider.activeTabId;
                return _buildTabItem(tab, isActive, tabProvider);
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              tabProvider.addBlankTab();
            },
            tooltip: '新建空白页签',
          ),
        ],
      ),
    );
  }

  Widget _buildTabItem(TabItem tab, bool isActive, TabProvider tabProvider) {
    String displayTitle = tab.title;
    if (displayTitle.length > 15) {
      displayTitle = '${displayTitle.substring(0, 12)}...';
    }
    if (tab.isModified) {
      displayTitle += '*';
    }

    return GestureDetector(
      onTap: () {
        tabProvider.setActiveTab(tab.id);
      },
      onLongPress: () {
        _showTabMenu(tab, tabProvider);
      },
      child: Container(
        constraints: const BoxConstraints(minWidth: 120, maxWidth: 200),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isActive
                  ? Theme.of(context).colorScheme.primary
                  : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: Text(
                displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isActive
                      ? Theme.of(context).colorScheme.primary
                      : null,
                  fontWeight: isActive ? FontWeight.bold : null,
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () {
                _closeTab(tab, tabProvider);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showTabMenu(TabItem tab, TabProvider tabProvider) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('关闭当前页签'),
              onTap: () {
                Navigator.pop(context);
                _closeTab(tab, tabProvider);
              },
            ),
            ListTile(
              leading: const Icon(Icons.close_fullscreen),
              title: const Text('关闭其他页签'),
              onTap: () {
                Navigator.pop(context);
                tabProvider.closeOtherTabs(tab.id);
              },
            ),
            ListTile(
              leading: const Icon(Icons.clear_all),
              title: const Text('关闭全部页签'),
              onTap: () {
                Navigator.pop(context);
                _closeAllTabs(tabProvider);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _closeTab(TabItem tab, TabProvider tabProvider) {
    if (tab.isModified) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('内容未保存'),
          content: Text('「${tab.title}」的内容未保存，是否放弃？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                tabProvider.closeTab(tab.id);
              },
              child: const Text('放弃'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(context);
                await _saveTab(tab, tabProvider);
              },
              child: const Text('保存'),
            ),
          ],
        ),
      );
    } else {
      tabProvider.closeTab(tab.id);
    }
  }

  void _closeAllTabs(TabProvider tabProvider) {
    if (tabProvider.hasUnsavedTabs) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('有未保存的内容'),
          content: const Text('部分页签内容未保存，是否继续关闭全部？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                tabProvider.closeAllTabs();
                tabProvider.addBlankTab();
              },
              child: const Text('关闭全部'),
            ),
          ],
        ),
      );
    } else {
      tabProvider.closeAllTabs();
      tabProvider.addBlankTab();
    }
  }

  Future<void> _saveTab(TabItem tab, TabProvider tabProvider) async {
    if (tab.fileId.isNotEmpty) {
      final fileProvider = context.read<FileProvider>();
      await fileProvider.saveFileContent(tab.fileId, tab.content);
    }
    tabProvider.markTabAsSaved(tab.id);
    tabProvider.closeTab(tab.id);
  }

  Widget _buildFindReplaceBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _findController,
                  decoration: InputDecoration(
                    hintText: '查找',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _findController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              setState(() {
                                _findController.clear();
                                _matchPositions.clear();
                                _currentMatchIndex = 0;
                              });
                            },
                          )
                        : null,
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  onChanged: (value) => _findAllMatches(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_up),
                onPressed: _matchPositions.isNotEmpty
                    ? () => _findPrevious()
                    : null,
              ),
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_down),
                onPressed: _matchPositions.isNotEmpty
                    ? () => _findNext()
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _replaceController,
                  decoration: const InputDecoration(
                    hintText: '替换为',
                    prefixIcon: Icon(Icons.edit),
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: _matchPositions.isNotEmpty
                    ? () => _replaceCurrent()
                    : null,
                child: const Text('替换'),
              ),
              TextButton(
                onPressed: _matchPositions.isNotEmpty
                    ? () => _replaceAll()
                    : null,
                child: const Text('全部替换'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              FilterChip(
                label: const Text('正则'),
                selected: _isRegexMode,
                onSelected: (value) {
                  setState(() {
                    _isRegexMode = value;
                    _findAllMatches();
                  });
                },
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('区分大小写'),
                selected: _caseSensitive,
                onSelected: (value) {
                  setState(() {
                    _caseSensitive = value;
                    _findAllMatches();
                  });
                },
              ),
              const SizedBox(width: 8),
              if (_matchPositions.isNotEmpty)
                Text(
                  '${_currentMatchIndex + 1}/${_matchPositions.length}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  setState(() {
                    _showFindReplace = false;
                    _findController.clear();
                    _replaceController.clear();
                    _matchPositions.clear();
                    _currentMatchIndex = 0;
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _findAllMatches() {
    final query = _findController.text;
    if (query.isEmpty) {
      setState(() {
        _matchPositions.clear();
        _currentMatchIndex = 0;
      });
      return;
    }

    final content = _controller.text;
    final matches = <int>[];

    try {
      if (_isRegexMode) {
        final regex = RegExp(query, caseSensitive: _caseSensitive);
        for (final match in regex.allMatches(content)) {
          matches.add(match.start);
        }
      } else {
        int start = 0;
        while (true) {
          final index = _caseSensitive
              ? content.indexOf(query, start)
              : content.toLowerCase().indexOf(query.toLowerCase(), start);
          if (index == -1) break;
          matches.add(index);
          start = index + 1;
        }
      }
    } catch (e) {
      matches.clear();
    }

    setState(() {
      _matchPositions = matches;
      _currentMatchIndex = matches.isNotEmpty ? 0 : -1;
    });

    if (matches.isNotEmpty) {
      _highlightMatch(matches[0]);
    }
  }

  void _findNext() {
    if (_matchPositions.isEmpty) return;
    setState(() {
      _currentMatchIndex = (_currentMatchIndex + 1) % _matchPositions.length;
    });
    _highlightMatch(_matchPositions[_currentMatchIndex]);
  }

  void _findPrevious() {
    if (_matchPositions.isEmpty) return;
    setState(() {
      _currentMatchIndex =
          (_currentMatchIndex - 1 + _matchPositions.length) %
          _matchPositions.length;
    });
    _highlightMatch(_matchPositions[_currentMatchIndex]);
  }

  void _highlightMatch(int position) {
    final query = _findController.text;
    _controller.selection = TextSelection(
      baseOffset: position,
      extentOffset: position + query.length,
    );
  }

  void _replaceCurrent() {
    if (_matchPositions.isEmpty || _currentMatchIndex < 0) return;

    final query = _findController.text;
    final replaceText = _replaceController.text;
    final position = _matchPositions[_currentMatchIndex];

    final newContent = _controller.text.replaceRange(
      position,
      position + query.length,
      replaceText,
    );

    _controller.text = newContent;
    _saveToHistory(newContent);

    final tabProvider = context.read<TabProvider>();
    if (tabProvider.activeTab != null) {
      tabProvider.updateTabContent(tabProvider.activeTab!.id, newContent);
    }

    _findAllMatches();
  }

  void _replaceAll() {
    if (_matchPositions.isEmpty) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认替换'),
        content: Text('即将替换 ${_matchPositions.length} 处匹配内容，是否继续？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _performReplaceAll();
            },
            child: const Text('确认'),
          ),
        ],
      ),
    );
  }

  void _performReplaceAll() {
    final query = _findController.text;
    final replaceText = _replaceController.text;
    var newContent = _controller.text;

    if (_isRegexMode) {
      try {
        final regex = RegExp(query, caseSensitive: _caseSensitive);
        newContent = newContent.replaceAll(regex, replaceText);
      } catch (e) {
        return;
      }
    } else {
      newContent = _caseSensitive
          ? newContent.replaceAll(query, replaceText)
          : newContent.replaceAll(
              RegExp(query, caseSensitive: false),
              replaceText,
            );
    }

    _controller.text = newContent;
    _saveToHistory(newContent);

    final tabProvider = context.read<TabProvider>();
    if (tabProvider.activeTab != null) {
      tabProvider.updateTabContent(tabProvider.activeTab!.id, newContent);
    }

    _findAllMatches();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已替换 ${_matchPositions.length} 处')),
      );
    }
  }

  Widget _buildEditArea(TabProvider tabProvider, TabItem activeTab) {
    switch (_editMode) {
      case EditMode.editOnly:
        return _buildEditor(tabProvider, activeTab);
      case EditMode.previewOnly:
        return _buildPreview(activeTab.content);
      case EditMode.splitView:
        return Row(
          children: [
            Expanded(child: _buildEditor(tabProvider, activeTab)),
            VerticalDivider(color: Theme.of(context).dividerColor, width: 1),
            Expanded(child: _buildPreview(activeTab.content)),
          ],
        );
    }
  }

  Widget _buildEditor(TabProvider tabProvider, TabItem activeTab) {
    return TextField(
      controller: _controller,
      scrollController: _scrollController,
      maxLines: null,
      expands: true,
      textAlignVertical: TextAlignVertical.top,
      decoration: const InputDecoration(
        border: InputBorder.none,
        contentPadding: EdgeInsets.all(16),
      ),
      onChanged: (value) {
        tabProvider.updateTabContent(activeTab.id, value);
        if (_editHistory[_historyIndex] != value) {
          _saveToHistory(value);
        }
      },
    );
  }

  Widget _buildPreview(String content) {
    return Markdown(
      data: content,
      selectable: true,
      onTapLink: (text, href, title) {
        if (href != null) {
          launchUrl(Uri.parse(href));
        }
      },
      styleSheet: MarkdownStyleSheet(
        p: const TextStyle(fontSize: 16),
        h1: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        h2: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        h3: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        h4: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        h5: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        h6: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        code: TextStyle(
          backgroundColor: Theme.of(
            context,
          ).colorScheme.surfaceContainerHighest,
          fontFamily: 'monospace',
        ),
        codeblockDecoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        blockquote: TextStyle(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
        ),
        blockquoteDecoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: Theme.of(context).colorScheme.primary,
              width: 4,
            ),
          ),
        ),
        tableBorder: TableBorder.all(color: Theme.of(context).dividerColor),
        tableCellsDecoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainer,
        ),
      ),
    );
  }

  Widget _buildToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildToolbarButton(Icons.title, 'H1', () => _insertHeading(1)),
            _buildToolbarButton(Icons.title, 'H2', () => _insertHeading(2)),
            _buildToolbarButton(Icons.title, 'H3', () => _insertHeading(3)),
            const VerticalDivider(width: 1),
            _buildToolbarButton(
              Icons.format_bold,
              '加粗',
              () => _insertSurrounding('**', '**'),
            ),
            _buildToolbarButton(
              Icons.format_italic,
              '斜体',
              () => _insertSurrounding('*', '*'),
            ),
            _buildToolbarButton(
              Icons.format_strikethrough,
              '删除线',
              () => _insertSurrounding('~~', '~~'),
            ),
            const VerticalDivider(width: 1),
            _buildToolbarButton(Icons.list, '无序列表', () => _insertLine('- ')),
            _buildToolbarButton(
              Icons.format_list_numbered,
              '有序列表',
              () => _insertLine('1. '),
            ),
            _buildToolbarButton(
              Icons.format_quote,
              '引用',
              () => _insertLine('> '),
            ),
            const VerticalDivider(width: 1),
            _buildToolbarButton(
              Icons.code,
              '行内代码',
              () => _insertSurrounding('`', '`'),
            ),
            _buildToolbarButton(
              Icons.data_object,
              '代码块',
              () => _insertCodeBlock(),
            ),
            const VerticalDivider(width: 1),
            _buildToolbarButton(Icons.link, '链接', () => _insertLink()),
            _buildToolbarButton(Icons.image, '图片', () => _insertImage()),
            _buildToolbarButton(Icons.table_chart, '表格', () => _insertTable()),
            const VerticalDivider(width: 1),
            _buildToolbarButton(Icons.undo, '撤销', _undo),
            _buildToolbarButton(Icons.redo, '重做', _redo),
          ],
        ),
      ),
    );
  }

  Widget _buildToolbarButton(
    IconData icon,
    String tooltip,
    VoidCallback onPressed,
  ) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        icon: Icon(icon, size: 20),
        onPressed: onPressed,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        padding: EdgeInsets.zero,
      ),
    );
  }

  void _insertHeading(int level) {
    final prefix = '#' * level + ' ';
    _insertAtCursor(prefix);
  }

  void _insertSurrounding(String prefix, String suffix) {
    final selection = _controller.selection;
    final selectedText = selection.textInside(_controller.text);

    if (selectedText.isNotEmpty) {
      final newText = _controller.text.replaceRange(
        selection.start,
        selection.end,
        '$prefix$selectedText$suffix',
      );
      _controller.text = newText;
      _controller.selection = TextSelection.collapsed(
        offset: selection.end + prefix.length + suffix.length,
      );
    } else {
      _insertAtCursor('$prefix$suffix');
      _controller.selection = TextSelection.collapsed(
        offset: _controller.selection.baseOffset - suffix.length,
      );
    }

    _saveToHistory(_controller.text);
    final tabProvider = context.read<TabProvider>();
    if (tabProvider.activeTab != null) {
      tabProvider.updateTabContent(tabProvider.activeTab!.id, _controller.text);
    }
  }

  void _insertLine(String prefix) {
    final cursorPos = _controller.selection.baseOffset;
    final text = _controller.text;

    int lineStart = text.lastIndexOf('\n', cursorPos - 1);
    if (lineStart == -1) lineStart = 0;

    final newText = text.replaceRange(lineStart, lineStart, prefix);
    _controller.text = newText;
    _controller.selection = TextSelection.collapsed(
      offset: cursorPos + prefix.length,
    );

    _saveToHistory(_controller.text);
    final tabProvider = context.read<TabProvider>();
    if (tabProvider.activeTab != null) {
      tabProvider.updateTabContent(tabProvider.activeTab!.id, _controller.text);
    }
  }

  void _insertCodeBlock() {
    const codeBlock = '\n```\n\n```\n';
    _insertAtCursor(codeBlock);
    _controller.selection = TextSelection.collapsed(
      offset: _controller.selection.baseOffset - 5,
    );
  }

  void _insertLink() {
    const linkTemplate = '[链接文本](链接地址)';
    _insertAtCursor(linkTemplate);
    _controller.selection = TextSelection(
      baseOffset: _controller.selection.baseOffset - linkTemplate.length + 1,
      extentOffset: _controller.selection.baseOffset - linkTemplate.length + 5,
    );
  }

  void _insertImage() {
    _showInsertImageDialog();
  }

  void _insertTable() {
    const tableTemplate = '''
| 表头1 | 表头2 | 表头3 |
|-------|-------|-------|
| 内容1 | 内容2 | 内容3 |
''';
    _insertAtCursor(tableTemplate);
  }

  void _insertAtCursor(String text) {
    final cursorPos = _controller.selection.baseOffset;
    final newText = _controller.text.replaceRange(cursorPos, cursorPos, text);
    _controller.text = newText;
    _controller.selection = TextSelection.collapsed(
      offset: cursorPos + text.length,
    );

    _saveToHistory(_controller.text);
    final tabProvider = context.read<TabProvider>();
    if (tabProvider.activeTab != null) {
      tabProvider.updateTabContent(tabProvider.activeTab!.id, _controller.text);
    }
  }

  void _showInsertImageDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('插入图片'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('从相册选择'),
              onTap: () {
                Navigator.pop(context);
                _pickLocalImage();
              },
            ),
            ListTile(
              leading: const Icon(Icons.link),
              title: const Text('网络图片URL'),
              onTap: () {
                Navigator.pop(context);
                _showImageUrlDialog();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _pickLocalImage() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);

    if (result != null && result.files.isNotEmpty) {
      final fileName = result.files.first.name;
      final imageSyntax = '![$fileName](${result.files.first.path})';
      _insertAtCursor(imageSyntax);
    }
  }

  void _showImageUrlDialog() {
    final urlController = TextEditingController();
    final altController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('网络图片'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: altController,
              decoration: const InputDecoration(
                labelText: '图片描述 (Alt)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: urlController,
              decoration: const InputDecoration(
                labelText: '图片URL',
                border: OutlineInputBorder(),
              ),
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
              Navigator.pop(context);
              final alt = altController.text.isNotEmpty
                  ? altController.text
                  : '图片';
              final url = urlController.text;
              if (url.isNotEmpty) {
                final imageSyntax = '![$alt]($url)';
                _insertAtCursor(imageSyntax);
              }
            },
            child: const Text('插入'),
          ),
        ],
      ),
    );
  }

  void _showHistoryDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('历史记录'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: ListView.builder(
            itemCount: _editHistory.length,
            reverse: true,
            itemBuilder: (context, index) {
              final actualIndex = _editHistory.length - 1 - index;
              final isCurrent = actualIndex == _historyIndex;

              return ListTile(
                title: Text(
                  '版本 ${actualIndex + 1}',
                  style: TextStyle(
                    fontWeight: isCurrent ? FontWeight.bold : null,
                  ),
                ),
                subtitle: Text(
                  _editHistory[actualIndex].length > 50
                      ? '${_editHistory[actualIndex].substring(0, 47)}...'
                      : _editHistory[actualIndex],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: isCurrent
                    ? const Icon(Icons.check, color: Colors.green)
                    : null,
                onTap: () {
                  Navigator.pop(context);
                  _showHistoryVersionDialog(actualIndex);
                },
              );
            },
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

  void _showHistoryVersionDialog(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('版本 ${index + 1}'),
        content: SingleChildScrollView(child: Text(_editHistory[index])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _compareWithCurrent(index);
            },
            child: const Text('对比'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _restoreVersion(index);
            },
            child: const Text('恢复'),
          ),
        ],
      ),
    );
  }

  void _compareWithCurrent(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('差异对比'),
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Text(
                        '历史版本',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Text(_editHistory[index]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const VerticalDivider(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Text(
                        '当前版本',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Text(_controller.text),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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

  void _restoreVersion(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认恢复'),
        content: const Text('回滚后将覆盖当前内容，是否继续？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _controller.text = _editHistory[index];
              _historyIndex = index;
              final tabProvider = context.read<TabProvider>();
              if (tabProvider.activeTab != null) {
                tabProvider.updateTabContent(
                  tabProvider.activeTab!.id,
                  _controller.text,
                );
              }
              if (mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('已恢复到历史版本')));
              }
            },
            child: const Text('确认'),
          ),
        ],
      ),
    );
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
      final initialContent = savedContent ?? '';
      final tab = TabItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        fileId: file.id,
        title: file.name,
        content: initialContent,
        isModified: false,
        isBlank: false,
      );
      tabProvider.addTab(tab);
      _editHistory.clear();
      _editHistory.add(initialContent);
      _historyIndex = 0;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const EditorScreen()),
    );
  }
}

class _FileManagerDrawer extends StatefulWidget {
  final Function(FileItem) onFileSelected;

  const _FileManagerDrawer({required this.onFileSelected});

  @override
  State<_FileManagerDrawer> createState() => _FileManagerDrawerState();
}

class _FileManagerDrawerState extends State<_FileManagerDrawer> {
  @override
  Widget build(BuildContext context) {
    final fileProvider = context.watch<FileProvider>();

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
              .map((item) => _buildDrawerTreeItem(item, fileProvider, 0)),
        ],
      ),
    );
  }

  Widget _buildDrawerTreeItem(
    FileItem item,
    FileProvider fileProvider,
    int level,
  ) {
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
                const SizedBox(width: 20),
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
            } else {
              Navigator.pop(context);
              widget.onFileSelected(item);
            }
          },
        ),
        if (item.isDirectory && isExpanded)
          ...fileProvider
              .getChildren(item.id)
              .map(
                (child) => _buildDrawerTreeItem(child, fileProvider, level + 1),
              ),
      ],
    );
  }
}
