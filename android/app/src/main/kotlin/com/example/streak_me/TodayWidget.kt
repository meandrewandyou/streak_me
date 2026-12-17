package com.example.streak_me

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Typeface
import android.os.Build
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.text.style.StyleSpan
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import java.util.Calendar

class TodayWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray,
    ) {
        for (id in ids) {
            manager.updateAppWidget(id, todayWidgetViews(context, id))
        }
        scheduleMidnightRefresh(context)
    }

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java)
            ?.cancel(midnightRefresh(context))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == Intent.ACTION_DATE_CHANGED ||
            intent.action == Intent.ACTION_TIME_CHANGED ||
            intent.action == Intent.ACTION_TIMEZONE_CHANGED
        ) {
            refreshTodayWidget(context)
        }
    }
}

fun refreshTodayWidget(context: Context) {
    val manager = AppWidgetManager.getInstance(context)
    val ids = manager.getAppWidgetIds(
        ComponentName(context, TodayWidgetProvider::class.java),
    )
    for (id in ids) {
        manager.updateAppWidget(id, todayWidgetViews(context, id))
    }
    if (ids.isNotEmpty()) scheduleMidnightRefresh(context)
}

/** Redraws the widget just after local midnight, when "today" changes. */
private fun scheduleMidnightRefresh(context: Context) {
    val alarms = context.getSystemService(AlarmManager::class.java) ?: return
    val midnight = Calendar.getInstance().apply {
        add(Calendar.DAY_OF_MONTH, 1)
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 5)
        set(Calendar.MILLISECOND, 0)
    }.timeInMillis
    val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
        alarms.canScheduleExactAlarms()
    if (exact) {
        alarms.setExactAndAllowWhileIdle(AlarmManager.RTC, midnight, midnightRefresh(context))
    } else {
        alarms.setAndAllowWhileIdle(AlarmManager.RTC, midnight, midnightRefresh(context))
    }
}

