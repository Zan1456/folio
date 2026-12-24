package app.zan1456.folio.widget

import android.content.Context
import android.content.Intent
import android.text.SpannableString
import android.text.Spanned
import android.text.style.StrikethroughSpan
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import app.zan1456.folio.R

class TimetableWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory =
        TimetableWidgetFactory(applicationContext)
}

/** Builds the lesson rows; colors follow LessonTile (current / cancelled / substitute). */
private class TimetableWidgetFactory(private val context: Context) :
    RemoteViewsService.RemoteViewsFactory {

    private var data: WidgetData? = null
    private var lessons: List<WidgetLesson> = emptyList()
    private lateinit var theme: WidgetTheme

    override fun onCreate() = load()
    override fun onDataSetChanged() = load()
    override fun onDestroy() {}

    private fun load() {
        data = WidgetStore.loadData(context)
        theme = WidgetStore.loadTheme(context)
        lessons = data?.displayDay()?.lessons ?: emptyList()
    }

    override fun getCount() = lessons.size
    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount() = 1
    override fun getItemId(position: Int) = position.toLong()
    override fun hasStableIds() = false

    override fun getViewAt(position: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_timetable_item)
        val lesson = lessons.getOrNull(position) ?: return views
        val now = data?.now() ?: System.currentTimeMillis()

        val isCurrent = !lesson.cancelled && lesson.start <= now && lesson.end > now
        val isPast = lesson.end <= now

        // ── Sidebar ──────────────────────────────────────────────────────────
        val hasDigit = lesson.index.any { it.isDigit() }
        views.setTextViewText(R.id.item_index, lesson.index + if (hasDigit) "." else "")
        views.setTextViewText(R.id.item_start, formatTime(lesson.start))
        views.setTextViewText(R.id.item_end, formatTime(lesson.end))

        // ── Card ─────────────────────────────────────────────────────────────
        val accent: (WidgetPalette) -> Int = when {
            lesson.cancelled -> { p -> p.error }
            lesson.substitute -> { _ -> ORANGE }
            else -> { p -> p.accent }
        }
        val highlighted = isCurrent || lesson.cancelled || lesson.substitute
        val fade = if (isPast) 0.45f else 1f

        if (highlighted) {
            // like secondaryContainer / errorContainer / orange 18%
            theme.fill(views, R.id.item_card_bg, if (isCurrent) 38 else 46, accent)
        } else {
            theme.fill(views, R.id.item_card_bg) { it.card }
        }

        theme.text(views, R.id.item_index) { p ->
            withAlpha(if (highlighted) accent(p) else p.text, (if (highlighted) 1f else 0.7f) * fade)
        }
        theme.text(views, R.id.item_start) { withAlpha(it.text, 0.45f * fade) }
        theme.text(views, R.id.item_end) { withAlpha(it.text, 0.45f * fade) }

        val subject = SpannableString(lesson.subject)
        if (lesson.cancelled) {
            subject.setSpan(StrikethroughSpan(), 0, subject.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
        views.setTextViewText(R.id.item_subject, subject)
        theme.text(views, R.id.item_subject) { withAlpha(it.text, fade) }

        if (lesson.room.isNotBlank()) {
            views.setViewVisibility(R.id.item_room_box, View.VISIBLE)
            views.setTextViewText(R.id.item_room, lesson.room)
            theme.fill(views, R.id.item_room_bg, 46, accent)
            theme.text(views, R.id.item_room) { withAlpha(accent(it), fade) }
        } else {
            views.setViewVisibility(R.id.item_room_box, View.GONE)
        }

        val strings = data
        val desc = when {
            lesson.cancelled -> strings?.string("cancelled", "Elmarad") ?: ""
            lesson.substitute && lesson.teacher.isNotBlank() ->
                "${strings?.string("substitute", "Helyettesítés")}: ${lesson.teacher}"
            else -> lesson.description
        }
        if (desc.isNotBlank()) {
            views.setViewVisibility(R.id.item_desc, View.VISIBLE)
            views.setTextViewText(R.id.item_desc, desc)
            theme.text(views, R.id.item_desc) { withAlpha(it.text, 0.55f * fade) }
        } else {
            views.setViewVisibility(R.id.item_desc, View.GONE)
        }

        views.setOnClickFillInIntent(R.id.item_root, Intent())
        return views
    }

    companion object {
        private const val ORANGE = 0xFFFF9500.toInt()
    }
}
