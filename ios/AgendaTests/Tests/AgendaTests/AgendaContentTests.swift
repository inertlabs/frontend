import XCTest

@testable import Agenda

final class AgendaContentTests: XCTestCase {
  private let amsterdam = "Europe/Amsterdam"
  private let losAngeles = "America/Los_Angeles"
  private let today = "2026-12-16"

  func test_noOverdueSectionWhenNothingIsOverdue() {
    // GIVEN
    let snapshot = snapshotOf(amsterdam, [item("a", today, "14:00", amsterdam)])

    // WHEN
    let content = AgendaContent(snapshot: snapshot, at: at(today, "09:00", amsterdam), strings: .main)

    // THEN
    XCTAssertNil(overdue(content))
    XCTAssertEqual(content.overdueCount, 0)
  }

  func test_showsAllOverdueWhenThreeOrFewer() {
    // GIVEN
    let items = (1...3).map { item("o\($0)", day(today, -$0), "10:00", amsterdam) }

    // WHEN
    let content = AgendaContent(snapshot: snapshotOf(amsterdam, items), at: at(today, "09:00", amsterdam), strings: .main)

    // THEN
    XCTAssertEqual(keys(overdue(content)), ["o1", "o2", "o3"])
    XCTAssertEqual(content.olderOverdueCount, 0)
  }

  func test_showsThreeMostRecentOverdueAndCountsTheRest() {
    // GIVEN
    let items = (1...5).map { item("o\($0)", day(today, -$0), "10:00", amsterdam) }

    // WHEN
    let content = AgendaContent(snapshot: snapshotOf(amsterdam, items), at: at(today, "09:00", amsterdam), strings: .main)

    // THEN
    XCTAssertEqual(keys(overdue(content)), ["o1", "o2", "o3"], "the three most recent overdue items")
    XCTAssertEqual(content.olderOverdueCount, 2)
    XCTAssertEqual(content.overdueCount, 5)
  }

  func test_overdueListsNewestFirstSoCheckingOffTheTopSlidesTheRestUp() {
    // GIVEN
    let items = (1...5).map { item("o\($0)", day(today, -$0), "10:00", amsterdam, completed: $0 == 1) }

    // WHEN
    let content = AgendaContent(snapshot: snapshotOf(amsterdam, items), at: at(today, "09:00", amsterdam), strings: .main)

    // THEN
    XCTAssertEqual(overdue(content)!.items.map(\.key), ["o2", "o3", "o4"])
  }

  func test_completedItemsFromEarlierDaysNeverCountAsOverdue() {
    // GIVEN
    var items = [item("open", day(today, -1), "10:00", amsterdam)]
    items += (2...5).map { item("done\($0)", day(today, -$0), "10:00", amsterdam, completed: true) }

    // WHEN
    let content = AgendaContent(snapshot: snapshotOf(amsterdam, items), at: at(today, "09:00", amsterdam), strings: .main)

    // THEN
    XCTAssertEqual(keys(overdue(content)), ["open"])
    XCTAssertEqual(content.olderOverdueCount, 0)
    XCTAssertFalse(allKeys(content).contains { $0.hasPrefix("done") }, "completed past items appear nowhere")
  }

  func test_itemDueEarlierTodayStaysUnderToday() {
    // GIVEN
    let snapshot = snapshotOf(amsterdam, [item("morning", today, "08:00", amsterdam)])

    // WHEN
    let content = AgendaContent(snapshot: snapshot, at: at(today, "23:30", amsterdam), strings: .main)

    // THEN
    XCTAssertNil(overdue(content))
    XCTAssertEqual(dayGroups(content).map(keys), [["morning"]])
  }

  func test_checkingOffAnOverdueItemRefillsFromOlderOnes() {
    // GIVEN
    let items = (1...5).map { item("o\($0)", day(today, -$0), "10:00", amsterdam, completed: $0 == 1) }

    // WHEN
    let content = AgendaContent(snapshot: snapshotOf(amsterdam, items), at: at(today, "09:00", amsterdam), strings: .main)

    // THEN
    XCTAssertEqual(keys(overdue(content)), ["o2", "o3", "o4"])
    XCTAssertEqual(content.olderOverdueCount, 1)
  }

