package ru.mesh.expressive.util

import ru.mesh.expressive.data.model.HomeworkItem
import ru.mesh.expressive.data.model.LessonScheduleItem

internal fun LessonScheduleItem.numericKey(): Long? =
    id.removePrefix("ev_").substringBefore('_').toLongOrNull()?.takeIf { it > 0 }

private fun LessonScheduleItem.sameSubject(task: HomeworkItem) =
    if (task.subjectId > 0 && subjectId > 0) task.subjectId == subjectId
    else subject.isNotBlank() && subject.trim().equals(task.subject.trim(), true)

internal fun HomeworkItem.matchLesson(candidates: List<LessonScheduleItem>): LessonScheduleItem? {
    val possible = candidates.filter { it.sameSubject(this) }
    val linked = lessonId?.takeIf { it > 0 }
    if (linked != null) return candidates.firstOrNull { it.numericKey() == linked }
    return possible.singleOrNull { !it.homework.isNullOrBlank() && it.homework.trim() == description.trim() }
        ?: possible.singleOrNull()
}

/** An assignment linked to another lesson must never leak across repeated subjects. */
internal fun LessonScheduleItem.tasksOn(
    day: String, all: List<HomeworkItem>, peers: List<LessonScheduleItem> = listOf(this)
): List<HomeworkItem> {
    val keys = (listOf(this) + mergedLessons.orEmpty()).mapNotNull { it.numericKey() }.toSet()
    return all.filter { task ->
        val linked = task.lessonId?.takeIf { it > 0 }
        val date = sequenceOf(task.rawTargetDate, task.rawDueDate, task.targetDate, task.dueDate)
            .map { it.substringBefore("T").trim() }.firstOrNull { it.length == 10 && it[4] == '-' && it[7] == '-' }
        when {
            linked != null && keys.isNotEmpty() -> linked in keys
            !sameSubject(task) -> false
            date != null -> date == day && (peers.size <= 1 || task.matchLesson(peers)?.id == id)
            else -> !homework.isNullOrBlank() && homework.trim() == task.description.trim()
        }
    }
}

internal fun LessonScheduleItem.homeworkText(linked: List<HomeworkItem>): String =
    (listOf(homework.orEmpty()) + linked.map { it.description })
        .map { it.trim() }.filter(String::isNotEmpty).distinct().joinToString("\n")
