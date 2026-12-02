import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<String> writeTempPhotoFile(Uint8List bytes) async {
  final tempDir = await getTemporaryDirectory();
  final outFile = File('${tempDir.path}/photo_${DateTime.now().millisecondsSinceEpoch}.jpg');
  await outFile.writeAsBytes(bytes, flush: true);
  return outFile.path;
}

Future<void> shareCsvFile(Uint8List csvBytes, String cleanName) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$cleanName');
  await file.writeAsBytes(csvBytes, flush: true);

  await Share.shareXFiles(
    [XFile(file.path, mimeType: 'text/csv')],
    subject: cleanName,
  );
}

Future<void> saveAndOpenNativePdf(
  BuildContext context,
  Uint8List bytes,
  String cleanName,
) async {
  final dir = await getApplicationDocumentsDirectory();
  final file = File('${dir.path}/$cleanName');
  await file.writeAsBytes(bytes, flush: true);

  final result = await OpenFilex.open(file.path, type: 'application/pdf');
  if (result.type == ResultType.noAppToOpen && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('No PDF viewer app found. You can share the PDF instead.'),
        action: SnackBarAction(
          label: 'Share PDF',
          onPressed: () => Share.shareXFiles([XFile(file.path, mimeType: 'application/pdf')]),
        ),
      ),
    );
  } else if (result.type != ResultType.done && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved to app files, could not open automatically: ${result.message}')),
    );
  }
}

Future<MultipartFile> multipartPhotoFile({
  required Uint8List bytes,
  required String filePath,
  required String fileName,
}) async {
  if (filePath.isNotEmpty && File(filePath).existsSync()) {
    return MultipartFile.fromFile(
      filePath,
      filename: fileName,
      contentType: DioMediaType('image', 'jpeg'),
    );
  }
  return MultipartFile.fromBytes(
    bytes,
    filename: fileName,
    contentType: DioMediaType('image', 'jpeg'),
  );
}
