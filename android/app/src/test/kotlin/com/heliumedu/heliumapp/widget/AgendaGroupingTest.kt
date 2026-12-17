package com.heliumedu.heliumapp.widget

import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime
import java.util.TimeZone
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class AgendaGroupingTest {
    private val amsterdam = ZoneId.of("Europe/Amsterdam")
    private val losAngeles = ZoneId.of("America/Los_Angeles")
    private val today = LocalDate.of(2026, 12, 16)
    private lateinit var deviceZone: TimeZone

    @Before
    fun setUp() {
        deviceZone = TimeZone.getDefault()
        TimeZone.setDefault(TimeZone.getTimeZone("Asia/Tokyo"))
    }

    @After
    fun tearDown() {
        TimeZone.setDefault(deviceZone)
    }

    @Test
    fun test_noOverdueSectionWhenNothingIsOverdue() {
        // GIVEN
        val snapshot = snapshotOf(amsterdam, listOf(item("a", today, "14:00", amsterdam)))

        // WHEN
        val groups = AgendaGrouping.groups(snapshot, at(today, "09:00", amsterdam))

        // THEN
        assertNull(group(groups, AgendaGroup.Kind.OVERDUE))
    }

    @Test
    fun test_showsAllOverdueWhenThreeOrFewer() {
        // GIVEN
        val overdue = (1..3).map { item("o$it", today.minusDays(it.toLong()), "10:00", amsterdam) }
        val snapshot = snapshotOf(amsterdam, overdue)

        // WHEN
        val groups = AgendaGrouping.groups(snapshot, at(today, "09:00", amsterdam))

        // THEN
        val section = group(groups, AgendaGroup.Kind.OVERDUE)!!
        assertEquals(setOf("o1", "o2", "o3"), keys(section))
        assertEquals(0, section.olderOverdueCount)
    }

    @Test
    fun test_showsThreeMostRecentOverdueAndCountsTheRest() {
        // GIVEN
        val overdue = (1..5).map { item("o$it", today.minusDays(it.toLong()), "10:00", amsterdam) }
        val snapshot = snapshotOf(amsterdam, overdue)

        // WHEN
        val groups = AgendaGrouping.groups(snapshot, at(today, "09:00", amsterdam))

        // THEN
        val section = group(groups, AgendaGroup.Kind.OVERDUE)!!
        assertEquals("the three most recent overdue items", setOf("o1", "o2", "o3"), keys(section))
        assertEquals(2, section.olderOverdueCount)
    }

    @Test
    fun test_overdueListsNewestFirstSoCheckingOffTheTopSlidesTheRestUp() {
        // GIVEN
        val overdue = (1..5).map { item("o$it", today.minusDays(it.toLong()), "10:00", amsterdam, completed = it == 1) }

        // WHEN
        val groups = AgendaGrouping.groups(snapshotOf(amsterdam, overdue), at(today, "09:00", amsterdam))

        // THEN
        assertEquals(listOf("o2", "o3", "o4"), group(groups, AgendaGroup.Kind.OVERDUE)!!.items.map { it.key })
    }

    @Test
    fun test_completedItemsFromEarlierDaysNeverCountAsOverdue() {
        // GIVEN
        val items = listOf(
            item("open", today.minusDays(1), "10:00", amsterdam),
            item("done1", today.minusDays(2), "10:00", amsterdam, completed = true),
            item("done2", today.minusDays(3), "10:00", amsterdam, completed = true),
            item("done3", today.minusDays(4), "10:00", amsterdam, completed = true),
            item("done4", today.minusDays(5), "10:00", amsterdam, completed = true),
        )

        // WHEN
        val groups = AgendaGrouping.groups(snapshotOf(amsterdam, items), at(today, "09:00", amsterdam))

        // THEN
        val section = group(groups, AgendaGroup.Kind.OVERDUE)!!
        assertEquals(setOf("open"), keys(section))
        assertEquals(0, section.olderOverdueCount)
        assertFalse("completed past items appear nowhere", allKeys(groups).any { it.startsWith("done") })
    }

    @Test
    fun test_itemDueEarlierTodayStaysUnderToday() {
        // GIVEN
        val snapshot = snapshotOf(amsterdam, listOf(item("morning", today, "08:00", amsterdam)))

        // WHEN
        val groups = AgendaGrouping.groups(snapshot, at(today, "23:30", amsterdam))

        // THEN
        assertEquals(setOf("morning"), keys(group(groups, AgendaGroup.Kind.TODAY)!!))
        assertNull(group(groups, AgendaGroup.Kind.OVERDUE))
    }

    @Test
    fun test_checkingOffAnOverdueItemRefillsFromOlderOnes() {
        // GIVEN
        val overdue = (1..5).map { item("o$it", today.minusDays(it.toLong()), "10:00", amsterdam) }
        val checkedOff = overdue.map { if (it.key == "o1") it.copy(completed = true) else it }

        // WHEN
        val groups = AgendaGrouping.groups(snapshotOf(amsterdam, checkedOff), at(today, "09:00", amsterdam))

        // THEN
        val section = group(groups, AgendaGroup.Kind.OVERDUE)!!
        assertEquals(setOf("o2", "o3", "o4"), keys(section))
        assertEquals(1, section.olderOverdueCount)
    }

    @Test
    fun test_checkedOverdueItemKeepsItsSlotWhileItsSaveIsPending() {
        // GIVEN
        val overdue = (1..5).map { item("o$it", today.minusDays(it.toLong()), "10:00", amsterdam) }
        val pending = overdue.map { if (it.key == "o1") it.copy(completed = true, completionPending = true) else it }

        // WHEN
        val groups = AgendaGrouping.groups(snapshotOf(amsterdam, pending), at(today, "09:00", amsterdam))

        // THEN
        val section = group(groups, AgendaGroup.Kind.OVERDUE)!!
        assertEquals(setOf("o1", "o2", "o3"), keys(section))
        assertTrue("the pending item shows checked", section.items.first { it.key == "o1" }.completed)
        assertEquals(2, section.olderOverdueCount)
    }

    @Test
    fun test_todayShowsOpenAndCompletedItemsInTheAppsOrder() {
        // GIVEN
        val items = listOf(
            item("late", today, "18:00", amsterdam),
            item("done", today, "09:00", amsterdam, completed = true),
            item("noon", today, "12:00", amsterdam),
        )

        // WHEN
        val groups = AgendaGrouping.groups(snapshotOf(amsterdam, items), at(today, "08:00", amsterdam))

        // THEN
        val section = group(groups, AgendaGroup.Kind.TODAY)!!
        assertEquals(listOf("done", "noon", "late"), section.items.map { it.key })
        assertTrue(section.items.first { it.key == "done" }.completed)
    }

    @Test
    fun test_upcomingDaysGroupByDayAndSkipEmptyDays() {
        // GIVEN
        val items = listOf(
            item("tomorrow", today.plusDays(1), "10:00", amsterdam),
            item("in3a", today.plusDays(3), "10:00", amsterdam),
            item("in3b", today.plusDays(3), "15:00", amsterdam),
            item("in5", today.plusDays(5), "10:00", amsterdam),
        )

        // WHEN
        val groups = AgendaGrouping.groups(snapshotOf(amsterdam, items), at(today, "08:00", amsterdam))

        // THEN
        assertEquals(setOf("tomorrow"), keys(group(groups, AgendaGroup.Kind.TOMORROW)!!))
        val later = groups.filter { it.kind == AgendaGroup.Kind.LATER }
        assertEquals("one heading per day with items", 2, later.size)
        assertEquals(listOf("in3a", "in3b"), later[0].items.map { it.key })
        assertEquals(listOf("in5"), later[1].items.map { it.key })
        assertTrue(groups.none { it.items.isEmpty() })
    }

    @Test
    fun test_allDayItemsGroupByTheirDay() {
        // GIVEN
        val items = listOf(
            allDayItem("todayAllDay", today, amsterdam),
            allDayItem("yesterdayAllDay", today.minusDays(1), amsterdam),
        )

        // WHEN
        val groups = AgendaGrouping.groups(snapshotOf(amsterdam, items), at(today, "23:59", amsterdam))

        // THEN
        assertEquals(setOf("todayAllDay"), keys(group(groups, AgendaGroup.Kind.TODAY)!!))
        assertEquals(setOf("yesterdayAllDay"), keys(group(groups, AgendaGroup.Kind.OVERDUE)!!))
    }

    @Test
    fun test_staleSnapshotRollsOverAtMidnightWithoutTheApp() {
        // GIVEN
        val generated = at(today, "20:00", amsterdam)
        val items = listOf(
            item("wasToday", today, "21:00", amsterdam),
            item("wasTomorrow", today.plusDays(1), "10:00", amsterdam),
            item("wasLastInWindow", today.plusDays(7), "10:00", amsterdam),
        )
        val snapshot = snapshotOf(amsterdam, items, generatedAt = generated)

        // WHEN
        val groups = AgendaGrouping.groups(snapshot, at(today.plusDays(1), "00:05", amsterdam))

        // THEN
        assertEquals(setOf("wasToday"), keys(group(groups, AgendaGroup.Kind.OVERDUE)!!))
        assertEquals(setOf("wasTomorrow"), keys(group(groups, AgendaGroup.Kind.TODAY)!!))
        assertEquals(setOf("wasLastInWindow"), keys(groups.single { it.kind == AgendaGroup.Kind.LATER }))
    }

    @Test
    fun test_accountZoneDecidesTheDayInAmsterdam() {
        assertAccountZoneDecidesTheDay(amsterdam)
    }

    @Test
    fun test_accountZoneDecidesTheDayInLosAngeles() {
        assertAccountZoneDecidesTheDay(losAngeles)
    }

    @Test
    fun test_dstTransitionDayKeepsWallClockDays() {
        // GIVEN
        val dstEnd = LocalDate.of(2026, 10, 25)
        val items = listOf(
            item("before", dstEnd, "01:30", amsterdam),
            item("after", dstEnd, "23:30", amsterdam),
            item("next", dstEnd.plusDays(1), "00:30", amsterdam),
        )

        // WHEN
        val groups = AgendaGrouping.groups(snapshotOf(amsterdam, items), at(dstEnd, "00:15", amsterdam))

        // THEN
        assertEquals(listOf("before", "after"), group(groups, AgendaGroup.Kind.TODAY)!!.items.map { it.key })
        assertEquals(setOf("next"), keys(group(groups, AgendaGroup.Kind.TOMORROW)!!))
    }

    @Test
    fun test_olderSnapshotCountStillAddsToOlderOverdue() {
        // GIVEN
        val overdue = (1..3).map { item("o$it", today.minusDays(it.toLong()), "10:00", amsterdam) }
        val snapshot = snapshotOf(amsterdam, overdue, olderOverdueCount = 4)

        // WHEN
        val groups = AgendaGrouping.groups(snapshot, at(today, "09:00", amsterdam))

        // THEN
        val section = group(groups, AgendaGroup.Kind.OVERDUE)!!
        assertEquals(setOf("o1", "o2", "o3"), keys(section))
        assertEquals(4, section.olderOverdueCount)
    }

    @Test
    fun test_eachOccurrenceOfARepeatingAssignmentIsItsOwnRow() {
        // GIVEN
        val occurrences = (0..2).map {
            item("reading_$it", today.plusDays(it.toLong()), "10:00", amsterdam).copy(title = "Weekly reading")
        }

        // WHEN
        val groups = AgendaGrouping.groups(snapshotOf(amsterdam, occurrences), at(today, "08:00", amsterdam))

        // THEN
        assertEquals(setOf("reading_0"), keys(group(groups, AgendaGroup.Kind.TODAY)!!))
        assertEquals(setOf("reading_1"), keys(group(groups, AgendaGroup.Kind.TOMORROW)!!))
        assertEquals(setOf("reading_2"), keys(groups.single { it.kind == AgendaGroup.Kind.LATER }))
    }

    private fun assertAccountZoneDecidesTheDay(zone: ZoneId) {
        // GIVEN
        val items = listOf(
            item("lastMinuteToday", today, "23:45", zone),
            item("firstMinuteTomorrow", today.plusDays(1), "00:15", zone),
        )

        // WHEN
        val groups = AgendaGrouping.groups(snapshotOf(zone, items), at(today, "23:30", zone))

        // THEN
        assertEquals("$zone today", setOf("lastMinuteToday"), keys(group(groups, AgendaGroup.Kind.TODAY)!!))
        assertEquals(
            "$zone tomorrow",
            setOf("firstMinuteTomorrow"),
            keys(group(groups, AgendaGroup.Kind.TOMORROW)!!),
        )
    }

    private fun at(day: LocalDate, time: String, zone: ZoneId): Instant =
        ZonedDateTime.of(day, LocalTime.parse(time), zone).toInstant()

    private fun item(key: String, day: LocalDate, time: String, zone: ZoneId, completed: Boolean = false) = AgendaItem(
        key = key,
        title = key,
        start = at(day, time, zone),
        day = day,
        timeLabel = time,
        className = "Biology",
        color = 0,
        completed = completed,
        url = "https://app.heliumedu.com/planner?id=$key",
    )

    private fun allDayItem(key: String, day: LocalDate, zone: ZoneId) =
        item(key, day, "00:00", zone).copy(timeLabel = "")

    private fun snapshotOf(
        zone: ZoneId,
        items: List<AgendaItem>,
        generatedAt: Instant = at(today, "07:00", zone),
        olderOverdueCount: Int = 0,
    ): AgendaSnapshot {
        val first = generatedAt.atZone(zone).toLocalDate().minusDays(10)
        val days = (0L..30L).associate { first.plusDays(it) to AgendaDay(weekday = "Weekday", date = "Date") }
        return AgendaSnapshot(
            signedIn = true,
            language = "en",
            generatedAt = generatedAt,
            timeZone = zone,
            olderOverdueCount = olderOverdueCount,
            days = days,
            items = items.sortedBy { it.start },
        )
    }

    private fun group(groups: List<AgendaGroup>, kind: AgendaGroup.Kind) = groups.firstOrNull { it.kind == kind }

    private fun keys(group: AgendaGroup) = group.items.map { it.key }.toSet()

    private fun allKeys(groups: List<AgendaGroup>) = groups.flatMap { it.items }.map { it.key }.toSet()
}
