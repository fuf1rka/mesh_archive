import SwiftUI
import ComposeApp
import UniformTypeIdentifiers

struct DetailPage<Content: View>: View {
    @EnvironmentObject private var diary: Diary
    @Environment(\.dismiss) private var dismiss
    let title: String
    let content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44).archiveGlass()
                }.accessibilityLabel("Назад")
                Spacer()
                Text(title).font(.system(.headline, design: .serif)).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }.padding(.horizontal, 16).padding(.vertical, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) { content }
                    .frame(maxWidth: 680, alignment: .leading)
                    .padding(.horizontal, 20).padding(.vertical, 12).padding(.bottom, 32)
                    .frame(maxWidth: .infinity)
            }
        }.background {
            ArchiveWallpaper(path: diary.bridge.photoPath, dim: Double(diary.bridge.dim), blur: Double(diary.bridge.blur))
                .ignoresSafeArea()
        }.buttonStyle(.plain)
            .foregroundColor(.white).tint(.white).preferredColorScheme(.dark)
    }
}

struct CaptionField: View {
    let title: String
    let text: String
    init(_ title: String, _ text: String?) {
        self.title = title
        self.text = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
    var body: some View {
        if !text.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.footnote).foregroundColor(.secondary)
                Text(text).lineSpacing(3).textSelection(.enabled)
            }
        }
    }
}

struct QuietAction: View {
    let label: String
    let symbol: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(label, systemImage: symbol).font(.subheadline.weight(.medium))
                .padding(.horizontal, 12).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 48).archiveGlass()
        }
    }
}

struct DiarySearch: View {
    @Binding var query: String
    var prompt: String
    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundColor(.secondary)
            TextField(prompt, text: $query).submitLabel(.search).disableAutocorrection(true)
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").frame(width: 34, height: 42) }
                    .accessibilityLabel("Очистить поиск")
            }
        }.padding(.horizontal, 14).frame(minHeight: 44).archiveGlass()
    }
}

struct SubjectHeading: View {
    var name: String
    var detail: String
    var body: some View {
        HStack(spacing: 14) {
            SubjectSymbol(subject: name)
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(.system(.title2, design: .serif).weight(.semibold))
                if !detail.isEmpty { Text(detail).font(.subheadline).foregroundColor(.secondary) }
            }
        }
    }
}

struct ResourceLinkRow: View {
    let bridge: ArchiveBridge
    let name: String
    let url: String?
    @Environment(\.openURL) private var openURL
    @State private var failed = false
    var body: some View {
        if let url, let link = URL(string: url), let scheme = link.scheme?.lowercased(),
           ["https", "http"].contains(scheme), link.host != nil {
            SectionLink(title: name.isEmpty ? "Материал" : name, icon: "doc") {
                openURL(link) { accepted in failed = !accepted }
            }
            if failed { Text("Не удалось открыть материал").font(.footnote).foregroundColor(.secondary) }
        } else {
            Label(name + " · нет ссылки", systemImage: "doc").foregroundColor(.secondary)
        }
    }
}

struct TransferView: View {
    @ObservedObject var diary: Diary
    var task: HomeworkItem?
    var lesson: LessonScheduleItem?
    @State private var choosing = false
    @State private var localError = ""
    @State private var staged: URL?
    private var bridge: ArchiveBridge { diary.bridge }
    private var allowed: Bool {
        if let task { return bridge.canSend(item: task) }
        if let lesson { return bridge.canSendLesson(item: lesson) }
        return false
    }
    private func discard() {
        if let staged { try? FileManager.default.removeItem(at: staged.deletingLastPathComponent()) }
        staged = nil
    }
    private func prepare(_ selection: Result<URL, Error>) {
        do {
            let url = try selection.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size > 0, lesson == nil || size <= 5 * 1024 * 1024 else {
                localError = size == 0 ? "Файл пуст" : "Выбери фото до 5 МБ"
                return
            }
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
            let copy = dir.appendingPathComponent(url.lastPathComponent)
            try FileManager.default.copyItem(at: url, to: copy)
            staged = copy
        } catch { localError = "Не удалось открыть выбранный файл" }
    }
    var body: some View {
        Group {
            if bridge.uploading || bridge.transferring {
                ProgressView(bridge.uploading ? "Отправка…" : "Загрузка…")
            } else if allowed {
                if let url = staged {
                    CaptionField("Выбранный файл", url.lastPathComponent)
                    QuietAction(label: "Отправить учителю", symbol: "paperplane") {
                        staged = nil
                        bridge.submit(path: url.path, task: task, lesson: lesson) {
                            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
                        }
                    }
                    Button("Отмена") { discard() }
                } else {
                    QuietAction(label: lesson == nil ? "Прикрепить файл" : "Прикрепить фото работы", symbol: "paperclip") {
                        localError = ""
                        choosing = true
                    }
                }
            }
            if !localError.isEmpty { Text(localError).font(.footnote) }
            if !bridge.report.isEmpty { Text(bridge.report).font(.footnote) }
            if let message = bridge.transferMessage { Text(message).font(.footnote) }
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: lesson == nil ? [.data] : [.image], onCompletion: prepare)
        .onDisappear { discard() }
    }
}

enum DiaryDate {
    static func label(_ raw: String) -> String {
        let c = raw.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard c.count == 3, let date = SchoolDate.calendar.date(from: DateComponents(year: c[0], month: c[1], day: c[2])) else { return raw }
        if SchoolDate.calendar.isDateInToday(date) { return "Сегодня" }
        if SchoolDate.calendar.isDateInTomorrow(date) { return "Завтра" }
        if SchoolDate.calendar.isDateInYesterday(date) { return "Вчера" }
        if !SchoolDate.calendar.isDate(date, equalTo: Date(), toGranularity: .year) {
            return date.formatted(.dateTime.locale(SchoolDate.ru).day().month(.wide).year())
        }
        return SchoolDate.title(date)
    }
    static func due(_ item: HomeworkItem) -> String {
        for value in [item.rawTargetDate, item.rawDueDate, item.targetDate, item.dueDate] where !value.isEmpty {
            return value.contains("T") ? String(value.prefix(10)) : value
        }
        return "Без даты"
    }
}
