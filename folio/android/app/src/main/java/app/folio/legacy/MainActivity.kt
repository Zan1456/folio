package app.zan1456.folio

import android.content.Intent
import android.util.Log
import com.google.android.gms.wearable.MessageClient
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.Wearable
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import app.zan1456.folio.live_activity.LiveLessonNotificationManager
import app.zan1456.folio.wear.WearSyncManager
import app.zan1456.folio.widget.WidgetStore

class MainActivity : FlutterFragmentActivity(), MessageClient.OnMessageReceivedListener {

    private val LIVE_ACTIVITY_CHANNEL = "app.zan1456.folio/android_live_activity"
    private val WEAR_CHANNEL = "app.zan1456.folio/wear_sync"
    private val HOME_WIDGET_CHANNEL = "app.zan1456.folio/home_widget"
    private val TAG = "FolioPhone.MainActivity"

    private var wearSync: WearSyncManager? = null
    private var homeWidgetChannel: MethodChannel? = null
    private var pendingWidgetPage: String? = null

    companion object {
        var wearChannel: MethodChannel? = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val manager = LiveLessonNotificationManager(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LIVE_ACTIVITY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "showOrUpdateNative" -> {
                        val title = call.argument<String>("title") ?: ""
                        val body = call.argument<String>("body") ?: ""
                        val subText = call.argument<String>("subText")
                        val details = call.argument<String>("state")?.let { state ->
                            LiveLessonNotificationManager.LiveDetails(
                                state = state,
                                subject = call.argument<String>("subject") ?: title,
                                index = call.argument<String>("index") ?: "",
                                room = call.argument<String>("room") ?: "",
                                description = call.argument<String>("description") ?: "",
                                startMs = call.argument<Number>("startMs")?.toLong() ?: 0L,
                                endMs = call.argument<Number>("endMs")?.toLong() ?: 0L,
                                nextSubject = call.argument<String>("nextSubject") ?: "",
                                nextRoom = call.argument<String>("nextRoom") ?: "",
                                accent = call.argument<String>("accent") ?: "",
                                nextLabel = call.argument<String>("nextLabel") ?: "",
                                lastLabel = call.argument<String>("lastLabel") ?: "",
                            )
                        }
                        manager.showOrUpdateNative(title, body, subText, details)
                        result.success(null)
                    }
                    "showOrUpdateHyperOs" -> {
                        val title = call.argument<String>("title") ?: ""
                        val body = call.argument<String>("body") ?: ""
                        val subText = call.argument<String>("subText")
                        val remainingSeconds = call.argument<Int>("remainingSeconds") ?: 0
                        manager.showOrUpdateHyperOs(title, body, subText, remainingSeconds)
                        result.success(null)
                    }
                    "cancel" -> {
                        manager.cancel()
                        result.success(null)
                    }
                    "getCookies" -> {
                        val url = call.argument<String>("url") ?: ""
                        val cookieManager = android.webkit.CookieManager.getInstance()
                        val cookies = cookieManager.getCookie(url) ?: ""
                        result.success(cookies)
                    }
                    else -> result.notImplemented()
                }
            }

        // ── Home screen widgets ───────────────────────────────────────────
        pendingWidgetPage = takeWidgetPage(intent)
        homeWidgetChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            HOME_WIDGET_CHANNEL
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateTimetable" -> {
                        WidgetStore.saveData(applicationContext, call.argument<String>("data") ?: "")
                        result.success(null)
                    }
                    "updateTheme" -> {
                        WidgetStore.saveTheme(applicationContext, call.argument<String>("theme") ?: "")
                        result.success(null)
                    }
                    "consumeLaunchPage" -> {
                        result.success(pendingWidgetPage)
                        pendingWidgetPage = null
                    }
                    else -> result.notImplemented()
                }
            }
        }

        // ── Wear OS sync channel ──────────────────────────────────────────
        val wearMethodChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            WEAR_CHANNEL
        )
        wearChannel = wearMethodChannel
        val sync = WearSyncManager(this, wearMethodChannel)
        wearSync = sync

        wearMethodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "sendTimetable" -> {
                    val json = call.argument<String>("json") ?: ""
                    sync.sendTimetable(json)
                    result.success(null)
                }
                "sendNotifications" -> {
                    val json = call.argument<String>("json") ?: ""
                    sync.sendNotifications(json)
                    result.success(null)
                }
                "isWatchConnected" -> {
                    sync.checkConnection()
                    result.success(sync.isConnected())
                }
                "scheduleMorningSync" -> {
                    sync.scheduleMorningSync()
                    result.success(null)
                }
                "getSyncEnabled" -> {
                    result.success(sync.getSyncEnabled())
                }
                "setSyncEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    sync.setSyncEnabled(enabled)
                    result.success(null)
                }
                "sendCachedToWatch" -> {
                    sync.sendCachedData()
                    result.success(null)
                }
                "sendPairConfirm" -> {
                    val code = call.argument<String>("code") ?: ""
                    sync.sendPairConfirm(code)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        sync.checkConnection()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        takeWidgetPage(intent)?.let { page ->
            homeWidgetChannel?.invokeMethod("openPage", page)
        }
    }

    /** Page requested by a home screen widget tap; removed so it is only handled once. */
    private fun takeWidgetPage(intent: Intent?): String? {
        val page = intent?.getStringExtra(WidgetStore.EXTRA_OPEN_PAGE) ?: return null
        intent.removeExtra(WidgetStore.EXTRA_OPEN_PAGE)
        return page
    }

    override fun onResume() {
        super.onResume()
        Log.d(TAG, "onResume: registering MessageClient listener")
        Wearable.getMessageClient(this).addListener(this)
            .addOnSuccessListener { Log.d(TAG, "MessageClient listener registered OK") }
            .addOnFailureListener { e -> Log.e(TAG, "MessageClient addListener FAILED: ${e.message}", e) }
    }

    override fun onPause() {
        Log.d(TAG, "onPause: unregistering MessageClient listener")
        Wearable.getMessageClient(this).removeListener(this)
        super.onPause()
    }

    // Receives messages from the watch when the phone app is in the foreground.
    // Complements PhoneWearListenerService which handles background delivery.
    override fun onMessageReceived(messageEvent: MessageEvent) {
        val path = messageEvent.path
        Log.d(TAG, "onMessageReceived: path=$path from=${messageEvent.sourceNodeId}")
        when (path) {
            "/folio/sync-request" -> {
                Log.d(TAG, "sync-request: pushing cached data to watch")
                wearSync?.sendCachedData()
                android.os.Handler(android.os.Looper.getMainLooper()).post {
                    wearChannel?.invokeMethod("onSyncRequested", null)
                }
            }
            "/folio/pair-request" -> {
                val code = messageEvent.data.toString(Charsets.UTF_8)
                Log.d(TAG, "pair-request from watch: code=$code")
                android.os.Handler(android.os.Looper.getMainLooper()).post {
                    wearChannel?.invokeMethod("onPairRequest", code)
                }
            }
        }
    }

    override fun onDestroy() {
        wearChannel = null
        wearSync = null
        homeWidgetChannel = null
        super.onDestroy()
    }
}
