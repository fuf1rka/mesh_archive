import SwiftUI
import ComposeApp

enum DiaryDestination: String, Identifiable {
    case overview = "DASHBOARD", feed = "EVENTS_FEED", meals = "MEALS", card = "MOSKVENOK"
    case attendance = "ATTENDANCE", classmates = "CLASSMATES", circles = "CIRCLES", workbook = "WORKBOOK"
    case portfolio = "PORTFOLIO", exams = "EXAMS", skills = "SOFT_SKILLS", ranking = "RATING"
    case gifts = "GIFTS", tournaments = "TOURNAMENTS", gradebook = "GRADEBOOK", student = "STUDENT_CARD"
    case profile = "PROFILE", settings = "SETTINGS", search = "SEARCH"

    var id: String { rawValue }
    var info: (title: String, symbol: String, tools: String) {
        switch self {
        case .overview: return ("Дневник", "square.grid.2x2", "")
        case .feed: return ("Лента событий","bell","Фильтры и действия")
        case .meals: return ("Питание и баланс","fork.knife","Меню и заказы")
        case .card: return ("Карта «Москвёнок»","creditcard","Открыть карту и код")
        case .attendance: return ("Посещаемость","clock","Пропуски и справки")
        case .classmates: return ("Мой класс","person.2","Профили и поздравления")
        case .circles: return ("Кружки и секции","figure.walk","Поиск и запись")
        case .workbook: return ("Электронная тетрадь","book.closed","Работы и загрузка фото")
        case .portfolio: return ("Портфолио","folder","Достижения и диагностики")
        case .exams: return ("Экзамены","doc.text","Задания и подготовка")
        case .skills: return ("Учебные навыки","lightbulb","Пройти анкету")
        case .ranking: return ("Рейтинг","chart.bar","Сравнение по предметам")
        case .gifts: return ("Подарки и звёзды","gift","Коллекция и отправка")
        case .tournaments: return ("Турниры","star","Участие и задания")
        case .gradebook: return ("Зачётная книжка","book","Семестры и PDF")
        case .student: return ("Студенческий билет","person.crop.rectangle","Показать билет")
        case .settings: return ("Настройки","gearshape","Дополнительные настройки")
        case .profile: return ("Профиль","person","")
        case .search: return ("Поиск","magnifyingglass","")
        }
    }
}

struct DirectoryView: View {
    @ObservedObject var diary: Diary
    private func group(_ title: String, _ pages: [DiaryDestination]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.footnote.weight(.medium)).foregroundColor(.secondary).padding(.bottom, 6)
            ForEach(pages) { page in
                SectionLink(title: page.info.title, icon: page.info.symbol) { diary.destination = page }
                Divider().padding(.leading, 41)
            }
        }
    }

    var body: some View {
        let user = diary.bridge.user
        VStack(alignment: .leading, spacing: 20) {
            Button { diary.destination = .profile } label: {
                HStack(spacing: 12) {
                    Image(systemName: "person.crop.circle").font(.largeTitle).frame(width: 50, height: 50).archiveGlass()
                    VStack(alignment: .leading) {
                        Text([user.firstName, user.lastName].filter { !$0.isEmpty }.joined(separator: " "))
                            .font(.system(.title3, design: .serif).weight(.medium))
                        Text(user.className).font(.footnote).foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundColor(.secondary).font(.caption)
                }.contentShape(Rectangle())
            }
            Button { diary.destination = .search } label: {
                HStack { Image(systemName: "magnifyingglass"); Text("Поиск по дневнику"); Spacer() }
                    .foregroundColor(.secondary).padding(.horizontal, 15).frame(minHeight: 44).archiveGlass()
            }
            group("Каждый день", [.overview,.feed,.meals,.card,.attendance])
            group("Учёба", [.workbook,.portfolio,.exams,.skills] + (diary.bridge.college ? [.gradebook,.student] : []))
            group("Школа", [.classmates,.circles,.ranking,.gifts,.tournaments])
            group("Приложение", [.settings])
            SectionLink(title: "Обои", icon: "photo") { diary.wallpaperMenu = true }
        }
    }
}

