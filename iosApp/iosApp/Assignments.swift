import SwiftUI
import ComposeApp

struct AssignmentList: View {
    @ObservedObject var diary: Diary
    @State private var filter = 0
    @State private var query = ""
    @State private var search = false
    @State private var sortBySubject = false
    @State private var dueRange = 0
    private var bridge: ArchiveBridge { diary.bridge }

    private func group(_ item: HomeworkItem) -> String {
        sortBySubject ? item.subject : DiaryDate.due(item)
    }

    var body: some View {
        let all = bridge.dueTasks(range: Int32(dueRange))
        let todo = all.filter { !bridge.taskDone(item: $0) }
        let visible = all.filter { item in
            let done = bridge.taskDone(item: item)
            let matches = filter == 2 ? done : (!bridge.hideCompleted || !done) && (filter == 0 || bridge.digital(item: item))
            return matches && (query.isEmpty || item.subject.localizedCaseInsensitiveContains(query)
                || bridge.assignmentText(item: item).localizedCaseInsensitiveContains(query))
        }
        let groups = Dictionary(grouping: visible, by: group)
        let today = SchoolDate.key(Date())
        let keys = groups.keys.sorted { a,b in
            if sortBySubject { return a.localizedStandardCompare(b) == .orderedAscending }
            if (a < today) != (b < today) { return a >= today }
            return a < today ? a > b : a < b
        }
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Осталось \(todo.count) из \(all.count)").font(.subheadline).foregroundColor(.secondary)
                Spacer()
                Button { search.toggle(); if !search { query = "" } } label: {
                    Image(systemName: "magnifyingglass").frame(width: 44, height: 44)
                }.accessibilityLabel("Поиск по заданиям")
                Menu {
                    Picker("Срок", selection: $dueRange) {
                        Text("Все даты").tag(0)
                        Text("На сегодня").tag(1)
                        Text("На следующий учебный день").tag(2)
                    }
                    Picker("Группировка", selection: $sortBySubject) {
                        Text("По сроку").tag(false)
                        Text("По предмету").tag(true)
                    }
                    Toggle("Скрывать выполненные", isOn: Binding(get: { bridge.hideCompleted }, set: {
                        bridge.hideDone(enabled: $0)
                    }))
                } label: { Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44) }
                .accessibilityLabel("Вид заданий")
            }
            if search { DiarySearch(query: $query, prompt: "Предмет или текст задания") }
            if dueRange != 0 {
                Button { dueRange = 0 } label: {
                    Label(dueRange == 1 ? "На сегодня" : "На следующий учебный день", systemImage: "xmark.circle")
                        .font(.subheadline).padding(10).archiveGlass()
                }
            }
            Picker("Задания", selection: $filter) {
                Text(bridge.hideCompleted ? "В работе" : "Все").tag(0)
                Text("ЦДЗ").tag(1)
                Text("Готово").tag(2)
            }.pickerStyle(.segmented).accessibilityIdentifier("homework.filter")
            if visible.isEmpty {
                Text(bridge.refreshing ? "Загрузка заданий…" : query.isEmpty ? "Здесь пока нет заданий" : "Ничего не найдено")
                    .foregroundColor(.secondary).padding(.vertical, 30)
            }
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(keys, id: \.self) { key in
                    let tasks = groups[key] ?? []
                    HStack {
                        Text(sortBySubject ? key : DiaryDate.label(key)).font(.system(.title3, design: .serif).weight(.semibold))
                        Spacer()
                        Text(String(tasks.count)).font(.footnote).foregroundColor(.secondary)
                    }.padding(.top, 16).padding(.bottom, 4)
                    ForEach(tasks.indices, id: \.self) { i in
                        AssignmentRow(diary: diary, item: tasks[i], showDate: sortBySubject)
                    }
                }
            }
        }
        .sheet(isPresented: Binding(get: { diary.selectedTask != nil }, set: { if !$0 { diary.selectedTask = nil } }),
               onDismiss: { bridge.clearTask() }) {
            if let task = diary.selectedTask { AssignmentDetail(diary: diary, original: task) }
        }
    }
}

struct AssignmentRow: View {
    @ObservedObject var diary: Diary
    let item: HomeworkItem
    var showDate = false
    private var bridge: ArchiveBridge { diary.bridge }

