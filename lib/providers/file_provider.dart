import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

class FileItem {
  final String id;
  final String name;
  final String path;
  final String? parentId;
  final bool isDirectory;
  final int size;
  final DateTime lastModified;
  final List<String> tags;
  final String? encoding;
  final DateTime? deletedAt;
  final String? originalPath;

  FileItem({
    required this.id,
    required this.name,
    required this.path,
    this.parentId,
    required this.isDirectory,
    required this.size,
    required this.lastModified,
    this.tags = const [],
    this.encoding,
    this.deletedAt,
    this.originalPath,
  });

  FileItem copyWith({
    String? id,
    String? name,
    String? path,
    String? parentId,
    bool? isDirectory,
    int? size,
    DateTime? lastModified,
    List<String>? tags,
    String? encoding,
    DateTime? deletedAt,
    String? originalPath,
  }) {
    return FileItem(
      id: id ?? this.id,
      name: name ?? this.name,
      path: path ?? this.path,
      parentId: parentId ?? this.parentId,
      isDirectory: isDirectory ?? this.isDirectory,
      size: size ?? this.size,
      lastModified: lastModified ?? this.lastModified,
      tags: tags ?? this.tags,
      encoding: encoding ?? this.encoding,
      deletedAt: deletedAt ?? this.deletedAt,
      originalPath: originalPath ?? this.originalPath,
    );
  }

  String get extension {
    if (isDirectory) return '';
    final lastDotIndex = name.lastIndexOf('.');
    if (lastDotIndex == -1 || lastDotIndex == name.length - 1) {
      return '';
    }
    return name.substring(lastDotIndex + 1).toLowerCase();
  }

  bool get isSupported {
    if (isDirectory) return true;
    final lowerName = name.toLowerCase();
    if (lowerName.endsWith('.md')) return true;
    if (lowerName.endsWith('.txt')) return true;
    if (lowerName.endsWith('.md.txt')) return true;
    if (lowerName.endsWith('.markdown')) return true;
    if (lowerName.endsWith('.mdown')) return true;
    if (lowerName.endsWith('.mkd')) return true;
    if (lowerName.endsWith('.mdx')) return true;
    return false;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'path': path,
      'parentId': parentId,
      'isDirectory': isDirectory,
      'size': size,
      'lastModified': lastModified.toIso8601String(),
      'tags': tags,
      'encoding': encoding,
      'deletedAt': deletedAt?.toIso8601String(),
      'originalPath': originalPath,
    };
  }

  factory FileItem.fromJson(Map<String, dynamic> json) {
    return FileItem(
      id: json['id'] as String,
      name: json['name'] as String,
      path: json['path'] as String,
      parentId: json['parentId'] as String?,
      isDirectory: json['isDirectory'] as bool,
      size: json['size'] as int,
      lastModified: DateTime.parse(json['lastModified'] as String),
      tags:
          (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList() ??
          const [],
      encoding: json['encoding'] as String?,
      deletedAt: json['deletedAt'] != null
          ? DateTime.parse(json['deletedAt'] as String)
          : null,
      originalPath: json['originalPath'] as String?,
    );
  }
}

class Repository {
  final String id;
  final String name;
  final String localPath;
  final String? webDAVUrl;
  final bool isDefault;
  final DateTime createdAt;

  Repository({
    required this.id,
    required this.name,
    required this.localPath,
    this.webDAVUrl,
    this.isDefault = false,
    required this.createdAt,
  });

