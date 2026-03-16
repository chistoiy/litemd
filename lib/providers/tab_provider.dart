import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class TabItem {
  final String id;
  final String fileId;
  final String title;
  final String content;
  final bool isModified;
  final int cursorPosition;
  final double scrollPosition;
  final bool isBlank;

  TabItem({
    required this.id,
    required this.fileId,
    required this.title,
    required this.content,
    this.isModified = false,
    this.cursorPosition = 0,
    this.scrollPosition = 0.0,
    this.isBlank = false,
  });

  TabItem copyWith({
    String? id,
    String? fileId,
    String? title,
    String? content,
    bool? isModified,
    int? cursorPosition,
    double? scrollPosition,
    bool? isBlank,
  }) {
    return TabItem(
      id: id ?? this.id,
      fileId: fileId ?? this.fileId,
      title: title ?? this.title,
      content: content ?? this.content,
      isModified: isModified ?? this.isModified,
      cursorPosition: cursorPosition ?? this.cursorPosition,
      scrollPosition: scrollPosition ?? this.scrollPosition,
      isBlank: isBlank ?? this.isBlank,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fileId': fileId,
      'title': title,
      'content': content,
      'isModified': isModified,
      'cursorPosition': cursorPosition,
      'scrollPosition': scrollPosition,
      'isBlank': isBlank,
    };
  }

  factory TabItem.fromJson(Map<String, dynamic> json) {
    return TabItem(
      id: json['id'] as String,
      fileId: json['fileId'] as String,
      title: json['title'] as String,
      content: json['content'] as String,
      isModified: json['isModified'] as bool? ?? false,
      cursorPosition: json['cursorPosition'] as int? ?? 0,
      scrollPosition: (json['scrollPosition'] as num?)?.toDouble() ?? 0.0,
      isBlank: json['isBlank'] as bool? ?? false,
    );
  }
}

class TabProvider extends ChangeNotifier {
  final SharedPreferences prefs;
  final List<TabItem> _tabs = [];
  String? _activeTabId;

  TabProvider(this.prefs) {
    _loadTabs();
  }

  List<TabItem> get tabs => List.unmodifiable(_tabs);
  String? get activeTabId => _activeTabId;
  TabItem? get activeTab {
    if (_activeTabId == null) return null;
    try {
      return _tabs.firstWhere((t) => t.id == _activeTabId);
    } catch (e) {
      return null;
    }
  }

  bool get hasUnsavedTabs {
    return _tabs.any((t) => t.isModified);
  }

  TabItem? getTabByFileId(String fileId) {
    try {
      return _tabs.firstWhere((t) => t.fileId == fileId);
    } catch (e) {
      return null;
    }
  }

  bool hasFileTab(String fileId) {
    return _tabs.any((t) => t.fileId == fileId);
  }

  void addTab(TabItem tab) {
    _tabs.add(tab);
    _activeTabId = tab.id;
    notifyListeners();
  }

  void addBlankTab() {
    final tab = TabItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      fileId: '',
      title: '未命名文件',
      content: '',
      isModified: false,
      isBlank: true,
    );
    _tabs.add(tab);
    _activeTabId = tab.id;
    notifyListeners();
  }

  void updateTab(TabItem tab) {
    final index = _tabs.indexWhere((t) => t.id == tab.id);
    if (index != -1) {
      _tabs[index] = tab;
      notifyListeners();
    }
  }

  void updateTabTitle(String tabId, String title) {
    final index = _tabs.indexWhere((t) => t.id == tabId);
    if (index != -1) {
      _tabs[index] = _tabs[index].copyWith(title: title);
      notifyListeners();
    }
  }

  void setActiveTab(String tabId) {
    if (_tabs.any((t) => t.id == tabId)) {
      _activeTabId = tabId;
      notifyListeners();
    }
  }

  void closeTab(String tabId) {
    _tabs.removeWhere((t) => t.id == tabId);
    if (_activeTabId == tabId) {
      _activeTabId = _tabs.isNotEmpty ? _tabs.last.id : null;
    }
    notifyListeners();
  }

  void closeAllTabs() {
    _tabs.clear();
    _activeTabId = null;
    notifyListeners();
  }

  void closeOtherTabs(String tabId) {
    final activeTab = _tabs.firstWhere((t) => t.id == tabId);
    _tabs.clear();
    _tabs.add(activeTab);
    _activeTabId = tabId;
    notifyListeners();
  }

  void updateTabContent(String tabId, String content) {
    final index = _tabs.indexWhere((t) => t.id == tabId);
    if (index != -1) {
      _tabs[index] = _tabs[index].copyWith(
        content: content,
        isModified: true,
      );
      notifyListeners();
    }
  }

  void markTabAsSaved(String tabId) {
    final index = _tabs.indexWhere((t) => t.id == tabId);
    if (index != -1) {
      _tabs[index] = _tabs[index].copyWith(isModified: false);
      notifyListeners();
    }
  }

  Future<void> saveTabs() async {
    try {
      final tabsJson = _tabs.map((tab) => tab.toJson()).toList();
      final tabsString = jsonEncode(tabsJson);
      await prefs.setString('saved_tabs', tabsString);
      if (_activeTabId != null) {
        await prefs.setString('active_tab_id', _activeTabId!);
      }
    } catch (e) {
      print('Failed to save tabs: $e');
    }
  }

  Future<void> _loadTabs() async {
    try {
      final tabsString = prefs.getString('saved_tabs');
      final activeTabId = prefs.getString('active_tab_id');
      
      if (tabsString != null) {
        final tabsJson = jsonDecode(tabsString) as List;
        for (final tabJson in tabsJson) {
          _tabs.add(TabItem.fromJson(tabJson as Map<String, dynamic>));
        }
        if (activeTabId != null && _tabs.any((t) => t.id == activeTabId)) {
          _activeTabId = activeTabId;
        } else if (_tabs.isNotEmpty) {
          _activeTabId = _tabs.first.id;
        }
        notifyListeners();
      }
    } catch (e) {
      print('Failed to load tabs: $e');
    }
  }

  Future<void> clearSavedTabs() async {
    await prefs.remove('saved_tabs');
    await prefs.remove('active_tab_id');
  }
}
