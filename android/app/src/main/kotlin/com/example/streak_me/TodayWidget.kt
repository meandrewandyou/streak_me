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
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import java.util.Locale

/** Sent by the midnight alarm; redraws both widget kinds. */
private const val ACTION_REFRESH = "com.example.streak_me.REFRESH_WIDGETS"

/** The one-line widget. It also receives the clock, midnight and language broadcasts. */
class TodayWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray,
    ) {
        refreshTodayWidget(context)
    }

    override fun onDisabled(context: Context) {
        cancelMidnightRefreshIfUnused(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH ||
            intent.action == Intent.ACTION_DATE_CHANGED ||
            intent.action == Intent.ACTION_TIME_CHANGED ||
            intent.action == Intent.ACTION_TIMEZONE_CHANGED ||
            intent.action == Intent.ACTION_LOCALE_CHANGED
        ) {
            refreshTodayWidget(context)
        }
    }
}

/** The one-cell widget: an icon and the waiting count. */
class CompactWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray,
    ) {
        refreshTodayWidget(context)
    }

    override fun onDisabled(context: Context) {
        cancelMidnightRefreshIfUnused(context)
    }
}

/** Redraws every placed widget of both kinds from the saved plan. */
fun refreshTodayWidget(context: Context) {
    val manager = AppWidgetManager.getInstance(context)
    val today = readToday(context)
    val colors = if (widgetIsDark(context)) DarkColors else LightColors
    val lineIds = manager.getAppWidgetIds(
        ComponentName(context, TodayWidgetProvider::class.java),
    )
    for (id in lineIds) {
        manager.updateAppWidget(id, todayWidgetViews(context, id, today, colors))
    }
    val compactIds = manager.getAppWidgetIds(
        ComponentName(context, CompactWidgetProvider::class.java),
    )
    for (id in compactIds) {
        manager.updateAppWidget(id, compactWidgetViews(context, id, today, colors))
    }
    if (lineIds.isNotEmpty() || compactIds.isNotEmpty()) scheduleMidnightRefresh(context)
}

private fun cancelMidnightRefreshIfUnused(context: Context) {
    val manager = AppWidgetManager.getInstance(context)
    val anyLeft = listOf(TodayWidgetProvider::class.java, CompactWidgetProvider::class.java)
        .any { manager.getAppWidgetIds(ComponentName(context, it)).isNotEmpty() }
    if (!anyLeft) {
        context.getSystemService(AlarmManager::class.java)
            ?.cancel(midnightRefresh(context))
    }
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
    val intent = Intent(context, TodayWidgetProvider::class.java).apply {
        action = ACTION_REFRESH
    }
    return PendingIntent.getBroadcast(
        context,
        0,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}

private fun todayWidgetViews(
    context: Context,
    widgetId: Int,
    today: Today,
    colors: WidgetColors,
): RemoteViews {
    val views = RemoteViews(context.packageName, R.layout.today_widget)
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
    views.setTextViewText(
        R.id.today_message,
        todayWidgetLine(inAppLanguage(context), today, colors),
    )
    views.setOnClickPendingIntent(R.id.today_root, openApp(context, widgetId))
    return views
}

/**
 * A flame over the count while streaks wait. Otherwise one mark: a lit check
 * when today is done, an unlit check when nothing is due, and an unlit flame
 * when the plan cannot be read.
 */
private fun compactWidgetViews(
    context: Context,
    widgetId: Int,
    today: Today,
    colors: WidgetColors,
): RemoteViews {
    val views = RemoteViews(context.packageName, R.layout.compact_widget)
    views.setInt(R.id.compact_root, "setBackgroundResource", colors.compactGlass)
    val waiting = today is Today.Waiting
    views.setViewVisibility(R.id.compact_waiting, if (waiting) View.VISIBLE else View.GONE)
    views.setViewVisibility(R.id.compact_mark, if (waiting) View.GONE else View.VISIBLE)
    if (today is Today.Waiting) {
        views.setInt(R.id.compact_flame, "setColorFilter", colors.accentInk)
        views.setTextColor(R.id.compact_count, colors.ink)
        views.setTextViewText(
            R.id.compact_count,
            if (today.count > 99) "99+" else today.count.toString(),
        )
    } else {
        val lit = today is Today.AllDone
        views.setInt(
            R.id.compact_mark,
            "setBackgroundResource",
            if (lit) colors.mark else colors.markOff,
        )
        views.setImageViewResource(
            R.id.compact_mark,
            if (today is Today.Unknown) R.drawable.today_widget_flame else R.drawable.today_widget_check,
        )
        views.setInt(R.id.compact_mark, "setColorFilter", if (lit) colors.onMark else colors.muted)
    }
    val texts = inAppLanguage(context)
    val spoken = when (today) {
        is Today.Waiting -> texts.resources.getQuantityString(
            R.plurals.compact_widget_waiting_spoken,
            today.count,
            today.count,
        )
        Today.AllDone -> texts.getString(R.string.today_widget_done)
        Today.NoStreaks -> texts.getString(R.string.today_widget_none)
        Today.Unknown -> texts.getString(R.string.today_widget_unknown)
    }
    views.setContentDescription(R.id.compact_root, spoken)
    views.setOnClickPendingIntent(R.id.compact_root, openApp(context, widgetId))
    return views
}

private fun openApp(context: Context, widgetId: Int): PendingIntent {
    return PendingIntent.getActivity(
        context,
        widgetId,
        Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        },
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}

/** Colors from `StreakPalette` in lib/theme.dart. */
private class WidgetColors(
    val glass: Int,
    val compactGlass: Int,
    val mark: Int,
    val markOff: Int,
    val onMark: Int,
    val ink: Int,
    val muted: Int,
    val accentInk: Int,
)

private val LightColors = WidgetColors(
    glass = R.drawable.today_widget_glass_light,
    compactGlass = R.drawable.compact_widget_glass_light,
    mark = R.drawable.today_widget_mark_light,
    markOff = R.drawable.today_widget_mark_off_light,
    onMark = 0xFFFFFFFF.toInt(),
    ink = 0xFF14171C.toInt(),
    muted = 0xFF636B78.toInt(),
    accentInk = 0xFF0B7A51.toInt(),
)

private val DarkColors = WidgetColors(
    glass = R.drawable.today_widget_glass_dark,
    compactGlass = R.drawable.compact_widget_glass_dark,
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

private fun readWidgetTheme(context: Context): String = readSetting(context, "theme") ?: "system"

/** [context] with the language chosen in Settings, or as it is to follow the device. */
private fun inAppLanguage(context: Context): Context {
    val language = readSetting(context, "language") ?: return context
    val configuration = Configuration(context.resources.configuration)
    configuration.setLocale(Locale.forLanguageTag(language))
    return context.createConfigurationContext(configuration)
}

private fun readSetting(context: Context, name: String): String? {
    val file = File(context.filesDir, "today_widget.json")
    if (!file.isFile) return null
    return try {
        JSONObject(file.readText()).optString(name).ifEmpty { null }
    } catch (_: Exception) {
        null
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
        Locale.ROOT,
        calendar.get(Calendar.YEAR),
        calendar.get(Calendar.MONTH) + 1,
        calendar.get(Calendar.DAY_OF_MONTH),
    )
}
