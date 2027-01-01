import SwiftUI

extension Color {
    static let nestInk = Color(red: 0.16, green: 0.19, blue: 0.24)
    static let nestPaper = Color(red: 1, green: 0.97, blue: 0.89)
    static let nestTeal = Color(red: 0.10, green: 0.34, blue: 0.34)
    static let nestApricot = Color(red: 1, green: 0.72, blue: 0.34)
}

struct KittenPose {
    var sleeping = false
    var sad = false
    var sit: CGFloat = 0
    var tilt: Double = 0
    var nod: CGFloat = 0
    var tail: Double = 0
    var leftPaw: CGFloat = 0
    var rightPaw: CGFloat = 0
}

struct Kitten: View {
    let happy: Bool
    let tiny: Bool
    let stage: PetLife.Stage
    let pose: KittenPose
    private let fur = Color(red: 0.96, green: 0.54, blue: 0.20)
    private let stripe = Color(red: 0.72, green: 0.29, blue: 0.11)

    init(happy: Bool = false, tiny: Bool = false, stage: PetLife.Stage = .baby,
         pose: KittenPose = KittenPose()) {
        self.happy = happy
        self.tiny = tiny
        self.stage = stage
        self.pose = pose
    }

    var body: some View {
        GeometryReader { proxy in
            let u = min(proxy.size.width, proxy.size.height) / 100
            ZStack {
                if !tiny { bodyAndTail(u: u) }
                face(u: tiny ? u * 1.12 : u * (stage == .baby ? 1 : 0.91))
                    .rotationEffect(.degrees(pose.tilt))
                    .offset(y: tiny ? 2*u : (-8 + 10*pose.sit + pose.nod)*u)
                if !tiny { paws(u: u) }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .scaleEffect(tiny ? 1 : (stage == .baby ? 0.85 : stage == .junior ? 0.94 : 1),
                         anchor: .bottom)
            .scaleEffect(x: 1, y: pose.sleeping ? 0.76 : 1, anchor: .bottom)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func bodyAndTail(u: CGFloat) -> some View {
        ZStack {
            Capsule().fill(stripe)
                .frame(width: 17*u, height: (stage == .baby ? 36 : 46)*u)
                .rotationEffect(.degrees(42 + pose.tail), anchor: .bottom)
                .offset(x: 20*u, y: 22*u)
            Ellipse().fill(fur)
                .frame(width: (60 + 12*pose.sit)*u, height: (51 - 10*pose.sit)*u)
                .offset(y: (19 + 6*pose.sit)*u)
            Ellipse().fill(Color.nestPaper).frame(width: 39*u, height: 29*u).offset(y: 28*u)
            if stage != .baby {
                Capsule().fill(Color.nestTeal).frame(width: 51*u, height: 7*u)
                    .offset(y: (21 + 9*pose.sit)*u)
            }
            if stage == .adult {
                Circle().fill(Color.nestApricot).frame(width: 9*u, height: 9*u)
                    .overlay(Circle().strokeBorder(stripe, lineWidth: u))
                    .offset(y: (26 + 9*pose.sit)*u)
            }
        }
    }

    private func paws(u: CGFloat) -> some View {
        ForEach([-1, 1], id: \.self) { side in
            let lift = side < 0 ? pose.leftPaw : pose.rightPaw
            let x = CGFloat(side) * (18 - 7*pose.sit + 9*lift)
            Capsule().fill(Color.nestPaper)
                .frame(width: 17*u, height: (17 - 6*pose.sit)*u)
                .overlay {
                    if lift > 0.55 {
                        Circle().fill(Color.pink.opacity(0.55)).frame(width: 7*u, height: 7*u)
                    }
                }
                .offset(x: x*u, y: (39 + 2*pose.sit - 26*lift)*u)
        }
    }

    private func face(u: CGFloat) -> some View {
        ZStack {
            ForEach([-1, 1], id: \.self) { side in
                ZStack {
                    Ear().fill(fur)
                    Ear().fill(Color(red: 1, green: 0.69, blue: 0.57))
                        .padding(5*u).offset(y: 2*u)
                }
                .frame(width: 34*u, height: 34*u)
                .rotationEffect(.degrees(Double(side)*21))
                .offset(x: CGFloat(side)*26*u, y: -25*u)
            }
            RoundedRectangle(cornerRadius: 32*u, style: .continuous)
                .fill(Color.nestApricot).frame(width: 83*u, height: 62*u)
            if !tiny {
                ForEach(-1...1, id: \.self) { index in
                    Capsule().fill(fur).frame(width: 5*u, height: index == 0 ? 15*u : 10*u)
                        .offset(x: CGFloat(index)*9*u, y: -23*u)
                }
            }
            ForEach([-1, 1], id: \.self) { side in
                if pose.sleeping || pose.sad {
                    SmileEye().stroke(Color.nestInk, style: StrokeStyle(lineWidth: 3*u, lineCap: .round))
                        .frame(width: 10*u, height: 3*u)
                        .rotationEffect(.degrees(180))
                        .offset(x: CGFloat(side)*19*u, y: 2*u)
                } else if happy && !tiny {
                    SmileEye().stroke(Color.nestInk, style: StrokeStyle(lineWidth: 3.2*u, lineCap: .round))
                        .frame(width: 10*u, height: 5*u).offset(x: CGFloat(side)*19*u, y: 1*u)
                } else {
                    Capsule().fill(Color.nestInk)
                        .frame(width: (tiny ? 11 : 7)*u, height: (tiny ? 15 : 10)*u)
                        .offset(x: CGFloat(side)*19*u)
                }
                Ellipse().fill(Color.nestPaper)
                    .frame(width: 21*u, height: 16*u)
                    .offset(x: CGFloat(side)*8*u, y: 13*u)
                if !tiny {
                    Capsule().fill(fur).frame(width: 10*u, height: 5*u)
                        .offset(x: CGFloat(side)*28*u, y: 9*u)
                }
            }
            Capsule().fill(Color.nestInk).frame(width: 7*u, height: 5*u).offset(y: 8*u)
        }
    }
}

private struct Ear: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: r.height))
        p.addQuadCurve(to: CGPoint(x: r.width*0.38, y: r.height*0.12),
                       control: CGPoint(x: r.width*0.12, y: r.height*0.32))
        p.addQuadCurve(to: CGPoint(x: r.width*0.62, y: r.height*0.12),
                       control: CGPoint(x: r.midX, y: -r.height*0.05))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY),
                       control: CGPoint(x: r.width*0.88, y: r.height*0.32))
        p.closeSubpath()
        return p
    }
}

private struct SmileEye: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY),
                       control: CGPoint(x: r.midX, y: -r.height))
        return p
    }
}