private fun midnightRefresh(context: Context): PendingIntent {
    val ids = AppWidgetManager.getInstance(context).getAppWidgetIds(
        ComponentName(context, TodayWidgetProvider::class.java),
    )
    val intent = Intent(context, TodayWidgetProvider::class.java).apply {
        action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
        putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
    }
    return PendingIntent.getBroadcast(
        context,
        0,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}

private fun todayWidgetViews(context: Context, widgetId: Int): RemoteViews {
    val views = RemoteViews(context.packageName, R.layout.today_widget)
    val colors = if (widgetIsDark(context)) DarkColors else LightColors
    val today = readToday(context)
    val lit = today !is Today.NoStreaks
    views.setInt(R.id.today_root, "setBackgroundResource", colors.glass)
    views.setInt(
        R.id.today_mark,
        "setBackgroundResource",
        if (lit) colors.mark else colors.markOff,
    )
    views.setImageViewResource(
        R.id.today_mark,
        if (today is Today.AllDone) R.drawable.today_widget_check else R.drawable.today_widget_flame,
    )
    views.setInt(R.id.today_mark, "setColorFilter", if (lit) colors.onMark else colors.muted)
    views.setTextColor(R.id.today_message, colors.ink)
    views.setTextViewText(R.id.today_message, todayWidgetLine(context, today, colors))
    val open = PendingIntent.getActivity(
        context,
        widgetId,
        Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        },
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
    views.setOnClickPendingIntent(R.id.today_root, open)
    return views
}

/** Colors from `StreakPalette` in lib/theme.dart. */
private class WidgetColors(
    val glass: Int,
    val mark: Int,
    val markOff: Int,
    val onMark: Int,
    val ink: Int,
    val muted: Int,
    val accentInk: Int,
)

private val LightColors = WidgetColors(
    glass = R.drawable.today_widget_glass_light,
    mark = R.drawable.today_widget_mark_light,
    markOff = R.drawable.today_widget_mark_off_light,
    onMark = 0xFFFFFFFF.toInt(),
    ink = 0xFF14171C.toInt(),
    muted = 0xFF636B78.toInt(),
    accentInk = 0xFF0B7A51.toInt(),
)

private val DarkColors = WidgetColors(
    glass = R.drawable.today_widget_glass_dark,
    mark = R.drawable.today_widget_mark_dark,
    markOff = R.drawable.today_widget_mark_off_dark,
    onMark = 0xFF042A1B.toInt(),
    ink = 0xFFF1F4F8.toInt(),
    muted = 0xFF98A2B3.toInt(),
    accentInk = 0xFF6FEDB9.toInt(),
)

private fun widgetIsDark(context: Context): Boolean {
    return when (readWidgetTheme(context)) {
        "dark" -> true
        "light" -> false
        else -> {
            val night = context.resources.configuration.uiMode and
                Configuration.UI_MODE_NIGHT_MASK
            night == Configuration.UI_MODE_NIGHT_YES
        }
    }
}

private fun readWidgetTheme(context: Context): String {
    val file = File(context.filesDir, "today_widget.json")
    if (!file.isFile) return "system"
    return try {
        JSONObject(file.readText()).optString("theme", "system")
    } catch (_: Exception) {
        "system"
    }
}

/** What the widget says today. */
private sealed interface Today {
    data class Waiting(val count: Int) : Today
    data object AllDone : Today
    data object NoStreaks : Today

    /** The file is unreadable, or the app's plan ran out with runs still going. */
    data object Unknown : Today
}

/**
 * Today from the plan the app writes on every change: `days` maps
 * `yyyy-MM-dd` to `[due, waiting]`, and `settled` means no streak runs
 * after the last day. No file yet is a fresh install with no streaks.
 */
private fun readToday(context: Context): Today {
    val file = File(context.filesDir, "today_widget.json")
    if (!file.isFile) return Today.NoStreaks
    return try {
        val json = JSONObject(file.readText())
        val day = json.getJSONObject("days").optJSONArray(todayKey())
        when {
            day == null && json.optBoolean("settled") && todayIsAfterPlan(json) -> Today.NoStreaks
            day == null -> Today.Unknown
            day.getInt(0) == 0 -> Today.NoStreaks
            day.getInt(1) == 0 -> Today.AllDone
            else -> Today.Waiting(day.getInt(1))
        }
    } catch (_: Exception) {
        Today.Unknown
    }
}

/** Today is past every day in the plan, not before its first one. */
private fun todayIsAfterPlan(json: JSONObject): Boolean {
    val days = json.getJSONObject("days").keys().asSequence().toList()
    val first = days.minOrNull() ?: return true
    return todayKey() > first
}

/** "Streaks awaiting check-in: N" with N bold in the accent, or a friendlier line. */
private fun todayWidgetLine(context: Context, today: Today, colors: WidgetColors): CharSequence {
    return when (today) {
        Today.Unknown -> context.getString(R.string.today_widget_unknown)
        Today.NoStreaks -> context.getString(R.string.today_widget_none)
        Today.AllDone -> context.getString(R.string.today_widget_done)
        is Today.Waiting -> {
            val count = today.count.toString()
            SpannableStringBuilder(context.getString(R.string.today_widget_waiting))
                .append(" ")
                .apply {
                    val start = length
                    append(count)
                    setSpan(StyleSpan(Typeface.BOLD), start, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    setSpan(
                        ForegroundColorSpan(colors.accentInk),
                        start,
                        length,
                        Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                    )
                    setSpan(RelativeSizeSpan(1.15f), start, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                }
        }
    }
}

private fun todayKey(): String {
    val calendar = Calendar.getInstance()
    return "%04d-%02d-%02d".format(
        calendar.get(Calendar.YEAR),
        calendar.get(Calendar.MONTH) + 1,
        calendar.get(Calendar.DAY_OF_MONTH),
    )
}
