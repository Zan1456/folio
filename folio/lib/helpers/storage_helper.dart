// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:typed_data';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class StorageHelper {
  static Future<bool> requestStoragePermission() async {
    if (!Platform.isAndroid) return true;

    final sdkInt = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
    final permission =
        sdkInt >= 30 ? Permission.manageExternalStorage : Permission.storage;

    if (await permission.request().isGranted) {
      return true;
    }

    if (await permission.isPermanentlyDenied) {
      openAppSettings();
    }
    return false;
  }

  static Future<bool> write(String path, Uint8List data) async {
    try {
      if (await requestStoragePermission()) {
        await File(path).writeAsBytes(data);
        return true;
      } else {
        return false;
      }
    } catch (error) {
      print("ERROR: StorageHelper.write: $error");
      return false;
    }
  }

  static Future<String> downloadsPath() async {
    String downloads;

    if (Platform.isAndroid) {
      downloads = "/storage/self/primary/Download";
    } else {
      downloads = (await getTemporaryDirectory()).path;
    }

    return downloads;
    // return (await getTemporaryDirectory()).path;
  }
}
