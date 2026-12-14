package ru.mesh.expressive

import androidx.compose.ui.window.ComposeUIViewController
import com.russhwolf.settings.Settings
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.*
import kotlinx.datetime.*
import platform.UIKit.UIViewController
import ru.mesh.expressive.data.local.SessionManager
import ru.mesh.expressive.data.model.*
import ru.mesh.expressive.data.repository.MeshRepository
import ru.mesh.expressive.ui.components.computeNextSchoolDayInfo
import ru.mesh.expressive.ui.components.matchesNextSchoolDay
import ru.mesh.expressive.ui.components.matchesToday
import ru.mesh.expressive.ui.platform.platformReadBytesFromUriOrPath
import ru.mesh.expressive.ui.viewmodel.DockSearchResult
import ru.mesh.expressive.ui.viewmodel.MainTab
import ru.mesh.expressive.ui.viewmodel.MeshMainViewModel
import ru.mesh.expressive.util.*

/** Shared by SwiftUI and every embedded Compose route. Never export credentials to the UI. */
class ArchiveBridge {
    // Seed only unset preferences. Keep the existing user's explicit choices.
    private val session = SessionManager(Settings().apply {
        if (!hasKey("visual_style")) putString("visual_style", "MONOCHROME")
        if (!hasKey("is_amoled_dark")) putBoolean("is_amoled_dark", true)
        if (!hasKey("start_tab")) putString("start_tab", "SCHEDULE")
    })
    private val model = MeshMainViewModel(MeshRepository(session), session)
    private val scope = MainScope()
    private var observer: Job? = null
    private var request: Job? = null
    private val loadingWeek = MutableStateFlow(false)
    private val failedWeek = MutableStateFlow(false)

    fun controller(): UIViewController = ComposeUIViewController { ArchiveModule(model) }
    fun exerciseController(): UIViewController = ComposeUIViewController { ArchiveModule(model, exerciseOnly = true) }
    val route get() = model.currentTab.value.name
    val routeTitle get() = tabTitle(model.currentTab.value)
    val grades = ArchiveGrades(model)
    val services = ArchiveServices(model)
    val gpa get() = model.activeGpa.value
    val user get() = model.studentProfile.value
    val children get() = model.childrenList.value
    val meals get() = model.mealsBalance.value
    val attendance get() = model.attendance.value
    val widgets get() = model.dashboardBlocks.value.map { it.name }
    val widgetOptions get() = DashboardBlockType.entries.filter { !it.collegeOnly || model.isCollegeRegion.value }.map { it.name }
    fun widgetTitle(key: String) = DashboardBlockType.valueOf(key).title
    fun showWidget(key: String, enabled: Boolean) = model.toggleDashboardBlockVisibility(DashboardBlockType.valueOf(key), enabled)
    fun moveWidget(index: Int, target: Int) = model.moveDashboardBlock(index, target)
    fun resetWidgets() = model.resetDashboardBlocks()
    val vacations get() = model.vacationPeriods.value
    val averageScope get() = model.dashboardGpaScope.value
    fun changeScope(key: String) = model.setDashboardGpaScope(key)
    val hideCompleted get() = model.hideCompletedHomework.value
    fun hideDone(enabled: Boolean) = model.toggleHideCompletedHomework(enabled)
    fun selectChild(item: ChildProfileSummary) = model.selectChild(item.id)
    fun search(query: String) = model.searchApp(query)
    fun searchRoute(item: DockSearchResult) = item.targetTab.name
    fun follow(item: DockSearchResult) = model.navigateFromSearch(item)
    fun signOut() = model.logout()
    val detailTask get() = model.selectedHomeworkForDetails.value
    val detailLesson get() = model.selectedLessonForDetails.value
    val taskLoading get() = model.isLoadingHomeworkMaterials.value
    val lessonLoading get() = model.isLessonDetailsLoading.value
    val markDetail get() = model.selectedMarkDetailed.value
    val markLoading get() = model.isMarkDetailedLoading.value
    val ranks get() = model.markSubjectRanks.value
    val distribution: List<ArchiveCount> get() {
        val server = markDetail?.classResults?.marksDistributions.orEmpty().mapNotNull { row ->
            val label = row.markValue?.origin ?: row.markValue?.five?.toString() ?: return@mapNotNull null
            label to (row.numberOfStudents ?: return@mapNotNull null)
        }
        val counts = server.ifEmpty {
            ranks.mapNotNull { it.lessonMark?.toString() }.groupingBy { it }.eachCount().toList()
        }
        val total = counts.sumOf { it.second }.coerceAtLeast(1)
        return counts.sortedByDescending { it.first.toIntOrNull() }
            .map { (label, count) -> ArchiveCount(label, count, count.toDouble() / total) }
    }
    val hasExercise get() = model.activeCdzSolve.value != null || model.activeTestExecutionUrl.value != null || model.cdzResultState.value.visible
    val transferMessage get() = model.downloadStatusMessage.value
    val transferring get() = model.isDownloadingFile.value
    private val uploadMessage = MutableStateFlow("")
    private val sending = MutableStateFlow(false)
    val report get() = uploadMessage.value
    val uploading get() = sending.value

