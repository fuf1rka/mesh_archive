package ru.mesh.expressive

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.Modifier
import androidx.compose.ui.window.ComposeUIViewController
import com.russhwolf.settings.Settings
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.*
import kotlinx.datetime.*
import platform.UIKit.UIViewController
import ru.mesh.expressive.data.local.SessionManager
import ru.mesh.expressive.data.model.*
import ru.mesh.expressive.data.repository.MeshRepository
import ru.mesh.expressive.ui.platform.iosEdgeSwipeBack
import ru.mesh.expressive.ui.viewmodel.MainTab
import ru.mesh.expressive.ui.viewmodel.MeshMainViewModel
import ru.mesh.expressive.util.diarySchedule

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

    fun controller(): UIViewController = ComposeUIViewController {
        Box(Modifier.fillMaxSize().iosEdgeSwipeBack()) { App(model) }
    }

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
                wallpaperPath, wallpaperDim, wallpaperBlur, hapticFeedbackEnabled)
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
    fun calculator(item: SubjectSummary) = model.openMarkCalculator(item)
    fun average(item: SubjectSummary): String {
        val result = item.displayedAverage(model.showWeightedGpa.value)
        if (!result.hasValue) return "—"
        val number = ru.mesh.expressive.ui.platform.formatDecimal(result.value, 2)
        return if (result.isPartial) "≈ $number" else number
    }

    fun closeDetails() {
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
}