  func test_checkedOverdueItemKeepsItsSlotWhileItsSaveIsPending() {
    // GIVEN
    var items = (1...5).map { item("o\($0)", day(today, -$0), "10:00", amsterdam, completed: $0 == 1) }
    items[0].completionPendingSince = 1

    // WHEN
    let content = AgendaContent(snapshot: snapshotOf(amsterdam, items), at: at(today, "09:00", amsterdam), strings: .main)

    // THEN
    XCTAssertEqual(keys(overdue(content)), ["o1", "o2", "o3"])
    XCTAssertTrue(overdue(content)!.items.first { $0.key == "o1" }!.completed)
    XCTAssertEqual(content.olderOverdueCount, 2)
    XCTAssertEqual(content.overdueCount, 4, "the checked item no longer counts as overdue")
  }

  func test_todayShowsOpenAndCompletedItemsInTheAppsOrder() {
    // GIVEN
    let items = [
      item("done", today, "09:00", amsterdam, completed: true),
      item("noon", today, "12:00", amsterdam),
      item("late", today, "18:00", amsterdam),
    ]

    // WHEN
    let content = AgendaContent(snapshot: snapshotOf(amsterdam, items), at: at(today, "08:00", amsterdam), strings: .main)

    // THEN
    let todayGroup = dayGroups(content).first
    XCTAssertEqual(todayGroup?.items.map(\.key), ["done", "noon", "late"])
    XCTAssertEqual(todayGroup?.items.first?.completed, true)
  }

  func test_upcomingDaysGroupByDayAndSkipEmptyDays() {
    // GIVEN
    let items = [
      item("tomorrow", day(today, 1), "10:00", amsterdam),
      item("in3a", day(today, 3), "10:00", amsterdam),
      item("in3b", day(today, 3), "15:00", amsterdam),
      item("in5", day(today, 5), "10:00", amsterdam),
    ]

    // WHEN
    let content = AgendaContent(snapshot: snapshotOf(amsterdam, items), at: at(today, "08:00", amsterdam), strings: .main)

    // THEN
    XCTAssertEqual(dayGroups(content).map { $0.items.map(\.key) }, [["tomorrow"], ["in3a", "in3b"], ["in5"]])
    XCTAssertEqual(Set(content.groups.map(\.title)).count, content.groups.count, "one heading per day")
  }

  func test_allDayItemsGroupByTheirDay() {
    // GIVEN
    let items = [
      item("yesterdayAllDay", day(today, -1), "00:00", amsterdam, timeLabel: ""),
      item("todayAllDay", today, "00:00", amsterdam, timeLabel: ""),
    ]

    // WHEN
    let content = AgendaContent(snapshot: snapshotOf(amsterdam, items), at: at(today, "23:59", amsterdam), strings: .main)

    // THEN
    XCTAssertEqual(keys(overdue(content)), ["yesterdayAllDay"])
    XCTAssertEqual(dayGroups(content).map(keys), [["todayAllDay"]])
  }

  func test_staleSnapshotRollsOverAtMidnightWithoutTheApp() {
    // GIVEN
    let items = [
      item("wasToday", today, "21:00", amsterdam),
      item("wasTomorrow", day(today, 1), "10:00", amsterdam),
      item("wasLastInWindow", day(today, 7), "10:00", amsterdam),
    ]
    let snapshot = snapshotOf(amsterdam, items, generatedAt: at(today, "20:00", amsterdam))

    // WHEN
    let content = AgendaContent(snapshot: snapshot, at: at(day(today, 1), "00:05", amsterdam), strings: .main)

    // THEN
    XCTAssertEqual(keys(overdue(content)), ["wasToday"])
    XCTAssertEqual(dayGroups(content).map(keys), [["wasTomorrow"], ["wasLastInWindow"]])
    XCTAssertEqual(content.today, day(today, 1))
  }

  func test_accountZoneDecidesTheDayInAmsterdam() {
    assertAccountZoneDecidesTheDay(amsterdam)
  }

  func test_accountZoneDecidesTheDayInLosAngeles() {
    assertAccountZoneDecidesTheDay(losAngeles)
  }

  func test_dstTransitionDayKeepsWallClockDays() {
    // GIVEN
    let dstEnd = "2026-10-25"
    let items = [
      item("before", dstEnd, "01:30", amsterdam),
      item("after", dstEnd, "23:30", amsterdam),
      item("next", day(dstEnd, 1), "00:30", amsterdam),
    ]

    // WHEN
    let content = AgendaContent(
      snapshot: snapshotOf(amsterdam, items, generatedAt: at(dstEnd, "00:00", amsterdam)),
      at: at(dstEnd, "00:15", amsterdam),
      strings: .main
    )

    // THEN
    XCTAssertEqual(dayGroups(content).map { $0.items.map(\.key) }, [["before", "after"], ["next"]])
  }

