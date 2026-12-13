import SwiftUI
import ComposeApp

enum SchoolDate {
    static var calendar: Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = .autoupdatingCurrent
        return result
    }
    static let ru = Locale(identifier: "ru_RU")
    static func shift(_ day: Date, _ count: Int) -> Date {
        calendar.date(byAdding: .day, value: count, to: day) ?? day
    }
    static func monday(_ day: Date) -> Date {
        shift(day, -((calendar.component(.weekday, from: day) + 5) % 7))
    }
    static func key(_ day: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    static func title(_ day: Date) -> String {
        let text = day.formatted(.dateTime.locale(ru).weekday(.wide).day().month(.wide))
        return text.prefix(1).uppercased() + text.dropFirst()
    }
    static func minute(_ time: String) -> Int? {
        let bits = time.split(separator: ":")
        guard bits.count >= 2, let h = Int(bits[0]), let m = Int(bits[1]),
              (0...23).contains(h), (0...59).contains(m) else { return nil }
        return h * 60 + m
    }
}

struct ScheduleView: View {
    @ObservedObject var diary: Diary
    @State private var selectedLesson: LessonSelection?
    @State private var pendingDetail: LessonScheduleItem?
    @Environment(\.dynamicTypeSize) private var size
    private var bridge: ArchiveBridge { diary.bridge }
    private var monday: Date { SchoolDate.monday(diary.day) }
    private var weekID: String { SchoolDate.key(monday) + ":" + bridge.profileKey }

    var body: some View {
        VStack(spacing: 8) {
            if size.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) { summary }
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack { summary }
            }
            weekControls
            let lessons = bridge.lessons(day: SchoolDate.key(diary.day))
            if bridge.failed && !bridge.offline {
                Button { bridge.loadWeek(start: SchoolDate.key(monday), force: true) } label: {
                    Label("Не удалось обновить неделю. Повторить", systemImage: "arrow.clockwise")
                        .font(.footnote).padding(.vertical, 10)
                }
            }
            if lessons.isEmpty {
                if bridge.fetching || bridge.refreshing {
                    ProgressView("Загрузка расписания").padding(.top, 40)
                } else {
                    Text(bridge.offline || bridge.failed ? "Нет сохранённых уроков" : "На этот день уроков нет")
                        .foregroundColor(.secondary).padding(.top, 40)
                }
            } else {
                TimelineView(.everyMinute) { context in
                    VStack(spacing: 0) {
                        ForEach(lessons.indices, id: \.self) { i in
                            let lesson = lessons[i]
                            Button {
                                selectedLesson = LessonSelection(item: lesson)
                            } label: {
                                LessonLine(lesson: lesson, bridge: bridge, day: diary.day,
                                           now: context.date, separator: i < lessons.count - 1)
                            }.accessibilityIdentifier("lesson.\(i)")
                        }
                    }
                }
            }
        }
        .task(id: weekID) { bridge.loadWeek(start: SchoolDate.key(monday), force: false) }
        .sheet(item: $selectedLesson, onDismiss: {
            if let item = pendingDetail {
                pendingDetail = nil
                diary.open("SCHEDULE") { bridge.openLesson(item: item) }
            }
        }) { selection in
            LessonSheet(item: selection.item, day: diary.day) {
                pendingDetail = selection.item
                selectedLesson = nil
            }
        }
    }

    @ViewBuilder private var summary: some View {
        Button { diary.open("MEALS") } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Школьная карта").font(.footnote).foregroundColor(.secondary)
                HStack(spacing: 6) {
                    Image(systemName: "creditcard").font(.body)
                    Text(bridge.hasBalance ? bridge.amount.formatted(.currency(code: "RUB").locale(SchoolDate.ru)
                        .precision(.fractionLength(0...2))) : "—")
                        .font(.system(.title2, design: .serif).weight(.semibold))
                        .minimumScaleFactor(0.7)
                }.frame(minHeight: 30)
            }
        }.accessibilityIdentifier("balance")
        if !size.isAccessibilitySize { Spacer(minLength: 4) }
        Button { diary.select(.marks) } label: {
            VStack(alignment: size.isAccessibilitySize ? .leading : .trailing, spacing: 6) {
                Text("Последние оценки").font(.footnote).foregroundColor(.secondary)
                HStack(spacing: 5) {
                    let marks = Array(bridge.recent.prefix(4))
                    if marks.isEmpty { Text("—") }
                    ForEach(marks.indices, id: \.self) { index in
                        GradeBadge(item: marks[index])
                    }
                }.frame(minHeight: 30)
            }
        }.accessibilityIdentifier("recent")
    }

    private func weekStep(_ delta: Int) -> some View {
        Button { diary.day = SchoolDate.shift(diary.day, delta * 7) } label: {
            Image(systemName: delta < 0 ? "chevron.left" : "chevron.right")
                .font(.footnote.weight(.semibold)).frame(width: 40, height: 44).contentShape(Rectangle())
        }.accessibilityLabel(delta < 0 ? "Предыдущая неделя" : "Следующая неделя")
    }

    private var weekControls: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text(SchoolDate.title(diary.day)).font(.system(.headline, design: .serif))
                Spacer(minLength: 4)
                Button("Сегодня") { diary.day = SchoolDate.calendar.startOfDay(for: Date()) }
                    .font(.footnote).foregroundColor(.secondary).frame(minHeight: 44)
                weekStep(-1)
                weekStep(1)
            }
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    let day = SchoolDate.shift(monday, i)
                    let selected = SchoolDate.calendar.isDate(day, inSameDayAs: diary.day)
                    Button { diary.day = day } label: {
                        VStack(spacing: 3) {
                            Text(["Пн","Вт","Ср","Чт","Пт","Сб","Вс"][i])
                                .font(.caption).foregroundColor(selected ? .white : .secondary)
                            Text(String(SchoolDate.calendar.component(.day, from: day))).font(.body.weight(.medium))
                        }
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background { if selected { Capsule().fill(.black.opacity(0.66))
                            .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 0.6)) } }
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel(SchoolDate.title(day))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(4).archiveGlass()
            .simultaneousGesture(DragGesture(minimumDistance: 28).onEnded { v in
                if abs(v.translation.width) > abs(v.translation.height) {
                    diary.day = SchoolDate.shift(diary.day, v.translation.width < 0 ? 7 : -7)
                }
            })
        }
    }
}

