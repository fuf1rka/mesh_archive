import SwiftUI
import ComposeApp

struct GradeList: View {
    @ObservedObject var diary: Diary
    @State private var mode = 0
    @State private var period = ""
    @State private var form = ""
    @State private var mark: MarkItem?
    private var bridge: ArchiveBridge { diary.bridge }

    var body: some View {
        let grades = bridge.grades
        let unfiltered = grades.subjectsFor(period: period, form: "")
        let forms = Set(unfiltered.flatMap(\.marks).compactMap { $0.controlFormName?.trimmingCharacters(in: .whitespaces) }
                            .filter { !$0.isEmpty }).sorted()
        let subjects = form.isEmpty ? unfiltered : grades.subjectsFor(period: period, form: form)
        let allMarks = subjects.flatMap(\.marks).sorted { ($0.createdAt ?? $0.date) > ($1.createdAt ?? $1.date) }
        VStack(spacing: 12) {
            HStack {
                Menu {
                    Button("Весь год") { period = ""; form = "" }
                    ForEach(grades.periods, id: \.self) { name in
                        Button(name) { period = name; form = "" }
                    }
                } label: {
                    HStack {
                        Text(period.isEmpty ? "Весь год" : period).font(.system(.headline, design: .serif))
                        Image(systemName: "chevron.down").font(.caption)
                    }.frame(minHeight: 44)
                }
                Spacer()
                Menu {
                    Picker("Тип работы", selection: $form) {
                        Text("Все работы").tag("")
                        ForEach(forms, id: \.self) { Text($0).tag($0) }
                    }
                    Toggle("Учитывать вес", isOn: Binding(get: { grades.weighted }, set: {
                        grades.setWeightedMode(enabled: $0)
                    }))
                } label: {
                    Image(systemName: form.isEmpty ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                        .font(.title3).frame(width: 44, height: 44)
                }.accessibilityLabel("Фильтры и средний балл")
            }
            if !form.isEmpty {
                Button { form = "" } label: {
                    Label(form, systemImage: "xmark.circle").font(.footnote).padding(10).archiveGlass()
                }
            }
            Picker("Показать", selection: $mode) {
                Text("По датам").tag(0)
                Text("По предметам").tag(1)
            }.pickerStyle(.segmented).accessibilityIdentifier("marks.mode")
            if mode == 0 {
                GradeTimeline(marks: allMarks, selected: $mark)
            } else {
                if subjects.isEmpty { Text("Нет предметов за этот период").foregroundColor(.secondary) }
                LazyVStack(spacing: 0) {
                    ForEach(subjects.indices, id: \.self) { i in
                        let subject = subjects[i]
                        Button { diary.selectedSubject = subject } label: {
                            HStack(spacing: 12) {
                                SubjectSymbol(subject: subject.subject)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(subject.subject).font(.system(.headline, design: .serif))
                                    Text(subject.marks.suffix(6).map(\.rawValue).joined(separator: "   "))
                                        .font(.subheadline.monospacedDigit()).foregroundColor(.secondary)
                                }
                                Spacer()
                                Text(bridge.average(item: subject)).font(.headline.monospacedDigit())
                                Image(systemName: "chevron.right").font(.caption).foregroundColor(.secondary)
                            }.padding(.vertical, 12).contentShape(Rectangle())
                        }
                        Divider().padding(.leading, 62)
                    }
                }
            }
        }
        .markSheet(diary: diary, selected: $mark)
        .sheet(isPresented: Binding(get: { diary.selectedSubject != nil }, set: { if !$0 { diary.selectedSubject = nil } })) {
            if let subject = diary.selectedSubject {
                SubjectPage(diary: diary, subject: subject, period: period)
            }
        }
    }
}

private struct GradeTimeline: View {
    let marks: [MarkItem]
    @Binding var selected: MarkItem?
    var body: some View {
        let groups = Dictionary(grouping: marks) { String($0.date.prefix(10)) }
        let days = groups.keys.sorted(by: >)
        LazyVStack(alignment: .leading, spacing: 0) {
            if marks.isEmpty { Text("За этот период оценок нет").foregroundColor(.secondary).padding(.top, 24) }
            ForEach(days, id: \.self) { day in
                let rows = groups[day] ?? []
                Text(day.isEmpty ? "Без даты" : DiaryDate.label(day))
                    .font(.footnote.weight(.medium)).foregroundColor(.secondary).padding(.top, 16)
                ForEach(rows.indices, id: \.self) { index in
                    MarkRow(item: rows[index]) { selected = rows[index] }
                    Divider().padding(.leading, 62)
                }
            }
        }
    }
}

