package app.zan1456.folio.live_activity

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.content.res.ColorStateList
import android.graphics.Color
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import app.zan1456.folio.widget.WidgetStore
import app.zan1456.folio.MainActivity
import app.zan1456.folio.R
import io.github.d4viddf.hyperisland_kit.HyperIslandNotification

class LiveLessonNotificationManager(private val context: Context) {

    companion object {
        const val CHANNEL_ID = "live_lesson_activity"
        const val NOTIFICATION_ID = 1337
    }

    init {
        createNotificationChannel()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Jelenlegi óra",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Az éppen folyó óra élő értesítése"
                enableVibration(false)
                setSound(null, null)
                setShowBadge(false)
            }
            notificationManager().createNotificationChannel(channel)
        }
    }

    /** Extra data for the live card styled layout (sent by newer Dart code). */
    data class LiveDetails(
        val state: String,
        val subject: String,
        val index: String,
        val room: String,
        val description: String,
        val startMs: Long,
        val endMs: Long,
        val nextSubject: String,
        val nextRoom: String,
        val accent: String,
        val nextLabel: String,
        val lastLabel: String,
    )

    fun showOrUpdateNative(title: String, body: String, subText: String?, details: LiveDetails? = null) {
        val pendingIntent = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_widget_school)
            .setContentTitle(title)
            .setContentText(body)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setOngoing(true)
            .setAutoCancel(false)
            .setShowWhen(false)
            .setSilent(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(pendingIntent)

        if (!subText.isNullOrBlank()) {
            builder.setSubText(subText)
        }

        if (details != null && details.endMs > System.currentTimeMillis()) {
            val accent = resolveAccent(details.accent)
            builder.setColor(accent)
                .setStyle(NotificationCompat.DecoratedCustomViewStyle())
                .setCustomContentView(buildLiveViews(R.layout.notification_live_lesson, details, accent))
                .setCustomBigContentView(buildLiveViews(R.layout.notification_live_lesson_big, details, accent))
                .setTimeoutAfter(details.endMs - System.currentTimeMillis() + 60_000L)
        }

        notificationManager().notify(NOTIFICATION_ID, builder.build())
    }

    /** Live activity color if the user picked one, otherwise the app's accent color. */
    private fun resolveAccent(hex: String): Int {
        val custom = try {
            if (hex.isBlank()) null else Color.parseColor(hex)
        } catch (e: Exception) {
            null
        }
        if (custom != null && (custom and 0xFFFFFF) != 0 && (custom and 0xFFFFFF) != 0x676767) {
            return custom
        }
        return WidgetStore.loadTheme(context).current.accent
    }

    private fun buildLiveViews(layout: Int, d: LiveDetails, accent: Int): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        val now = System.currentTimeMillis()
        val isBreak = d.state == "duringBreak"
        val isLesson = d.state == "duringLesson"

        // Icon box (same as the live card's 38dp subject box)
        views.setImageViewResource(R.id.n_icon, if (isBreak) R.drawable.ic_widget_cafe else R.drawable.ic_widget_school)
        views.setInt(R.id.n_icon, "setColorFilter", accent)
        views.setInt(R.id.n_icon_bg, "setColorFilter", accent)
        views.setInt(R.id.n_icon_bg, "setImageAlpha", 36)

        views.setTextViewText(R.id.n_subject, d.subject)

        if (d.room.isNotBlank()) {
            views.setViewVisibility(R.id.n_room_box, View.VISIBLE)
            views.setTextViewText(R.id.n_room, d.room)
            views.setTextColor(R.id.n_room, accent)
            views.setInt(R.id.n_room_bg, "setColorFilter", accent)
            views.setInt(R.id.n_room_bg, "setImageAlpha", 40)
        } else {
            views.setViewVisibility(R.id.n_room_box, View.GONE)
        }

        // Countdown runs natively, so it stays accurate even if Flutter is paused
        views.setChronometer(R.id.n_timer, SystemClock.elapsedRealtime() + (d.endMs - now), null, true)
        views.setChronometerCountDown(R.id.n_timer, true)

        if (d.startMs in 1 until d.endMs && (isLesson || isBreak)) {
            val progress = (((now - d.startMs).toDouble() / (d.endMs - d.startMs)) * 1000).toInt().coerceIn(0, 1000)
            views.setViewVisibility(R.id.n_progress, View.VISIBLE)
            views.setProgressBar(R.id.n_progress, 1000, progress, false)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                views.setColorStateList(R.id.n_progress, "setProgressTintList", ColorStateList.valueOf(accent))
            }
        } else {
            views.setViewVisibility(R.id.n_progress, View.GONE)
        }

        // Expanded-only views
        if (layout == R.layout.notification_live_lesson_big) {
            if (d.description.isNotBlank()) {
                views.setViewVisibility(R.id.n_desc, View.VISIBLE)
                views.setTextViewText(R.id.n_desc, d.description)
            } else {
                views.setViewVisibility(R.id.n_desc, View.GONE)
            }

            when {
                // before the first lesson the "next" lesson is already the title
                !isLesson && !isBreak -> views.setViewVisibility(R.id.n_next_row, View.GONE)
                d.nextSubject.isBlank() -> {
                    views.setViewVisibility(R.id.n_next_row, View.VISIBLE)
                    views.setImageViewResource(R.id.n_next_icon, R.drawable.ic_widget_home)
                    views.setTextViewText(R.id.n_next_text, d.lastLabel)
                }
                else -> {
                    views.setViewVisibility(R.id.n_next_row, View.VISIBLE)
                    views.setImageViewResource(R.id.n_next_icon, R.drawable.ic_widget_arrow)
                    val room = if (d.nextRoom.isNotBlank()) " · ${d.nextRoom}" else ""
                    views.setTextViewText(R.id.n_next_text, "${d.nextLabel}: ${d.nextSubject}$room")
                }
            }
            views.setInt(R.id.n_next_icon, "setColorFilter", accent)
        }

        return views
    }

    fun showOrUpdateHyperOs(title: String, body: String, subText: String?, remainingSeconds: Int) {
        // HyperIsland-ToolKit requires API 26+; fall back on older devices
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            showOrUpdateNative(title, body, subText)
            return
        }
        try {
            val pendingIntent = PendingIntent.getActivity(
                context, 0,
                Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val now = System.currentTimeMillis()
            val baseTime = now + (remainingSeconds * 1000L)

            val bigIslandText = if (body.isNotBlank()) "$title • $body" else title

            val hiBuilder = HyperIslandNotification.Builder(context, CHANNEL_ID, bigIslandText)
                .setEnableFloat(false)
                .setIslandFirstFloat(false)
                .setChatInfo(
                    title = bigIslandText,
                    content = "",
                    timer = io.github.d4viddf.hyperisland_kit.models.TimerInfo(-1, baseTime, remainingSeconds * 1000L, now),
                    pictureKey = "",
                    actionKeys = emptyList()
                )
                .setBigIslandCountdown(baseTime, bigIslandText)
                .setSmallIsland(title)

            val notification = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .setOngoing(true)
                .setAutoCancel(false)
                .setShowWhen(true)
                .setWhen(baseTime)
                .setUsesChronometer(true)
                .apply { if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) setChronometerCountDown(true) }
                .setSilent(true)
                .setOnlyAlertOnce(true)
                .setContentIntent(pendingIntent)
                .apply { if (!subText.isNullOrBlank()) setSubText(subText) }
                .addExtras(hiBuilder.buildResourceBundle())
                .build()

            notification.extras.putString("miui.focus.param", hiBuilder.buildJsonParam())
            notificationManager().notify(NOTIFICATION_ID, notification)
        } catch (e: Exception) {
            // HyperOS not available – fall back to native notification
            showOrUpdateNative(title, body, subText)
        }
    }

    fun cancel() {
        notificationManager().cancel(NOTIFICATION_ID)
    }

    private fun notificationManager(): NotificationManager =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
}