  func test_olderSnapshotCountStillAddsToOlderOverdue() {
    // GIVEN
    let items = (1...3).map { item("o\($0)", day(today, -$0), "10:00", amsterdam) }

    // WHEN
    let content = AgendaContent(
      snapshot: snapshotOf(amsterdam, items, olderOverdueCount: 4),
      at: at(today, "09:00", amsterdam),
      strings: .main
    )

    // THEN
    XCTAssertEqual(keys(overdue(content)), ["o1", "o2", "o3"])
    XCTAssertEqual(content.olderOverdueCount, 4)
    XCTAssertEqual(content.overdueCount, 7)
  }

  func test_eachOccurrenceOfARepeatingAssignmentIsItsOwnRow() {
    // GIVEN
    let items = (0...2).map { item("reading_\($0)", day(today, $0), "10:00", amsterdam, title: "Weekly reading") }

    // WHEN
    let content = AgendaContent(snapshot: snapshotOf(amsterdam, items), at: at(today, "08:00", amsterdam), strings: .main)

    // THEN
    XCTAssertEqual(dayGroups(content).map(keys), [["reading_0"], ["reading_1"], ["reading_2"]])
  }

  private func assertAccountZoneDecidesTheDay(_ zone: String, file: StaticString = #filePath, line: UInt = #line) {
    // GIVEN
    let items = [
      item("lastMinuteToday", today, "23:45", zone),
      item("firstMinuteTomorrow", day(today, 1), "00:15", zone),
    ]

    // WHEN
    let content = AgendaContent(snapshot: snapshotOf(zone, items), at: at(today, "23:30", zone), strings: .main)

    // THEN
    XCTAssertEqual(content.today, today, zone, file: file, line: line)
    XCTAssertEqual(
      dayGroups(content).map(keys), [["lastMinuteToday"], ["firstMinuteTomorrow"]], zone, file: file, line: line)
  }

  private func calendar(_ zone: String) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    return calendar
  }

  private func day(_ base: String, _ offset: Int) -> String {
    let utc = calendar("UTC")
    let parts = base.split(separator: "-").map { Int($0)! }
    let date = utc.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2] + offset))!
    let shifted = utc.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", shifted.year!, shifted.month!, shifted.day!)
  }

  private func at(_ dayString: String, _ time: String, _ zone: String) -> Date {
    let date = dayString.split(separator: "-").map { Int($0)! }
    let clock = time.split(separator: ":").map { Int($0)! }
    return calendar(zone).date(
      from: DateComponents(year: date[0], month: date[1], day: date[2], hour: clock[0], minute: clock[1]))!
  }

  private func item(
    _ key: String, _ dayString: String, _ time: String, _ zone: String,
    completed: Bool = false, timeLabel: String? = nil, title: String? = nil
  ) -> AgendaItem {
    AgendaItem(
      key: key,
      title: title ?? key,
      start: at(dayString, time, zone),
      day: dayString,
      timeLabel: timeLabel ?? time,
      className: "Biology",
      color: "#4285F4",
      completed: completed,
      url: URL(string: "https://app.heliumedu.com/planner?id=\(key)")!
    )
  }

  private func snapshotOf(
    _ zone: String, _ items: [AgendaItem], generatedAt: Date? = nil, olderOverdueCount: Int = 0
  ) -> AgendaSnapshot {
    let generated = generatedAt ?? at(today, "07:00", zone)
    var days: [String: AgendaDay] = [:]
    for offset in -40...40 {
      let name = day(today, offset)
      days[name] = AgendaDay(weekday: "Weekday \(name)", date: "Date \(name)")
    }
    return AgendaSnapshot(
      version: HeliumAppGroup.agendaSnapshotVersion,
      signedIn: true,
      language: "en",
      generatedAt: generated,
      timeZone: zone,
      olderOverdueCount: olderOverdueCount,
      days: days,
      items: items.sorted { $0.start < $1.start }
    )
  }

  private func overdue(_ content: AgendaContent) -> AgendaGroup? {
    content.groups.first(where: \.isOverdue)
  }

  private func dayGroups(_ content: AgendaContent) -> [AgendaGroup] {
    content.groups.filter { !$0.isOverdue }
  }

  private func keys(_ group: AgendaGroup?) -> Set<String> {
    Set(group?.items.map(\.key) ?? [])
  }

  private func allKeys(_ content: AgendaContent) -> [String] {
    content.groups.flatMap(\.items).map(\.key)
  }
}
