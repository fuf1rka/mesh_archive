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

struct SectionLink: View {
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
