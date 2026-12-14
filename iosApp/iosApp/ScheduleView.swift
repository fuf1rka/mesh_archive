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
            let lessons = bridge.rows(day: SchoolDate.key(diary.day))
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
                                selectedLesson = LessonSelection(item: lesson.item)
                            } label: {
                                LessonLine(row: lesson, bridge: bridge, day: diary.day,
                                           now: context.date, separator: i < lessons.count - 1)
                            }.accessibilityIdentifier("lesson.\(i)")
                        }
                    }
                }
            }
        }
        .task(id: weekID) { bridge.loadWeek(start: SchoolDate.key(monday), force: false) }
        .sheet(item: $selectedLesson, onDismiss: { bridge.clearLesson() }) { selection in
            LessonSheet(diary: diary, original: selection.item, day: diary.day)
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

struct LessonSelection: Identifiable {
    let id = UUID()
    let item: LessonScheduleItem
}

struct LessonSheet: View {
    @ObservedObject var diary: Diary
    let original: LessonScheduleItem
    let day: Date
    @State private var assignment: HomeworkItem?
    @State private var mark: MarkItem?
    private var bridge: ArchiveBridge { diary.bridge }

    var body: some View {
        let item = bridge.detailLesson ?? original
        let info = bridge.lessonInfo(item: item, day: SchoolDate.key(day))
        let work = item.studentWork?.files ?? []
        DetailPage(SchoolDate.title(day)) {
            SubjectHeading(name: item.subject, detail: [item.startTime, item.endTime].filter { !$0.isEmpty }.joined(separator: "–"))
            if item.isCanceled { Text("Урок отменён") }
            else if item.isReplaced { Text("Замена") }
            CaptionField("Место", [item.room, item.locationInfo ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
            CaptionField("Преподаватель", item.teacherName)
            CaptionField("Тема урока", item.topic)
            Divider()
            CaptionField("Домашнее задание", info.text)
            ForEach(info.tasks.indices, id: \.self) { i in
                let linked = info.tasks[i]
                let number = info.tasks.count > 1 ? " \(i + 1)" : ""
                let test = bridge.digital(item: linked)
                QuietAction(label: (test ? "Открыть ЦДЗ" : "Открыть задание") + number,
                            symbol: test ? "display" : "book") { assignment = linked }
            }
            ExerciseList(diary: diary, materials: info.materials, expected: !info.materials.exercises.isEmpty,
                         loading: bridge.lessonLoading, reload: { bridge.openLesson(item: original) },
                         resume: { bridge.openLesson(item: original) })
            if !info.marks.isEmpty {
                Text("Оценки").font(.headline)
                ForEach(info.marks.indices, id: \.self) { i in
                    MarkRow(item: info.marks[i]) { mark = info.marks[i] }
                }
            }
            if !work.isEmpty {
                Text("Мои работы").font(.headline)
                ForEach(work.indices, id: \.self) { i in
                    ResourceLinkRow(bridge: bridge, name: work[i].fileName, url: work[i].fileUrl)
                }
            }
            TransferView(diary: diary, lesson: item)
        }
        .onAppear { bridge.clearReport(); bridge.openLesson(item: original) }
        .sheet(isPresented: Binding(get: { assignment != nil }, set: { if !$0 { assignment = nil } }),
               onDismiss: { bridge.clearTask(); bridge.openLesson(item: original) }) {
            if let assignment { AssignmentDetail(diary: diary, original: assignment) }
        }
        .markSheet(diary: diary, selected: $mark)
    }
}

private struct LessonLine: View {
    let row: ArchiveLesson
    private var lesson: LessonScheduleItem { row.item }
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
        HStack(alignment: .top, spacing: 13) {
            SubjectSymbol(subject: lesson.subject, current: remaining != nil).padding(.top, 13)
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
                if !row.text.isEmpty || row.digital {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(row.digital ? "ЦДЗ" : "ДЗ").font(.caption.weight(.semibold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(.white.opacity(0.10), in: Capsule())
                        Text(row.text.isEmpty ? "Открыть задание" : row.text)
                            .font(.subheadline).foregroundColor(.white.opacity(0.86))
                            .lineLimit(size.isAccessibilitySize ? nil : 2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }.padding(.vertical, 13).frame(minHeight: 76)
            .overlay(alignment: .bottom) {
                if separator { Rectangle().fill(.white.opacity(0.16)).frame(height: 0.5) }
            }
        }.contentShape(Rectangle())
    }
}
