import SwiftUI
import ComposeApp

struct AppearanceSheet: View {
    @ObservedObject var diary: Diary
    private var bridge: ArchiveBridge { diary.bridge }

    var body: some View {
        DetailPage("Вид расписания") {
            Text("Уроки").font(.system(.title3, design: .serif).weight(.medium))
            Toggle("Кабинет", isOn: Binding(get: { bridge.showRoom }, set: { bridge.displayRooms(enabled: $0) }))
            Toggle("Преподаватель", isOn: Binding(get: { bridge.showTeacher }, set: { bridge.displayTeachers(enabled: $0) }))
            Toggle("Замены", isOn: Binding(get: { bridge.showChanges }, set: { bridge.displayChanges(enabled: $0) }))
            Toggle("Скрыть внеурочные занятия", isOn: Binding(get: { bridge.hideActivities }, set: { bridge.hideExtras(enabled: $0) }))
            Divider()
            Toggle("Тактильный отклик", isOn: Binding(get: { bridge.haptics }, set: { bridge.enableHaptics(enabled: $0) }))
            if bridge.photoPath != nil {
                Divider()
                Text("Обои").font(.system(.title3, design: .serif).weight(.medium))
                HStack {
                    Text("Затемнение")
                    Spacer()
                    Text("\(Int((bridge.dim * 100).rounded())) %").monospacedDigit()
                }
                Slider(value: Binding(get: { bridge.dim }, set: { bridge.changeDim(value: $0) }),
                       in: 0...0.9, step: 0.05).accessibilityLabel("Затемнение")
                HStack {
                    Text("Размытие")
                    Spacer()
                    Text("\(Int(bridge.blur.rounded()))").monospacedDigit()
                }
                Slider(value: Binding(get: { bridge.blur }, set: { bridge.changeBlur(value: $0) }),
                       in: 0...50, step: 1).accessibilityLabel("Размытие")
            }
        }.toggleStyle(SwitchToggleStyle(tint: .gray))
    }
}