    fun taskKey(item: HomeworkItem) = item.id
    fun canDelete(file: HomeworkAttachmentItem) = (file.fileId ?: file.id) != null
    fun dueTasks(range: Int): List<HomeworkItem> = when (range) {
        1 -> assignments.filter { it.matchesToday() }
        2 -> computeNextSchoolDayInfo().let { info -> assignments.filter { it.matchesNextSchoolDay(info) } }
        else -> assignments
    }
    fun taskMaterials(item: HomeworkItem) = ArchiveMaterials(item.teacherFiles, item.testMaterials, item.lessonId, item)
    fun digital(item: HomeworkItem) = item.digital()
    fun canSend(item: HomeworkItem) = (item.homeworkEntryStudentId ?: 0L) > 0L && hasSession
    fun canSendLesson(item: LessonScheduleItem) = item.numericKey() != null && hasSession
    fun retryTask(item: HomeworkItem) = model.openHomeworkDetails(item, forceRefresh = true)
    fun clearTask() = model.closeHomeworkDetails()
    fun clearMark() = model.closeMarkDetails()
    fun clearLesson() = model.closeLessonDetails()
    fun clearReport() { uploadMessage.value = ""; model.clearDownloadStatus() }
    fun removeFile(item: HomeworkItem, file: HomeworkAttachmentItem) {
        val key = item.homeworkEntryStudentId ?: return
        val id = file.fileId ?: file.id ?: return
        if (sending.value || !hasSession) return
        sending.value = true
        scope.launch {
            try {
                val ok = model.repository.deleteHomeworkAttachment(key, id)
                uploadMessage.value = if (ok) "Файл удалён" else "Не удалось удалить файл"
                if (ok) reloadTask(item)
            } finally { sending.value = false }
        }
    }
    private fun reloadTask(item: HomeworkItem) {
        if (detailTask?.id == item.id) assignments.firstOrNull { it.id == item.id }?.let { model.openHomeworkDetails(it) }
    }
    fun submit(path: String, task: HomeworkItem?, lesson: LessonScheduleItem?, finished: () -> Unit) {
        if (sending.value || !hasSession) { finished(); return }
        sending.value = true
        uploadMessage.value = ""
        scope.launch {
            try {
                val (name, data) = platformReadBytesFromUriOrPath(path) ?: error("file")
                val (mime, bytes) = data
                val ok = when {
                    task != null -> model.repository.uploadHomeworkAttachment(
                        task.homeworkEntryStudentId ?: error("assignment"), bytes, name, mime)
                    lesson != null -> model.repository.uploadStudentWorkPhoto(
                        lessonScheduleItemId = lesson.numericKey() ?: error("lesson"),
                        fileName = name, bytes = bytes, mimeType = mime).isSuccess
                    else -> false
                }
                uploadMessage.value = if (ok) "Файл отправлен" else "Не удалось отправить файл"
                if (ok && task != null) reloadTask(task)
                if (ok && lesson != null && detailLesson?.id == lesson.id) openLesson(lesson)
            } catch (_: Exception) {
                uploadMessage.value = "Не удалось загрузить файл"
            } finally { sending.value = false; finished() }
        }
    }
    fun startExercise(item: ArchiveExercise, results: Boolean) {
        if (!item.available || hasExercise) return
        if (results && !item.resultOnly) {
            model.openTestResults(item.url, item.title, item.entry, item.uuid, item.lesson)
        } else {
            model.openTestExecution(item.url, item.title, item.entry, item.uuid, item.lesson, item.type)
        }
    }
    fun endExercise() {
        model.cancelExerciseLaunch()
        if (model.cdzResultState.value.visible) model.closeCdzResult()
        if (model.activeCdzSolve.value != null) model.closeCdzSolve()
        if (model.activeTestExecutionUrl.value != null || openingBrowser) model.closeTestExecution()
    }

