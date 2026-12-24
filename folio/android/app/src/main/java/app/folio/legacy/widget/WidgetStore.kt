package app.zan1456.folio.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.widget.RemoteViews
import app.zan1456.folio.MainActivity
import org.json.JSONObject
import java.util.Calendar

data class WidgetLesson(
    val index: String,
    val subject: String,
    val short: String,
    val room: String,
    val description: String,
    val teacher: String,
    val start: Long,
    val end: Long,
    val cancelled: Boolean,
    val substitute: Boolean,
)

data class WidgetDay(val date: Long, val label: String, val lessons: List<WidgetLesson>)

data class WidgetData(
    val bellDelay: Long,
    val days: List<WidgetDay>,
    val strings: Map<String, String>,
) {
    fun string(key: String, fallback: String): String = strings[key]?.ifBlank { null } ?: fallback

    /** "Now" shifted by the user's bell delay, like the in-app live card. */
    fun now(): Long = System.currentTimeMillis() + bellDelay

    /** First day that still has lessons that haven't ended yet. */
    fun displayDay(): WidgetDay? {
        val now = now()
        val today = startOfDay(System.currentTimeMillis())
        return days.firstOrNull { day ->
            day.date >= today && day.lessons.isNotEmpty() &&
                (day.date > today || day.lessons.any { it.end > now })
        }
    }

    /** Relative label for a day: "Today", "Tomorrow" or the formatted date. */
    fun relativeLabel(day: WidgetDay): String {
        val today = startOfDay(System.currentTimeMillis())
        val tomorrow = startOfDay(today + 36 * 3600 * 1000L)
        return when (day.date) {
            today -> string("today", "Ma")
            tomorrow -> string("tomorrow", "Holnap")
            else -> day.label
        }
    }

    /** Every moment at which the widgets' content changes. */
    fun boundaries(): List<Long> =
        days.flatMap { d -> d.lessons.flatMap { listOf(it.start, it.end) } }
            .map { it - bellDelay }
}

data class WidgetPalette(
    val accent: Int,
    val background: Int,
    val card: Int,
    val text: Int,
    val error: Int,
)

/**
 * Light + dark palette pair. On Android 12+ both are handed to the launcher so
 * the widget follows system dark mode without needing an update.
 */
class WidgetTheme(val light: WidgetPalette, val dark: WidgetPalette, private val night: Boolean) {
    private val useDayNight = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S

    val current: WidgetPalette get() = if (night) dark else light

    fun color(views: RemoteViews, id: Int, method: String, pick: (WidgetPalette) -> Int) {
        if (useDayNight) {
            views.setColorInt(id, method, pick(light), pick(dark))
        } else {
            views.setInt(id, method, pick(current))
        }
    }

    fun text(views: RemoteViews, id: Int, pick: (WidgetPalette) -> Int) =
        color(views, id, "setTextColor", pick)

    /** Tints a white shape drawable shown in an ImageView. */
    fun fill(views: RemoteViews, id: Int, alpha: Int = 255, pick: (WidgetPalette) -> Int) {
        color(views, id, "setColorFilter", pick)
        views.setInt(id, "setImageAlpha", alpha)
    }

    companion object {
        val DEFAULT_LIGHT = WidgetPalette(
            accent = Color.parseColor("#4F6A0F"),
            background = Color.parseColor("#FAFFF0"),
            card = Color.parseColor("#F3FBDE"),
            text = Color.BLACK,
            error = Color.parseColor("#FF3B30"),
        )
        val DEFAULT_DARK = WidgetPalette(
            accent = Color.parseColor("#BCE45B"),
            background = Color.parseColor("#0D1202"),
            card = Color.parseColor("#141905"),
            text = Color.WHITE,
            error = Color.parseColor("#FF453A"),
        )
    }
}

fun withAlpha(color: Int, alpha: Float): Int =
    (Math.round(alpha * 255).coerceIn(0, 255) shl 24) or (color and 0x00FFFFFF)

fun startOfDay(ms: Long): Long = Calendar.getInstance().apply {
    timeInMillis = ms
    set(Calendar.HOUR_OF_DAY, 0)
    set(Calendar.MINUTE, 0)
    set(Calendar.SECOND, 0)
    set(Calendar.MILLISECOND, 0)
}.timeInMillis

fun formatTime(ms: Long): String {
    val c = Calendar.getInstance().apply { timeInMillis = ms }
    return "%d:%02d".format(c.get(Calendar.HOUR_OF_DAY), c.get(Calendar.MINUTE))
}

object WidgetStore {
    private const val PREFS = "folio_home_widget"
    private const val KEY_DATA = "data"
    private const val KEY_THEME = "theme"

    const val ACTION_REFRESH = "app.zan1456.folio.widget.REFRESH"
    const val EXTRA_OPEN_PAGE = "folio_open_page"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun saveData(context: Context, json: String) {
        prefs(context).edit().putString(KEY_DATA, json).apply()
        refreshAll(context)
    }

    fun saveTheme(context: Context, json: String) {
        prefs(context).edit().putString(KEY_THEME, json).apply()
        refreshAll(context)
    }