struct ModuleView: View {
    @ObservedObject var diary: Diary
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { diary.select(diary.section) } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44).archiveGlass()
                }.accessibilityLabel("Назад")
                Spacer()
                Text(diary.bridge.routeTitle).font(.system(.headline, design: .serif))
                    .multilineTextAlignment(.center)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }.padding(.horizontal, 16).padding(.vertical, 6)
            ComposeView(bridge: diary.bridge).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct ServicePage: View {
    @ObservedObject var diary: Diary
    let page: DiaryDestination
    @Environment(\.dismiss) private var dismiss
    @State private var appearance = false
    @State private var query = ""
    @State private var logout = false
    @State private var expandedRows: Set<Int> = []
    private var bridge: ArchiveBridge { diary.bridge }
    private var user: StudentProfile { bridge.user }

    private func closeThen(_ action: @escaping (Diary) -> Void) {
        diary.afterService = action
        dismiss()
    }

    var body: some View {
        DetailPage(page.info.title) {
            switch page {
            case .profile: profile
            case .settings: settings
            case .search: search
            case .overview: DailyOverview(diary: diary)
            default:
                summary
                QuietAction(label: page.info.tools, symbol: page.info.symbol) {
                    closeThen { $0.showModule(page.rawValue) }
                }
                list
            }
        }
        .onAppear { bridge.services.prepare(route: page.rawValue) }
        .sheet(isPresented: $appearance) { AppearanceSheet(diary: diary) }
        .confirmationDialog("Выйти из аккаунта?", isPresented: $logout, titleVisibility: .visible) {
            Button("Выйти", role: .destructive) { bridge.signOut() }
            Button("Отмена", role: .cancel) {}
        }
    }

    @ViewBuilder private var profile: some View {
        Text([user.firstName, user.middleName, user.lastName].filter { !$0.isEmpty }.joined(separator: " "))
            .font(.system(.title, design: .serif))
        CaptionField("Класс", user.className)
        CaptionField("Учебное заведение", user.schoolName)
        let children = bridge.children
        if !children.isEmpty {
            Text("Переключить профиль").font(.headline)
            ForEach(children.indices, id: \.self) { i in
                SectionLink(title: children[i].fullName, icon: "person.crop.circle") {
                    bridge.selectChild(item: children[i])
                    closeThen { $0.select(.schedule) }
                }
            }
        }
        SectionLink(title: "Управление профилем", icon: "gearshape") { closeThen { $0.showModule("SETTINGS") } }
        if bridge.hasSession {
            Button("Выйти из аккаунта") { logout = true }.frame(minHeight: 44)
        } else {
            Button("Войти в МЭШ") { closeThen { $0.open("AUTH") } }.frame(minHeight: 44)
        }
    }

    @ViewBuilder private var settings: some View {
        SectionLink(title: "Вид расписания", icon: "slider.horizontal.3") { appearance = true }
        SectionLink(title: "Обои", icon: "photo") { closeThen { $0.wallpaperMenu = true } }
        Toggle("Скрывать выполненные задания", isOn: Binding(get: { bridge.hideCompleted },
                                                              set: { bridge.hideDone(enabled: $0) })).tint(.gray)
        Toggle("Учитывать вес оценок", isOn: Binding(get: { bridge.grades.weighted },
                                                  set: { bridge.grades.setWeightedMode(enabled: $0) })).tint(.gray)
        Divider()
        SectionLink(title: "Профиль", icon: "person") { closeThen { $0.destination = .profile } }
        SectionLink(title: "Авторизация", icon: "person.crop.circle") { closeThen { $0.open("AUTH") } }
        SectionLink(title: page.info.tools, icon: "gearshape.2") { closeThen { $0.showModule("SETTINGS") } }
    }

    @ViewBuilder private var search: some View {
        DiarySearch(query: $query, prompt: "Предмет, задание или раздел")
        let hits = bridge.search(query: query)
        if hits.isEmpty && !query.isEmpty { Text("Ничего не найдено").foregroundColor(.secondary) }
        ForEach(hits.indices, id: \.self) { i in
            let hit = hits[i]
            Button {
                closeThen { store in
                    let route = store.bridge.searchRoute(item: hit)
                    if let key = hit.homeworkId {
                        store.select(.homework)
                        store.selectedTask = store.bridge.assignments.first { store.bridge.taskKey(item: $0) == key }
                    } else if let subject = hit.subjectKey {
                        store.select(.marks)
                        store.selectedSubject = store.bridge.subjects.first { $0.subject == subject }
                    } else if let subject = hit.lessonSubject {
                        store.select(.schedule)
                        let today = SchoolDate.calendar.startOfDay(for: Date())
                        store.day = [today, SchoolDate.shift(today, 1)].first { date in
                            store.bridge.lessons(day: SchoolDate.key(date)).contains { $0.subject == subject }
                        } ?? today
                    } else if hit.settingsTabKey != nil || hit.circleQuery != nil || hit.circleId != nil {
                        store.bridge.follow(item: hit)
                        store.expanded = true
                    } else { store.open(route) }
                }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(hit.title).font(.system(.headline, design: .serif))
                    if !hit.subtitle.isEmpty { Text(hit.subtitle).font(.footnote).foregroundColor(.secondary) }
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            Divider()
        }
    }

    @ViewBuilder private var summary: some View {
        switch page {
        case .meals:
            Text(bridge.hasBalance ? bridge.amount.formatted(.currency(code: "RUB").locale(SchoolDate.ru)) : "Баланс недоступен")
                .font(.system(.largeTitle, design: .serif))
            if let limit = bridge.meals.dailyLimitRub {
                CaptionField("Лимит на день", limit.doubleValue.formatted(.currency(code: "RUB").locale(SchoolDate.ru)))
            }
        case .attendance:
            let info = bridge.attendance
            if info.totalLessons > 0 {
                Text("\(info.attendedLessons) из \(info.totalLessons) уроков").font(.system(.title2, design: .serif))
                ProgressView(value: Double(info.attendedLessons), total: Double(info.totalLessons))
            }
        default: EmptyView()
        }
    }

    @ViewBuilder private var list: some View {
        let rows = bridge.services.rows(route: page.rawValue)
        if bridge.services.loading(route: page.rawValue) { ProgressView("Обновление…") }
        else if let error = bridge.services.errorText(route: page.rawValue) {
            Text(error).font(.footnote).foregroundColor(.secondary)
            Button("Повторить") { bridge.services.prepare(route: page.rawValue) }
        } else if rows.isEmpty { Text("Пока нет данных").font(.subheadline).foregroundColor(.secondary) }
        if rows.count > 6 { DiarySearch(query: $query, prompt: "Найти в разделе") }
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(rows.indices, id: \.self) { i in
                let row = rows[i]
                if query.isEmpty || [row.title, row.supporting, row.body].contains(where: { $0.localizedCaseInsensitiveContains(query) }) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(row.title).font(.system(.headline, design: .serif))
                            Spacer()
                            if !row.value.isEmpty { Text(row.value).monospacedDigit() }
                        }
                        if !row.supporting.isEmpty { Text(row.supporting).font(.footnote).foregroundColor(.secondary) }
                        if !row.body.isEmpty {
                            Button {
                                if expandedRows.contains(i) { expandedRows.remove(i) } else { expandedRows.insert(i) }
                            } label: {
                                Text(row.body).font(.subheadline).multilineTextAlignment(.leading)
                                    .lineLimit(expandedRows.contains(i) ? nil : 3)
                            }
                        }
                    }.padding(.vertical, 12)
                    Divider()
                }
            }
        }
    }
}
