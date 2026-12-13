import SwiftUI
import ComposeApp

struct AppearanceSheet: View {
    @ObservedObject var diary: Diary
    @Environment(\.dismiss) private var dismiss
    private var bridge: ArchiveBridge { diary.bridge }

    var body: some View {
        NavigationView {
            Form {
                Section("Уроки") {
                    Toggle("Кабинет", isOn: Binding(get: { bridge.showRoom }, set: { bridge.displayRooms(enabled: $0) }))
                    Toggle("Преподаватель", isOn: Binding(get: { bridge.showTeacher }, set: { bridge.displayTeachers(enabled: $0) }))
                    Toggle("Замены", isOn: Binding(get: { bridge.showChanges }, set: { bridge.displayChanges(enabled: $0) }))
                    Toggle("Скрыть внеурочные занятия", isOn: Binding(get: { bridge.hideActivities }, set: { bridge.hideExtras(enabled: $0) }))
                }
                Section("Навигация") {
                    Toggle("Тактильный отклик", isOn: Binding(get: { bridge.haptics }, set: { bridge.enableHaptics(enabled: $0) }))
                }
                if bridge.photoPath != nil {
                    Section("Обои") {
                        VStack(alignment: .leading) {
                            Text("Затемнение")
                            Slider(value: Binding(get: { bridge.dim }, set: { bridge.changeDim(value: $0) }),
                                   in: 0...0.9, step: 0.05).accessibilityLabel("Затемнение")
                        }
                        VStack(alignment: .leading) {
                            Text("Размытие")
                            Slider(value: Binding(get: { bridge.blur }, set: { bridge.changeBlur(value: $0) }),
                                   in: 0...50, step: 1).accessibilityLabel("Размытие")
                        }
                    }
                }
            }
            .navigationTitle("Вид расписания")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
        .navigationViewStyle(.stack)
        .tint(.gray)
        .preferredColorScheme(.dark)
    }
}
