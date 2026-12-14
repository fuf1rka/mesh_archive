import SwiftUI
import ComposeApp

enum SectionID: String, CaseIterable {
    case schedule = "Расписание", homework = "ДЗ", marks = "Оценки", more = "Ещё"

    var title: String { self == .homework ? "Домашние задания" : rawValue }
    var symbol: String {
        switch self {
        case .schedule: return "calendar"
        case .homework: return "book"
        case .marks: return "chart.bar"
        case .more: return "ellipsis"
        }
    }

    var route: String {
        switch self {
        case .schedule: return "SCHEDULE"
        case .homework: return "HOMEWORK"
        case .marks: return "MARKS"
        case .more: return "DASHBOARD"
        }
    }
}

private struct ArchiveGlass: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) var solid
    @ViewBuilder func body(content: Content) -> some View {
        if solid {
            content.background(Color(white: 0.14), in: Capsule())
        } else if #available(iOS 26.0, *) {
            content.glassEffect(.clear.tint(.black.opacity(0.135)), in: Capsule())
        } else {
            content.background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.6))
        }
    }
}

extension View {
    func archiveGlass() -> some View { modifier(ArchiveGlass()) }
}

private struct ArchiveDock: View {
    @ObservedObject var diary: Diary
    @Namespace private var glass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize
    var body: some View {
        HStack(spacing: 0) {
            ForEach(SectionID.allCases, id: \.self) { item in
                let selected = diary.expanded ? item == .more : diary.section == item
                Button { diary.select(item) } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.symbol)
                            .symbolVariant(selected ? .fill : .none)
                            .font(.system(size: 22, weight: selected ? .semibold : .regular))
                            .frame(height: 25)
                        if !textSize.isAccessibilitySize {
                            Text(item.rawValue).font(.caption2.weight(.medium))
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                    .shadow(color: .black.opacity(0.65), radius: 3)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background {
                        if selected {
                            Capsule().fill(.black.opacity(0.61))
                                .overlay(Capsule().strokeBorder(.white.opacity(0.15), lineWidth: 0.5))
                                .matchedGeometryEffect(id: "selection", in: glass)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(item.rawValue)
                .accessibilityIdentifier("tab." + item.route)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4).archiveGlass()
        .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82), value: diary.section)
        .padding(.horizontal, 16).frame(maxWidth: 520).padding(.bottom, 4)
    }
}

struct ArchiveHome: View {
    @ObservedObject var diary: Diary
    @State private var appearance = false
    @Environment(\.scenePhase) private var phase
    private var bridge: ArchiveBridge { diary.bridge }

    var body: some View {
        ZStack(alignment: .bottom) {
            ArchiveWallpaper(path: bridge.photoPath, dim: Double(bridge.dim), blur: Double(bridge.blur))
                .ignoresSafeArea()
            if diary.expanded {
                ModuleView(diary: diary).padding(.bottom, 74)
            } else {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    if bridge.offline {
                        Label("Без сети · сохранённые данные", systemImage: "wifi.slash")
                            .font(.footnote).foregroundColor(.secondary)
                    }
                    if bridge.needsLogin {
                        HStack {
                            Button("Войти повторно") {
                                bridge.dismissLoginPrompt()
                                diary.open("AUTH")
                            }
                            Spacer()
                            Button("Позже") { bridge.dismissLoginPrompt() }
                        }.padding().archiveGlass()
                    }
                    switch diary.section {
                    case .schedule: ScheduleView(diary: diary)
                    case .homework: AssignmentList(diary: diary)
                    case .marks: GradeList(diary: diary)
                    case .more: DirectoryView(diary: diary)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 100)
                .frame(maxWidth: 720).frame(maxWidth: .infinity)
            }
            .id(diary.section)
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                let calendar = SchoolDate.calendar
                if calendar.isDateInYesterday(diary.day) { diary.day = calendar.startOfDay(for: Date()) }
                bridge.refresh()
            }
            .refreshable {
                bridge.refresh()
                if diary.section == .schedule {
                    bridge.loadWeek(start: SchoolDate.key(SchoolDate.monday(diary.day)), force: true)
                }
                for _ in 0..<120 {
                    if Task.isCancelled || !(bridge.refreshing || bridge.fetching) { break }
                    try? await Task.sleep(nanoseconds: 100_000_000)
                }
            }
            }
            ArchiveDock(diary: diary)
        }
        .buttonStyle(.plain)
        .foregroundColor(.white)
        .tint(.white)
        .onChange(of: phase) { value in
            if value == .active { diary.objectWillChange.send() }
        }
        .confirmationDialog("Обои", isPresented: $diary.wallpaperMenu, titleVisibility: .visible) {
            Button("Выбрать фото") { diary.wallpaperPicker = true }
            if bridge.photoPath != nil {
                Button("Вернуть чёрный фон", role: .destructive) { diary.removeWallpaper() }
            }
            Button("Отмена", role: .cancel) {}
        }
        .sheet(isPresented: $diary.wallpaperPicker) { WallpaperPicker(diary: diary) }
        .sheet(isPresented: $appearance) { AppearanceSheet(diary: diary) }
        .alert("Не удалось установить обои", isPresented: Binding(
            get: { diary.errorMessage != nil }, set: { if !$0 { diary.errorMessage = nil } }
        )) { Button("OK") {} } message: { Text(diary.errorMessage ?? "") }
    }

    private var header: some View {
        HStack {
            Button { diary.wallpaperMenu = true } label: {
                Image(systemName: "photo").frame(width: 44, height: 44).archiveGlass()
            }.accessibilityLabel("Обои")
            Spacer(minLength: 6)
            Text(diary.section.title)
                .font(.system(.title2, design: .serif).weight(.semibold))
                .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 6)
            Menu {
                Button("Вид расписания") { appearance = true }
                Button("Профиль") { diary.open("PROFILE") }
                Button("Настройки") { diary.open("SETTINGS") }
                Button("Дневник") { diary.open("DASHBOARD") }
                Button("Поиск") { diary.open("SEARCH") }
            } label: {
                Image(systemName: "person").frame(width: 44, height: 44).archiveGlass()
            }.accessibilityLabel("Профиль и действия")
        }
    }
}
