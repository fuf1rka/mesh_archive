package ru.mesh.expressive

import ru.mesh.expressive.data.model.*
import ru.mesh.expressive.data.repository.partitionTestAndFileMaterials
import ru.mesh.expressive.data.remote.CdzResultUrl
import ru.mesh.expressive.ui.viewmodel.MeshMainViewModel
import ru.mesh.expressive.util.*

class ArchiveExercise internal constructor(
    val title: String, val result: String, val done: Boolean, val review: Boolean,
    internal val url: String, internal val entry: Long?, internal val uuid: String?,
    internal val lesson: Long?, internal val type: String
) {
    val available get() = url.isNotBlank()
    val resultOnly get() = available && CdzResultUrl.isResultUrl(url)
}

class ArchiveMaterials internal constructor(
    files: List<LessonMaterialItem>, tests: List<LessonMaterialItem>,
    lessonKey: Long?, task: HomeworkItem? = null
) {
    private val normalized = partitionTestAndFileMaterials(files, tests)
    val documents = normalized.first
    val exercises: List<ArchiveExercise> = run {
        val link = task?.digitalTestUrl.orEmpty().trim()
        val items = normalized.second.ifEmpty {
            if (link.isEmpty()) emptyList() else listOf(LessonMaterialItem(title = "Цифровое задание", url = link))
        }
        items.mapIndexed { index, test ->
            val entry = test.homeworkEntryId ?: task?.homeworkEntryId ?: task?.homeworkEntryStudentId ?: task?.id?.toLongOrNull()
            val uuid = test.materialUuid ?: task?.materialRefs?.getOrNull(index)?.uuid
                ?: task?.materialRefs?.singleOrNull()?.uuid
            ArchiveExercise(test.title.ifBlank { "ЦДЗ ${index + 1}" }, test.resultScoreText.orEmpty(),
                test.isDone, test.needsReview, test.url.orEmpty().ifBlank { if (items.size == 1) link else "" },
                entry, uuid, lessonKey, test.typeName)
        }
    }
}

class ArchiveLesson internal constructor(val item: LessonScheduleItem, val tasks: List<HomeworkItem>) {
    val text = item.homeworkText(tasks)
    val materials = ArchiveMaterials(item.fileMaterials, item.testMaterials, item.numericKey())
    val digital = materials.exercises.isNotEmpty() || tasks.any { it.digital() }
    val marks = item.marks.ifEmpty {
        val value = item.rawMark ?: item.mark?.toString() ?: return@ifEmpty emptyList()
        listOf(MarkItem(id = item.markId?.toString().orEmpty(), subject = item.subject, value = item.mark ?: 0,
            rawValue = value, date = item.date, weight = item.markWeight, comment = item.markComment,
            isPoint = item.isPoint, pointDate = item.pointDate, controlFormName = item.markControlForm))
    }
}

internal fun HomeworkItem.digital() = hasDigitalTest || !digitalTestUrl.isNullOrBlank() ||
    testMaterials.isNotEmpty() || partitionTestAndFileMaterials(teacherFiles, testMaterials).second.isNotEmpty()

class ArchiveCount internal constructor(val label: String, val count: Int, val fraction: Double)

class ArchiveGrades internal constructor(private val model: MeshMainViewModel) {
    val weighted get() = model.showWeightedGpa.value
    fun setWeightedMode(enabled: Boolean) = model.toggleShowWeightedGpa(enabled)
    private fun ranges() = DateUtils.resolveStudyPeriods(
        periodsSchedules = model.periodsSchedules.value,
        subjectSummaries = model.subjectSummaries.value,
        periodMode = model.studyPeriodMode.value,
        className = model.studentProfile.value.className,
        corePeriods = model.corePeriods.value
    )
    val periods get() = ranges().map { it.title.trim() }.filter(String::isNotEmpty).distinct()
        .ifEmpty { model.subjectSummaries.value.flatMap { it.periods }.map { it.title.trim() }.filter(String::isNotEmpty).distinct() }

    fun subjectsFor(period: String, form: String): List<SubjectSummary> {
        val range = if (period.isBlank()) null else ranges().firstOrNull { it.title.trim() == period }
        return model.subjectSummaries.value.mapNotNull { subject ->
            val scope = if (period.isBlank()) subject else {
                val p = subject.periods.firstOrNull { it.title.trim().equals(period, true) }
                    ?: subject.periods.firstOrNull { range != null && it.startDate.isNotBlank()
                        && it.startDate == range.startDate && it.endDate == range.endDate }
                val start = range?.startDate?.ifBlank { null } ?: p?.startDate.orEmpty()
                val end = range?.endDate?.ifBlank { null } ?: p?.endDate.orEmpty()
                val dated = start.isNotBlank() && end.isNotBlank()
                val matching = if (!dated) emptyList() else subject.marks.filter {
                    it.date.substringBefore('T') in start..end
                }
                val fromPeriod = p?.marks.orEmpty().filter {
                    !dated || it.date.isBlank() || it.date.substringBefore('T') in start..end
                }
                val marks = (fromPeriod + matching).distinctBy { it.id.ifBlank { "${it.date}:${it.createdAt}:${it.rawValue}:${it.topic}:${it.controlFormName}:${it.weight}" } }
                if (marks.isEmpty() && p == null) return@mapNotNull null
                subject.copy(marks = marks, finalMark = p?.fixedValue, serverAverage = p?.serverAverage,
                    averageMark = p?.average ?: 0.0)
            }
            val selected = scope.marks.filter { form.isBlank() || it.controlFormName?.trim() == form }
                .map { if (it.subject.isBlank()) it.copy(subject = subject.subject, subjectId = subject.subjectId) else it }
            if (form.isNotBlank() && selected.isEmpty()) return@mapNotNull null
            if (form.isBlank()) scope.copy(marks = selected)
            else scope.copy(marks = selected, serverAverage = null, averageMark = 0.0, finalMark = null)
        }
    }

    fun forecast(subject: SubjectSummary, added: List<VirtualMark>, changes: List<ArchiveAdjustment>): SimulationResult {
        val indexed = changes.associateBy { it.index }
        val existing = MarkCalculatorEngine.buildInitialExistingMarks(subject).map { mark ->
            val change = indexed[mark.index] ?: return@map mark
            mark.copy(isExcluded = change.grade == 0, overrideValue = change.grade.takeIf { it > 0 })
        }
        return MarkCalculatorEngine.calculate(subject, existing, added, weighted, model.roundingLimits.value)
    }

    fun hints(result: SimulationResult) = result.goalHints.values.mapNotNull { it.firstOrNull() }

    fun hypothetical(key: Long, grade: Int, factor: Double) = VirtualMark(key, grade, factor)
    fun tenPoint(subject: SubjectSummary) = MarkScale.scaleOf(subject.marks) == GradeScale.TEN
}

class ArchiveAdjustment(val index: Int, val grade: Int)