struct MarkRow: View {
    let item: MarkItem
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                SubjectSymbol(subject: item.subject)
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.subject).font(.system(.headline, design: .serif))
                    Text(item.controlFormName ?? (item.topic.isEmpty ? "Работа" : item.topic))
                        .font(.subheadline).lineLimit(2).foregroundColor(.secondary)
                }
                Spacer()
                if item.weight != 1 { Text("×\(item.weight.formatted())").font(.caption).foregroundColor(.secondary) }
                GradeBadge(item: item)
            }.padding(.vertical, 12).contentShape(Rectangle())
        }.accessibilityIdentifier("mark.row")
    }
}

extension View {
    func markSheet(diary: Diary, selected: Binding<MarkItem?>) -> some View {
        sheet(isPresented: Binding(get: { selected.wrappedValue != nil },
                                   set: { if !$0 { selected.wrappedValue = nil } }),
              onDismiss: { diary.bridge.clearMark() }) {
            if let item = selected.wrappedValue { MarkDetail(diary: diary, item: item) }
        }
    }
}

private struct MarkDetail: View {
    @ObservedObject var diary: Diary
    let item: MarkItem
    var body: some View {
        let bridge = diary.bridge
        let detail = bridge.markDetail
        let files = detail?.allResultFiles ?? []
        let history = detail?.history ?? []
        let distribution = bridge.distribution
        DetailPage("Оценка") {
            SubjectHeading(name: item.subject, detail: DiaryDate.label(item.date))
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(detail?.value ?? item.rawValue).font(.system(size: 54, weight: .medium, design: .serif))
                Text("Вес ×\((detail?.weight?.doubleValue ?? item.weight).formatted())").foregroundColor(.secondary)
            }
            CaptionField("Работа", detail?.controlFormName ?? item.controlFormName)
            CaptionField("Тема", item.topic)
            CaptionField("Комментарий", detail?.comment ?? item.comment)
            CaptionField("Срок исправления", detail?.pointDate ?? item.pointDate)
            if bridge.markLoading { ProgressView("Загрузка подробностей…") }
            if !history.isEmpty {
                Text("История").font(.headline)
                ForEach(history.indices, id: \.self) { i in
                    let event = history[i]
                    CaptionField(event.date ?? "Изменение", (event.before?.value ?? "—") + " → " + (event.after?.value ?? "—"))
                }
            }
            ForEach(files.indices, id: \.self) { i in
                ResourceLinkRow(bridge: bridge, name: files[i].fileName ?? "Работа", url: files[i].fileUrl)
            }
            if let message = bridge.transferMessage { Text(message).font(.footnote) }
            if !distribution.isEmpty {
                Divider()
                Text("Результаты класса").font(.headline)
                ForEach(distribution.indices, id: \.self) { i in
                    let result = distribution[i]
                    HStack {
                        Text(result.label).frame(minWidth: 24)
                        ProgressView(value: result.fraction).tint(.white)
                        Text(String(result.count)).monospacedDigit()
                    }
                }
            }
        }
        .onAppear { bridge.clearReport(); bridge.openMark(item: item) }
    }
}

private struct SubjectPage: View {
    @ObservedObject var diary: Diary
    let subject: SubjectSummary
    let period: String
    @State private var mark: MarkItem?
    @State private var calculate = false
    var body: some View {
        DetailPage("Предмет") {
            SubjectHeading(name: subject.subject, detail: period.isEmpty ? "Весь год" : period)
            HStack {
                CaptionField(diary.bridge.grades.weighted ? "Средневзвешенный" : "Средний балл",
                             diary.bridge.average(item: subject))
                Spacer()
                CaptionField("Итог", subject.finalMark)
            }
            CaptionField("Преподаватель", subject.teacher)
            QuietAction(label: "Калькулятор оценок", symbol: "plus.forwardslash.minus") { calculate = true }
            GradeTimeline(marks: subject.marks.sorted { $0.date > $1.date }, selected: $mark)
        }
        .markSheet(diary: diary, selected: $mark)
        .sheet(isPresented: $calculate) { ForecastView(diary: diary, subject: subject) }
    }
}