    var body: some View {
        let done = bridge.taskDone(item: item)
        let text = bridge.assignmentText(item: item)
        HStack(alignment: .top, spacing: 10) {
            Button { diary.selectedTask = item } label: {
                HStack(alignment: .top, spacing: 12) {
                    SubjectSymbol(subject: item.subject)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(showDate ? DiaryDate.label(DiaryDate.due(item)) : item.subject)
                            .font(.system(.headline, design: .serif)).strikethrough(done)
                        if !text.isEmpty { Text(text).font(.subheadline).lineLimit(3).foregroundColor(.secondary) }
                        if bridge.digital(item: item) {
                            Label("ЦДЗ", systemImage: "display").font(.caption.weight(.medium))
                        }
                        if !item.attachments.isEmpty || !item.teacherFiles.isEmpty {
                            Label("Вложения", systemImage: "paperclip").font(.caption).foregroundColor(.secondary)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.contentShape(Rectangle())
            }.accessibilityIdentifier("assignment." + bridge.taskKey(item: item))
            Button { bridge.toggle(key: bridge.taskKey(item: item)) } label: {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.title2).frame(width: 44, height: 44)
            }.accessibilityLabel(done ? "Вернуть в работу" : "Отметить выполненным")
        }.padding(.vertical, 13)
        Divider().padding(.leading, 62)
    }
}

struct AssignmentDetail: View {
    @ObservedObject var diary: Diary
    let original: HomeworkItem
    @State private var deleting: HomeworkAttachmentItem?
    private var bridge: ArchiveBridge { diary.bridge }
    private var current: HomeworkItem {
        let key = bridge.taskKey(item: original)
        if let item = bridge.detailTask, bridge.taskKey(item: item) == key { return item }
        return bridge.assignments.first { bridge.taskKey(item: $0) == key } ?? original
    }
    var body: some View {
        let item = current
        let key = bridge.taskKey(item: item)
        let done = bridge.taskDone(item: bridge.assignments.first { bridge.taskKey(item: $0) == key } ?? item)
        DetailPage("Домашнее задание") {
            SubjectHeading(name: item.subject, detail: DiaryDate.label(DiaryDate.due(item)))
            CaptionField("Задание", bridge.assignmentText(item: item))
            ExerciseList(diary: diary, materials: bridge.taskMaterials(item: item),
                         expected: bridge.digital(item: item), loading: bridge.taskLoading,
                         reload: { bridge.retryTask(item: item) }, resume: { bridge.openTask(item: item) })
            if !item.attachments.isEmpty {
                Text("Мои файлы").font(.headline)
                ForEach(item.attachments.indices, id: \.self) { i in
                    let file = item.attachments[i]
                    HStack {
                        ResourceLinkRow(bridge: bridge, name: file.name, url: file.url)
                        if bridge.canSend(item: item) && bridge.canDelete(file: file) {
                            Button { deleting = file } label: {
                                Image(systemName: "trash").frame(width: 44, height: 44)
                            }.accessibilityLabel("Удалить файл")
                        }
                    }
                }
            }
            TransferView(diary: diary, task: item)
            QuietAction(label: done ? "Вернуть в работу" : "Отметить выполненным",
                        symbol: done ? "arrow.uturn.backward" : "checkmark.circle") {
                bridge.toggle(key: key)
            }
        }
        .onAppear { bridge.clearReport(); bridge.openTask(item: original) }
        .confirmationDialog("Удалить вложение?", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible, presenting: deleting) { file in
            Button("Удалить", role: .destructive) { bridge.removeFile(item: item, file: file) }
            Button("Отмена", role: .cancel) {}
        } message: { file in Text(file.name) }
    }
}

private struct ExerciseLaunch: Identifiable {
    let id = UUID()
    let item: ArchiveExercise
    let results: Bool
}

struct ExerciseList: View {
    @ObservedObject var diary: Diary
    let materials: ArchiveMaterials
    let expected: Bool
    let loading: Bool
    let reload: () -> Void
    let resume: () -> Void
    @State private var launch: ExerciseLaunch?

    var body: some View {
        let tests = materials.exercises
        let files = materials.documents
        VStack(alignment: .leading, spacing: 12) {
            if loading { ProgressView("Загрузка материалов…") }
            if !tests.isEmpty || expected {
                Divider()
                Text("Цифровые задания").font(.system(.title3, design: .serif).weight(.semibold))
                ForEach(tests.indices, id: \.self) { i in
                    let test = tests[i]
                    Text(test.title).font(.headline)
                    if test.review { Text("На проверке").font(.footnote).foregroundColor(.secondary) }
                    if !test.result.isEmpty { Text(test.result).font(.subheadline) }
                    if test.available {
                        if !test.resultOnly {
                            QuietAction(label: test.done ? "Открыть ЦДЗ" : "Решить ЦДЗ", symbol: "pencil.line") {
                                launch = ExerciseLaunch(item: test, results: false)
                            }
                        }
                        SectionLink(title: "Результаты попыток", icon: "checklist") {
                            launch = ExerciseLaunch(item: test, results: true)
                        }
                    }
                }
                if !loading && (tests.isEmpty || tests.contains(where: { !$0.available })) {
                    Text("Ссылка на задание ещё не получена").font(.subheadline).foregroundColor(.secondary)
                    QuietAction(label: "Обновить материалы", symbol: "arrow.clockwise", action: reload)
                }
            }
            if !files.isEmpty {
                Divider()
                Text("Материалы").font(.headline)
                ForEach(files.indices, id: \.self) { i in
                    ResourceLinkRow(bridge: diary.bridge, name: files[i].title, url: files[i].url)
                }
            }
        }.fullScreenCover(item: $launch, onDismiss: {
            diary.bridge.endExercise()
            resume()
        }) { value in
            ExercisePlayer(diary: diary, request: value)
        }
    }
}

private struct ExercisePlayer: View {
    @ObservedObject var diary: Diary
    let request: ExerciseLaunch
    @Environment(\.dismiss) private var dismiss
    @State private var timedOut = false
    @State private var started = false
    @State private var closing: Task<Void, Never>?
    private var bridge: ArchiveBridge { diary.bridge }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ComposeView(bridge: bridge, exercise: true).ignoresSafeArea()
            if !bridge.hasExercise {
                VStack(spacing: 20) {
                    if timedOut { Text("Не удалось открыть задание").font(.headline) }
                    else { ProgressView("Открываем ЦДЗ…") }
                    Button("Назад") { dismiss() }.frame(minHeight: 44)
                }
            }
        }.preferredColorScheme(.dark)
        .onChange(of: bridge.hasExercise) { visible in
            closing?.cancel()
            if !visible {
                closing = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 600_000_000)
                    if !Task.isCancelled && !bridge.hasExercise && !bridge.openingBrowser { dismiss() }
                }
            }
        }
        .task {
            guard !started else { return }
            started = true
            bridge.startExercise(item: request.item, results: request.results)
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            if !Task.isCancelled { timedOut = true }
        }
        .onDisappear { closing?.cancel() }
    }
}
