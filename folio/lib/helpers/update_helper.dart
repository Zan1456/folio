import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:folio/api/client.dart';
import 'package:folio/helpers/storage_helper.dart';
import 'package:folio/models/release.dart';
import 'package:open_filex/open_filex.dart';
import 'package:permission_handler/permission_handler.dart';

enum UpdateState { none, preparing, downloading, installing }

typedef UpdateCallback = Function(double progress, UpdateState state);

// ignore: todo
// TODO: cleanup old apk files

extension UpdateHelper on Release {
  /// Picks the release asset that matches this device's CPU architecture.
  ///
  /// Releases ship one APK per ABI (`app-arm64-v8a-release.apk`,
  /// `app-armeabi-v7a-release.apk`, …). [DeviceInfoPlugin.androidInfo] lists the
  /// device's supported ABIs most-preferred first, so the first asset whose name
  /// carries a supported ABI token is the right one to install. Falls back to a
  /// universal APK (one with no ABI token), then to the first asset, so a
  /// single-APK release still works.
  Future<ReleaseDownload?> pickDownload() async {
    if (downloads.isEmpty) return null;
    if (downloads.length == 1) return downloads.first;

    if (Platform.isAndroid) {
      try {
        final abis = (await DeviceInfoPlugin().androidInfo).supportedAbis;
        for (final abi in abis) {
          final token = abi.toLowerCase();
          final match = downloads.where(
              (d) => Uri.parse(d.url).path.toLowerCase().contains(token));
          if (match.isNotEmpty) return match.first;
        }
      } catch (_) {
        // fall through to the fallbacks below
      }
    }

    // No ABI-specific asset matched: prefer a universal build, else first asset.
    const abiTokens = ["arm64-v8a", "armeabi-v7a", "armeabi", "x86_64", "x86"];
    final universal = downloads.where((d) {
      final name = Uri.parse(d.url).path.toLowerCase();
      return !abiTokens.any(name.contains);
    });
    if (universal.isNotEmpty) return universal.first;

    return downloads.first;
  }

  Future<void> install({UpdateCallback? updateCallback}) async {
    updateCallback?.call(-1, UpdateState.preparing);

    final asset = await pickDownload();
    if (asset == null) {
      throw "no downloadable asset in release";
    }

    // Keep the ABI in the cached filename so a device never reuses an APK built
    // for a different architecture.
    final abi = _abiTag(asset.url);
    String downloads = await StorageHelper.downloadsPath();
    File apk = File("$downloads/folio-v$version${abi.isEmpty ? "" : "-$abi"}.apk");

    if (!await apk.exists()) {
      updateCallback?.call(-1, UpdateState.downloading);

      var bytes = await download(updateCallback: updateCallback, asset: asset);
      if (!await StorageHelper.write(apk.path, bytes)) {
        throw "failed to write apk: permission denied";
      }
    }

    updateCallback?.call(-1, UpdateState.installing);

    var installPerms = (await StorageHelper.requestStoragePermission() &&
        await Permission.requestInstallPackages.request().isGranted);
    if (installPerms) {
      var result = await OpenFilex.open(apk.path);

      if (result.type != ResultType.done) {
        // ignore: avoid_print
        print("ERROR: installUpdate.openFile: ${result.message}");
        throw result.message;
      }
    }

    updateCallback?.call(-1, UpdateState.none);
  }

  String _abiTag(String url) {
    const abiTokens = ["arm64-v8a", "armeabi-v7a", "armeabi", "x86_64", "x86"];
    final name = Uri.parse(url).path.toLowerCase();
    for (final t in abiTokens) {
      if (name.contains(t)) return t;
    }
    return "";
  }

  Future<Uint8List> download(
      {UpdateCallback? updateCallback, ReleaseDownload? asset}) async {
    final target = asset ?? await pickDownload();
    if (target == null) {
      throw "no downloadable asset in release";
    }
    var response = await FilcAPI.downloadRelease(target);
    if (response == null) {
      throw "failed to download release";
    }

    List<List<int>> chunks = [];
    int downloaded = 0;

    var completer = Completer<Uint8List>();
    final total = response.contentLength ?? 0;

    response.stream.listen(
      (List<int> chunk) {
        chunks.add(chunk);
        downloaded += chunk.length;
        updateCallback?.call(
            total > 0 ? downloaded / total : -1.0, UpdateState.downloading);
      },
      onDone: () {
        if (completer.isCompleted) return;
        // fájl összeállítása a ténylegesen letöltött bájtok alapján
        final Uint8List bytes = Uint8List(downloaded);
        int offset = 0;
        for (List<int> chunk in chunks) {
          bytes.setRange(offset, offset + chunk.length, chunk);
          offset += chunk.length;
        }

        completer.complete(bytes);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      },
      cancelOnError: true,
    );

    return completer.future;
  }
}
