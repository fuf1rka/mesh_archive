import SwiftUI
import UIKit
import ComposeApp

struct ComposeView: UIViewControllerRepresentable {
    let bridge: ArchiveBridge

    func makeUIViewController(context: Context) -> UIViewController {
        bridge.controller()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

final class Diary: ObservableObject {
    let bridge: ArchiveBridge
    @Published var section = SectionID.schedule
    @Published var expanded = false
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
        if wasAtLogin != bridge.atLogin {
            wasAtLogin = bridge.atLogin
            expanded = false
            section = .schedule
            day = Calendar.current.startOfDay(for: Date())
        }
        objectWillChange.send()
    }

    deinit { bridge.stop() }

    func open(_ route: String, prepare: () -> Void = {}) {
        let leavingLogin = bridge.atLogin
        bridge.navigate(route: route)
        prepare()
        expanded = !leavingLogin && route != "AUTH"
    }

    func select(_ dest: SectionID) {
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
                    .fullScreenCover(isPresented: $diary.expanded, onDismiss: { diary.bridge.closeDetails() }) {
                        VStack(spacing: 0) {
                            HStack {
                                Button { diary.expanded = false } label: {
                                    Label("Назад", systemImage: "chevron.left").frame(minHeight: 44)
                                }
                                Spacer()
                                Text("archivemesh").font(.system(.headline, design: .serif))
                            }.padding(.horizontal).foregroundColor(.white)
                            ComposeView(bridge: diary.bridge).ignoresSafeArea(edges: .bottom)
                        }.background(Color.black.ignoresSafeArea())
                    }
            }
        }
        .preferredColorScheme(.dark)
    }
}
