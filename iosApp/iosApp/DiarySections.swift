import SwiftUI
import ComposeApp

struct SubjectSymbol: View {
    let subject: String
    var current = false
    private var style: (String, Color) {
        let s = subject.lowercased()
        let rose = Color(red: 0.84, green: 0.64, blue: 0.65)
        let gold = Color(red: 0.86, green: 0.75, blue: 0.57)
        let steel = Color(red: 0.61, green: 0.74, blue: 0.85)
        let bronze = Color(red: 0.81, green: 0.62, blue: 0.5)
        let lilac = Color(red: 0.73, green: 0.66, blue: 0.84)
        let sage = Color(red: 0.61, green: 0.75, blue: 0.61)
        let teal = Color(red: 0.55, green: 0.75, blue: 0.72)
        switch true {
        case s.contains("русск"): return ("pencil.tip", rose)
        case s.contains("литерат"): return ("book", rose)
        case s.contains("геометр"): return ("triangle", gold)
        case s.contains("алгебр"), s.contains("математ"): return ("function", gold)
        case s.contains("физик"): return ("atom", steel)
        case s.contains("истори"), s.contains("обществ"): return ("building.columns", bronze)
        case s.contains("англ"), s.contains("язык"): return ("character.book.closed", lilac)
        case s.contains("биолог"): return ("leaf", sage)
        case s.contains("географ"): return ("globe.europe.africa", sage)
        case s.contains("хими"): return ("testtube.2", teal)
        case s.contains("информат"): return ("desktopcomputer", teal)
        case s.contains("физичес"), s.contains("спорт"): return ("figure.walk", bronze)
        case s.contains("музык"): return ("music.note", lilac)
        default: return ("graduationcap", steel)
        }
    }

    var body: some View {
        let (icon, tone) = style
        Image(systemName: icon).font(.system(size: 21, weight: .regular)).foregroundColor(tone)
            .frame(width: 50, height: 50)
            .background(LinearGradient(colors: [tone.opacity(0.28), tone.opacity(0.09)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
            .overlay(Circle().strokeBorder(tone.opacity(current ? 1 : 0.12), lineWidth: current ? 1.4 : 0.6))
            .accessibilityHidden(true)
    }
}

struct GradeBadge: View {
    let item: MarkItem
    var body: some View {
        Text(item.rawValue).font(.body.weight(.medium)).lineLimit(1).minimumScaleFactor(0.55)
            .frame(width: 31, height: 31).background(.white.opacity(0.11), in: Circle())
            .accessibilityLabel(item.subject + " " + item.rawValue)
    }
}

private struct SectionLink: View {
    let title: String
    let icon: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.body).frame(width: 27)
                Text(title).font(.system(.body, design: .serif))
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundColor(.secondary)
            }.frame(minHeight: 50).contentShape(Rectangle())
        }
    }
}

struct AssignmentList: View {
    @ObservedObject var diary: Diary
    @State private var activeOnly = false
    private var bridge: ArchiveBridge { diary.bridge }
    private func date(_ item: HomeworkItem) -> String {
        let value = item.rawTargetDate.isEmpty ? item.rawDueDate : item.rawTargetDate
        if !value.isEmpty { return String(value.prefix(10)) }
        let text = item.targetDate.isEmpty ? item.dueDate : item.targetDate
        return text.isEmpty ? "Без даты" : text
    }
    var body: some View {
        let items = bridge.assignments.filter { !activeOnly || !bridge.taskDone(item: $0) }
        let groups = Dictionary(grouping: items, by: date)
        VStack(spacing: 12) {
            Toggle("Только невыполненные", isOn: $activeOnly).tint(.gray)
            if items.isEmpty { Text("Заданий нет").foregroundColor(.secondary).padding() }
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(groups.keys.sorted(), id: \.self) { key in
                    Text(key).font(.headline).padding(.vertical, 12)
                    let tasks = groups[key] ?? []
                    ForEach(tasks.indices, id: \.self) { i in
                        let task = tasks[i]
                        let done = bridge.taskDone(item: task)
                        HStack(alignment: .top, spacing: 4) {
                            Button { bridge.toggle(key: task.id) } label: {
                                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                    .font(.title2).frame(width: 44, height: 44)
                            }.accessibilityLabel(done ? "Вернуть в работу" : "Отметить выполненным")
                            Button {
                                diary.open("HOMEWORK") { bridge.openTask(item: task) }
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(task.subject).font(.system(.headline, design: .serif)).strikethrough(done)
                                    Text(bridge.assignmentText(item: task)).font(.subheadline)
                                        .foregroundColor(.secondary).lineLimit(4)
                                    if task.hasDigitalTest { Label("ЦДЗ", systemImage: "display").font(.caption) }
                                }.padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                        }
                        Divider()
                    }
                }
            }
            SectionLink(title: "Все задания и фильтры", icon: "slider.horizontal.3") { diary.open("HOMEWORK") }
        }
    }
}

