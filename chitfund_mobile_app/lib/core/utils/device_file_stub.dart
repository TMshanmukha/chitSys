import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

Future<String> writeTempPhotoFile(Uint8List bytes) async => '';

Future<void> shareCsvFile(Uint8List csvBytes, String cleanName) async {
  await Share.shareXFiles(
    [XFile.fromData(csvBytes, name: cleanName, mimeType: 'text/csv')],
    subject: cleanName,
  );
}

Future<void> saveAndOpenNativePdf(
  BuildContext context,
  Uint8List bytes,
  String cleanName,
) async {
  await Printing.sharePdf(bytes: bytes, filename: cleanName);
}

Future<MultipartFile> multipartPhotoFile({
  required Uint8List bytes,
  required String filePath,
  required String fileName,
}) async {
  return MultipartFile.fromBytes(
    bytes,
    filename: fileName,
    contentType: DioMediaType('image', 'jpeg'),
  );
}
