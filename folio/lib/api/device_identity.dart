import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:folio_kreta_api/client/api.dart';

/// Fills [KretaAPI.userAgent] and [KretaAPI.webViewUserAgent] from the real
/// device, so KRÉTA sees the official Android app running on this exact phone
/// rather than one string shared by every install.
///
/// Call once at startup, before any KRÉTA request. On anything but Android, or
/// on error, the plausible defaults stay in place.
Future<void> initKretaUserAgent() async {
  if (!Platform.isAndroid) return;
  try {
    final info = await DeviceInfoPlugin().androidInfo;
    final model = info.model;
    final release = info.version.release;
    final sdkInt = info.version.sdkInt;
    KretaAPI.userAgent =
        '${KretaAPI.appId}/${KretaAPI.appVersion}/$model/$release/$sdkInt';
    KretaAPI.webViewUserAgent = 'Mozilla/5.0 (Linux; Android $release; $model) '
        'AppleWebKit/537.36 (KHTML, like Gecko) '
        'Chrome/128.0.0.0 Mobile Safari/537.36';
  } catch (_) {
    // keep the defaults
  }
}
