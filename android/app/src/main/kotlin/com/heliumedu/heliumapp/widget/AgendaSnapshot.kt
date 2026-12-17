package com.heliumedu.heliumapp.widget

import android.graphics.Color
import com.heliumedu.heliumapp.HeliumShared
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import org.json.JSONArray
import org.json.JSONObject

/** The snapshot the app writes under [HeliumShared.AGENDA_SNAPSHOT_KEY]; see `AgendaWidgetService` on the Dart side. */
data class AgendaSnapshot(
    val signedIn: Boolean,
    val language: String?,
    val generatedAt: Instant,
    val timeZone: ZoneId,
    val olderOverdueCount: Int,
    val days: Map<LocalDate, AgendaDay>,
    val items: List<AgendaItem>,
) {
    companion object {
        fun parse(json: String): AgendaSnapshot? {
            val root = JSONObject(json)
            if (root.getInt("version") != HeliumShared.AGENDA_SNAPSHOT_VERSION) return null
            return AgendaSnapshot(
                signedIn = root.getBoolean("signedIn"),
                language = if (root.isNull("language")) null else root.getString("language"),
                generatedAt = Instant.parse(root.getString("generatedAt")),
                timeZone = ZoneId.of(root.getString("timeZone")),
                olderOverdueCount = root.getInt("olderOverdueCount"),
                days = root.optJSONObject("days")?.let(AgendaDay::parseAll).orEmpty(),
                items = root.getJSONArray("items").objects().map(AgendaItem::parse),
            )
        }
    }
}

/** A day's names as the app formats them, so the widget never formats dates itself. */
data class AgendaDay(val weekday: String, val date: String) {
    companion object {
        fun parseAll(json: JSONObject): Map<LocalDate, AgendaDay> = json.keys().asSequence().associate { day ->
            val names = json.getJSONObject(day)
            LocalDate.parse(day) to AgendaDay(weekday = names.getString("weekday"), date = names.getString("date"))
        }
    }
}

data class AgendaItem(
    val key: String,
    val title: String,
    val start: Instant,
    val day: LocalDate,
    val timeLabel: String,
    val className: String?,
    val color: Int,
    val completed: Boolean,
    val url: String,
    val completionPending: Boolean = false,
) {
    /** Overdue and not done, or checked off from the widget while its save is still pending. */
    fun isShownOverdue(today: LocalDate) = day.isBefore(today) && (!completed || completionPending)

    companion object {
        fun parse(json: JSONObject) = AgendaItem(
            key = json.getString("key"),
            title = json.getString("title"),
            start = Instant.parse(json.getString("start")),
            day = LocalDate.parse(json.getString("day")),
            timeLabel = json.getString("timeLabel"),
            className = if (json.isNull("className")) null else json.getString("className"),
            color = Color.parseColor(json.getString("color")),
            completed = json.getBoolean("completed"),
            url = json.getString("url"),
            completionPending = !json.isNull("completionPendingSince"),
        )
    }
}

data class AgendaGroup(val kind: Kind, val items: List<AgendaItem>, val olderOverdueCount: Int = 0) {
    enum class Kind { OVERDUE, TODAY, TOMORROW, LATER }
}

internal fun JSONArray.objects(): List<JSONObject> = (0 until length()).map(::getJSONObject)
