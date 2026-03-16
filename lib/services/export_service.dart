import 'dart:convert';
import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;

class ExportService {
  static const String exportFolder = 'export';

  static Future<String> getExportDirectory() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final exportDir = Directory(path.join(appDocDir.path, exportFolder));
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }
    return exportDir.path;
  }

  static Future<File> exportToPdf({
    required String content,
    required String filename,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
  }) async {
    final pdf = pw.Document();

    final markdownLines = content.split('\n');
    final widgets = <pw.Widget>[];

    for (final line in markdownLines) {
      if (line.startsWith('# ')) {
        widgets.add(
          pw.Text(
            line.substring(2),
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
          ),
        );
        widgets.add(pw.SizedBox(height: 8));
      } else if (line.startsWith('## ')) {
        widgets.add(
          pw.Text(
            line.substring(3),
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
        );
        widgets.add(pw.SizedBox(height: 8));
      } else if (line.startsWith('### ')) {
        widgets.add(
          pw.Text(
            line.substring(4),
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
        );
        widgets.add(pw.SizedBox(height: 8));
      } else if (line.startsWith('> ')) {
        widgets.add(
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              border: pw.Border(left: pw.BorderSide(color: PdfColors.grey, width: 4)),
            ),
            child: pw.Text(line.substring(2)),
          ),
        );
        widgets.add(pw.SizedBox(height: 8));
      } else if (line.startsWith('- ') || line.startsWith('* ')) {
        widgets.add(
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('• '),
              pw.Expanded(child: pw.Text(line.substring(2))),
            ],
          ),
        );
      } else if (line.trim().isEmpty) {
        widgets.add(pw.SizedBox(height: 8));
      } else {
        widgets.add(pw.Text(line));
      }
    }

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: widgets,
        ),
      ),
    );

    final exportDir = await getExportDirectory();
    final filePath = path.join(exportDir, '$filename.pdf');
    final file = File(filePath);
    await file.writeAsBytes(await pdf.save());

    return file;
  }

  static Future<File> exportToHtml({
    required String content,
    required String filename,
    bool embedImages = true,
  }) async {
    final htmlContent = md.markdownToHtml(
      content,
      extensionSet: md.ExtensionSet.gitHubWeb,
    );

    final htmlTemplate = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <title>$filename</title>
  <style>
    body {
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
      max-width: 800px;
      margin: 0 auto;
      padding: 20px;
      line-height: 1.6;
    }
    h1, h2, h3 { margin-top: 1.5em; }
    pre { background: #f5f5f5; padding: 10px; border-radius: 4px; overflow-x: auto; }
    code { background: #f5f5f5; padding: 2px 4px; border-radius: 3px; }
    blockquote { border-left: 4px solid #ddd; padding-left: 15px; color: #666; }
    img { max-width: 100%; height: auto; }
  </style>
</head>
<body>
$htmlContent
</body>
</html>
''';

    final exportDir = await getExportDirectory();
    final filePath = path.join(exportDir, '$filename.html');
    final file = File(filePath);
    await file.writeAsString(htmlTemplate, encoding: utf8);

    return file;
  }

  static Future<File> exportToTxt({
    required String content,
    required String filename,
  }) async {
    final exportDir = await getExportDirectory();
    final filePath = path.join(exportDir, '$filename.txt');
    final file = File(filePath);
    await file.writeAsString(content, encoding: utf8);

    return file;
  }

  static Future<List<File>> exportMultipleFiles({
    required List<Map<String, String>> files,
    required String format,
    bool merge = false,
  }) async {
    final exportedFiles = <File>[];

    if (merge && (format == 'pdf' || format == 'html')) {
      final mergedContent = files.map((f) => f['content']!).join('\n\n---\n\n');
      final filename = 'merged_${DateTime.now().millisecondsSinceEpoch}';
      
      File? exportedFile;
      if (format == 'pdf') {
        exportedFile = await exportToPdf(content: mergedContent, filename: filename);
      } else if (format == 'html') {
        exportedFile = await exportToHtml(content: mergedContent, filename: filename);
      }
      
      if (exportedFile != null) {
        exportedFiles.add(exportedFile);
      }
    } else {
      for (int i = 0; i < files.length; i++) {
        final file = files[i];
        final content = file['content']!;
        final filename = file['filename'] ?? 'file_$i';
        
        File? exportedFile;
        switch (format) {
          case 'pdf':
            exportedFile = await exportToPdf(content: content, filename: filename);
            break;
          case 'html':
            exportedFile = await exportToHtml(content: content, filename: filename);
            break;
          case 'txt':
            exportedFile = await exportToTxt(content: content, filename: filename);
            break;
        }
        
        if (exportedFile != null) {
          exportedFiles.add(exportedFile);
        }
      }
    }

    return exportedFiles;
  }

  static Future<List<File>> listExports() async {
    final exportDirPath = await getExportDirectory();
    final exportDir = Directory(exportDirPath);
    
    if (!await exportDir.exists()) return [];
    
    final files = await exportDir.list().toList();
    final exportFiles = files.whereType<File>().toList();
    
    exportFiles.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    
    return exportFiles;
  }
}
