// ignore_for_file: use_build_context_synchronously

import 'dart:io';
import 'dart:typed_data';

import 'package:folio/api/providers/user_provider.dart';
import 'package:folio/helpers/storage_helper.dart';
import 'package:folio_kreta_api/client/client.dart';
import 'package:folio_kreta_api/models/attachment.dart';
import 'package:folio_kreta_api/models/homework.dart';
import 'package:flutter/widgets.dart';
import 'package:open_filex/open_filex.dart';
import 'package:provider/provider.dart';

String _sanitizeFileName(String name) {
  // könyvtár-elérési utak eltávolítása a fájlnévből
  final base = name.split(RegExp(r'[/\\]')).last.replaceAll('..', '_').trim();
  return base.isEmpty ? 'attachment' : base;
}

extension AttachmentHelper on Attachment {
  Future<String> download(BuildContext context,
      {bool overwrite = false}) async {
    String downloads = await StorageHelper.downloadsPath();
    final safeName = _sanitizeFileName(name);
    final filePath = "$downloads/$safeName";

    if (!overwrite && await File(filePath).exists()) {
      return filePath;
    }

    Uint8List? data = await Provider.of<KretaClient>(context, listen: false)
        .getAPI(downloadUrl, rawResponse: true);
    if (data == null) return "";
    if (!await StorageHelper.write(filePath, data)) return "";

    return filePath;
  }

  Future<bool> open(BuildContext context) async {
    String downloads = await StorageHelper.downloadsPath();
    final filePath = "$downloads/${_sanitizeFileName(name)}";

    if (!await File(filePath).exists()) {
      final downloaded = await download(context);
      if (downloaded.isEmpty) return false;
    }
    var result = await OpenFilex.open(filePath);
    return result.type == ResultType.done;
  }
}

extension HomeworkAttachmentHelper on HomeworkAttachment {
  Future<String> download(BuildContext context,
      {bool overwrite = false}) async {
    String downloads = await StorageHelper.downloadsPath();
    final safeName = _sanitizeFileName(name);
    final filePath = "$downloads/$safeName";

    if (!overwrite && await File(filePath).exists()) {
      return filePath;
    }

    String url = downloadUrl(
        Provider.of<UserProvider>(context, listen: false).instituteCode ?? "");
    Uint8List? data = await Provider.of<KretaClient>(context, listen: false)
        .getAPI(url, rawResponse: true);
    if (data == null) return "";
    if (!await StorageHelper.write(filePath, data)) return "";

    return filePath;
  }

  Future<bool> open(BuildContext context) async {
    String downloads = await StorageHelper.downloadsPath();
    final filePath = "$downloads/${_sanitizeFileName(name)}";

    if (!await File(filePath).exists()) {
      final downloaded = await download(context);
      if (downloaded.isEmpty) return false;
    }
    var result = await OpenFilex.open(filePath);
    return result.type == ResultType.done;
  }
}