  Repository copyWith({
    String? id,
    String? name,
    String? localPath,
    String? webDAVUrl,
    bool? isDefault,
    DateTime? createdAt,
  }) {
    return Repository(
      id: id ?? this.id,
      name: name ?? this.name,
      localPath: localPath ?? this.localPath,
      webDAVUrl: webDAVUrl ?? this.webDAVUrl,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class FileProvider extends ChangeNotifier {
  final SharedPreferences prefs;
  final List<FileItem> _files = [];
  final List<FileItem> _favorites = [];
  final List<FileItem> _recentFiles = [];
  final List<FileItem> _recycleBin = [];
  final List<Repository> _repositories = [];
  final List<String> _selectedFileIds = [];
  final List<String> _authorizedPaths = [];
  final Set<String> _expandedFolderIds = {};
  String? _currentRepositoryId;
  String? _currentDirectoryId;
  String? _filterExtension;
  bool _isBatchSelectMode = false;

  static const String _fileContentKeyPrefix = 'file_content_';
  static const String _filesKey = 'saved_files';
  static const String _favoritesKey = 'saved_favorites';
  static const String _recentFilesKey = 'saved_recent_files';
  static const String _recycleBinKey = 'saved_recycle_bin';

  FileProvider(this.prefs) {
    _loadAuthorizedPaths();
    _filterExtension = null;
    print('FileProvider initialized, filterExtension: $_filterExtension');
    _loadFiles();
  }

  List<FileItem> get files => List.unmodifiable(_files);
  List<FileItem> get favorites => List.unmodifiable(_favorites);
  List<FileItem> get recentFiles => List.unmodifiable(_recentFiles);
  List<FileItem> get recycleBin => List.unmodifiable(_recycleBin);
  List<Repository> get repositories => List.unmodifiable(_repositories);
  List<String> get selectedFileIds => List.unmodifiable(_selectedFileIds);
  List<String> get authorizedPaths => List.unmodifiable(_authorizedPaths);
  Set<String> get expandedFolderIds => Set.unmodifiable(_expandedFolderIds);
  String? get currentRepositoryId => _currentRepositoryId;
  String? get currentDirectoryId => _currentDirectoryId;
  String? get filterExtension => _filterExtension;
  bool get isBatchSelectMode => _isBatchSelectMode;
  bool get hasSelection => _selectedFileIds.isNotEmpty;

  Repository? get currentRepository {
    if (_currentRepositoryId == null) return null;
    try {
      return _repositories.firstWhere((r) => r.id == _currentRepositoryId);
    } catch (e) {
      return null;
    }
  }

  List<FileItem> get currentDirectoryFiles {
    if (_currentDirectoryId == null) {
      return _files.where((f) => f.parentId == null).toList();
    }
    return _files.where((f) => f.parentId == _currentDirectoryId).toList();
  }

  void addFile(FileItem file) {
    _files.add(file);
    notifyListeners();
    _saveFiles();
  }

  void updateFile(FileItem file) {
    final index = _files.indexWhere((f) => f.id == file.id);
    if (index != -1) {
      _files[index] = file;
      notifyListeners();
      _saveFiles();
    }
  }

  void removeFile(String fileId) {
    _files.removeWhere((f) => f.id == fileId);
    _favorites.removeWhere((f) => f.id == fileId);
    _recentFiles.removeWhere((f) => f.id == fileId);
    notifyListeners();
    _saveFiles();
  }

  void addToFavorites(FileItem file) {
    if (!_favorites.any((f) => f.id == file.id)) {
      _favorites.add(file);
      notifyListeners();
      _saveFiles();
    }
  }

  void removeFromFavorites(String fileId) {
    _favorites.removeWhere((f) => f.id == fileId);
    notifyListeners();
    _saveFiles();
  }

  void addToRecentFiles(FileItem file) {
    _recentFiles.removeWhere((f) => f.id == file.id);
    _recentFiles.insert(0, file);
    if (_recentFiles.length > 30) {
      _recentFiles.removeLast();
    }
    notifyListeners();
    _saveFiles();
  }

  void clearRecentFiles() {
    _recentFiles.clear();
    notifyListeners();
    _saveFiles();
  }

  void removeRecentFileAt(int index) {
    if (index >= 0 && index < _recentFiles.length) {
      _recentFiles.removeAt(index);
      notifyListeners();
      _saveFiles();
    }
  }

  void moveToRecycleBin(FileItem file) {
    _files.removeWhere((f) => f.id == file.id);
    _favorites.removeWhere((f) => f.id == file.id);
    _recentFiles.removeWhere((f) => f.id == file.id);
    final recycledFile = file.copyWith(
      deletedAt: DateTime.now(),
      originalPath: file.path,
    );
    _recycleBin.add(recycledFile);
    notifyListeners();
    _saveFiles();
  }

  void restoreFromRecycleBin(String fileId) {
    final file = _recycleBin.firstWhere((f) => f.id == fileId);
    _recycleBin.removeWhere((f) => f.id == fileId);
    _files.add(file);
    notifyListeners();
    _saveFiles();
  }

  void deleteFromRecycleBin(String fileId) {
    _recycleBin.removeWhere((f) => f.id == fileId);
    notifyListeners();
    _saveFiles();
  }

  void clearRecycleBin() {
    _recycleBin.clear();
    notifyListeners();
    _saveFiles();
  }

  void addRepository(Repository repository) {
    _repositories.add(repository);
    if (_repositories.length == 1 || repository.isDefault) {
      _currentRepositoryId = repository.id;
    }
    notifyListeners();
  }

  void updateRepository(Repository repository) {
    final index = _repositories.indexWhere((r) => r.id == repository.id);
    if (index != -1) {
      _repositories[index] = repository;
      if (repository.isDefault) {
        _currentRepositoryId = repository.id;
      }
      notifyListeners();
    }
  }

  void removeRepository(String repositoryId) {
    _repositories.removeWhere((r) => r.id == repositoryId);
    if (_currentRepositoryId == repositoryId) {
      _currentRepositoryId = _repositories.isNotEmpty
          ? _repositories.first.id
          : null;
    }
    notifyListeners();
  }

  void setCurrentRepository(String repositoryId) {
    if (_repositories.any((r) => r.id == repositoryId)) {
      _currentRepositoryId = repositoryId;
      _currentDirectoryId = null;
      notifyListeners();
    }
  }

  void setCurrentDirectory(String? directoryId) {
    _currentDirectoryId = directoryId;
    notifyListeners();
  }

  void navigateToParent() {
    if (_currentDirectoryId == null) return;
    final currentDir = _files.firstWhere(
      (f) => f.id == _currentDirectoryId,
      orElse: () => FileItem(
        id: '',
        name: '',
        path: '',
        isDirectory: true,
        size: 0,
        lastModified: DateTime.now(),
      ),
    );
    if (currentDir.id.isNotEmpty) {
      _currentDirectoryId = currentDir.parentId;
      notifyListeners();
    }
  }

  List<FileItem> getChildren(String? parentId) {
    return _files.where((f) => f.parentId == parentId).toList()..sort((a, b) {
      if (a.isDirectory != b.isDirectory) {
        return a.isDirectory ? -1 : 1;
      }
      return a.name.compareTo(b.name);
    });
  }

  List<FileItem> searchFiles(String query, {int scope = 0}) {
    final lowerQuery = query.toLowerCase();
    return _files.where((f) {
      switch (scope) {
        case 0:
          return f.name.toLowerCase().contains(lowerQuery) ||
              f.tags.any((tag) => tag.toLowerCase().contains(lowerQuery));
        case 1:
          return f.name.toLowerCase().contains(lowerQuery);
        case 2:
          return f.tags.any((tag) => tag.toLowerCase().contains(lowerQuery));
        default:
          return f.name.toLowerCase().contains(lowerQuery) ||
              f.tags.any((tag) => tag.toLowerCase().contains(lowerQuery));
      }
    }).toList();
  }

  List<FileItem> getFilesByExtension(String extension) {
    return _files.where((f) => f.extension == extension).toList();
  }

  List<FileItem> getFilesByTag(String tag) {
    return _files.where((f) => f.tags.contains(tag)).toList();
  }

  List<String> getAllTags() {
    final tags = <String>{};
    for (final file in _files) {
      tags.addAll(file.tags);
    }
    return tags.toList()..sort();
  }

  void toggleBatchSelectMode() {
    _isBatchSelectMode = !_isBatchSelectMode;
    if (!_isBatchSelectMode) {
      _selectedFileIds.clear();
    }
    notifyListeners();
  }

  void toggleSelection(String fileId) {
    if (_selectedFileIds.contains(fileId)) {
      _selectedFileIds.remove(fileId);
    } else {
      _selectedFileIds.add(fileId);
    }
    notifyListeners();
  }

  void selectAll() {
    _selectedFileIds.clear();
    final children = getChildren(_currentDirectoryId);
    for (final child in children) {
      _selectedFileIds.add(child.id);
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectedFileIds.clear();
    notifyListeners();
  }

  void deleteSelected() {
    for (final fileId in _selectedFileIds) {
      final file = _files.firstWhere(
        (f) => f.id == fileId,
        orElse: () => FileItem(
          id: '',
          name: '',
          path: '',
          isDirectory: true,
          size: 0,
          lastModified: DateTime.now(),
        ),
      );
      if (file.id.isNotEmpty) {
        moveToRecycleBin(file);
      }
    }
    _selectedFileIds.clear();
    _isBatchSelectMode = false;
    notifyListeners();
  }

  void setFilterExtension(String? extension) {
    _filterExtension = extension;
    notifyListeners();
  }

  void clearFilter() {
    _filterExtension = null;
    notifyListeners();
  }

  List<FileItem> getFilteredChildren(String? parentId) {
    var children = getChildren(parentId);
    print(
      'getFilteredChildren - parentId: $parentId, total children: ${children.length}, filterExtension: $_filterExtension',
    );
    if (_filterExtension != null) {
      children = children
          .where((f) => f.extension == _filterExtension || f.isDirectory)
          .toList();
      print('After filtering: ${children.length} items');
    }
    return children;
  }

  void moveFile(String fileId, String? newParentId) {
    final index = _files.indexWhere((f) => f.id == fileId);
    if (index != -1) {
      final file = _files[index];
      final newPath = newParentId == null
          ? '/${file.name}'
          : '${_files.firstWhere((f) => f.id == newParentId).path}/${file.name}';
      _files[index] = file.copyWith(
        parentId: newParentId,
        path: newPath,
        lastModified: DateTime.now(),
      );
      notifyListeners();
    }
  }

  void copyFile(String fileId, String? newParentId) {
    final file = _files.firstWhere(
      (f) => f.id == fileId,
      orElse: () => FileItem(
        id: '',
        name: '',
        path: '',
        isDirectory: true,
        size: 0,
        lastModified: DateTime.now(),
      ),
    );
    if (file.id.isNotEmpty) {
      final newId = _uuid.v4();
      final newPath = newParentId == null
          ? '/${file.name}'
          : '${_files.firstWhere((f) => f.id == newParentId).path}/${file.name}';
      final newFile = file.copyWith(
        id: newId,
        parentId: newParentId,
        path: newPath,
        lastModified: DateTime.now(),
      );
      _files.add(newFile);
      notifyListeners();
    }
  }

  void _loadAuthorizedPaths() {
    final savedPaths = prefs.getStringList('authorized_paths') ?? [];
    _authorizedPaths.addAll(savedPaths);
  }

  Future<void> _saveAuthorizedPaths() async {
    await prefs.setStringList('authorized_paths', _authorizedPaths);
  }

  Future<void> addAuthorizedPath(String path) async {
    if (!_authorizedPaths.contains(path)) {
      _authorizedPaths.add(path);
      await _saveAuthorizedPaths();
      notifyListeners();
    }
  }

  Future<void> removeAuthorizedPath(String path) async {
    _authorizedPaths.remove(path);
    await _saveAuthorizedPaths();
    notifyListeners();
  }

  bool isPathAuthorized(String path) {
    return _authorizedPaths.contains(path);
  }

  bool isFolderExpanded(String folderId) {
    return _expandedFolderIds.contains(folderId);
  }

  void toggleFolderExpanded(String folderId) {
    if (_expandedFolderIds.contains(folderId)) {
      _expandedFolderIds.remove(folderId);
    } else {
      _expandedFolderIds.add(folderId);
    }
    notifyListeners();
  }

  void expandAllFolders() {
    for (final file in _files) {
      if (file.isDirectory) {
        _expandedFolderIds.add(file.id);
      }
    }
    notifyListeners();
  }

  void collapseAllFolders() {
    _expandedFolderIds.clear();
    notifyListeners();
  }

  List<FileItem> getDirectoryTree() {
    return _buildDirectoryTree(null);
  }

  List<FileItem> _buildDirectoryTree(String? parentId) {
    final children = getChildren(parentId);
    final result = <FileItem>[];
    for (final child in children) {
      result.add(child);
      if (child.isDirectory) {
        result.addAll(_buildDirectoryTree(child.id));
      }
    }
    return result;
  }

  Future<void> saveFileContent(String fileId, String content) async {
    final key = '$_fileContentKeyPrefix$fileId';
    await prefs.setString(key, content);

    final index = _files.indexWhere((f) => f.id == fileId);
    if (index != -1) {
      _files[index] = _files[index].copyWith(
        size: content.length,
        lastModified: DateTime.now(),
      );
      notifyListeners();
    }
  }

  String? getFileContent(String fileId) {
    final key = '$_fileContentKeyPrefix$fileId';
    return prefs.getString(key);
  }

  Future<void> _saveFiles() async {
    try {
      final filesJson = _files.map((f) => f.toJson()).toList();
      await prefs.setString(_filesKey, jsonEncode(filesJson));

      final favoritesJson = _favorites.map((f) => f.toJson()).toList();
      await prefs.setString(_favoritesKey, jsonEncode(favoritesJson));

      final recentFilesJson = _recentFiles.map((f) => f.toJson()).toList();
      await prefs.setString(_recentFilesKey, jsonEncode(recentFilesJson));

      final recycleBinJson = _recycleBin.map((f) => f.toJson()).toList();
      await prefs.setString(_recycleBinKey, jsonEncode(recycleBinJson));
    } catch (e) {
      print('Failed to save files: $e');
    }
  }

  Future<void> _loadFiles() async {
    try {
      final filesString = prefs.getString(_filesKey);
      if (filesString != null) {
        final filesJson = jsonDecode(filesString) as List;
        _files.clear();
        for (final json in filesJson) {
          _files.add(FileItem.fromJson(json as Map<String, dynamic>));
        }
      }

      final favoritesString = prefs.getString(_favoritesKey);
      if (favoritesString != null) {
        final favoritesJson = jsonDecode(favoritesString) as List;
        _favorites.clear();
        for (final json in favoritesJson) {
          _favorites.add(FileItem.fromJson(json as Map<String, dynamic>));
        }
      }

      final recentFilesString = prefs.getString(_recentFilesKey);
      if (recentFilesString != null) {
        final recentFilesJson = jsonDecode(recentFilesString) as List;
        _recentFiles.clear();
        for (final json in recentFilesJson) {
          _recentFiles.add(FileItem.fromJson(json as Map<String, dynamic>));
        }
      }

      final recycleBinString = prefs.getString(_recycleBinKey);
      if (recycleBinString != null) {
        final recycleBinJson = jsonDecode(recycleBinString) as List;
        _recycleBin.clear();
        for (final json in recycleBinJson) {
          _recycleBin.add(FileItem.fromJson(json as Map<String, dynamic>));
        }
      }

      notifyListeners();
    } catch (e) {
      print('Failed to load files: $e');
    }
  }
}
