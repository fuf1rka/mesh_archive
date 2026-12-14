import SwiftUI
import ComposeApp

struct DailyOverview: View {
    @ObservedObject var diary: Diary
    @Environment(\.dismiss) private var dismiss
    @State private var edit = false
    @State private var offset = 0
    @State private var selectedLesson: LessonSelection?
    @State private var selectedMark: MarkItem?
    private var bridge: ArchiveBridge { diary.bridge }
    private var day: Date { SchoolDate.shift(SchoolDate.calendar.startOfDay(for: Date()), offset) }

    private func go(_ route: String) {
        let date = day
        diary.afterService = { store in
            if route == "SCHEDULE" { store.day = date }
            store.open(route)
        }
        dismiss()
    }

    var body: some View {
        let widgets = bridge.widgets
        HStack {
            Text(SchoolDate.title(Date())).font(.system(.title3, design: .serif))
            Spacer()
            Button(edit ? "Готово" : "Изменить") { edit.toggle() }
                .font(.subheadline).padding(.horizontal, 14).frame(minHeight: 44).archiveGlass()
        }
        if edit {
            ForEach(widgets.indices, id: \.self) { i in
                let key = widgets[i]
                HStack(spacing: 0) {
                    Button { bridge.showWidget(key: key, enabled: false) } label: {
                        Image(systemName: "minus.circle").frame(width: 44, height: 44)
                    }.accessibilityLabel("Скрыть " + bridge.widgetTitle(key: key))
                    Text(bridge.widgetTitle(key: key))
                    Spacer()
                    Button { bridge.moveWidget(index: Int32(i), target: Int32(i - 1)) } label: {
                        Image(systemName: "chevron.up").frame(width: 44, height: 44)
                    }.disabled(i == 0).accessibilityLabel("Выше")
                    Button { bridge.moveWidget(index: Int32(i), target: Int32(i + 1)) } label: {
                        Image(systemName: "chevron.down").frame(width: 44, height: 44)
                    }.disabled(i + 1 == widgets.count).accessibilityLabel("Ниже")
                }
            }
            ForEach(bridge.widgetOptions.filter { !widgets.contains($0) }, id: \.self) { key in
                Button { bridge.showWidget(key: key, enabled: true) } label: {
                    Label(bridge.widgetTitle(key: key), systemImage: "plus.circle").frame(minHeight: 44)
                }
            }
            QuietAction(label: "Вернуть исходный порядок", symbol: "arrow.counterclockwise") { bridge.resetWidgets() }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(widgets, id: \.self) { key in
                    Divider()
                    widget(key)
                }
                if widgets.isEmpty { Text("Выбери разделы через «Изменить»").foregroundColor(.secondary) }
            }
            .sheet(item: $selectedLesson, onDismiss: { bridge.clearLesson() }) { value in
                LessonSheet(diary: diary, original: value.item, day: day)
            }
            .markSheet(diary: diary, selected: $selectedMark)
        }
    }

    @ViewBuilder private func widget(_ key: String) -> some View {
        let title = bridge.widgetTitle(key: key)
        switch key {
        case "PROFILE_HEADER":
            SectionLink(title: [bridge.user.firstName, bridge.user.lastName, bridge.user.className]
                .filter { !$0.isEmpty }.joined(separator: " "), icon: "person") { go("PROFILE") }
        case "GPA_CARD":
            HStack {
                Button { go("MARKS") } label: {
                    CaptionField(title, bridge.gpa > 0 ? bridge.gpa.formatted(.number.precision(.fractionLength(2))) : "—")
                }
                Spacer()
                Picker("Период", selection: Binding(get: { bridge.averageScope }, set: { bridge.changeScope(key: $0) })) {
                    Text("Год").tag("YEAR")
                    Text("30 дней").tag("MONTH")
                    Text("Четверть").tag("QUARTERS")
                    Text("Триместр").tag("TRIMESTERS")
                }.pickerStyle(.menu)
            }
        case "MEALS_CARD":
            let amount = bridge.hasBalance ? bridge.amount.formatted(.currency(code: "RUB").locale(SchoolDate.ru)) : "—"
            SectionLink(title: title + " · " + amount, icon: "creditcard") { go("MEALS") }
        case "COLLEGE_STUDENT_CARD":
            SectionLink(title: title, icon: "person.crop.rectangle") { go("STUDENT_CARD") }
        case "COLLEGE_GRADEBOOK_CARD":
            SectionLink(title: title, icon: "book") { go("GRADEBOOK") }
        case "RECENT_MARKS":
            SectionLink(title: title, icon: "chart.bar") { go("MARKS") }
            let recent = Array(bridge.recent.prefix(4))
            ForEach(recent.indices, id: \.self) { i in
                MarkRow(item: recent[i]) { selectedMark = recent[i] }
            }
        case "SCHEDULE":
            SectionLink(title: title, icon: "calendar") { go("SCHEDULE") }
            Picker("День", selection: $offset) {
                Text("Сегодня").tag(0)
                Text("Завтра").tag(1)
            }.pickerStyle(.segmented)
            let lessons = bridge.lessons(day: SchoolDate.key(day))
            if lessons.isEmpty { Text("Нет уроков").foregroundColor(.secondary) }
            ForEach(lessons.indices, id: \.self) { i in
                let lesson = lessons[i]
                Button { selectedLesson = LessonSelection(item: lesson) } label: {
                    HStack {
                        Text(lesson.subject).strikethrough(lesson.isCanceled)
                        Spacer()
                        Text(lesson.startTime).monospacedDigit().foregroundColor(.secondary)
                    }.frame(minHeight: 44).contentShape(Rectangle())
                }
            }
        case "HOMEWORK":
            SectionLink(title: title, icon: "book") { go("HOMEWORK") }
            let next = bridge.dueTasks(range: 2).filter { !bridge.taskDone(item: $0) }
            let tasks = Array((next.isEmpty ? bridge.assignments.filter { !bridge.taskDone(item: $0) } : next).prefix(3))
            if tasks.isEmpty { Text("Нет заданий в работе").foregroundColor(.secondary) }
            ForEach(tasks.indices, id: \.self) { i in
                let item = tasks[i]
                Button {
                    diary.afterService = { store in store.select(.homework); store.selectedTask = item }
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.subject).font(.system(.headline, design: .serif))
                        Text(bridge.assignmentText(item: item)).font(.subheadline).foregroundColor(.secondary).lineLimit(2)
                    }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
            }
        case "VACATIONS":
            let periods = bridge.vacations.filter { $0.isCurrent || $0.isUpcoming }
            if periods.isEmpty { CaptionField(title, "Даты пока неизвестны") }
            ForEach(periods.indices, id: \.self) { i in
                let period = periods[i]
                CaptionField(period.title, DiaryDate.label(period.startDate) + " – " + DiaryDate.label(period.endDate))
            }
        default: EmptyView()
        }
    }
}
