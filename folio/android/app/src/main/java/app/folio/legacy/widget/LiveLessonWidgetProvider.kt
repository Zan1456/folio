package app.zan1456.folio.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import app.zan1456.folio.R

/** Home screen version of the in-app live card: current lesson / break / next lesson. */
class LiveLessonWidgetProvider : AppWidgetProvider() {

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
            for (id in ids) {
                manager.updateAppWidget(id, build(context, data, theme))
            }
        }

        private fun build(context: Context, data: WidgetData?, theme: WidgetTheme): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_live)
            views.setOnClickPendingIntent(R.id.widget_root, WidgetStore.openAppIntent(context, null, 200))

            // ── Static theming ───────────────────────────────────────────────
            theme.fill(views, R.id.widget_bg) { it.card }
            theme.text(views, R.id.live_label) { withAlpha(it.text, 0.42f) }
            theme.text(views, R.id.live_trailing) { withAlpha(it.text, 0.48f) }
            theme.fill(views, R.id.live_icon_bg, 31) { it.accent }
            theme.color(views, R.id.live_icon, "setColorFilter") { it.accent }
            theme.text(views, R.id.live_subject) { it.text }
            theme.text(views, R.id.live_desc) { withAlpha(it.text, 0.5f) }
            theme.fill(views, R.id.live_room_bg, 36) { it.accent }
            theme.text(views, R.id.live_room) { withAlpha(it.accent, 0.9f) }
            theme.text(views, R.id.live_timer) { withAlpha(it.text, 0.48f) }
            theme.color(views, R.id.live_divider, "setBackgroundColor") { withAlpha(it.text, 0.08f) }
            theme.color(views, R.id.live_next_row, "setBackgroundColor") { withAlpha(it.text, 0.03f) }
            theme.color(views, R.id.live_next_icon, "setColorFilter") { withAlpha(it.text, 0.4f) }
            theme.text(views, R.id.live_next_text) { withAlpha(it.text, 0.7f) }
            theme.fill(views, R.id.live_next_room_bg, 31) { it.accent }
            theme.text(views, R.id.live_next_room) { withAlpha(it.accent, 0.8f) }
            theme.text(views, R.id.live_next_time) { withAlpha(it.text, 0.45f) }
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.S) {
                views.setColorStateList(
                    R.id.live_progress, "setProgressTintList",
                    android.content.res.ColorStateList.valueOf(theme.light.accent),
                    android.content.res.ColorStateList.valueOf(theme.dark.accent),
                )
            }

            if (data == null) {
                showIdle(views, "Folio", "Nyisd meg a Foliót az órarend betöltéséhez")
                views.setTextViewText(R.id.live_label, "Folio")
                return views
            }

            val now = data.now()
            val todayDate = startOfDay(System.currentTimeMillis())
            val today = data.days.firstOrNull { it.date == todayDate }
                ?.lessons?.filter { !it.cancelled } ?: emptyList()

            val current = today.firstOrNull { it.start <= now && it.end > now }
            val next = today.firstOrNull { it.start > now }
            val prev = today.lastOrNull { it.end <= now }

            when {
                // ── During lesson ────────────────────────────────────────────
                current != null -> {
                    views.setTextViewText(R.id.live_label, data.string("now", "Most"))
                    views.setTextViewText(
                        R.id.live_trailing,
                        "${formatTime(current.start)} – ${formatTime(current.end)}",
                    )
                    showLesson(views, current, R.drawable.ic_widget_school, showDescription = true)
                    showProgress(views, data, current.start, current.end)
                    showNext(views, data, next)
                }

                // ── During break ─────────────────────────────────────────────
                prev != null && next != null -> {
                    views.setTextViewText(R.id.live_label, data.string("now", "Most"))
                    views.setTextViewText(R.id.live_trailing, "${formatTime(prev.end)} – ${formatTime(next.start)}")
                    views.setImageViewResource(R.id.live_icon, R.drawable.ic_widget_cafe)
                    views.setTextViewText(R.id.live_subject, data.string("break", "Szünet"))
                    views.setViewVisibility(R.id.live_desc, View.GONE)
                    views.setViewVisibility(R.id.live_room_box, View.GONE)
                    showProgress(views, data, prev.end, next.start)
                    showNext(views, data, next)
                }

                // ── Before the first lesson (today or a later day) ──────────
                else -> {
                    val day = data.displayDay()
                    val upcoming = day?.lessons?.firstOrNull { !it.cancelled && it.start > now }
                    if (day == null || upcoming == null) {
                        showIdle(
                            views,
                            data.string("no_lessons", "Nincs több órád"),
                            data.string("no_lessons_sub", ""),
                        )
                        views.setTextViewText(R.id.live_label, data.string("today", "Ma"))
                        return views
                    }

                    views.setTextViewText(R.id.live_label, data.string("first_lesson", "Első óra"))
                    views.setTextViewText(
                        R.id.live_trailing,
                        "${data.relativeLabel(day)} · ${formatTime(upcoming.start)}",
                    )
                    showLesson(views, upcoming, R.drawable.ic_widget_school, showDescription = false)
                    views.setViewVisibility(R.id.live_progress_row, View.GONE)

                    val after = day.lessons.firstOrNull { !it.cancelled && it.start > upcoming.start }
                    showNext(views, data, after, hideWhenMissing = true)
                }
            }

            return views
        }

        private fun showLesson(views: RemoteViews, lesson: WidgetLesson, icon: Int, showDescription: Boolean) {
            views.setImageViewResource(R.id.live_icon, icon)
            views.setTextViewText(R.id.live_subject, lesson.subject)

            if (showDescription && lesson.description.isNotBlank()) {
                views.setViewVisibility(R.id.live_desc, View.VISIBLE)
                views.setTextViewText(R.id.live_desc, lesson.description)
            } else {
                views.setViewVisibility(R.id.live_desc, View.GONE)
            }

            if (lesson.room.isNotBlank()) {
                views.setViewVisibility(R.id.live_room_box, View.VISIBLE)
                views.setTextViewText(R.id.live_room, lesson.room)
            } else {
                views.setViewVisibility(R.id.live_room_box, View.GONE)
            }
        }

        private fun showProgress(views: RemoteViews, data: WidgetData, start: Long, end: Long) {
            val now = data.now()
            val total = (end - start).coerceAtLeast(1)
            val progress = (((now - start).toDouble() / total) * 1000).toInt().coerceIn(0, 1000)

            views.setViewVisibility(R.id.live_progress_row, View.VISIBLE)
            views.setProgressBar(R.id.live_progress, 1000, progress, false)

            // Chronometer runs on its own, so the countdown stays live between updates
            val remaining = end - now
            views.setChronometer(R.id.live_timer, SystemClock.elapsedRealtime() + remaining, null, true)
            views.setChronometerCountDown(R.id.live_timer, true)
        }

        private fun showNext(
            views: RemoteViews,
            data: WidgetData,
            next: WidgetLesson?,
            hideWhenMissing: Boolean = false,
        ) {
            if (next == null && hideWhenMissing) {
                views.setViewVisibility(R.id.live_divider, View.GONE)
                views.setViewVisibility(R.id.live_next_row, View.GONE)
                return
            }
            views.setViewVisibility(R.id.live_divider, View.VISIBLE)
            views.setViewVisibility(R.id.live_next_row, View.VISIBLE)

            if (next == null) {
                views.setImageViewResource(R.id.live_next_icon, R.drawable.ic_widget_home)
                views.setTextViewText(R.id.live_next_text, data.string("last_lesson", "Ez a nap utolsó órája"))
                views.setViewVisibility(R.id.live_next_room_box, View.GONE)
                views.setViewVisibility(R.id.live_next_time, View.GONE)
                return
            }

            views.setImageViewResource(R.id.live_next_icon, R.drawable.ic_widget_arrow)
            views.setTextViewText(R.id.live_next_text, next.subject)
            if (next.room.isNotBlank()) {
                views.setViewVisibility(R.id.live_next_room_box, View.VISIBLE)
                views.setTextViewText(R.id.live_next_room, next.room)
            } else {
                views.setViewVisibility(R.id.live_next_room_box, View.GONE)
            }
            views.setViewVisibility(R.id.live_next_time, View.VISIBLE)
            views.setTextViewText(R.id.live_next_time, formatTime(next.start))
        }

        private fun showIdle(views: RemoteViews, title: String, subtitle: String) {
            views.setTextViewText(R.id.live_trailing, "")
            views.setImageViewResource(R.id.live_icon, R.drawable.ic_widget_home)
            views.setTextViewText(R.id.live_subject, title)
            if (subtitle.isNotBlank()) {
                views.setViewVisibility(R.id.live_desc, View.VISIBLE)
                views.setTextViewText(R.id.live_desc, subtitle)
            } else {
                views.setViewVisibility(R.id.live_desc, View.GONE)
            }
            views.setViewVisibility(R.id.live_room_box, View.GONE)
            views.setViewVisibility(R.id.live_progress_row, View.GONE)
            views.setViewVisibility(R.id.live_divider, View.GONE)
            views.setViewVisibility(R.id.live_next_row, View.GONE)
        }
    }
}
