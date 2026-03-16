import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../providers/webdav_provider.dart';
import '../models/webdav_config.dart';

class WebDAVSettingsScreen extends StatefulWidget {
  const WebDAVSettingsScreen({super.key});

  @override
  State<WebDAVSettingsScreen> createState() => _WebDAVSettingsScreenState();
}

class _WebDAVSettingsScreenState extends State<WebDAVSettingsScreen> {
  static const Uuid _uuid = Uuid();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WebDAV同步设置'),
      ),
      body: Consumer<WebDAVProvider>(
        builder: (context, webdavProvider, child) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildWebDAVConfigsSection(webdavProvider),
              const SizedBox(height: 24),
              _buildSyncConfigSection(webdavProvider),
              const SizedBox(height: 24),
              _buildSyncStatusSection(webdavProvider),
              _buildSyncQueueSection(webdavProvider),
              const SizedBox(height: 24),
              _buildSyncLogsSection(webdavProvider),
            ],
          );
        },
      ),
    );
  }

  Widget _buildWebDAVConfigsSection(WebDAVProvider provider) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'WebDAV服务配置',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () => _showAddConfigDialog(provider),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (provider.webdavConfigs.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('暂无WebDAV配置'),
                ),
              )
            else
              ...provider.webdavConfigs.map((config) {
                return _buildConfigItem(config, provider);
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildConfigItem(WebDAVConfig config, WebDAVProvider provider) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(config.name),
        subtitle: Text('${config.serverUrl}\n${config.username}'),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: config.isEnabled,
              onChanged: (value) {
                provider.updateWebDAVConfig(
                  config.copyWith(isEnabled: value),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () => _showEditConfigDialog(config, provider),
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => _confirmDeleteConfig(config.id, provider),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncConfigSection(WebDAVProvider provider) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '同步设置',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              title: const Text('同步范围'),
              subtitle: Text(_getSyncScopeText(provider.syncConfig.syncScope)),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => _showSyncScopeDialog(provider),
            ),
            if (provider.syncConfig.syncScope == SyncScope.selectedFolders)
              ListTile(
                title: const Text('选择同步文件夹'),
                subtitle: Text('已选择 ${provider.syncConfig.syncFolderIds.length} 个文件夹'),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () => _showSelectFoldersDialog(provider),
              ),
            if (provider.syncConfig.syncScope == SyncScope.selectedExtensions)
              ListTile(
                title: const Text('选择同步格式'),
                subtitle: Text('已选择 ${provider.syncConfig.syncExtensions.length} 种格式'),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () => _showSelectExtensionsDialog(provider),
              ),
            ListTile(
              title: const Text('同步触发方式'),
              subtitle: Text(_getTriggerTypeText(provider.syncConfig.triggerType)),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => _showTriggerTypeDialog(provider),
            ),
            if (provider.syncConfig.triggerType == SyncTriggerType.scheduled)
              ListTile(
                title: const Text('同步间隔'),
                subtitle: Text('${provider.syncConfig.syncInterval?.inMinutes ?? 15} 分钟'),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () => _showSyncIntervalDialog(provider),
              ),
            ListTile(
              title: const Text('网络条件'),
              subtitle: Text(_getNetworkConditionText(provider.syncConfig.networkCondition)),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => _showNetworkConditionDialog(provider),
            ),
            ListTile(
              title: const Text('同步黑名单'),
              subtitle: Text('已排除 ${provider.syncConfig.excludedPaths.length} 个项目'),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => _showBlacklistDialog(provider),
            ),
            ListTile(
              title: const Text('默认冲突解决方式'),
              subtitle: Text(_getConflictResolutionText(provider.syncConfig.defaultConflictResolution)),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => _showDefaultConflictResolutionDialog(provider),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncStatusSection(WebDAVProvider provider) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '同步状态',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(
                  _getStatusIcon(provider.syncStatus),
                  color: _getStatusColor(provider.syncStatus),
                  size: 32,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _getStatusText(provider.syncStatus),
                        style: const TextStyle(fontSize: 16),
                      ),
                      if (provider.syncStatus == SyncStatus.syncing ||
                          provider.syncStatus == SyncStatus.checking)
                        Column(
                          children: [
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: provider.syncProgress,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${(provider.syncProgress * 100).toStringAsFixed(0)}%',
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: provider.syncStatus == SyncStatus.syncing
                        ? null
                        : () => provider.startSync(),
                    icon: const Icon(Icons.sync),
                    label: const Text('开始同步'),
                  ),
                ),
                const SizedBox(width: 8),
                if (provider.syncStatus == SyncStatus.syncing)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => provider.cancelSync(),
                      icon: const Icon(Icons.stop),
                      label: const Text('取消'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            if (provider.conflicts.isNotEmpty) ...[
              const SizedBox(height: 16),
              Card(
                color: Colors.orange.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '发现 ${provider.conflicts.length} 个同步冲突',
                        style: const TextStyle(
                          color: Colors.orange,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...provider.conflicts.map((conflict) {
                        return ListTile(
                          title: Text(conflict.filePath),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(
                                onPressed: () => _showConflictResolutionDialog(conflict, provider),
                                child: const Text('处理'),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () => provider.resolveAllConflicts(),
                        child: const Text('全部解决'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSyncLogsSection(WebDAVProvider provider) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '同步日志',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (provider.syncLogs.isNotEmpty)
                  TextButton(
                    onPressed: () => provider.clearLogs(),
                    child: const Text('清空'),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (provider.syncLogs.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('暂无同步日志'),
                ),
              )
            else
              SizedBox(
                height: 200,
                child: ListView.builder(
                  itemCount: provider.syncLogs.length,
                  itemBuilder: (context, index) {
                    final log = provider.syncLogs[index];
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        _getStatusIcon(log.status),
                        color: _getStatusColor(log.status),
                        size: 16,
                      ),
                      title: Text(log.action),
                      subtitle: Text(log.filePath),
                      trailing: Text(
                        '${log.timestamp.hour.toString().padLeft(2, '0')}:${log.timestamp.minute.toString().padLeft(2, '0')}',
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showAddConfigDialog(WebDAVProvider provider) {
    _showConfigDialog(provider, null);
  }

  void _showEditConfigDialog(WebDAVConfig config, WebDAVProvider provider) {
    _showConfigDialog(provider, config);
  }

  void _showConfigDialog(WebDAVProvider provider, WebDAVConfig? existingConfig) {
    final nameController = TextEditingController(text: existingConfig?.name);
    final serverUrlController = TextEditingController(text: existingConfig?.serverUrl);
    final usernameController = TextEditingController(text: existingConfig?.username);
    final passwordController = TextEditingController();
    final remotePathController = TextEditingController(text: existingConfig?.remotePath ?? '/');
    bool isTesting = false;
    bool testSuccess = false;
    bool showHttpWarning = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void checkHttpWarning() {
            final url = serverUrlController.text.toLowerCase().trim();
            setDialogState(() {
              showHttpWarning = url.startsWith('http://');
            });
          }

          return AlertDialog(
            title: Text(existingConfig == null ? '添加WebDAV配置' : '编辑WebDAV配置'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: '配置名称',
                      hintText: '如：工作同步',
                    ),
                  ),
                  TextField(
                    controller: serverUrlController,
                    decoration: const InputDecoration(
                      labelText: '服务地址',
                      hintText: 'https://example.com/webdav',
                    ),
                    onChanged: (_) => checkHttpWarning(),
                  ),
                  if (showHttpWarning)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning, color: Colors.orange, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '协议不安全，可能存在数据泄露风险，建议使用HTTPS协议',
                              style: TextStyle(color: Colors.orange.shade800, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  TextField(
                    controller: usernameController,
                    decoration: const InputDecoration(
                      labelText: '用户名',
                    ),
                  ),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: existingConfig == null ? '密码' : '密码（留空则不修改）',
                    ),
                  ),
                  TextField(
                    controller: remotePathController,
                    decoration: const InputDecoration(
                      labelText: '远程目录',
                      hintText: '/',
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (isTesting)
                    const CircularProgressIndicator()
                  else if (testSuccess)
                    const Text(
                      '连接成功',
                      style: TextStyle(color: Colors.green),
                    )
                  else
                    ElevatedButton(
                      onPressed: () async {
                        setDialogState(() => isTesting = true);
                        final testConfig = WebDAVConfig(
                          id: existingConfig?.id ?? _uuid.v4(),
                          name: nameController.text,
                          serverUrl: serverUrlController.text,
                          username: usernameController.text,
                          remotePath: remotePathController.text,
                        );
                        final success = await provider.testConnection(
                          testConfig,
                          passwordController.text,
                        );
                        setDialogState(() {
                          isTesting = false;
                          testSuccess = success;
                        });
                      },
                      child: const Text('测试连接'),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (nameController.text.isEmpty ||
                      serverUrlController.text.isEmpty ||
                      usernameController.text.isEmpty ||
                      (existingConfig == null && passwordController.text.isEmpty)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('请填写完整信息')),
                    );
                    return;
                  }

                  if (existingConfig == null) {
                    final config = WebDAVConfig(
                      id: _uuid.v4(),
                      name: nameController.text,
                      serverUrl: serverUrlController.text,
                      username: usernameController.text,
                      remotePath: remotePathController.text,
                    );
                    provider.addWebDAVConfig(config, passwordController.text);
                  } else {
                    final config = existingConfig.copyWith(
                      name: nameController.text,
                      serverUrl: serverUrlController.text,
                      username: usernameController.text,
                      remotePath: remotePathController.text,
                    );
                    provider.updateWebDAVConfig(
                      config,
                      password: passwordController.text.isNotEmpty
                          ? passwordController.text
                          : null,
                    );
                  }
                  Navigator.pop(context);
                },
                child: Text(existingConfig == null ? '添加' : '保存'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmDeleteConfig(String configId, WebDAVProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: const Text('确定要删除这个WebDAV配置吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              provider.deleteWebDAVConfig(configId);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  void _showTriggerTypeDialog(WebDAVProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('同步触发方式'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: SyncTriggerType.values.map((type) {
            return RadioListTile<SyncTriggerType>(
              title: Text(_getTriggerTypeText(type)),
              value: type,
              groupValue: provider.syncConfig.triggerType,
              onChanged: (value) {
                if (value != null) {
                  provider.updateSyncConfig(
                    provider.syncConfig.copyWith(triggerType: value),
                  );
                  Navigator.pop(context);
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showSyncIntervalDialog(WebDAVProvider provider) {
    final intervals = [15, 30, 60, 120, 240];
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('同步间隔'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: intervals.map((minutes) {
            return RadioListTile<int>(
              title: Text('$minutes 分钟'),
              value: minutes,
              groupValue: provider.syncConfig.syncInterval?.inMinutes,
              onChanged: (value) {
                if (value != null) {
                  provider.updateSyncConfig(
                    provider.syncConfig.copyWith(
                      syncInterval: Duration(minutes: value),
                    ),
                  );
                  Navigator.pop(context);
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showNetworkConditionDialog(WebDAVProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('网络条件'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: SyncNetworkCondition.values.map((condition) {
            return RadioListTile<SyncNetworkCondition>(
              title: Text(_getNetworkConditionText(condition)),
              value: condition,
              groupValue: provider.syncConfig.networkCondition,
              onChanged: (value) {
                if (value != null) {
                  provider.updateSyncConfig(
                    provider.syncConfig.copyWith(networkCondition: value),
                  );
                  Navigator.pop(context);
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showDefaultConflictResolutionDialog(WebDAVProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('默认冲突解决方式'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: ConflictResolution.values.map((resolution) {
            return RadioListTile<ConflictResolution>(
              title: Text(_getConflictResolutionText(resolution)),
              value: resolution,
              groupValue: provider.syncConfig.defaultConflictResolution,
              onChanged: (value) {
                if (value != null) {
                  provider.updateSyncConfig(
                    provider.syncConfig.copyWith(defaultConflictResolution: value),
                  );
                  Navigator.pop(context);
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showConflictResolutionDialog(SyncConflict conflict, WebDAVProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('解决冲突'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('文件: ${conflict.filePath}'),
            const SizedBox(height: 16),
            const Text('请选择解决方式：'),
            ...ConflictResolution.values.map((resolution) {
              return RadioListTile<ConflictResolution>(
                title: Text(_getConflictResolutionText(resolution)),
                value: resolution,
                groupValue: conflict.resolution,
                onChanged: (value) {
                  if (value != null) {
                    provider.resolveConflict(conflict.filePath, value);
                    Navigator.pop(context);
                  }
                },
              );
            }),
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

  String _getTriggerTypeText(SyncTriggerType type) {
    switch (type) {
      case SyncTriggerType.manual:
        return '手动触发';
      case SyncTriggerType.autoOnSave:
        return '保存后自动同步';
      case SyncTriggerType.scheduled:
        return '定时同步';
    }
  }

  String _getNetworkConditionText(SyncNetworkCondition condition) {
    switch (condition) {
      case SyncNetworkCondition.wifiOnly:
        return '仅WiFi';
      case SyncNetworkCondition.any:
        return '任意网络';
      case SyncNetworkCondition.chargingOnly:
        return '仅充电时';
    }
  }

  String _getConflictResolutionText(ConflictResolution resolution) {
    switch (resolution) {
      case ConflictResolution.keepLocal:
        return '保留本地版本';
      case ConflictResolution.keepRemote:
        return '保留远程版本';
      case ConflictResolution.keepBoth:
        return '保留双版本';
      case ConflictResolution.manualMerge:
        return '手动合并';
    }
  }

  IconData _getStatusIcon(SyncStatus status) {
    switch (status) {
      case SyncStatus.idle:
        return Icons.cloud_done;
      case SyncStatus.checking:
        return Icons.cloud_sync;
      case SyncStatus.syncing:
        return Icons.sync;
      case SyncStatus.success:
        return Icons.check_circle;
      case SyncStatus.failed:
        return Icons.error;
    }
  }

  Color _getStatusColor(SyncStatus status) {
    switch (status) {
      case SyncStatus.idle:
        return Colors.grey;
      case SyncStatus.checking:
        return Colors.blue;
      case SyncStatus.syncing:
        return Colors.blue;
      case SyncStatus.success:
        return Colors.green;
      case SyncStatus.failed:
        return Colors.red;
    }
  }

  String _getStatusText(SyncStatus status) {
    switch (status) {
      case SyncStatus.idle:
        return '空闲';
      case SyncStatus.checking:
        return '检查差异...';
      case SyncStatus.syncing:
        return '同步中...';
      case SyncStatus.success:
        return '同步成功';
      case SyncStatus.failed:
        return '同步失败';
    }
  }

  String _getSyncScopeText(SyncScope scope) {
    switch (scope) {
      case SyncScope.all:
        return '全部文件';
      case SyncScope.selectedFolders:
        return '指定文件夹';
      case SyncScope.selectedExtensions:
        return '指定格式文件';
    }
  }

  void _showSyncScopeDialog(WebDAVProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('同步范围'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: SyncScope.values.map((scope) {
            return RadioListTile<SyncScope>(
              title: Text(_getSyncScopeText(scope)),
              value: scope,
              groupValue: provider.syncConfig.syncScope,
              onChanged: (value) {
                if (value != null) {
                  provider.updateSyncConfig(
                    provider.syncConfig.copyWith(syncScope: value),
                  );
                  Navigator.pop(context);
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showSelectFoldersDialog(WebDAVProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择同步文件夹'),
        content: const Text('文件夹选择功能开发中...'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _showSelectExtensionsDialog(WebDAVProvider provider) {
    final extensions = ['.md', '.markdown', '.mdown', '.mkd', '.mdx', '.txt'];
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('选择同步格式'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: extensions.map((ext) {
                  final isSelected = provider.syncConfig.syncExtensions.contains(ext);
                  return CheckboxListTile(
                    title: Text(ext),
                    value: isSelected,
                    onChanged: (value) {
                      final currentExtensions = List<String>.from(provider.syncConfig.syncExtensions);
                      if (value == true) {
                        if (!currentExtensions.contains(ext)) {
                          currentExtensions.add(ext);
                        }
                      } else {
                        currentExtensions.remove(ext);
                      }
                      provider.updateSyncConfig(
                        provider.syncConfig.copyWith(syncExtensions: currentExtensions),
                      );
                      setDialogState(() {});
                    },
                  );
                }).toList(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('确定'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showBlacklistDialog(WebDAVProvider provider) {
    final excludedPaths = provider.syncConfig.excludedPaths;
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('同步黑名单'),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () {
                    _showAddToBlacklistDialog(provider, setDialogState);
                  },
                ),
              ],
            ),
            content: excludedPaths.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('黑名单为空'),
                  )
                : SizedBox(
                    width: double.maxFinite,
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: excludedPaths.length,
                      itemBuilder: (context, index) {
                        final path = excludedPaths[index];
                        return ListTile(
                          title: Text(path),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () {
                              final newExcludedPaths = List<String>.from(excludedPaths);
                              newExcludedPaths.removeAt(index);
                              provider.updateSyncConfig(
                                provider.syncConfig.copyWith(excludedPaths: newExcludedPaths),
                              );
                              setDialogState(() {});
                            },
                          ),
                        );
                      },
                    ),
                  ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('确定'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAddToBlacklistDialog(WebDAVProvider provider, StateSetter setDialogState) {
    final controller = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('添加到黑名单'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: '文件/文件夹路径',
            hintText: '/path/to/exclude',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              final path = controller.text.trim();
              if (path.isNotEmpty) {
                final newExcludedPaths = List<String>.from(provider.syncConfig.excludedPaths);
                if (!newExcludedPaths.contains(path)) {
                  newExcludedPaths.add(path);
                  provider.updateSyncConfig(
                    provider.syncConfig.copyWith(excludedPaths: newExcludedPaths),
                  );
                }
                Navigator.pop(context);
              }
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncQueueSection(WebDAVProvider provider) {
    if (provider.syncQueue.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      margin: const EdgeInsets.only(top: 24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '同步队列',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: ListView.builder(
                itemCount: provider.syncQueue.length,
                itemBuilder: (context, index) {
                  final item = provider.syncQueue[index];
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      _getSyncActionIcon(item.action),
                      color: _getSyncQueueItemColor(item.status),
                      size: 20,
                    ),
                    title: Text(
                      item.filePath.split('/').last,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getSyncQueueItemStatusText(item.status),
                          style: TextStyle(
                            fontSize: 12,
                            color: _getSyncQueueItemColor(item.status),
                          ),
                        ),
                        if (item.progress != null)
                          LinearProgressIndicator(
                            value: item.progress,
                            minHeight: 4,
                          ),
                      ],
                    ),
                    trailing: item.totalSize != null
                        ? Text(
                            _formatFileSize(item.completedSize ?? 0),
                            style: const TextStyle(fontSize: 12),
                          )
                        : null,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getSyncActionIcon(SyncAction action) {
    switch (action) {
      case SyncAction.upload:
        return Icons.upload;
      case SyncAction.download:
        return Icons.download;
      case SyncAction.delete:
        return Icons.delete_outline;
    }
  }

  Color _getSyncQueueItemColor(SyncQueueItemStatus status) {
    switch (status) {
      case SyncQueueItemStatus.waiting:
        return Colors.grey;
      case SyncQueueItemStatus.syncing:
        return Colors.blue;
      case SyncQueueItemStatus.success:
        return Colors.green;
      case SyncQueueItemStatus.failed:
        return Colors.red;
    }
  }

  String _getSyncQueueItemStatusText(SyncQueueItemStatus status) {
    switch (status) {
      case SyncQueueItemStatus.waiting:
        return '等待中';
      case SyncQueueItemStatus.syncing:
        return '同步中';
      case SyncQueueItemStatus.success:
        return '成功';
      case SyncQueueItemStatus.failed:
        return '失败';
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    } else if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    } else {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
  }
}
