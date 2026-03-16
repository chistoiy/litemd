import 'dart:convert';
import 'package:http/http.dart' as http;
import 'dart:typed_data';

class WebDAVService {
  final String serverUrl;
  final String username;
  final String password;
  final http.Client _client;

  WebDAVService({
    required this.serverUrl,
    required this.username,
    required this.password,
  }) : _client = http.Client();

  String get _basicAuth {
    final credentials = '$username:$password';
    return 'Basic ${base64Encode(utf8.encode(credentials))}';
  }

  Map<String, String> get _headers {
    return {
      'Authorization': _basicAuth,
      'Content-Type': 'application/xml',
    };
  }

  String _normalizeUrl(String path) {
    final url = serverUrl.endsWith('/') ? serverUrl : '$serverUrl/';
    final cleanPath = path.startsWith('/') ? path.substring(1) : path;
    return '$url$cleanPath';
  }

  Future<bool> testConnection() async {
    try {
      final response = await _client.send(
        http.Request('PROPFIND', Uri.parse(_normalizeUrl('')))
          ..headers.addAll(_headers)
          ..headers['Depth'] = '0',
      );
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      return false;
    }
  }

  Future<bool> createDirectory(String path) async {
    try {
      final response = await _client.send(
        http.Request('MKCOL', Uri.parse(_normalizeUrl(path)))
          ..headers.addAll(_headers),
      );
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      return false;
    }
  }

  Future<bool> ensureDirectoryExists(String path) async {
    final exists = await _directoryExists(path);
    if (exists) return true;

    final parts = path.split('/').where((p) => p.isNotEmpty).toList();
    String currentPath = '';

    for (final part in parts) {
      currentPath = '$currentPath/$part';
      final exists = await _directoryExists(currentPath);
      if (!exists) {
        final success = await createDirectory(currentPath);
        if (!success) return false;
      }
    }

    return true;
  }

  Future<bool> _directoryExists(String path) async {
    try {
      final response = await _client.send(
        http.Request('PROPFIND', Uri.parse(_normalizeUrl(path)))
          ..headers.addAll(_headers)
          ..headers['Depth'] = '0',
      );
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      return false;
    }
  }

  Future<List<WebDAVFileInfo>> listFiles(String path) async {
    try {
      final response = await _client.send(
        http.Request('PROPFIND', Uri.parse(_normalizeUrl(path)))
          ..headers.addAll(_headers)
          ..headers['Depth'] = '1',
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return [];
      }

      final body = await response.stream.bytesToString();
      return _parsePropfindResponse(body);
    } catch (e) {
      return [];
    }
  }

  List<WebDAVFileInfo> _parsePropfindResponse(String xml) {
    final files = <WebDAVFileInfo>[];
    final hrefRegex = RegExp(r'<d:href>(.*?)</d:href>');
    final displayNameRegex = RegExp(r'<d:displayname>(.*?)</d:displayname>');
    final isCollectionRegex = RegExp(r'<d:collection/>');
    final getContentLengthRegex = RegExp(r'<d:getcontentlength>(\d+)</d:getcontentlength>');
    final getLastModifiedRegex = RegExp(r'<d:getlastmodified>(.*?)</d:getlastmodified>');
    final getETagRegex = RegExp(r'<d:getetag>(.*?)</d:getetag>');

    final responses = xml.split('<d:response>').skip(1);

    for (final response in responses) {
      final hrefMatch = hrefRegex.firstMatch(response);
      final displayNameMatch = displayNameRegex.firstMatch(response);
      final isCollection = isCollectionRegex.hasMatch(response);
      final contentLengthMatch = getContentLengthRegex.firstMatch(response);
      final lastModifiedMatch = getLastModifiedRegex.firstMatch(response);
      final etagMatch = getETagRegex.firstMatch(response);

      if (hrefMatch != null) {
        String name = displayNameMatch?.group(1) ?? '';
        if (name.isEmpty) {
          final href = hrefMatch.group(1)!;
          name = href.split('/').lastWhere((p) => p.isNotEmpty, orElse: () => '');
        }

        if (name.isNotEmpty) {
          files.add(WebDAVFileInfo(
            name: name,
            path: hrefMatch.group(1)!,
            isDirectory: isCollection,
            size: contentLengthMatch != null ? int.tryParse(contentLengthMatch.group(1)!) : null,
            lastModified: lastModifiedMatch != null ? DateTime.tryParse(lastModifiedMatch.group(1)!) : null,
            etag: etagMatch?.group(1),
          ));
        }
      }
    }

    return files;
  }

  Future<bool> uploadFile(String remotePath, Uint8List data) async {
    try {
      final response = await _client.put(
        Uri.parse(_normalizeUrl(remotePath)),
        headers: {
          'Authorization': _basicAuth,
          'Content-Type': 'application/octet-stream',
        },
        body: data,
      );
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      return false;
    }
  }

  Future<Uint8List?> downloadFile(String remotePath) async {
    try {
      final response = await _client.get(
        Uri.parse(_normalizeUrl(remotePath)),
        headers: {
          'Authorization': _basicAuth,
        },
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.bodyBytes;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<bool> deleteFile(String remotePath) async {
    try {
      final response = await _client.delete(
        Uri.parse(_normalizeUrl(remotePath)),
        headers: {
          'Authorization': _basicAuth,
        },
      );
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      return false;
    }
  }

  void dispose() {
    _client.close();
  }
}

class WebDAVFileInfo {
  final String name;
  final String path;
  final bool isDirectory;
  final int? size;
  final DateTime? lastModified;
  final String? etag;

  WebDAVFileInfo({
    required this.name,
    required this.path,
    required this.isDirectory,
    this.size,
    this.lastModified,
    this.etag,
  });
}
