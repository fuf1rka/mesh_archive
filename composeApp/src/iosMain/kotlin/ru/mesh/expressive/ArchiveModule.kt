package ru.mesh.expressive

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import ru.mesh.expressive.ui.components.*
import ru.mesh.expressive.ui.platform.LocalContentBottomPadding
import ru.mesh.expressive.ui.platform.PlatformMessages
import ru.mesh.expressive.ui.platform.iosEdgeSwipeBack
import ru.mesh.expressive.ui.screens.GiftSendScreen
import ru.mesh.expressive.ui.theme.*
import ru.mesh.expressive.ui.viewmodel.MeshMainViewModel
import ru.mesh.expressive.ui.viewmodel.MainTab

/** A single feature rendered inside the iOS navigation hierarchy, never the original app shell. */
@Composable
internal fun ArchiveModule(model: MeshMainViewModel, exerciseOnly: Boolean = false) {
    val tab by model.currentTab.collectAsState()
    val gift by model.isGiftSendActive.collectAsState()
    val haptic by model.hapticFeedbackEnabled.collectAsState()
    val spring by model.enableSpringPhysics.collectAsState()
    val scale by model.appFontScale.collectAsState()
    val photo by model.wallpaperPath.collectAsState()
    val dim by model.wallpaperDim.collectAsState()
    val blur by model.wallpaperBlur.collectAsState()
    val hasPhoto = !photo.isNullOrBlank()
    var monet by remember { mutableStateOf(model.sessionManager.isMonetEnabled) }
    val notices = remember { SnackbarHostState() }
    LaunchedEffect(model) {
        PlatformMessages.messages.collect { notices.showSnackbar(it) }
    }
    ThemeRevealHost {
        MeshExpressiveTheme(darkTheme = true, dynamicColor = false, amoledDark = true,
            visualStyle = VISUAL_STYLE_MONOCHROME, appFontScale = scale,
            hasWallpaper = hasPhoto, translucentCards = hasPhoto, cardAlpha = 0.6f) {
            val type = MaterialTheme.typography
            val serif = FontFamily.Serif
            val colors = MaterialTheme.colorScheme.copy(
                surfaceContainer = Color(0xFF101010).copy(alpha = if (hasPhoto) 0.63f else 1f),
                surfaceContainerHigh = Color(0xFF181818).copy(alpha = if (hasPhoto) 0.8f else 1f),
                surfaceVariant = Color(0xFF151515), outlineVariant = Color(0xFF292929)
            )
            MaterialTheme(colorScheme = colors, typography = type.copy(
                headlineLarge = type.headlineLarge.copy(fontFamily = serif),
                headlineMedium = type.headlineMedium.copy(fontFamily = serif),
                headlineSmall = type.headlineSmall.copy(fontFamily = serif),
                titleLarge = type.titleLarge.copy(fontFamily = serif),
                titleMedium = type.titleMedium.copy(fontFamily = serif)
            ), shapes = Shapes(medium = RoundedCornerShape(14.dp), large = RoundedCornerShape(18.dp))) {
                CompositionLocalProvider(
                    LocalContentBottomPadding provides 28.dp,
                    LocalHapticFeedbackEnabled provides haptic,
                    LocalSpringPhysicsEnabled provides spring,
                    ru.mesh.expressive.feature.cdz.LocalArchiveCdzHeader provides true,
                    LocalContentColor provides Color.White
                ) {
                    Box(Modifier.fillMaxSize().background(Color.Black).iosEdgeSwipeBack()) {
                        if (!exerciseOnly) {
                            if (hasPhoto) WallpaperBackground(photo, dim, blur, isDarkTheme = true)
                            when {
                                gift -> GiftSendScreen(viewModel = model)
                                tab in setOf(MainTab.HOMEWORK, MainTab.MARKS, MainTab.SCHEDULE, MainTab.DASHBOARD) -> Unit
                                else -> TabScreenContent(tab, model, monet) {
                                    monet = it
                                    model.sessionManager.isMonetEnabled = it
                                }
                            }
                        }
                        TestExecutionWebViewDialog(model)
                        CdzSolveOverlay(model)
                        CdzResultOverlay(model)
                        SnackbarHost(notices, modifier = Modifier.align(Alignment.BottomCenter))
                    }
                }
            }
        }
    }
}
