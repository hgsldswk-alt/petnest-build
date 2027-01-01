import Foundation
import SwiftUI
import WidgetKit

private struct RoomEntry: TimelineEntry {
    let date: Date
    let pet: PetState?
}

private struct RoomProvider: TimelineProvider {
    func placeholder(in context: Context) -> RoomEntry {
        let now = Date()
        return RoomEntry(date: now, pet: PetState(now: now))
    }

    func getSnapshot(in context: Context, completion: @escaping (RoomEntry) -> Void) {
        let now = Date()
        let saved = try? NestStore.load()
        completion(context.isPreview ? placeholder(in: context) :
            RoomEntry(date: now, pet: saved?.projected(at: now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RoomEntry>) -> Void) {
        let now = Date()
        let saved = try? NestStore.load()
        let calendar = Calendar.current
        let start = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        var dates: Set<Date> = [now]
        for n in 1...24 {
            if let date = calendar.date(byAdding: .hour, value: n, to: start) {
                dates.insert(date)
            }
        }
        if let end = saved?.walk?.end, end > now { dates.insert(end) }
        let entries = dates.sorted().map { RoomEntry(date: $0, pet: saved?.projected(at: $0)) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(3600))))
    }
}

struct RoomWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: NestStore.kind, provider: RoomProvider()) { entry in
            RoomWidgetContent(entry: entry)
                .widgetURL(NestStore.homeURL)
                .containerBackground(for: .widget) { Color.nestPaper }
        }
        .configurationDisplayName("小窝")
        .description("看看它在哪儿。散步时轻点组件，叫它回家。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct RoomWidgetContent: View {
    @Environment(\.widgetFamily) private var family
    let entry: RoomEntry

    var body: some View {
        RoomView(date: entry.date, pet: entry.pet, medium: family == .systemMedium)
    }
}
