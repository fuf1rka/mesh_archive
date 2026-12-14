package ru.mesh.expressive.util

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import ru.mesh.expressive.data.model.HomeworkItem
import ru.mesh.expressive.data.model.LessonScheduleItem

class DiaryHomeworkTest {
    private val first = LessonScheduleItem(id = "ev_123_1", subjectId = 7L, subject = "Физика")
    private val second = first.copy(id = "ev_124")
    private val day = "2026-12-14"
    private val task = HomeworkItem(id = "a", subjectId = 7L, subject = "Физика",
        description = "§ 14", rawTargetDate = day + "T08:30:00")

    @Test fun explicitLinksDistinguishRepeatedLessons() {
        val linked = task.copy(lessonId = 124L)
        assertEquals(emptyList(), first.tasksOn(day, listOf(linked)))
        assertEquals(listOf(linked), second.tasksOn(day, listOf(linked)))
        assertEquals(123L, first.numericKey())
        assertNull(first.copy(id = "club_123").numericKey())
    }

    @Test fun fallbackUsesTargetDateAndSubject() {
        val other = task.copy(id = "b", subjectId = 8L)
        val later = task.copy(id = "c", rawTargetDate = "2026-12-15", rawDueDate = day)
        val named = task.copy(id = "d", subjectId = 0L, subject = " физика ")
        assertEquals(listOf(task, named), first.tasksOn(day, listOf(task, other, later, named)))
    }

    @Test fun pairIncludesBothPartsWithoutDuplicateText() {
        val pair = first.copy(id = "pair", mergedLessons = listOf(first, second), homework = " § 14 ")
        val a = task.copy(lessonId = 123L)
        val b = task.copy(id = "b", lessonId = 124L, description = "№ 22")
        val matched = pair.tasksOn(day, listOf(a, b, task.copy(lessonId = 125L)))
        assertEquals(listOf(a, b), matched)
        assertEquals("§ 14\n№ 22", pair.homeworkText(matched))
    }

    @Test fun missingDateRequiresSameNonemptyText() {
        val item = task.copy(rawTargetDate = "")
        assertEquals(emptyList(), first.tasksOn(day, listOf(item)))
        assertEquals(listOf(item), first.copy(homework = item.description).tasksOn(day, listOf(item)))
    }

    @Test fun ambiguousDateDoesNotGuessWhichLessonHasTheTest() {
        assertNull(task.matchLesson(listOf(first, second)))
        val withText = second.copy(homework = task.description)
        val peers = listOf(first, withText)
        assertEquals(124L, task.matchLesson(peers)?.numericKey())
        assertEquals(emptyList(), first.tasksOn(day, listOf(task), peers))
        assertEquals(listOf(task), withText.tasksOn(day, listOf(task), peers))
    }
}