struct GradeList: View {
    @ObservedObject var diary: Diary
    @State private var mode = 0
    var body: some View {
        let bridge = diary.bridge
        let recent = bridge.recent
        let subjects = bridge.subjects
        VStack(spacing: 12) {
            Picker("Показать", selection: $mode) {
                Text("Последние").tag(0)
                Text("По предметам").tag(1)
            }.pickerStyle(.segmented)
            if mode == 0 {
                if recent.isEmpty { Text("Пока нет оценок").foregroundColor(.secondary) }
                ForEach(recent.indices, id: \.self) { i in
                    let mark = recent[i]
                    Button { diary.open("MARKS") { bridge.openMark(item: mark) } } label: {
                        HStack(spacing: 12) {
                            SubjectSymbol(subject: mark.subject)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(mark.subject).font(.system(.headline, design: .serif))
                                Text([mark.controlFormName ?? mark.topic, mark.date].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.footnote).foregroundColor(.secondary)
                            }
                            Spacer()
                            GradeBadge(item: mark)
                        }.contentShape(Rectangle())
                    }
                    Divider()
                }
            } else {
                Text("Выбери предмет для расчёта среднего балла").foregroundColor(.secondary).font(.footnote)
                ForEach(subjects.indices, id: \.self) { i in
                    let subject = subjects[i]
                    Button { diary.open("MARKS") { bridge.calculator(item: subject) } } label: {
                        HStack {
                            SubjectSymbol(subject: subject.subject)
                            Text(subject.subject).font(.system(.headline, design: .serif))
                            Spacer()
                            Text(bridge.average(item: subject)).monospacedDigit()
                        }.contentShape(Rectangle())
                    }
                    Divider()
                }
            }
            SectionLink(title: "Все оценки, периоды и фильтры", icon: "slider.horizontal.3") { diary.open("MARKS") }
        }
    }
}

struct DirectoryView: View {
    @ObservedObject var diary: Diary
    private var entries: [(String,String,String)] {
        var links = [
            ("DASHBOARD","Дневник","square.grid.2x2"), ("EVENTS_FEED","Лента событий","bell"),
            ("MEALS","Питание и баланс","fork.knife"), ("MOSKVENOK","Карта «Москвёнок»","creditcard"),
            ("ATTENDANCE","Посещаемость","clock"), ("CLASSMATES","Мой класс","person.2"),
            ("CIRCLES","Кружки и секции","figure.walk"), ("WORKBOOK","Электронная тетрадь","book.closed"),
            ("PORTFOLIO","Портфолио","folder"), ("EXAMS","Экзамены","doc.text"),
            ("SOFT_SKILLS","Учебные навыки","lightbulb"), ("RATING","Рейтинг","chart.bar"),
            ("GIFTS","Подарки и звёзды","gift"), ("TOURNAMENTS","Турниры","star")
        ]
        if diary.bridge.college {
            links += [("GRADEBOOK","Зачётная книжка","book"), ("STUDENT_CARD","Студенческий билет","person.crop.rectangle")]
        }
        links += [("SETTINGS","Настройки","gearshape"), ("AUTH","Авторизация","person.crop.circle")]
        return links
    }
    var body: some View {
        VStack(spacing: 0) {
            SectionLink(title: "Обои", icon: "photo") { diary.wallpaperMenu = true }
            Divider()
            ForEach(entries, id: \.0) { link in
                SectionLink(title: link.1, icon: link.2) { diary.open(link.0) }
                Divider()
            }
        }
    }
}
