package ru.mesh.expressive

import ru.mesh.expressive.ui.platform.formatDecimal
import ru.mesh.expressive.ui.screens.GradebookCategory
import ru.mesh.expressive.ui.viewmodel.MeshMainViewModel

class ArchiveLine internal constructor(
    val title: String, val supporting: String = "", val value: String = "",
    val body: String = ""
)

class ArchiveServices internal constructor(private val model: MeshMainViewModel) {
    fun prepare(route: String): Unit = with(model) {
        if (route == "EVENTS_FEED") markEventsFeedAsRead()
        if (!isLoggedIn) return@with
        when (route) {
            "MOSKVENOK" -> loadMoskvenok()
            "CIRCLES" -> refreshCircles()
            "TOURNAMENTS" -> loadTournaments()
            "WORKBOOK" -> loadWorkbookOverview()
            "EVENTS_FEED" -> refreshEventsFeed()
            "SOFT_SKILLS" -> if (softSkillsState.value.periods.isEmpty()) loadSoftSkills()
            "STUDENT_CARD" -> loadCollegeStudentCard(false)
            "GRADEBOOK" -> GradebookCategory.EXAMS_AND_TESTS.let {
                loadCollegeAttestation(it.cacheKey, it.forms, isCurrentYear = true, forceRefresh = false)
            }
            else -> Unit
        }
        Unit
    }

    fun loading(route: String): Boolean = with(model) {
        when (route) {
            "MOSKVENOK" -> moskvenokState.value.isLoading
            "CIRCLES" -> isCircleSearching.value
            "TOURNAMENTS" -> isTournamentsLoading.value
            "WORKBOOK" -> workbookState.value.isLoading
            "SOFT_SKILLS" -> softSkillsState.value.isLoading
            "EVENTS_FEED" -> isEventsFeedLoading.value
            "STUDENT_CARD" -> isCollegeStudentCardLoading.value
            "GRADEBOOK" -> isCollegeAttestationLoading.value
            "CLASSMATES" -> isClassmatesLoading.value
            else -> isRefreshing.value
        }
    }

    fun errorText(route: String): String? = with(model) {
        when (route) {
            "MOSKVENOK" -> moskvenokState.value.error
            "TOURNAMENTS" -> tournamentsError.value
            "CIRCLES" -> circleSearchError.value
            "SOFT_SKILLS" -> softSkillsState.value.error
            "WORKBOOK" -> workbookState.value.error
            "GRADEBOOK" -> collegeAttestationError.value
            "STUDENT_CARD" -> collegeStudentCardError.value
            else -> null
        }
    }

    fun rows(route: String): List<ArchiveLine> = with(model) {
        when (route) {
            "MEALS" -> mealsBalance.value.transactions.map {
                ArchiveLine(it.title.ifBlank { "Операция" }, it.timestamp,
                    (if (it.isDebit) "−" else "+") + formatDecimal(kotlin.math.abs(it.amountRub), 2) + " ₽")
            }
            "MOSKVENOK" -> moskvenokState.value.snapshot.fields.map { ArchiveLine(it.first, it.second) }
            "EVENTS_FEED" -> eventsFeed.value.map {
                ArchiveLine(it.subjectName.ifBlank { it.category }, listOf(it.actionLabel, it.formattedTime)
                    .filter(String::isNotBlank).joinToString(" · "), it.markValue.orEmpty(), it.description)
            }
            "ATTENDANCE" -> attendance.value.days.filterNot { it.isFuture }.sortedByDescending { it.rawDate }.map {
                ArchiveLine(it.dateFormatted, it.summary, body = listOfNotNull(it.visit?.timeIn, it.visit?.timeOut)
                    .filter(String::isNotBlank).joinToString(" – "))
            }.ifEmpty { attendance.value.visits.map { ArchiveLine(it.date, it.timeIn + " – " + it.timeOut, it.duration) } }
            "CLASSMATES" -> classmates.value.sortedBy { it.lastName }.map {
                ArchiveLine("${it.lastName} ${it.firstName}".trim(), when {
                    it.isCurrentUser -> "Мой профиль"
                    it.isBirthdayToday -> "Сегодня день рождения"
                    else -> ""
                })
            }
            "CIRCLES" -> circleSearchResults.value.map {
                ArchiveLine(it.programmShortName ?: it.programmService ?: "Кружок", it.scheduleOfService.orEmpty(),
                    body = it.description.orEmpty())
            }
            "WORKBOOK" -> workbookState.value.latestWorks.map {
                ArchiveLine(it.subjectName, it.lessonDate)
            }.ifEmpty { workbookState.value.subjects.map { ArchiveLine(it.name) } }
            "PORTFOLIO" -> portfolioAchievements.value.map {
                ArchiveLine(it.title, listOf(it.date, it.category).filter(String::isNotBlank).joinToString(" · "),
                    body = it.description)
            }
            "EXAMS" -> govExams.value.map {
                ArchiveLine(it.name, it.date, it.normalizedMarkValue)
            } + egeOgeExams.value.map { ArchiveLine(it.examName, it.levelName.orEmpty()) }
            "SOFT_SKILLS" -> softSkillsState.value.groups.map {
                ArchiveLine(it.groupName, softSkillsState.value.selectedPeriod?.periodName.orEmpty(),
                    it.averageStudentWeight()?.let { score -> formatDecimal(score, 2) }.orEmpty())
            }
            "RATING" -> academicClassRanks.value.sortedBy { it.rankPlace }.map {
                ArchiveLine(if (it.isCurrentUser) "Мой результат" else it.displayName.ifBlank { "Ученик" },
                    "Место ${it.rankPlace}", formatDecimal(it.averageMark, 2))
            }
            "GIFTS" -> rewards.value.map { ArchiveLine(it.title, value = "${it.costStars} ★", body = it.description.orEmpty()) }
            "TOURNAMENTS" -> tournaments.value.map { ArchiveLine(it.name, it.datesText, it.statusLabel, it.description) }
            "GRADEBOOK" -> collegeAttestations.value[GradebookCategory.EXAMS_AND_TESTS.cacheKey]?.semesters.orEmpty()
                .flatMap { term -> term.attestationForms.orEmpty().flatMap { form ->
                    form.subjects.orEmpty().map { entry -> ArchiveLine(entry.subjectName.orEmpty(),
                        term.name.orEmpty(), entry.mark?.value?.toString() ?: entry.mark?.description.orEmpty()) }
                } }
            "STUDENT_CARD" -> collegeStudentCard.value?.let {
                listOf(ArchiveLine("Студенческий билет", it.studentCardNumber.orEmpty()),
                    ArchiveLine("Специальность", it.professionSpecialtyName.orEmpty()),
                    ArchiveLine("Действует до", it.studentCardValidUntil.orEmpty()))
            }.orEmpty()
            else -> emptyList()
        }
    }
}