private struct LessonSelection: Identifiable {
    let id = UUID()
    let item: LessonScheduleItem
}

private struct LessonSheet: View {
    let item: LessonScheduleItem
    let day: Date
    let more: () -> Void
    @Environment(\.dismiss) private var dismiss

    @ViewBuilder private func field(_ title: String, _ value: String?) -> some View {
        if let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.footnote).foregroundColor(.secondary)
                Text(value).textSelection(.enabled)
            }
            Divider()
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Назад") { dismiss() }.frame(minHeight: 44)
                Spacer()
                Text(SchoolDate.title(day)).font(.subheadline).foregroundColor(.secondary)
            }.padding(.horizontal, 22).padding(.top, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        SubjectSymbol(subject: item.subject)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.subject).font(.system(.title2, design: .serif).bold())
                            Text([item.startTime, item.endTime].filter { !$0.isEmpty }.joined(separator: "–"))
                                .monospacedDigit().foregroundColor(.secondary)
                        }
                    }
                    if item.isCanceled { Text("Урок отменён") }
                    else if item.isReplaced { Text("Замена") }
                    field("Место", [item.room, item.locationInfo ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                    field("Преподаватель", item.teacherName)
                    field("Тема урока", item.topic)
                    field("Домашнее задание", item.homework)
                    field("Оценка", item.rawMark)
                    field("Комментарий", item.markComment)
                    Button(action: more) {
                        Label("Материалы и подробности", systemImage: "doc.text")
                            .frame(maxWidth: .infinity, minHeight: 54).archiveGlass()
                    }.accessibilityIdentifier("lesson.materials")
                }.padding(22)
            }
        }.background(Color.black.ignoresSafeArea()).tint(.white).preferredColorScheme(.dark)
    }
}

private struct LessonLine: View {
    let lesson: LessonScheduleItem
    let bridge: ArchiveBridge
    let day: Date
    let now: Date
    let separator: Bool
    @Environment(\.dynamicTypeSize) var size

    private var remaining: Int? {
        guard !lesson.isCanceled, SchoolDate.calendar.isDate(day, inSameDayAs: now),
              let start = SchoolDate.minute(lesson.startTime), let end = SchoolDate.minute(lesson.endTime) else { return nil }
        let current = SchoolDate.calendar.component(.hour, from: now) * 60 + SchoolDate.calendar.component(.minute, from: now)
        return start <= current && current < end ? end - current : nil
    }
    private var subtitle: String {
        var parts = [String]()
        if lesson.isCanceled { parts.append("Отменён") }
        else if remaining != nil { parts.append("Сейчас") }
        if bridge.showChanges && lesson.isReplaced { parts.append("Замена") }
        if bridge.showRoom && !lesson.room.isEmpty { parts.append(lesson.room) }
        if bridge.showTeacher && !lesson.teacherName.isEmpty { parts.append(lesson.teacherName) }
        if parts.isEmpty { return lesson.topic ?? "Урок \(lesson.lessonNumber)" }
        return parts.joined(separator: " · ")
    }
    private var clock: some View {
        Text([lesson.startTime, lesson.endTime].filter { !$0.isEmpty }.joined(separator: "–"))
            .font(.subheadline.monospacedDigit()).foregroundColor(.secondary).fixedSize()
    }

    var body: some View {
        HStack(spacing: 13) {
            SubjectSymbol(subject: lesson.subject, current: remaining != nil)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(lesson.subject).font(.system(.headline, design: .serif)).strikethrough(lesson.isCanceled)
                    Spacer(minLength: 0)
                    if !size.isAccessibilitySize { clock }
                }
                if size.isAccessibilitySize { clock }
                HStack {
                    Text(subtitle).font(.subheadline).foregroundColor(.secondary)
                    Spacer(minLength: 0)
                    if let remaining {
                        Text("Ещё \(remaining) мин").font(.caption.weight(.medium)).padding(.horizontal, 7)
                            .padding(.vertical, 3).background(.white.opacity(0.13), in: Capsule())
                    }
                }
            }.padding(.vertical, 13).frame(minHeight: 76)
            .overlay(alignment: .bottom) {
                if separator { Rectangle().fill(.white.opacity(0.16)).frame(height: 0.5) }
            }
        }.contentShape(Rectangle())
    }
}
