package app.zan1456.folio.widget

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Fired by the alarm scheduled in [WidgetStore] at lesson boundaries and on boot. */
class WidgetUpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        WidgetStore.refreshAll(context)
    }
}
