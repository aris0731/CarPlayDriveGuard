import SwiftUI
import WidgetKit

struct DriveGuardEntry: TimelineEntry {
    let date: Date
    let snapshot: DriveGuardSnapshot
}

struct DriveGuardProvider: TimelineProvider {
    func placeholder(in context: Context) -> DriveGuardEntry {
        DriveGuardEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (DriveGuardEntry) -> Void) {
        completion(DriveGuardEntry(date: Date(), snapshot: .loadFromAppGroup()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DriveGuardEntry>) -> Void) {
        let entry = DriveGuardEntry(date: Date(), snapshot: .loadFromAppGroup())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 5, to: Date()) ?? Date().addingTimeInterval(300)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

/// Glanceable CarPlay Dashboard Widget (iOS 26+ CarPlay Widget Stack compatible — requires no special CarPlay entitlement).
struct DriveGuardWidgetView: View {
    let entry: DriveGuardEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("DriveGuard TW", systemImage: "car.circle.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.cyan)
                Spacer()
                if let limit = entry.snapshot.nearestCameraLimitKmh {
                    Text("限速 \(limit)")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(entry.snapshot.isOverspeeding ? Color.red : Color.orange, in: Capsule())
                        .foregroundStyle(.white)
                }
            }

            HStack(spacing: 8) {
                Image(systemName: "camera.metering.spot")
                    .foregroundStyle(entry.snapshot.isOverspeeding ? .red : .orange)
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.snapshot.nearestCameraName)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    if let dist = entry.snapshot.nearestCameraDistanceMeters {
                        Text("距離 \(dist) 公尺")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Divider()

            HStack {
                Label {
                    Text("\(entry.snapshot.nearestParkingSpaces ?? 0) 格")
                        .font(.caption2.weight(.semibold))
                } icon: {
                    Image(systemName: "parkingsign.circle.fill")
                        .foregroundStyle(.blue)
                }

                Spacer()

                Label {
                    Text("\(entry.snapshot.nearestEVAvailable ?? 0) 空槍")
                        .font(.caption2.weight(.semibold))
                } icon: {
                    Image(systemName: "bolt.car.fill")
                        .foregroundStyle(.green)
                }
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

@main
struct DriveGuardWidget: Widget {
    let kind: String = "DriveGuardCarPlayWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DriveGuardProvider()) { entry in
            DriveGuardWidgetView(entry: entry)
        }
        .configurationDisplayName("DriveGuard 測速與停車")
        .description("在 CarPlay 儀表板小工具快速檢視前方測速照相、附近空位停車場與 EV 充電空槍。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
