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
    const supportedExtensions = [
      'md',
      'markdown',
      'mdown',
      'mkd',
      'mdx',
      'txt',
    ];
    return supportedExtensions.contains(extension);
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

  FileProvider(this.prefs) {
    _loadAuthorizedPaths();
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
  }

  void updateFile(FileItem file) {
    final index = _files.indexWhere((f) => f.id == file.id);
    if (index != -1) {
      _files[index] = file;
      notifyListeners();
    }
  }

  void removeFile(String fileId) {
    _files.removeWhere((f) => f.id == fileId);
    _favorites.removeWhere((f) => f.id == fileId);
    _recentFiles.removeWhere((f) => f.id == fileId);
    notifyListeners();
  }

  void addToFavorites(FileItem file) {
    if (!_favorites.any((f) => f.id == file.id)) {
      _favorites.add(file);
      notifyListeners();
    }
  }

  void removeFromFavorites(String fileId) {
    _favorites.removeWhere((f) => f.id == fileId);
    notifyListeners();
  }

  void addToRecentFiles(FileItem file) {
    _recentFiles.removeWhere((f) => f.id == file.id);
    _recentFiles.insert(0, file);
    if (_recentFiles.length > 30) {
      _recentFiles.removeLast();
    }
    notifyListeners();
  }

  void clearRecentFiles() {
    _recentFiles.clear();
    notifyListeners();
  }

  void removeRecentFileAt(int index) {
    if (index >= 0 && index < _recentFiles.length) {
      _recentFiles.removeAt(index);
      notifyListeners();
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
  }

  void restoreFromRecycleBin(String fileId) {
    final file = _recycleBin.firstWhere((f) => f.id == fileId);
    _recycleBin.removeWhere((f) => f.id == fileId);
    _files.add(file);
    notifyListeners();
  }

  void deleteFromRecycleBin(String fileId) {
    _recycleBin.removeWhere((f) => f.id == fileId);
    notifyListeners();
  }

  void clearRecycleBin() {
    _recycleBin.clear();
    notifyListeners();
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
      _currentRepositoryId = _repositories.isNotEmpty ? _repositories.first.id : null;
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
    return _files.where((f) => f.parentId == parentId).toList()
      ..sort((a, b) {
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
      final file = _files.firstWhere((f) => f.id == fileId, orElse: () => FileItem(
        id: '',
        name: '',
        path: '',
        isDirectory: true,
        size: 0,
        lastModified: DateTime.now(),
      ));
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
    if (_filterExtension != null) {
      children = children.where((f) => f.extension == _filterExtension || f.isDirectory).toList();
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
    final file = _files.firstWhere((f) => f.id == fileId, orElse: () => FileItem(
      id: '',
      name: '',
      path: '',
      isDirectory: true,
      size: 0,
      lastModified: DateTime.now(),
    ));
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
}
