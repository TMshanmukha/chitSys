import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../network/connectivity_service.dart';
import 'device_file_helper.dart';
import 'friendly_error.dart';

class PickedPhotoResult {
  final String dataUri;
  final String filePath;
  final Uint8List bytes;
  final String mimeType;

  const PickedPhotoResult({
    required this.dataUri,
    required this.filePath,
    required this.bytes,
    this.mimeType = 'image/jpeg',
  });

  int get sizeBytes => bytes.length;
}

typedef TestImagePickOverride = Future<({String name, Uint8List bytes})?> Function(ImageSource source);

class DeviceActions {
  DeviceActions._();

  @visibleForTesting
  static TestImagePickOverride? testImagePickOverride;

  static pw.Font? _pdfBaseFont;
  static pw.Font? _pdfBoldFont;
  static pw.Font? _pdfTeluguFont;

  static Future<pw.ThemeData?> _loadPdfTheme() async {
    try {
      _pdfBaseFont ??= pw.Font.ttf(
        await rootBundle.load('assets/fonts/PlusJakartaSans-Regular.ttf'),
      );
      _pdfBoldFont ??= pw.Font.ttf(
        await rootBundle.load('assets/fonts/PlusJakartaSans-Bold.ttf'),
      );
      _pdfTeluguFont ??= pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoSansTelugu-Regular.ttf'),
      );
      return pw.ThemeData.withFont(
        base: _pdfBaseFont,
        bold: _pdfBoldFont,
        fontFallback: [_pdfTeluguFont!],
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> copyToClipboard(
    BuildContext context,
    String text, {
    String toastText = 'Copied to clipboard',
  }) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(toastText)));
    }
  }

  /// Export tabular rows as CSV and open Android share/save sheet cleanly.
  static Future<void> exportCsv({
    required BuildContext context,
    required String fileName,
    required List<String> headers,
    required List<List<dynamic>> rows,
  }) async {
    try {
      String escapeCell(dynamic cell) {
        final str = (cell ?? '').toString();
        if (str.contains(',') || str.contains('"') || str.contains('\n')) {
          return '"${str.replaceAll('"', '""')}"';
        }
        return str;
      }

      final csvBuffer = StringBuffer();
      // UTF-8 BOM ensures Excel / mobile sheets open ₹ cleanly without mojibake
      csvBuffer.write('\uFEFF');
      csvBuffer.writeln(headers.map(escapeCell).join(','));
      for (final row in rows) {
        csvBuffer.writeln(row.map(escapeCell).join(','));
      }

      final safeName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_');
      final cleanName = safeName.endsWith('.csv') ? safeName : '$safeName.csv';
      final csvBytes = Uint8List.fromList(utf8.encode(csvBuffer.toString()));
      await shareCsvFile(csvBytes, cleanName);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not export CSV file. Please try again.')),
        );
      }
    }
  }

  static Future<Uint8List> buildPdfBytes({
    required String title,
    String? subtitle,
    required List<MapEntry<String, String>> summaryRows,
    List<String>? tableHeaders,
    List<List<String>>? tableRows,
    String? footerNote,
  }) async {
    final theme = await _loadPdfTheme();
    final doc = pw.Document(theme: theme);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          if (subtitle != null && subtitle.isNotEmpty) ...[
            pw.SizedBox(height: 4),
            pw.Text(subtitle, style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
          ],
          pw.Divider(height: 18),
          ...summaryRows.map(
            (e) => pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    flex: 2,
                    child: pw.Text(e.key, style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
                  ),
                  pw.SizedBox(width: 8),
                  pw.Expanded(
                    flex: 3,
                    child: pw.Text(
                      e.value,
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (tableHeaders != null && tableRows != null && tableRows.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.TableHelper.fromTextArray(
              headers: tableHeaders,
              data: tableRows,
              headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF1E293B)),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.all(5),
            ),
          ],
          if (footerNote != null && footerNote.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text(footerNote, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
          ],
        ],
      ),
    );
    return doc.save();
  }

  /// Print or Save PDF with embedded ₹ & Telugu fonts, plus safe fallback error handling.
  static Future<void> printKeyValueDocument({
    BuildContext? context,
    required String title,
    String? subtitle,
    required List<MapEntry<String, String>> summaryRows,
    List<String>? tableHeaders,
    List<List<String>>? tableRows,
    String? footerNote,
  }) async {
    try {
      final bytes = await buildPdfBytes(
        title: title,
        subtitle: subtitle,
        summaryRows: summaryRows,
        tableHeaders: tableHeaders,
        tableRows: tableRows,
        footerNote: footerNote,
      );
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: title);
    } catch (_) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open PDF printer. Try saving or sharing instead.')),
        );
      }
    }
  }

  /// Saves PDF safely inside app documents dir and opens with FileProvider (`open_filex`),
  /// reporting a clear message if no PDF viewer app is installed.
  static Future<void> saveAndOpenPdf({
    required BuildContext context,
    required String fileName,
    required String title,
    String? subtitle,
    required List<MapEntry<String, String>> summaryRows,
    List<String>? tableHeaders,
    List<List<String>>? tableRows,
    String? footerNote,
  }) async {
    try {
      final bytes = await buildPdfBytes(
        title: title,
        subtitle: subtitle,
        summaryRows: summaryRows,
        tableHeaders: tableHeaders,
        tableRows: tableRows,
        footerNote: footerNote,
      );
      final safeName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_');
      final cleanName = safeName.endsWith('.pdf') ? safeName : '$safeName.pdf';
      if (!context.mounted) return;
      await saveAndOpenNativePdf(context, bytes, cleanName);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save PDF document. Please try again.')),
        );
      }
    }
  }

  static bool _isSupportedImageName(String name) {
    final lower = name.toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.heic') ||
        lower.endsWith('.heif');
  }

  /// Camera / Gallery picker using Android System Photo Picker on Android 13+ (no broad
  /// storage permission needed) + automatic resize/JPEG compression <= 350 KB so uploads
  /// succeed reliably on phone & laptop against both multipart and 1 MB JSON backends.
  static Future<PickedPhotoResult?> pickAndCompressImage(
    BuildContext context,
    ImageSource source, {
    ValueChanged<String>? onError,
    int maxRawBytes = 10 * 1024 * 1024,
    int maxCompressedBytes = 350 * 1024,
  }) async {
    void reportError(String msg) {
      if (onError != null) onError(msg);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }

    try {
      String pickedName;
      String pickedMime = '';
      Uint8List rawBytes;
      String rawPath = '';

      if (testImagePickOverride != null) {
        final mock = await testImagePickOverride!(source);
        if (mock == null) return null;
        pickedName = mock.name;
        rawBytes = mock.bytes;
        rawPath = mock.name;
      } else {
        final picker = ImagePicker();
        final xFile = await picker.pickImage(
          source: source,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 90,
        );
        if (xFile == null) return null;
        pickedName = xFile.name;
        pickedMime = (xFile.mimeType ?? '').toLowerCase();
        rawPath = xFile.path;
        rawBytes = await xFile.readAsBytes();
      }

      if (rawBytes.isEmpty) {
        reportError('The selected image appears empty. Please choose another photo.');
        return null;
      }
      final validMime = pickedMime.startsWith('image/') &&
          !pickedMime.contains('gif') &&
          !pickedMime.contains('svg');
      if (!_isSupportedImageName(pickedName) && !validMime) {
        reportError('Unsupported file type. Please select a JPG, PNG, or WebP photo.');
        return null;
      }
      if (rawBytes.length > maxRawBytes) {
        reportError('Selected photo is too large (max 10 MB allowed).');
        return null;
      }

      Uint8List compressed = rawBytes;
      if (testImagePickOverride == null) {
        var quality = 78;
        var maxSide = 1024;
        for (int attempt = 0; attempt < 3; attempt++) {
          try {
            final result = await FlutterImageCompress.compressWithList(
              rawBytes,
              minWidth: maxSide,
              minHeight: maxSide,
              quality: quality,
              format: CompressFormat.jpeg,
            );
            if (result.isNotEmpty) {
              compressed = Uint8List.fromList(result);
            }
          } catch (_) {
            // Keep original bytes if platform compressor fails on small web images
          }
          if (compressed.length <= maxCompressedBytes) break;
          quality = attempt == 0 ? 60 : 45;
          maxSide = 768;
        }
      }

      if (compressed.length > maxCompressedBytes * 2) {
        reportError('Could not compress image under upload limit. Try taking a closer photo.');
        return null;
      }

      String compressedPath = rawPath;
      if (testImagePickOverride == null) {
        try {
          final saved = await writeTempPhotoFile(compressed);
          if (saved.isNotEmpty) compressedPath = saved;
        } catch (_) {}
      }

      final b64 = base64Encode(compressed);
      return PickedPhotoResult(
        dataUri: 'data:image/jpeg;base64,$b64',
        filePath: compressedPath,
        bytes: compressed,
        mimeType: 'image/jpeg',
      );
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('camera') || code.contains('denied')) {
        reportError('Camera permission was denied. Enable Camera access in Android App Settings.');
      } else if (code.contains('photo') || code.contains('access')) {
        reportError('Photo library access was denied. Enable permission in Android Settings.');
      } else {
        reportError('Could not pick photo (${e.message ?? e.code}). Please try again.');
      }
      return null;
    } catch (e) {
      reportError('Unable to select photo. Please try a different JPG/PNG image.');
      return null;
    }
  }

  /// Backward-compatible wrapper returning compressed data URI string directly.
  static Future<String?> pickImageBase64(
    BuildContext context,
    ImageSource source, {
    ValueChanged<String>? onError,
  }) async {
    final res = await pickAndCompressImage(context, source, onError: onError);
    return res?.dataUri;
  }

  /// Multipart/form-data upload helper with progress callback (for approved `/upload/photo` endpoint).
  static Future<String?> uploadPhotoMultipart({
    required Dio dio,
    required String endpoint,
    required PickedPhotoResult photo,
    String fieldName = 'photo',
    void Function(double progress)? onProgress,
  }) async {
    if (!ConnectivityService.instance.isOnline) {
      throw DioException(
        requestOptions: RequestOptions(path: endpoint),
        type: DioExceptionType.connectionError,
        message: 'You are offline. Connect to the internet to upload photos.',
      );
    }

    final fileName = 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final formData = FormData.fromMap({
      fieldName: await multipartPhotoFile(
        bytes: photo.bytes,
        filePath: photo.filePath,
        fileName: fileName,
      ),
    });

    try {
      final res = await dio.post<dynamic>(
        endpoint,
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
        onSendProgress: (sent, total) {
          if (total > 0 && onProgress != null) {
            onProgress((sent / total).clamp(0.0, 1.0));
          }
        },
      );
      if (res.data is Map) {
        final d = res.data as Map;
        final url = d['url'] ?? d['photo_url'] ?? (d['data'] is Map ? d['data']['url'] : null);
        return url?.toString();
      }
      return null;
    } on DioException catch (e) {
      throw Exception(FriendlyError.getMessage(e, 'Photo upload failed.'));
    }
  }
}
