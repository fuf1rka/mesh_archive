import SwiftUI
import UIKit
import ComposeApp

struct ComposeView: UIViewControllerRepresentable {
    let bridge: ArchiveBridge
    var exercise = false

    func makeUIViewController(context: Context) -> UIViewController {
        exercise ? bridge.exerciseController() : bridge.controller()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

final class Diary: ObservableObject {
    let bridge: ArchiveBridge
    @Published var section = SectionID.schedule
    @Published var expanded = false
    @Published var destination: DiaryDestination?
    var afterService: ((Diary) -> Void)?
    @Published var selectedTask: HomeworkItem?
    @Published var selectedSubject: SubjectSummary?
    @Published var day = Calendar.current.startOfDay(for: Date())
    @Published var wallpaperPicker = false
    @Published var wallpaperMenu = false
    @Published var errorMessage: String?
    private var wasAtLogin: Bool

    init() {
        MainViewControllerKt.setOAuthPresenter(presenter: OAuthPresenter.shared)
        bridge = ArchiveBridge()
        wasAtLogin = bridge.atLogin
        bridge.observe { [weak self] in
            DispatchQueue.main.async { self?.receive() }
        }
    }

    private func receive() {
        if expanded && bridge.route == "DASHBOARD" {
            select(.more)
            destination = .overview
        }
        if expanded, let tab = SectionID.allCases.first(where: { $0 != .more && $0.route == bridge.route }) {
            select(tab)
        }
        if wasAtLogin != bridge.atLogin {
            wasAtLogin = bridge.atLogin
            afterService = nil
            expanded = false
            destination = nil
            selectedTask = nil
            selectedSubject = nil
            section = .schedule
            day = Calendar.current.startOfDay(for: Date())
        }
        objectWillChange.send()
    }

    deinit { bridge.stop() }

    func open(_ route: String) {
        if bridge.atLogin || route == "AUTH" {
            bridge.navigate(route: route)
            return
        }
        if let tab = SectionID.allCases.first(where: { $0 != .more && $0.route == route }) {
            select(tab)
        } else if let page = DiaryDestination(rawValue: route) {
            destination = page
        } else {
            showModule(route)
        }
    }

    func showModule(_ route: String) {
        bridge.navigate(route: route)
        expanded = bridge.route == route
    }

    func select(_ dest: SectionID) {
        if expanded {
            expanded = false
            bridge.closeDetails()
        }
        guard section != dest else { return }
        if bridge.haptics { UISelectionFeedbackGenerator().selectionChanged() }
        section = dest
    }
}

struct ContentView: View {
    @StateObject private var diary = Diary()

    var body: some View {
        Group {
            if diary.bridge.atLogin {
                ArchiveWelcome(diary: diary)
            } else {
                ArchiveHome(diary: diary)
                    .sheet(item: $diary.destination, onDismiss: {
                        let follow = diary.afterService
                        diary.afterService = nil
                        follow?(diary)
                    }) { page in
                        ServicePage(diary: diary, page: page)
                    }
            }
        }
        .environmentObject(diary)
        .preferredColorScheme(.dark)
    }
}
