import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionManager {
  final BuildContext context;

  PermissionManager(this.context);

  Future<bool> checkAndRequestPermissions() async {
    Permission permission;
    
    if (await _isAndroid13OrAbove()) {
      permission = Permission.photos;
    } else {
      permission = Permission.storage;
    }

    final status = await permission.status;
    
    if (status.isGranted) {
      return true;
    }

    if (status.isPermanentlyDenied) {
      if (context.mounted) {
        await _showPermissionSettingsDialog();
      }
      return false;
    }

    final result = await _showPermissionDialog();
    if (!result) {
      return false;
    }

    final requestResult = await permission.request();
    return requestResult.isGranted;
  }

  Future<bool> _isAndroid13OrAbove() async {
    return true;
  }

  Future<bool> _showPermissionDialog() async {
    if (!context.mounted) return false;
    
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('需要存储权限'),
        content: const Text(
          '轻写 Markdown 需要存储权限来访问本地文件进行编辑与管理。\n\n授予权限后，您可以：\n• 导入和编辑本地 Markdown 文件\n• 自动保存编辑内容\n• 管理文件和文件夹',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('暂不授权'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('授权'),
          ),
        ],
      ),
    );
    
    return result ?? false;
  }

  Future<void> _showPermissionSettingsDialog() async {
    if (!context.mounted) return;
    
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('权限已永久拒绝'),
        content: const Text(
          '存储权限已被永久拒绝。\n\n请在系统设置中手动开启权限：\n1. 打开系统设置\n2. 找到「轻写 Markdown」\n3. 开启「存储」权限',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('稍后再说'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(context).pop();
              await openAppSettings();
            },
            child: const Text('打开设置'),
          ),
        ],
      ),
    );
  }
}