private struct ForecastView: View {
    @ObservedObject var diary: Diary
    let subject: SubjectSummary
    @State private var added: [VirtualMark] = []
    @State private var changes: [Int: Int] = [:]
    @State private var weight = 1.0
    @State private var serial: Int64 = 0
    var body: some View {
        let grades = diary.bridge.grades
        let adjustments = changes.map { ArchiveAdjustment(index: Int32($0.key), grade: Int32($0.value)) }
        let result = grades.forecast(subject: subject, added: added, changes: adjustments)
        let top = grades.tenPoint(subject: subject) ? 10 : 5
        DetailPage("Калькулятор") {
            SubjectHeading(name: subject.subject, detail: "Прогноз не меняет оценки в журнале")
            HStack {
                Text(result.baseAverage.formatted(.number.precision(.fractionLength(2))))
                    .foregroundColor(.secondary)
                Image(systemName: "arrow.right").font(.body)
                Text(result.simAverage.formatted(.number.precision(.fractionLength(2))))
            }.font(.largeTitle.monospacedDigit())
            if result.fivePointForecast && result.totalWeight > 0 {
                Text("Прогноз итоговой оценки · \(result.simFinalMark)").font(.headline)
                ForecastHints(hints: grades.hints(result: result), margin: result.safetyMargin)
            }
            if result.droppedMarksCount > 0 { Text("Часть оценок не участвует в расчёте").font(.footnote) }
            if grades.weighted {
                Stepper("Вес ×\(weight.formatted())", value: $weight, in: 0.5...10, step: 0.5)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5)) {
                ForEach(1...top, id: \.self) { n in
                    Button {
                        serial += 1
                        added.append(grades.hypothetical(key: serial, grade: Int32(n), factor: weight))
                    } label: {
                        Text(String(n)).font(.headline).frame(maxWidth: .infinity, minHeight: 46).archiveGlass()
                    }
                }
            }
            if !added.isEmpty {
                Text("Добавленные оценки").font(.headline)
                ForEach(added.indices, id: \.self) { i in
                    HStack {
                        Text(String(added[i].value))
                        if grades.weighted { Text("×\(added[i].weight.formatted())").foregroundColor(.secondary) }
                        Spacer()
                        Button { added.remove(at: i) } label: { Image(systemName: "minus.circle").frame(width: 44, height: 44) }
                            .accessibilityLabel("Убрать оценку")
                    }
                }
            }
            if !changes.isEmpty || !added.isEmpty {
                Button("Сбросить прогноз") { added.removeAll(); changes.removeAll() }
            }
            if !subject.marks.isEmpty {
                Divider()
                Text("Оценки в журнале").font(.system(.title3, design: .serif).weight(.medium))
                Text("Нажми на оценку, чтобы заменить или исключить её из прогноза.").font(.footnote).foregroundColor(.secondary)
                ForEach(subject.marks.indices, id: \.self) { i in
                    let mark = subject.marks[i]
                    Menu {
                        Button("Как в журнале") { changes[i] = nil }
                        Button("Исключить из расчёта") { changes[i] = 0 }
                        ForEach(1...top, id: \.self) { n in
                            Button("Заменить на \(n)") { changes[i] = n }
                        }
                    } label: {
                        HStack {
                            GradeBadge(item: mark)
                            Text(DiaryDate.label(mark.date)).font(.subheadline)
                            Spacer()
                            if let change = changes[i] {
                                Text(change == 0 ? "Исключена" : "→ \(change)")
                            } else if grades.weighted {
                                Text("×\(mark.weight.formatted())").foregroundColor(.secondary)
                            }
                            Image(systemName: "chevron.down").font(.caption)
                        }.frame(minHeight: 44).contentShape(Rectangle())
                    }
                }
            }
        }
    }
}

private struct ForecastHints: View {
    let hints: [MarkCombinationHint]
    let margin: SafetyMargin?
    var body: some View {
        DisclosureGroup("Как изменится итог") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(hints.indices, id: \.self) { i in
                    let hint = hints[i]
                    let parts = [hint.fivesCount > 0 ? "пятёрок \(hint.fivesCount)" : "",
                                 hint.foursCount > 0 ? "четвёрок \(hint.foursCount)" : ""].filter { !$0.isEmpty }
                    Text("Для \(hint.targetGrade) · \(parts.joined(separator: ", ")) · вес ×\(hint.weight.formatted())")
                }
                if let margin {
                    let threes = margin.safeThreesX1 == Int32.max ? "без ограничений" : String(margin.safeThreesX1)
                    Text("Без снижения итога · двоек \(margin.safeTwosX1) или троек \(threes) с весом 1")
                }
                if hints.isEmpty && margin == nil { Text("Пока недостаточно данных") }
            }.frame(maxWidth: .infinity, alignment: .leading).font(.subheadline).padding(.vertical, 8)
        }
    }
}
