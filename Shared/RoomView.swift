import Foundation
import SwiftUI

struct RoomView: View {
    let date: Date
    let pet: PetState?
    let medium: Bool

    var body: some View {
        Group {
            if let pet = pet {
                if medium {
                    HStack(spacing: 16) {
                        portrait(pet, size: 84)
                        info(pet)
                        Spacer(minLength: 0)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        portrait(pet, size: 54).frame(maxWidth: .infinity)
                        info(pet)
                    }
                }
            } else {
                Label("打开小窝，接团子回家", systemImage: "pawprint.fill")
                    .font(.subheadline.bold())
            }
        }
        .foregroundStyle(Color.nestInk)
    }

    private func portrait(_ pet: PetState, size: CGFloat) -> some View {
        let room = PetState.Room.at(date)
        return ZStack {
            Circle().fill(Color.nestTeal.opacity(0.12))
            Kitten(happy: pet.mood >= 80, stage: pet.life.stage,
                   pose: KittenPose(sleeping: pet.walk == nil && PetLife.asleep(at: date)))
            Image(systemName: pet.walk != nil ? "figure.walk" :
                    room == .blanket ? "moon.stars.fill" :
                    room == .window ? "sun.max.fill" : "cloud.fill")
                .font(.caption2.bold())
                .foregroundStyle(Color.nestTeal)
                .offset(x: size * 0.50, y: -size * 0.35)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func info(_ pet: PetState) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if let walk = pet.walk {
                Text("散步 · \(walk.end.formatted(date: .omitted, time: .shortened)) 回").font(.subheadline.bold())
            } else {
                Text(PetState.Room.at(date).location(of: pet.displayName)).font(.headline)
            }
            Text("心情 \(pet.mood) · 余粮 \(pet.rations)")
                .font(.caption.weight(.semibold)).monospacedDigit()
                .foregroundStyle(Color.nestTeal)
        }
        .lineLimit(1).minimumScaleFactor(0.65)
    }
}
