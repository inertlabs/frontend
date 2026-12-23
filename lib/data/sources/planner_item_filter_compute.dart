import 'package:heliumapp/utils/planner_helper.dart';
import 'package:heliumapp/utils/search_helpers.dart';
import 'package:heliumapp/utils/sort_helpers.dart';

/// Lightweight representation of a planner item for [PlannerFilterRules].
/// Contains only the fields needed for filtering and sorting operations.
///
/// Values that need the data source are resolved when the item is built, so both filter
/// passes read the same thing: the category title (embedded category first), completion
/// with any pending check-off, graded and overdue. [start] and [end] are the effective
/// (drag-override-aware) times, so drag-drop positioning matches the order SfCalendar
/// reads from getStartTime.
class FilterableItem {
  final int id;
  final int index;
  final PlannerItemType type;
  final String title;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final bool completed;
  final bool graded;
  final bool overdue;
  final int? courseId;
  final String? categoryTitle;
  final String? ownerId;

  const FilterableItem({
    required this.id,
    required this.index,
    required this.type,
    required this.title,
    required this.start,
    required this.end,
    required this.allDay,
    this.completed = false,
    this.graded = false,
    this.overdue = false,
    this.courseId,
    this.categoryTitle,
    this.ownerId,
  });
}

/// Parameters for filtering planner items
class FilterParams {
  final List<String> filterTypes;
  final List<String> filterCategories;
  final Set<int> selectedCourseIds;
  final Set<String> filterStatuses;
  final String searchQuery;
  final Map<int, bool> completedOverrides;
  final Set<int> selectedExternalCalendarIds;

  const FilterParams({
    required this.filterTypes,
    required this.filterCategories,
    required this.selectedCourseIds,
    required this.filterStatuses,
    required this.searchQuery,
    required this.completedOverrides,
    required this.selectedExternalCalendarIds,
  });
}

/// Input data for the compute function
class FilterComputeInput {
  final List<FilterableItem> items;
  final FilterParams params;

  const FilterComputeInput({required this.items, required this.params});
}

/// The Planner's filter rules. Every filter decision goes through these, so the two
/// filter passes always agree. Add or change a rule here, never in a pass.
///
/// The passes themselves stay separate; don't merge them into one (HE-422):
/// - The background pass ([computeFilteredItems] through `compute()`) runs when filters
///   or items change or a range loads, so filtering a large planner doesn't hang the UI.
/// - The main-thread pass serves callers that need the result within the same frame,
///   which an isolate can't give: drag and resize (`setTimeOverride`) and
///   `resetAppointments` rebuild the calendar before the frame renders, or SfCalendar
///   shows the item in the wrong place or duplicated for a frame; an edited item's
///   in-place update checks it is still shown; Todos lists occurrences.
abstract final class PlannerFilterRules {
  /// Whether [item]'s type is shown by the type filter and, for an external calendar
  /// event, the calendar filter.
  static bool passesTypeFilter(FilterableItem item, FilterParams params) {
    final includeAllTypes = params.filterTypes.isEmpty;
    switch (item.type) {
      case PlannerItemType.homework:
        return includeAllTypes || params.filterTypes.contains(PlannerFilterType.assignments.value);
      case PlannerItemType.event:
        return includeAllTypes || params.filterTypes.contains(PlannerFilterType.events.value);
      case PlannerItemType.courseSchedule:
        return includeAllTypes || params.filterTypes.contains(PlannerFilterType.classSchedules.value);
      case PlannerItemType.external:
        if (!includeAllTypes && !params.filterTypes.contains(PlannerFilterType.externalCalendars.value)) {
          return false;
        }
        if (params.selectedExternalCalendarIds.isEmpty) return true;
        return params.selectedExternalCalendarIds.contains(int.tryParse(item.ownerId ?? ''));
    }
  }

  /// Whether [item] passes the class, category, status and search filters.
  static bool passesFilters(FilterableItem item, FilterParams params) {
    if (params.selectedCourseIds.isNotEmpty) {
      if (item.type == PlannerItemType.homework && item.courseId != null) {
        if (!params.selectedCourseIds.contains(item.courseId)) {
          return false;
        }
      } else if (item.type == PlannerItemType.courseSchedule && item.ownerId != null) {
        // ownerId is the course ID (e.g., "42")
        final courseId = int.tryParse(item.ownerId!);
        if (courseId != null && !params.selectedCourseIds.contains(courseId)) {
          return false;
        }
      }
    }

    if (params.filterCategories.isNotEmpty && item.type == PlannerItemType.homework) {
      final categoryTitle = item.categoryTitle;
      if (categoryTitle == null || categoryTitle.trim().isEmpty) {
        return false;
      }
      if (!params.filterCategories.contains(categoryTitle)) {
        return false;
      }
    }

    // While the student is toggling completion, the item stays visible
    if (params.filterStatuses.isNotEmpty &&
        item.type == PlannerItemType.homework &&
        !params.completedOverrides.containsKey(item.id)) {
      final matches =
          matchesStatusOtherThanOverdue(params.filterStatuses, completed: item.completed, graded: item.graded) ||
          (params.filterStatuses.contains(PlannerFilterStatus.overdue.value) && item.overdue);
      if (!matches) return false;
    }

    if (params.searchQuery.isNotEmpty) {
      if (!SearchHelper.matches(item.title, params.searchQuery)) {
        return false;
      }
    }

    return true;
  }

  /// Whether an assignment matches any status filter in [statuses] other than Overdue.
  static bool matchesStatusOtherThanOverdue(Set<String> statuses, {required bool completed, required bool graded}) {
    return (statuses.contains(PlannerFilterStatus.complete.value) && completed) ||
        (statuses.contains(PlannerFilterStatus.incomplete.value) && !completed) ||
        (statuses.contains(PlannerFilterStatus.graded.value) && graded) ||
        (statuses.contains(PlannerFilterStatus.ungraded.value) && !graded);
  }

  /// The Planner's order, from the shared calendar item comparison in sort_helpers.dart.
  static int compare(FilterableItem a, FilterableItem b) {
    return Sort.comparePlannerItems(
      aType: a.type,
      bType: b.type,
      aAllDay: a.allDay,
      bAllDay: b.allDay,
      aStart: a.start,
      bStart: b.start,
      aEnd: a.end,
      bEnd: b.end,
      aTitle: a.title,
      bTitle: b.title,
      aCourseId: a.courseId,
      bCourseId: b.courseId,
    );
  }
}

/// Top-level function that runs filtering and sorting, on a background isolate through
/// `compute()` or synchronously on the main thread.
/// Returns the indices of items that pass the filter, in sorted order.
List<int> computeFilteredItems(FilterComputeInput input) {
  final params = input.params;
  final filtered =
      input.items
          .where(
            (item) =>
                PlannerFilterRules.passesTypeFilter(item, params) && PlannerFilterRules.passesFilters(item, params),
          )
          .toList()
        ..sort(PlannerFilterRules.compare);
  return filtered.map((item) => item.index).toList();
}
