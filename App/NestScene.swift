import SwiftUI

struct NestScene: View {
    let room: PetState.Room
    private var night: Bool { room == .blanket }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let arch = RoundedRectangle(cornerRadius: w * 0.4, style: .continuous)
            ZStack {
                LinearGradient(
                    colors: night ? [Color.indigo, Color.nestInk] :
                        [Color(red: 0.55, green: 0.81, blue: 0.86), Color.nestPaper],
                    startPoint: .top, endPoint: .bottom
                )
                Image(systemName: night ? "moon.stars.fill" : "sun.max.fill")
                    .font(.system(size: w * 0.135)).foregroundStyle(Color.nestPaper)
                    .offset(x: w * 0.16, y: -h * 0.26)
                ForEach(0..<2, id: \.self) { i in
                    Ellipse().fill(i == 0 ? Color.nestTeal.opacity(0.45) : Color.nestTeal)
                        .frame(width: w * 1.35, height: h * 0.83)
                        .offset(x: (i == 0 ? -0.45 : 0.42)*w, y: h * (i == 0 ? 0.34 : 0.43))
                }
            }
            .frame(width: w, height: h)
            .clipShape(arch)
            .overlay(arch.strokeBorder(.white.opacity(0.7), lineWidth: 8))
        }
        .accessibilityHidden(true)
    }
}

struct Cushion: View {
    var body: some View {
        ZStack {
            Capsule().fill(Color(red: 0.70, green: 0.29, blue: 0.19))
            Capsule().fill(Color(red: 0.93, green: 0.47, blue: 0.31))
                .offset(y: -8)
                .overlay(Ellipse().fill(Color.nestInk.opacity(0.14)).padding(.horizontal, 25).padding(.vertical, 8))
            Image(systemName: "pawprint.fill").font(.caption2)
                .foregroundStyle(Color.nestPaper).offset(y: 12)
        }
        .accessibilityHidden(true)
    }
}