    val openingBrowser get() = model.activeTestExecutionTitle.value != null && model.activeTestExecutionUrl.value == null

    val atLogin get() = model.currentTab.value == MainTab.AUTH
    val regionName get() = model.selectedRegion.value.shortName
    val useMosRu get() = model.selectedRegion.value.usesMosRuOAuth
    val webProvider get() = model.selectedRegion.value.isGosuslugiProvider
    val authenticating get() = model.isOAuthLoading.value
    val signInFailed get() = model.oAuthError.value != null
    val hasSession get() = model.isLoggedIn
    fun signIn() = model.startOAuthLogin(useEsia = true)
    fun abortSignIn() = model.resetOAuthState()
    val needsLogin get() = model.showReAuthDialog.value
    val refreshing get() = model.isRefreshing.value
    val offline get() = model.isOffline.value
    val fetching get() = loadingWeek.value
    val failed get() = failedWeek.value
    val college get() = model.isCollegeRegion.value || session.epguIsCollege
    val profileKey get() = model.studentProfile.value.id
    val photoPath get() = model.wallpaperPath.value
    val dim get() = model.wallpaperDim.value
    val blur get() = model.wallpaperBlur.value
    val haptics get() = model.hapticFeedbackEnabled.value
    val amount get() = model.mealsBalance.value.clientBalanceRub
    val hasBalance get() = model.mealsBalance.value != MealsBalance()
    val recent get() = model.recentMarks.value
    val assignments get() = model.homeworkList.value
    val subjects get() = model.subjectSummaries.value
    val showRoom get() = model.showScheduleRoom.value
    val showTeacher get() = model.showScheduleTeacher.value
    val showChanges get() = model.showScheduleReplacement.value
    val hideActivities get() = model.hideExtraActivities.value
    fun displayRooms(enabled: Boolean) = model.toggleShowScheduleRoom(enabled)
    fun displayTeachers(enabled: Boolean) = model.toggleShowScheduleTeacher(enabled)
    fun displayChanges(enabled: Boolean) = model.toggleShowScheduleReplacement(enabled)
    fun hideExtras(enabled: Boolean) = model.toggleHideExtraActivities(enabled)
    fun enableHaptics(enabled: Boolean) = model.toggleHapticFeedback(enabled)
    fun changeDim(value: Float) = model.setWallpaperDim(value)
    fun changeBlur(value: Float) = model.setWallpaperBlur(value)

