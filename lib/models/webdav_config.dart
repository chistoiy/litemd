
import 'dart:typed_data';

enum SyncTriggerType {
  manual,
  autoOnSave,
  scheduled,
}

enum SyncNetworkCondition {
  wifiOnly,
  any,
  chargingOnly,
}

enum SyncScope {
  all,
  selectedFolders,
  selectedExtensions,
}

enum ConflictResolution {
  keepLocal,
  keepRemote,
  keepBoth,
  manualMerge,
}

enum SyncStatus {
  idle,
  checking,
  syncing,
  success,
  failed,
}

enum SyncQueueItemStatus {
  waiting,
  syncing,
  success,
  failed,
}

enum SyncAction {
  upload,
  download,
  delete,
}

class SyncQueueItem {
  final String id;
  final String filePath;
  final SyncAction action;
  SyncQueueItemStatus status;
  final int? totalSize;
  int? completedSize;
  String? errorMessage;
  final Uint8List? fileData;

  SyncQueueItem({
    required this.id,
    required this.filePath,
    required this.action,
    this.status = SyncQueueItemStatus.waiting,
    this.totalSize,
    this.completedSize,
    this.errorMessage,
    this.fileData,
  });

  double? get progress {
    if (totalSize == null || totalSize == 0) return null;
    if (completedSize == null) return 0.0;
    return completedSize! / totalSize!;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'filePath': filePath,
      'action': action.index,
      'status': status.index,
      'totalSize': totalSize,
      'completedSize': completedSize,
      'errorMessage': errorMessage,
      'fileData': fileData,
    };
  }

  factory SyncQueueItem.fromJson(Map<String, dynamic> json) {
    return SyncQueueItem(
      id: json['id'] as String,
      filePath: json['filePath'] as String,
      action: SyncAction.values[json['action'] as int],
      status: SyncQueueItemStatus.values[json['status'] as int],
      totalSize: json['totalSize'] as int?,
      completedSize: json['completedSize'] as int?,
      errorMessage: json['errorMessage'] as String?,
      fileData: json['fileData'] as Uint8List?,
    );
  }
}

class WebDAVConfig {
  final String id;
  final String name;
  final String serverUrl;
  final String username;
  final String remotePath;
  final bool isEnabled;
  final DateTime? lastSyncTime;

  WebDAVConfig({
    required this.id,
    required this.name,
    required this.serverUrl,
    required this.username,
    required this.remotePath,
    this.isEnabled = true,
    this.lastSyncTime,
  });

  WebDAVConfig copyWith({
    String? id,
    String? name,
    String? serverUrl,
    String? username,
    String? remotePath,
    bool? isEnabled,
    DateTime? lastSyncTime,
  }) {
    return WebDAVConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      serverUrl: serverUrl ?? this.serverUrl,
      username: username ?? this.username,
      remotePath: remotePath ?? this.remotePath,
      isEnabled: isEnabled ?? this.isEnabled,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'serverUrl': serverUrl,
      'username': username,
      'remotePath': remotePath,
      'isEnabled': isEnabled,
      'lastSyncTime': lastSyncTime?.toIso8601String(),
    };
  }

  factory WebDAVConfig.fromJson(Map<String, dynamic> json) {
    return WebDAVConfig(
      id: json['id'] as String,
      name: json['name'] as String,
      serverUrl: json['serverUrl'] as String,
      username: json['username'] as String,
      remotePath: json['remotePath'] as String,
      isEnabled: json['isEnabled'] as bool? ?? true,
      lastSyncTime: json['lastSyncTime'] != null
          ? DateTime.parse(json['lastSyncTime'] as String)
          : null,
    );
  }
}

class SyncConfig {
  final SyncScope syncScope;
  final List<String> syncFolderIds;
  final List<String> syncExtensions;
  final SyncTriggerType triggerType;
  final Duration? syncInterval;
  final SyncNetworkCondition networkCondition;
  final List<String> excludedPaths;
  final ConflictResolution defaultConflictResolution;

  SyncConfig({
    this.syncScope = SyncScope.all,
    this.syncFolderIds = const [],
    this.syncExtensions = const ['.md', '.markdown', '.mdown', '.mkd', '.mdx', '.txt'],
    this.triggerType = SyncTriggerType.manual,
    this.syncInterval,
    this.networkCondition = SyncNetworkCondition.wifiOnly,
    this.excludedPaths = const [],
    this.defaultConflictResolution = ConflictResolution.keepLocal,
  });

