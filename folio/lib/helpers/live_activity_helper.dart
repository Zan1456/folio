import 'package:folio/api/providers/live_card_provider.dart';
import '../api/providers/liveactivity/platform_channel.dart';


class LiveActivityHelper {
  @pragma('vm:entry-point')
  Future<void> backgroundJob() async {
    // initialize provider
    if (!LiveCardProvider.hasDayEnd) {
      if (LiveCardProvider.LAData.isNotEmpty) {
        await PlatformChannel.updateLiveActivity(LiveCardProvider.LAData);
      }
    } else {
      await PlatformChannel.endLiveActivity();
      LiveCardProvider.serverSync.unregister();
    }
  }
}