    fun observe(changed: () -> Unit) {
        observer?.cancel()
        val sources: List<StateFlow<*>> = with(model) {
            listOf(currentTab, selectedRegion, isOAuthLoading, oAuthError,
                showReAuthDialog, isRefreshing, isOffline, loadingWeek, failedWeek,
                studentProfile, mealsBalance, recentMarks, homeworkList, subjectSummaries,
                weekSchedule, scheduleToday, scheduleTomorrow, customClubs, hideExtraActivities,
                showScheduleTeacher, showScheduleRoom, showScheduleReplacement, isCollegeRegion,
                wallpaperPath, wallpaperDim, wallpaperBlur, hapticFeedbackEnabled,
                selectedHomeworkForDetails, selectedLessonForDetails, selectedMarkDetailed,
                isLoadingHomeworkMaterials, isLessonDetailsLoading, isMarkDetailedLoading, markSubjectRanks,
                activeCdzSolve, activeTestExecutionUrl, activeTestExecutionTitle, cdzResultState,
                childrenList, model.classmates, model.attendance,
                eventsFeed, dashboardBlocks, vacationPeriods, dashboardGpaScope, showWeightedGpa,
                periodsSchedules, corePeriods, studyPeriodMode,
                hideCompletedHomework, roundingLimits, uploadMessage, sending,
                isDownloadingFile, downloadStatusMessage, activeGpa, collegeAttestations,
                collegeStudentCard, moskvenokState, circleSearchResults, portfolioAchievements,
                govExams, egeOgeExams, academicClassRanks, rewards, tournaments, softSkillsState,
                workbookState, isTournamentsLoading, isCircleSearching, isClassmatesLoading,
                isEventsFeedLoading, isCollegeStudentCardLoading, isCollegeAttestationLoading,
                tournamentsError, circleSearchError, collegeAttestationError, collegeStudentCardError)
        }
        observer = scope.launch {
            combine(sources.map { source -> source.map { Unit } }) { Unit }.collect { changed() }
        }
    }

    fun stop() = scope.cancel()
    fun refresh() { if (model.isLoggedIn && !refreshing) model.refreshData() }
    fun setPhoto(path: String?) = model.setWallpaper(path)
    fun toggle(key: String) = model.toggleHomework(key)
    fun assignmentText(item: HomeworkItem) = item.description
    fun taskDone(item: HomeworkItem) = item.isDone
    fun dismissLoginPrompt() = model.dismissReAuthDialog()
    fun navigate(route: String) {
        MainTab.entries.firstOrNull { it.name == route }?.let(model::selectTab)
    }
    fun openLesson(item: LessonScheduleItem) = model.openLessonDetails(item)
    fun openTask(item: HomeworkItem) = model.openHomeworkDetails(item)
    fun openMark(item: MarkItem) = model.openMarkDetails(item)
    fun average(item: SubjectSummary): String {
        val result = item.displayedAverage(model.showWeightedGpa.value)
        if (!result.hasValue) return "—"
        val number = ru.mesh.expressive.ui.platform.formatDecimal(result.value, 2)
        return if (result.isPartial) "≈ $number" else number
    }

    fun closeDetails() {
        endExercise()
        if (model.isGiftSendActive.value) model.closeGiftSend()
        model.closeLessonDetails()
        model.closeMarkDetails()
        model.closeHomeworkDetails()
        model.closeMarkCalculator()
    }

    fun loadWeek(start: String, force: Boolean) {
        val monday = LocalDate.parse(start)
        request?.cancel()
        failedWeek.value = false
        loadingWeek.value = false
        if (!model.isLoggedIn || atLogin) return
        val days = (0..6).map { monday.plus(it, DateTimeUnit.DAY).toString() }
        if (!force && days.all { it in model.weekSchedule.value }) return
        request = scope.launch {
            loadingWeek.value = true
            val success = runCatching { model.repository.loadScheduleForDateRange(start, days.last()) }
                .getOrDefault(false)
            ensureActive()
            failedWeek.value = !success
            loadingWeek.value = false
        }
    }

    fun lessons(day: String): List<LessonScheduleItem> {
        val today = Clock.System.now().toLocalDateTime(TimeZone.currentSystemDefault()).date
        return diarySchedule(
            day, today, if (hasSession) model.weekSchedule.value else emptyMap(),
            model.scheduleToday.value, model.scheduleTomorrow.value,
            if (hasSession) model.customClubs.value else emptyList(), college, hideActivities
        )
    }

    fun lessonInfo(item: LessonScheduleItem, day: String) =
        ArchiveLesson(item, item.tasksOn(day, assignments, lessons(day)))
    fun rows(day: String): List<ArchiveLesson> {
        val peers = lessons(day)
        val tasks = assignments
        return peers.map { ArchiveLesson(it, it.tasksOn(day, tasks, peers)) }
    }
}
