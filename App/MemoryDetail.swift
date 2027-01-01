import Foundation
import SwiftUI

extension PetLife.Memory.Kind {
    var title: String {
        switch self {
        case .island: return String(localized: "第一次上灵动岛")
        case .sit: return String(localized: "第一次坐下")
        case .hundredDays: return String(localized: "陪伴 100 天")
        }
    }

    var hint: String {
        switch self {
        case .island: return String(localized: "向上甩，带它出门散步")
        case .sit: return String(localized: "在小窝教它坐下")
        case .hundredDays: return String(localized: "相伴第 100 天自动收录")
        }
    }

    var symbol: String {
        switch self {
        case .island: return "figure.walk"
        case .sit: return "pawprint.fill"
        case .hundredDays: return "heart.fill"
        }
    }

    var caption: String {
        switch self {
        case .island: return String(localized: "小小的一跃，和你一起去看世界。")
        case .sit: return String(localized: "从今天起，你身边有了我的位置。")
        case .hundredDays: return String(localized: "一百个早安，下一百天也一起过吧。")
        }
    }
}

@MainActor
struct MemoryDetail: View {
    let memory: PetLife.Memory
    let name: String
    @State private var poster: Image?
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                if let poster {
                    poster.resizable().scaledToFit()
                        .frame(maxWidth: 360)
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                        .accessibilityLabel(Text(memory.kind.title))
                    ShareLink(item: poster, preview: SharePreview(Text(memory.kind.title), image: poster)) {
                        Label("分享纪念图", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .frame(maxWidth: 320, minHeight: 52)
                            .foregroundStyle(Color.nestPaper)
                            .background(Color.nestTeal, in: Capsule())
                    }
                    .accessibilityIdentifier("memory.share")
                } else if failed {
                    Button("重新生成纪念图") { render() }
                } else {
                    ProgressView()
                }
            }
            .padding(22).frame(maxWidth: .infinity)
        }
        .background(Color.nestApricot.opacity(0.18).ignoresSafeArea())
        .navigationTitle("我们的回忆")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if poster == nil { render() } }
    }

    private func render() {
        let renderer = ImageRenderer(content: MemoryPrint(memory: memory, name: name)
            .environment(\.colorScheme, .light)
            .environment(\.dynamicTypeSize, .large))
        renderer.scale = 3
        guard let image = renderer.uiImage else { failed = true; return }
        poster = Image(uiImage: image)
    }
}

private struct MemoryPrint: View {
    let memory: PetLife.Memory
    let name: String

    var body: some View {
        VStack(spacing: 14) {
            Text(verbatim: name).font(.system(size: 24, weight: .bold, design: .rounded))
                .lineLimit(1).minimumScaleFactor(0.55)
            ZStack {
                NestScene(room: .window).frame(width: 196, height: 218)
                Cushion().frame(width: 170, height: 32).offset(y: 71)
                Kitten(happy: true, stage: memory.stage,
                       pose: KittenPose(sit: memory.kind == .sit ? 1 : 0, tilt: -6))
                    .frame(width: 135, height: 135)
                    .offset(y: memory.kind == .island ? -14 : 7)
                Image(systemName: memory.kind.symbol)
                    .font(.title2.bold()).frame(width: 54, height: 54)
                    .background(Color.nestApricot, in: Circle())
                    .overlay(Circle().strokeBorder(Color.nestPaper, lineWidth: 4))
                    .offset(x: 85, y: -70)
            }
            Text(memory.kind.title).font(.system(size: 26, weight: .bold, design: .rounded))
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(memory.kind.caption).font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center).frame(height: 40)
            Text(memory.date.formatted(date: .long, time: .omitted))
                .font(.footnote.bold().monospacedDigit()).foregroundStyle(Color.nestTeal)
        }
        .foregroundStyle(Color.nestInk)
        .padding(.horizontal, 24)
        .frame(width: 360, height: 450)
        .background(Color.nestPaper)
    }
}
