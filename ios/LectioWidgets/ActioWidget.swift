// Actio — domovský widget (iOS WidgetKit).
//
// NASADENIE (v Xcode):
//  1. File → New → Target → Widget Extension  (názov napr. „LectioWidgets",
//     odškrtni „Include Configuration Intent").
//  2. Obsah auto-vygenerovaného .swift súboru NAHRAĎ týmto (nech je @main len raz).
//  3. Pridaj capability „App Groups" na target Runner AJ na widget target a
//     zaškrtni group "group.sk.dpapp.app.ios604688a889d93" (musí sa zhodovať
//     s HomeWidgetService._appGroupId v Dart).
//  4. Build number widget targetu musí byť rovnaký ako Runner.
//
// Dáta zapisuje appka cez balík home_widget; ťuknutie otvorí dnešné Lectio
// (deep-link "lectio-divina://actio" — scheme už je registrovaný v Info.plist).

import WidgetKit
import SwiftUI
import UIKit

private let appGroupId = "group.sk.dpapp.app.ios604688a889d93"

/// Jemný odtieň pozadia widgetu — svetlá levanduľová / tmavá navy podľa režimu.
private func widgetTint() -> Color {
    Color(UIColor { tc in
        tc.userInterfaceStyle == .dark
            ? UIColor(red: 0x1C / 255.0, green: 0x20 / 255.0, blue: 0x30 / 255.0, alpha: 1)
            : UIColor(red: 0xEE / 255.0, green: 0xF0 / 255.0, blue: 0xF7 / 255.0, alpha: 1)
    })
}

struct ActioEntry: TimelineEntry {
    let date: Date
    let text: String
    let reference: String
}

struct ActioProvider: TimelineProvider {
    func placeholder(in context: Context) -> ActioEntry {
        ActioEntry(date: Date(), text: "Dnešný duchovný impulz…", reference: "")
    }

    func getSnapshot(in context: Context, completion: @escaping (ActioEntry) -> Void) {
        completion(readEntry())
    }

    // 11.3.1 (Dušan 8. 12.): widget sa menil až po otvorení appky — po polnoci
    // znova čítal včerajší text. Teraz si dnešné actio stiahne sám
    // (/api/public/lectio/today v jazyku appky); bez internetu ostane
    // posledné a skúsi to znova o 30 min.
    func getTimeline(in context: Context, completion: @escaping (Timeline<ActioEntry>) -> Void) {
        let defaults = UserDefaults(suiteName: appGroupId)
        let today = localDay(Date())
        if defaults?.string(forKey: "actio_date") == today {
            completion(Timeline(entries: [readEntry()], policy: .after(nextMidnight())))
            return
        }
        fetchToday(today: today) { fetched in
            let fresh = defaults?.string(forKey: "actio_date") == today
            let retry = Date().addingTimeInterval(30 * 60)
            completion(Timeline(
                entries: [readEntry()],
                policy: .after(fresh ? nextMidnight() : min(retry, nextMidnight()))))
        }
    }

    private func readEntry() -> ActioEntry {
        let defaults = UserDefaults(suiteName: appGroupId)
        return ActioEntry(
            date: Date(),
            text: defaults?.string(forKey: "actio_text") ?? "Otvor dnešné Lectio",
            reference: defaults?.string(forKey: "actio_ref") ?? "")
    }

    private func localDay(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    private func nextMidnight() -> Date {
        let start = Calendar.current.startOfDay(
            for: Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date())
        return start.addingTimeInterval(5 * 60) // server má nový deň istotne
    }

    /// Stiahne dnešné actio a uloží ho do App Group (rovnaké kľúče ako appka).
    /// Uloží len novší deň, než už má — server môže mať ešte včerajšok.
    private func fetchToday(today: String, done: @escaping (Bool) -> Void) {
        let defaults = UserDefaults(suiteName: appGroupId)
        let lang = defaults?.string(forKey: "actio_lang") ?? "sk"
        var comps = URLComponents(string: "https://www.lectio.one/api/public/lectio/today")!
        // d = deň zariadenia → nový kľúč CDN cache každý deň (bez včerajška z cache).
        comps.queryItems = [
            URLQueryItem(name: "lang", value: lang),
            URLQueryItem(name: "source", value: "ios-widget"),
            URLQueryItem(name: "d", value: today),
        ]
        var req = URLRequest(url: comps.url!)
        req.timeoutInterval = 10
        URLSession.shared.dataTask(with: req) { data, response, _ in
            guard
                let data = data,
                (response as? HTTPURLResponse)?.statusCode == 200,
                let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                let day = json["date"] as? String,
                let lectio = json["lectio"] as? [String: Any],
                let actio = (lectio["actio"] as? String)?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                !actio.isEmpty
            else { return done(false) }
            let stored = defaults?.string(forKey: "actio_date") ?? ""
            guard day > stored else { return done(false) }
            defaults?.set(actio, forKey: "actio_text")
            defaults?.set(lectio["reference"] as? String ?? "", forKey: "actio_ref")
            defaults?.set(day, forKey: "actio_date")
            done(true)
        }.resume()
    }
}

struct ActioWidgetEntryView: View {
    var entry: ActioEntry
    @Environment(\.widgetFamily) private var family
    // Brand deep purple #4A5085
    private let brand = Color(red: 0x4A / 255.0, green: 0x50 / 255.0, blue: 0x85 / 255.0)

    // Veľký widget (11.3.1, podnet Ivan Pôbiš 29. 11.): čo najviac textu
    // Actio — väčšie písmo a viac riadkov; malý/stredný ostávajú ako boli.
    private var isLarge: Bool {
        family == .systemLarge || family == .systemExtraLarge
    }

    private var lineLimit: Int {
        switch family {
        case .systemLarge: return 14
        case .systemExtraLarge: return 16
        default: return 5
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: isLarge ? 10 : 6) {
            Text("ACTIO")
                .font(isLarge ? .caption : .caption2).bold()
                .tracking(1.5)
                .foregroundColor(brand)
            Text(entry.text)
                .font(.system(isLarge ? .title3 : .callout, design: .serif))
                .italic()
                .lineSpacing(isLarge ? 4 : 0)
                .lineLimit(lineLimit)
                .minimumScaleFactor(isLarge ? 0.6 : 0.7)
                .foregroundColor(.primary)
            Spacer(minLength: 0)
            if !entry.reference.isEmpty {
                Text(entry.reference)
                    .font(isLarge ? .footnote : .caption2)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(URL(string: "lectio-divina://actio"))
    }
}

@main
struct ActioWidget: Widget {
    let kind: String = "ActioWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ActioProvider()) { entry in
            if #available(iOS 17.0, *) {
                ActioWidgetEntryView(entry: entry)
                    .padding()
                    .containerBackground(widgetTint(), for: .widget)
            } else {
                ActioWidgetEntryView(entry: entry)
                    .padding()
                    .background(widgetTint())
            }
        }
        .configurationDisplayName("Actio")
        .description("Dnešný duchovný impulz z Lectio Divina.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
    }
}
