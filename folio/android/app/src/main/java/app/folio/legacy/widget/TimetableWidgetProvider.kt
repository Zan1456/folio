package app.zan1456.folio.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import app.zan1456.folio.R

/** Home screen widget listing the lessons of the current (or next) school day. */
class TimetableWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        WidgetStore.refreshAll(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_DATE_CHANGED -> WidgetStore.refreshAll(context)
        }
    }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val data = WidgetStore.loadData(context)
            val theme = WidgetStore.loadTheme(context)
            val day = data?.displayDay()

            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_timetable)

                theme.fill(views, R.id.widget_bg) { it.background }
                theme.text(views, R.id.header_label) { withAlpha(it.text, 0.42f) }
                theme.text(views, R.id.header_trailing) { withAlpha(it.text, 0.48f) }

                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    WidgetStore.openAppIntent(context, "timetable", 100),
                )

                if (data == null || day == null) {
                    views.setViewVisibility(R.id.lesson_list, View.GONE)
                    views.setViewVisibility(R.id.empty_view, View.VISIBLE)

                    val label = data?.string("today", "Ma") ?: "Folio"
                    views.setTextViewText(R.id.header_label, label)
                    views.setTextViewText(R.id.header_trailing, "")

                    views.setTextViewText(
                        R.id.empty_title,
                        if (data == null) "Folio" else data.string("no_lessons", "Nincs több órád"),
                    )
                    views.setTextViewText(
                        R.id.empty_subtitle,
                        data?.string("no_lessons_sub", "") ?: "Nyisd meg a Foliót az órarend betöltéséhez",
                    )
                    theme.text(views, R.id.empty_title) { it.text }
                    theme.text(views, R.id.empty_subtitle) { withAlpha(it.text, 0.5f) }
                    theme.fill(views, R.id.empty_icon_bg, 31) { it.accent }
                    theme.color(views, R.id.empty_icon, "setColorFilter") { it.accent }
                } else {
                    views.setViewVisibility(R.id.lesson_list, View.VISIBLE)
                    views.setViewVisibility(R.id.empty_view, View.GONE)

                    val relative = data.relativeLabel(day)
                    views.setTextViewText(R.id.header_label, relative)
                    views.setTextViewText(R.id.header_trailing, if (relative != day.label) day.label else "")

                    // Unique data URI per widget so launchers don't share cached factories
                    val serviceIntent = Intent(context, TimetableWidgetService::class.java).apply {
                        putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
                        setData(Uri.parse("folio-widget://timetable/$id"))
                    }
                    views.setRemoteAdapter(R.id.lesson_list, serviceIntent)
                    views.setPendingIntentTemplate(
                        R.id.lesson_list,
                        WidgetStore.openAppIntent(context, "timetable", 101, mutable = true),
                    )

                    // Scroll to the first lesson that hasn't ended yet
                    val now = data.now()
                    val firstUpcoming = day.lessons.indexOfFirst { it.end > now }.coerceAtLeast(0)
                    views.setScrollPosition(R.id.lesson_list, firstUpcoming)
                }

                manager.updateAppWidget(id, views)
            }
            @Suppress("DEPRECATION")
            manager.notifyAppWidgetViewDataChanged(ids, R.id.lesson_list)
        }
    }
}
