package ru.mesh.expressive.util

import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.LocalDate
import kotlinx.datetime.plus
import ru.mesh.expressive.data.model.CustomClubItem
import ru.mesh.expressive.data.model.LessonScheduleItem

/** An explicitly empty date wins over the shortcut lists, even on a school day. */
internal fun diarySchedule(
    day: String,
    today: LocalDate,
    week: Map<String, List<LessonScheduleItem>>,
    current: List<LessonScheduleItem>,
    tomorrow: List<LessonScheduleItem>,
    clubs: List<CustomClubItem>,
    college: Boolean,
    hideExtras: Boolean
): List<LessonScheduleItem> {
    val entries = week[day] ?: when (day) {
        today.toString() -> current
        today.plus(1, DateTimeUnit.DAY).toString() -> tomorrow
        else -> emptyList()
    }
    val visible = if (hideExtras) entries.filterNot { it.isExtraActivity }
        .mapIndexed { index, item -> item.copy(lessonNumber = index + 1) } else entries
    val grouped = if (college) CollegeScheduleUtils.mergeConsecutiveCollegePairs(visible) else visible
    return CollegeScheduleUtils.mergeScheduleWithCustomClubs(grouped, day, clubs)
}
