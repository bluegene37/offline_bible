package dev.genexis.offlinebible.widget

import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

// Gene - Dec, 3, 2026: SharedPreferences store and date/theme resolver for the Android Verse of the Day widget
data class WidgetVerseEntry(
    val book: String,
    val chapter: Int,
    val verse: Int,
    val ref: String,
    val text: String,
)

data class WidgetAppearance(
    val translation: String,
    val isDark: Boolean,
    val backgroundColor: Int,
    val accentColor: Int,
    val tintColor: Int,
    val primaryTextColor: Int,
    val secondaryTextColor: Int,
    val isSerif: Boolean,
)

data class WidgetSnapshot(
    val entry: WidgetVerseEntry,
    val appearance: WidgetAppearance,
)

object VerseWidgetStore {
    private const val PREFS_NAME = "offline_bible_widget_prefs"
    private const val KEY_PAYLOAD = "votd_payload_json"

    private val defaultEntry = WidgetVerseEntry(
        book = "John",
        chapter = 3,
        verse = 16,
        ref = "John 3:16",
        text = "For God so loved the world, that he gave his only begotten Son, " +
            "that whosoever believeth in him should not perish, but have " +
            "everlasting life.",
    )

    fun savePayload(context: Context, payloadJson: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_PAYLOAD, payloadJson)
            .apply()
    }

    fun loadTodaySnapshot(context: Context): WidgetSnapshot {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_PAYLOAD, null)
        if (raw.isNullOrBlank()) {
            return WidgetSnapshot(
                entry = defaultEntry,
                appearance = resolveAppearance(context, null),
            )
        }

        return try {
            val json = JSONObject(raw)
            val entry = resolveEntry(json)
            val appearance = resolveAppearance(context, json)
            WidgetSnapshot(entry = entry, appearance = appearance)
        } catch (_: Exception) {
            WidgetSnapshot(
                entry = defaultEntry,
                appearance = resolveAppearance(context, null),
            )
        }
    }

    private fun resolveEntry(json: JSONObject): WidgetVerseEntry {
        val entries = json.optJSONObject("entries")
        if (entries != null && entries.length() > 0) {
            val todayKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            entries.optJSONObject(todayKey)?.let { return parseEntry(it) }

            val sortedKeys = ArrayList<String>(entries.length())
            val iter = entries.keys()
            while (iter.hasNext()) {
                sortedKeys.add(iter.next())
            }
            sortedKeys.sort()
            if (sortedKeys.isNotEmpty()) {
                val dayIndex = (Calendar.getInstance().get(Calendar.DAY_OF_YEAR) - 1)
                    .coerceAtLeast(0) % sortedKeys.size
                entries.optJSONObject(sortedKeys[dayIndex])?.let { return parseEntry(it) }
            }
        }

        json.optJSONObject("fallback")?.let { return parseEntry(it) }
        return defaultEntry
    }

    private fun parseEntry(obj: JSONObject): WidgetVerseEntry {
        val book = obj.optString("book", "").trim()
        val chapter = obj.optInt("chapter", 0)
        val verse = obj.optInt("verse", 0)
        val text = obj.optString("text", "").trim()
        val ref = obj.optString("ref", "").trim()
        if (book.isEmpty() || chapter <= 0 || verse <= 0 || text.isEmpty()) {
            return defaultEntry
        }
        return WidgetVerseEntry(
            book = book,
            chapter = chapter,
            verse = verse,
            ref = if (ref.isNotEmpty()) ref else "$book $chapter:$verse",
            text = text,
        )
    }

    private fun resolveAppearance(context: Context, json: JSONObject?): WidgetAppearance {
        val themePref = json?.optString("themePref", "light") ?: "light"
        val systemDark = (context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        val isDark = when (themePref) {
            "dark" -> true
            "light" -> false
            else -> systemDark
        }

        val translation = json?.optString("translation", "KJV")?.ifBlank { "KJV" } ?: "KJV"
        val isSerif = json?.optBoolean("isSerif", false) ?: false

        val bgHex = if (isDark) {
            json?.optString("darkSurfaceHex", "#121212")
        } else {
            json?.optString("lightSurfaceHex", "#FBF9F4")
        }
        val accentHex = if (isDark) {
            json?.optString("darkAccentHex", "#ADC6FF")
        } else {
            json?.optString("lightAccentHex", "#0F52BA")
        }
        val tintHex = if (isDark) {
            json?.optString("darkTintHex", "#242830")
        } else {
            json?.optString("lightTintHex", "#E3ECFA")
        }

        return WidgetAppearance(
            translation = translation,
            isDark = isDark,
            backgroundColor = parseColorOrDefault(bgHex, if (isDark) 0xFF121212.toInt() else 0xFFFBF9F4.toInt()),
            accentColor = parseColorOrDefault(accentHex, if (isDark) 0xFFADC6FF.toInt() else 0xFF0F52BA.toInt()),
            tintColor = parseColorOrDefault(tintHex, if (isDark) 0xFF242830.toInt() else 0xFFE3ECFA.toInt()),
            primaryTextColor = if (isDark) 0xFFF2F2F2.toInt() else 0xFF1A1A1A.toInt(),
            secondaryTextColor = if (isDark) 0xFFA8ADB5.toInt() else 0xFF5F6368.toInt(),
            isSerif = isSerif,
        )
    }

    private fun parseColorOrDefault(hex: String?, fallback: Int): Int {
        if (hex.isNullOrBlank()) return fallback
        return try {
            Color.parseColor(hex)
        } catch (_: IllegalArgumentException) {
            fallback
        }
    }
}