    fun loadData(context: Context): WidgetData? {
        val raw = prefs(context).getString(KEY_DATA, null) ?: return null
        return try {
            val root = JSONObject(raw)
            val strings = mutableMapOf<String, String>()
            root.optJSONObject("strings")?.let { s ->
                s.keys().forEach { k -> strings[k] = s.optString(k) }
            }
            val daysJson = root.optJSONArray("days")
            val days = (0 until (daysJson?.length() ?: 0)).map { i ->
                val d = daysJson!!.getJSONObject(i)
                val lessonsJson = d.optJSONArray("lessons")
                WidgetDay(
                    date = d.optLong("date"),
                    label = d.optString("label"),
                    lessons = (0 until (lessonsJson?.length() ?: 0)).map { j ->
                        val l = lessonsJson!!.getJSONObject(j)
                        WidgetLesson(
                            index = l.optString("index"),
                            subject = l.optString("subject"),
                            short = l.optString("short"),
                            room = l.optString("room"),
                            description = l.optString("description"),
                            teacher = l.optString("teacher"),
                            start = l.optLong("start"),
                            end = l.optLong("end"),
                            cancelled = l.optBoolean("cancelled"),
                            substitute = l.optBoolean("substitute"),
                        )
                    },
                )
            }
            WidgetData(root.optLong("bellDelay"), days, strings)
        } catch (e: Exception) {
            null
        }
    }

    fun loadTheme(context: Context): WidgetTheme {
        val systemNight = (context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        val raw = prefs(context).getString(KEY_THEME, null)
            ?: return WidgetTheme(WidgetTheme.DEFAULT_LIGHT, WidgetTheme.DEFAULT_DARK, systemNight)

        return try {
            val root = JSONObject(raw)
            val light = parsePalette(root.optJSONObject("light"), WidgetTheme.DEFAULT_LIGHT)
            val dark = parsePalette(root.optJSONObject("dark"), WidgetTheme.DEFAULT_DARK)
            when (root.optString("mode")) {
                "light" -> WidgetTheme(light, light, false)
                "dark" -> WidgetTheme(dark, dark, true)
                else -> WidgetTheme(light, dark, systemNight)
            }
        } catch (e: Exception) {
            WidgetTheme(WidgetTheme.DEFAULT_LIGHT, WidgetTheme.DEFAULT_DARK, systemNight)
        }
    }

    private fun parsePalette(json: JSONObject?, fallback: WidgetPalette): WidgetPalette {
        if (json == null) return fallback
        fun c(key: String, def: Int) = try {
            Color.parseColor(json.optString(key))
        } catch (e: Exception) {
            def
        }
        return WidgetPalette(
            accent = c("accent", fallback.accent),
            background = c("background", fallback.background),
            card = c("card", fallback.card),
            text = c("text", fallback.text),
            error = c("error", fallback.error),
        )
    }

    /** Opens the app, optionally on a specific page. */
    /** [mutable] is needed for collection item templates, which receive fill-in intents. */
    fun openAppIntent(
        context: Context,
        page: String?,
        requestCode: Int,
        mutable: Boolean = false,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            if (page != null) putExtra(EXTRA_OPEN_PAGE, page)
        }
        val mutability = if (mutable && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_MUTABLE
        } else if (mutable) {
            0
        } else {
            PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getActivity(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or mutability,
        )
    }

    /** Re-renders every placed Folio widget and schedules the next refresh. */
    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)

        val timetableIds = manager.getAppWidgetIds(ComponentName(context, TimetableWidgetProvider::class.java))
        if (timetableIds.isNotEmpty()) {
            TimetableWidgetProvider.render(context, manager, timetableIds)
        }

        val liveIds = manager.getAppWidgetIds(ComponentName(context, LiveLessonWidgetProvider::class.java))
        if (liveIds.isNotEmpty()) {
            LiveLessonWidgetProvider.render(context, manager, liveIds)
        }

        scheduleNextRefresh(context, liveIds.isNotEmpty())
    }

    private fun scheduleNextRefresh(context: Context, hasLiveWidget: Boolean) {
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = PendingIntent.getBroadcast(
            context, 0,
            Intent(context, WidgetUpdateReceiver::class.java).setAction(ACTION_REFRESH),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val now = System.currentTimeMillis()
        val data = loadData(context)
        val nextMidnight = startOfDay(now) + 24 * 3600 * 1000L + 60_000L
        var next = data?.boundaries()?.filter { it > now }?.minOrNull() ?: nextMidnight
        next = minOf(next, nextMidnight)

        // Keep the live widget's progress bar roughly in sync while a lesson is going on
        if (hasLiveWidget && data != null) {
            val shifted = data.now()
            // lesson or break: between the first start and the last end of a day
            val ongoing = data.days.any { d ->
                d.lessons.any { it.start <= shifted } && d.lessons.any { it.end > shifted }
            }
            if (ongoing) next = minOf(next, now + 5 * 60_000L)
        }

        alarm.cancel(intent)
        alarm.setWindow(AlarmManager.RTC, next, 30_000L, intent)
    }
}
