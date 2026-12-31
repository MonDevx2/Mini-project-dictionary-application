package com.mondevx2.dictionary

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONException
import org.json.JSONObject
import java.time.LocalDate
import java.time.ZoneId
import java.util.concurrent.Executors

/**
 * The word of the day on the home screen, with the number of words to review.
 * The app says what to show for the coming days, since it does not run then.
 */
class WordWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val today = today(context)
        for (id in ids) manager.updateAppWidget(id, draw(context, manager, id, today))
        if (ids.isNotEmpty()) atMidnight(context, ids)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = manager.updateAppWidget(id, draw(context, manager, id, today(context)))

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(redraw(context, IntArray(0)))
    }

    /** What the app asks for. */
    class Calls(private val context: Context) : MethodChannel.MethodCallHandler {
        private val worker = Executors.newSingleThreadExecutor()

        override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
            val content = call.arguments
            when {
                call.method == "show" && content is String -> {
                    // Asking the phone about its widgets can take longer than
                    // a picture is on the screen, which would wait for it.
                    worker.execute {
                        try {
                            store(context).edit().putString(CONTENT, content).apply()
                            update(context)
                        } catch (e: RuntimeException) {
                            Log.w("Dictionary", "The widget was not drawn", e)
                        }
                    }
                    result.success(null)
                }
                call.method == "add" -> result.success(add())
                else -> result.notImplemented()
            }
        }

        /** Asks the person whether to put the widget on the home screen. */
        private fun add(): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
            val manager = AppWidgetManager.getInstance(context)
            return manager.isRequestPinAppWidgetSupported &&
                manager.requestPinAppWidget(name(context), null, null)
        }
    }

    private class Day(val title: String, val word: String, val meaning: String, val due: String)

    private companion object {
        const val CONTENT = "content"

        fun name(context: Context) = ComponentName(context, WordWidget::class.java)

        fun store(context: Context) =
            context.getSharedPreferences("word_widget", Context.MODE_PRIVATE)

        fun update(context: Context) {
            val ids = AppWidgetManager.getInstance(context).getAppWidgetIds(name(context))
            if (ids.isNotEmpty()) redraw(context, ids).send()
        }

        fun redraw(context: Context, ids: IntArray): PendingIntent = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, WordWidget::class.java)
                .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        /** The next word comes at midnight, or when the phone is next used. */
        fun atMidnight(context: Context, ids: IntArray) {
            val midnight = LocalDate.now().plusDays(1).atStartOfDay(ZoneId.systemDefault())
            context.getSystemService(AlarmManager::class.java).setWindow(
                AlarmManager.RTC,
                midnight.toInstant().toEpochMilli(),
                10 * 60 * 1000L,
                redraw(context, ids),
            )
        }

        /** Null until the app was opened for the first time. */
        fun today(context: Context): Day? {
            val content = store(context).getString(CONTENT, null) ?: return null
            return try {
                val all = JSONObject(content)
                val days = all.getJSONArray("days")
                val passed = LocalDate.now().toEpochDay() - all.getLong("from")
                val word = days.getJSONArray(Math.floorMod(passed, days.length()))
                // Later than planned for: as many are due as at the end.
                val due = days.getJSONArray(passed.coerceIn(0, days.length() - 1L).toInt())
                Day(all.getString("title"), word.getString(0), word.getString(1), due.getString(2))
            } catch (e: JSONException) {
                null
            }
        }

        fun draw(context: Context, manager: AppWidgetManager, id: Int, day: Day?): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.word_widget)
            if (day == null) {
                views.setTextViewText(R.id.widget_word, "Dictionary")
                views.setTextViewText(R.id.widget_meaning, context.getString(R.string.widget_empty))
            } else {
                views.setTextViewText(R.id.widget_title, day.title)
                views.setTextViewText(R.id.widget_word, day.word)
                views.setTextViewText(R.id.widget_meaning, day.meaning)
                views.setTextViewText(R.id.widget_due, day.due)
            }
            // The most is its height when the phone is upright, the least when
            // it is on its side.
            val upright =
                context.resources.configuration.orientation != Configuration.ORIENTATION_LANDSCAPE
            val height = manager.getAppWidgetOptions(id).getInt(
                if (upright) {
                    AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
                } else {
                    AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
                },
                200,
            )
            fun show(view: Int, on: Boolean) =
                views.setViewVisibility(view, if (on) View.VISIBLE else View.GONE)
            show(R.id.widget_title, day != null && height >= 100)
            show(R.id.widget_due, !day?.due.isNullOrEmpty() && height >= 130)
            views.setOnClickPendingIntent(R.id.widget, open(context, 1, day?.word))
            views.setOnClickPendingIntent(R.id.widget_due, open(context, 2, ""))
            return views
        }

        /** Opens the app at [text]: a word, or "" for the review. */
        fun open(context: Context, request: Int, text: String?): PendingIntent =
            PendingIntent.getActivity(
                context,
                request,
                MainActivity.visit(context, text, true),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
    }
}