  SyncConfig copyWith({
    SyncScope? syncScope,
    List<String>? syncFolderIds,
    List<String>? syncExtensions,
    SyncTriggerType? triggerType,
    Duration? syncInterval,
    SyncNetworkCondition? networkCondition,
    List<String>? excludedPaths,
    ConflictResolution? defaultConflictResolution,
  }) {
    return SyncConfig(
      syncScope: syncScope ?? this.syncScope,
      syncFolderIds: syncFolderIds ?? this.syncFolderIds,
      syncExtensions: syncExtensions ?? this.syncExtensions,
      triggerType: triggerType ?? this.triggerType,
      syncInterval: syncInterval ?? this.syncInterval,
      networkCondition: networkCondition ?? this.networkCondition,
      excludedPaths: excludedPaths ?? this.excludedPaths,
      defaultConflictResolution: defaultConflictResolution ?? this.defaultConflictResolution,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'syncScope': syncScope.index,
      'syncFolderIds': syncFolderIds,
      'syncExtensions': syncExtensions,
      'triggerType': triggerType.index,
      'syncInterval': syncInterval?.inMinutes,
      'networkCondition': networkCondition.index,
      'excludedPaths': excludedPaths,
      'defaultConflictResolution': defaultConflictResolution.index,
    };
  }

  factory SyncConfig.fromJson(Map<String, dynamic> json) {
    return SyncConfig(
      syncScope: SyncScope.values[json['syncScope'] as int? ?? 0],
      syncFolderIds: (json['syncFolderIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      syncExtensions: (json['syncExtensions'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const ['.md', '.markdown', '.mdown', '.mkd', '.mdx', '.txt'],
      triggerType: SyncTriggerType.values[json['triggerType'] as int? ?? 0],
      syncInterval: json['syncInterval'] != null
          ? Duration(minutes: json['syncInterval'] as int)
          : null,
      networkCondition:
          SyncNetworkCondition.values[json['networkCondition'] as int? ?? 0],
      excludedPaths: (json['excludedPaths'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      defaultConflictResolution:
          ConflictResolution.values[json['defaultConflictResolution'] as int? ?? 0],
    );
  }
}

class SyncFileInfo {
  final String filePath;
  final String? etag;
  final DateTime lastModified;
  final int size;
  final bool isDirectory;

  SyncFileInfo({
    required this.filePath,
    this.etag,
    required this.lastModified,
    required this.size,
    this.isDirectory = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'filePath': filePath,
      'etag': etag,
      'lastModified': lastModified.toIso8601String(),
      'size': size,
      'isDirectory': isDirectory,
    };
  }

  factory SyncFileInfo.fromJson(Map<String, dynamic> json) {
    return SyncFileInfo(
      filePath: json['filePath'] as String,
      etag: json['etag'] as String?,
      lastModified: DateTime.parse(json['lastModified'] as String),
      size: json['size'] as int,
      isDirectory: json['isDirectory'] as bool? ?? false,
    );
  }
}

class SyncConflict {
  final String filePath;
  final SyncFileInfo localInfo;
  final SyncFileInfo remoteInfo;
  ConflictResolution? resolution;

  SyncConflict({
    required this.filePath,
    required this.localInfo,
    required this.remoteInfo,
    this.resolution,
  });

  Map<String, dynamic> toJson() {
    return {
      'filePath': filePath,
      'localInfo': localInfo.toJson(),
      'remoteInfo': remoteInfo.toJson(),
      'resolution': resolution?.index,
    };
  }

  factory SyncConflict.fromJson(Map<String, dynamic> json) {
    return SyncConflict(
      filePath: json['filePath'] as String,
      localInfo: SyncFileInfo.fromJson(json['localInfo'] as Map<String, dynamic>),
      remoteInfo: SyncFileInfo.fromJson(json['remoteInfo'] as Map<String, dynamic>),
      resolution: json['resolution'] != null
          ? ConflictResolution.values[json['resolution'] as int]
          : null,
    );
  }
}

class SyncLogEntry {
  final DateTime timestamp;
  final String filePath;
  final String action;
  final SyncStatus status;
  final String? message;

  SyncLogEntry({
    required this.timestamp,
    required this.filePath,
    required this.action,
    required this.status,
    this.message,
  });

  Map<String, dynamic> toJson() {
    return {
      'timestamp': timestamp.toIso8601String(),
      'filePath': filePath,
      'action': action,
      'status': status.index,
      'message': message,
    };
  }

  factory SyncLogEntry.fromJson(Map<String, dynamic> json) {
    return SyncLogEntry(
      timestamp: DateTime.parse(json['timestamp'] as String),
      filePath: json['filePath'] as String,
      action: json['action'] as String,
      status: SyncStatus.values[json['status'] as int],
      message: json['message'] as String?,
    );
  }
}
