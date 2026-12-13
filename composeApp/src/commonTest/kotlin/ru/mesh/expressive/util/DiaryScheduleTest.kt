package ru.mesh.expressive.util

import kotlin.test.*
import kotlinx.datetime.LocalDate
import ru.mesh.expressive.data.model.CustomClubItem
import ru.mesh.expressive.data.model.LessonScheduleItem

class DiaryScheduleTest {
    private val date = LocalDate.parse("2026-12-31")
    private val algebra = LessonScheduleItem(id = "a", subject = "Алгебра", startTime = "09:00", endTime = "09:45")
    private val second = algebra.copy(id = "b", startTime = "09:55", endTime = "10:40", lessonNumber = 2)
    private fun rows(
        day: String = date.toString(),
        week: Map<String, List<LessonScheduleItem>> = emptyMap(),
        clubs: List<CustomClubItem> = emptyList(),
        college: Boolean = false,
        hide: Boolean = false
    ) = diarySchedule(day, date, week, listOf(algebra), listOf(second), clubs, college, hide)

    @Test fun newYearFallback() {
        assertEquals(listOf(algebra), rows())
        assertEquals(listOf(second), rows("2027-01-01"))
        assertTrue(rows("2027-01-02").isEmpty())
    }

    @Test fun confirmedEmptyDay() {
        assertTrue(rows(week = mapOf(date.toString() to emptyList())).isEmpty())
    }

    @Test fun extraActivityFilterKeepsOrderAndNumbers() {
        val day = mapOf(date.toString() to listOf(algebra.copy(source = "AE"), second))
        assertEquals(2, rows(week = day).size)
        assertEquals(second.copy(lessonNumber = 1), rows(week = day, hide = true).single())
    }

    @Test fun pairsOnlyForCollege() {
        val day = mapOf(date.toString() to listOf(algebra, second))
        assertEquals(2, rows(week = day).size)
        assertEquals(listOf(algebra, second), rows(week = day, college = true).single().mergedLessons)
    }

    @Test fun onlyEnabledClubsForSelectedWeekday() {
        val club = CustomClubItem(id = "c", title = "Музыка", daysOfWeek = setOf(4), startTime = "07:00")
        val clubs = listOf(club, club.copy(id = "d", isEnabled = false))
        assertEquals(listOf("Музыка", "Алгебра"), rows(clubs = clubs).map { it.subject })
        assertEquals(listOf(second), rows("2027-01-01", clubs = clubs))
    }
}
