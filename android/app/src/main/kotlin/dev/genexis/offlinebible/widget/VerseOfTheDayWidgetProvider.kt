package dev.genexis.offlinebible.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Typeface
import android.os.Bundle
import android.text.SpannableString
import android.text.Spanned
import android.text.style.StyleSpan
import android.text.style.TypefaceSpan
import android.widget.RemoteViews
import dev.genexis.offlinebible.MainActivity
import dev.genexis.offlinebible.R
import java.util.Calendar

// Gene - Dec, 3, 2026: Android AppWidgetProvider for Verse of the Day with midnight refresh and tap-to-open
class VerseOfTheDayWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_OPEN_VERSE = "dev.genexis.offlinebible.OPEN_VERSE"
        const val EXTRA_BOOK = "widget_book"
        const val EXTRA_CHAPTER = "widget_chapter"
        const val EXTRA_VERSE = "widget_verse"
        const val ACTION_MIDNIGHT_REFRESH = "dev.genexis.offlinebible.WIDGET_MIDNIGHT_REFRESH"
        private const val MIDNIGHT_REQUEST_CODE = 42031

        fun refreshAll(context: Context) {
            val appWidgetManager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, VerseOfTheDayWidgetProvider::class.java)
            val appWidgetIds = appWidgetManager.getAppWidgetIds(component)
            if (appWidgetIds.isEmpty()) return

            for (appWidgetId in appWidgetIds) {
                renderWidget(context, appWidgetManager, appWidgetId)
            }
            scheduleMidnightRefresh(context)
        }

        fun renderWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250)
            val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 120)

            val layoutRes = when {
                minWidth < 210 || minHeight < 110 -> R.layout.widget_verse_small
                minHeight >= 200 -> R.layout.widget_verse_large
                else -> R.layout.widget_verse_medium
            }

            val snapshot = VerseWidgetStore.loadTodaySnapshot(context)
            val entry = snapshot.entry
            val appearance = snapshot.appearance
            val views = RemoteViews(context.packageName, layoutRes)

            views.setInt(R.id.widget_bg, "setColorFilter", appearance.backgroundColor)
            views.setInt(R.id.widget_icon, "setColorFilter", appearance.accentColor)
            views.setTextColor(R.id.widget_header, appearance.accentColor)
            views.setTextColor(R.id.widget_verse_text, appearance.primaryTextColor)
            views.setTextColor(R.id.widget_reference, appearance.accentColor)

            val quoted = "\"${entry.text}\""
            val styledVerse = SpannableString(quoted).apply {
                setSpan(
                    TypefaceSpan(if (appearance.isSerif) "serif" else "sans-serif"),
                    0,
                    length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                )
                setSpan(
                    StyleSpan(Typeface.ITALIC),
                    0,
                    length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                )
            }
            views.setTextViewText(R.id.widget_verse_text, styledVerse)
            views.setTextViewText(R.id.widget_reference, entry.ref)

            if (layoutRes != R.layout.widget_verse_small) {
                views.setTextViewText(R.id.widget_translation, appearance.translation)
                views.setTextColor(R.id.widget_translation, appearance.accentColor)
                views.setInt(R.id.widget_chip_bg, "setColorFilter", appearance.tintColor)
            }

            if (layoutRes == R.layout.widget_verse_large) {
                views.setInt(R.id.widget_accent_bar, "setColorFilter", appearance.accentColor)
                views.setTextColor(R.id.widget_cta, appearance.secondaryTextColor)
            }

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                action = ACTION_OPEN_VERSE
                putExtra(EXTRA_BOOK, entry.book)
                putExtra(EXTRA_CHAPTER, entry.chapter)
                putExtra(EXTRA_VERSE, entry.verse)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val clickPendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, clickPendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        fun scheduleMidnightRefresh(context: Context) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                ?: return
            val nextMidnight = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 5)
                set(Calendar.MILLISECOND, 0)
            }
            val pendingIntent = midnightPendingIntent(context)
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC,
                nextMidnight.timeInMillis,
                pendingIntent,
            )
        }

        private fun cancelMidnightRefresh(context: Context) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                ?: return
            alarmManager.cancel(midnightPendingIntent(context))
        }

        private fun midnightPendingIntent(context: Context): PendingIntent {
            val intent = Intent(context, VerseOfTheDayWidgetProvider::class.java).apply {
                action = ACTION_MIDNIGHT_REFRESH
            }
            return PendingIntent.getBroadcast(
                context,
                MIDNIGHT_REQUEST_CODE,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        scheduleMidnightRefresh(context)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        cancelMidnightRefresh(context)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            renderWidget(context, appWidgetManager, appWidgetId)
        }
        scheduleMidnightRefresh(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        renderWidget(context, appWidgetManager, appWidgetId)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_MIDNIGHT_REFRESH,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            -> refreshAll(context)
        }
    }
}
