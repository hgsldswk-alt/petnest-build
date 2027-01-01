import Foundation
import SwiftUI

extension PetLife.Stage {
    var title: String {
        switch self {
        case .baby: return String(localized: "幼年")
        case .junior: return String(localized: "少年")
        case .adult: return String(localized: "成年")
        }
    }

    var skill: String {
        switch self {
        case .baby: return String(localized: "少年时会戴上小项圈，挥爪迎接你。")
        case .junior: return String(localized: "成年后会戴上铃铛，摸摸时会踩奶。")
        case .adult: return String(localized: "会挥爪，也会在你摸摸时踩奶。")
        }
    }
}

extension PetLife.Temperament {
    var title: String {
        switch self {
        case .curious: return String(localized: "好奇")
        case .foodie: return String(localized: "小馋猫")
        case .cuddly: return String(localized: "黏人")
        case .lively: return String(localized: "活泼")
        }
    }

    var line: String {
        switch self {
        case .curious: return String(localized: "窗外那朵云，好像一条鱼。")
        case .foodie: return String(localized: "咦，我好像闻到小鱼干了！")
        case .cuddly: return String(localized: "你的手好暖，再摸摸我的耳朵吧。")
        case .lively: return String(localized: "球滚到哪儿啦？我去追！")
        }
    }
}

extension PetLife.Occasion {
    var line: String {
        switch self {
        case .birthday: return String(localized: "今天我过生日，一起许个愿吧！")
        case .anniversary: return String(localized: "还记得吗？那年今天你接我回了家。")
        case .both: return String(localized: "今天是我的生日，也是我们相遇的日子！")
        }
    }
}

struct PetReaction {
    enum Kind {
        case welcome(PetLife.Welcome)
        case play(PetState.Play)
        case meal
    }

    let kind: Kind
    let started: Date

    func line(for pet: PetState) -> String {
        switch kind {
        case .welcome(.adopted): return String(localized: "你好呀，去成长册给我起个名字吧！")
        case .welcome(.missed): return String(localized: "好久没见，我有点想你了。靠近一点好吗？")
        case .welcome(.back):
            if let occasion = pet.life.occasion(at: started) { return occasion.line }
            if let last = pet.lastMeal {
                let time = last.formatted(date: .omitted, time: .shortened)
                return String(localized: "你回来啦！上次你在 \(time) 喂了我。")
            }
            return String(localized: "听到你的脚步声，我就跑来啦！")
        case .play(.stroke):
            return pet.life.stage == .adult ? String(localized: "左爪，右爪，给你踩踩奶。") :
                String(localized: "呼噜噜……就是这里。")
        case .play(.ball): return String(localized: "接住啦！再来一次？")
        case .play(.sit): return String(localized: "坐好啦，给你留了半个垫子。")
        case .meal: return String(localized: "好香呀！")
        }
    }
}

struct PetPerformance: View {
    let pet: PetState
    let reaction: PetReaction?
    let sleeping: Bool
    let held: Bool
    let reduceMotion: Bool

    var body: some View {
        let still = reduceMotion || held || NestStore.takingScreenshots
        let stage = pet.life.stage
        let temperament = pet.life.temperament
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: still)) { context in
            GeometryReader { proxy in
                let u = proxy.size.width / 100
                let frame = PetFrame(stage: stage, temperament: temperament,
                                     event: held ? nil : reaction, date: context.date,
                                     asleep: sleeping && !held, still: still)
                ZStack {
                    Kitten(happy: held || pet.mood >= 80 || reaction != nil,
                           stage: stage, pose: frame.pose)
                        .scaleEffect(frame.scale, anchor: .bottom)
                        .offset(x: frame.x*u, y: frame.y*u)
                    if let ball = frame.ball {
                        Image(systemName: "tennisball.fill")
                            .resizable().symbolRenderingMode(.palette)
                            .foregroundStyle(Color.nestPaper, Color(red: 0.88, green: 0.29, blue: 0.21))
                            .frame(width: 22*u, height: 22*u)
                            .rotationEffect(.degrees(Double(ball.x) * 5))
                            .offset(x: ball.x*u, y: ball.y*u)
                    }
                    if frame.pose.sleeping {
                        Image(systemName: "zzz").font(.system(size: 14*u, weight: .bold))
                            .foregroundStyle(Color.nestPaper)
                            .offset(x: 34*u, y: -34*u)
                    }
                }
            }
        }
    }
}

private struct PetFrame {
    var pose = KittenPose()
    var x: CGFloat = 0
    var y: CGFloat = 0
    var scale: CGFloat = 1
    var ball: CGPoint?

    init(stage: PetLife.Stage, temperament: PetLife.Temperament,
         event: PetReaction?, date: Date, asleep: Bool, still: Bool) {
        let clock = still ? 0 : date.timeIntervalSinceReferenceDate
        let beat = sin(clock * 2)
        pose.tail = 10 * beat
        if let event {
            let t = still ? 1.0 : max(0, date.timeIntervalSince(event.started))
            switch event.kind {
            case .welcome(let welcome):
                let run = max(0, 1 - t / 0.9)
                pose.sad = welcome == .missed && t < 2
                scale = CGFloat(1 - 0.36 * run)
                x = CGFloat(-30 * run)
                y = CGFloat(-abs(sin(run * .pi * 3)) * 9)
                pose.nod = pose.sad ? 7 : 0
                pose.tilt = pose.sad ? -10 : 0
                if stage != .baby && t < 2.5 {
                    pose.rightPaw = CGFloat(0.78 + 0.2 * sin(t * 10))
                }
            case .play(.stroke):
                pose.tilt = 10 + beat * 5
                if stage == .adult {
                    pose.leftPaw = CGFloat((1 + sin(clock * 8)) * 0.21)
                    pose.rightPaw = 0.42 - pose.leftPaw
                }
            case .play(.ball):
                let p = still ? 0.85 : min(1, t / 2.2)
                let bounce = abs(sin(p * .pi * 3)) * (1 - p)
                ball = CGPoint(x: -64 + 105 * p, y: 36 - 80 * bounce)
                x = CGFloat(-10 * sin(p * 2 * .pi))
                y = CGFloat(-14 * bounce)
                pose.rightPaw = CGFloat(0.48 * sin(p * .pi))
            case .play(.sit): pose.sit = CGFloat(min(1, t * 4))
            case .meal: pose.nod = CGFloat(5 + 5 * sin(clock * 7))
            }
        } else if asleep {
            pose.sleeping = true
            pose.sit = 1
            pose.tilt = -12
            pose.nod = CGFloat(6 + beat)
            pose.tail = 20
        } else if !still {
            switch temperament {
            case .curious: pose.tilt = 4 * sin(clock)
            case .foodie: pose.nod = CGFloat(4 + 4 * sin(clock * 3.2))
            case .cuddly:
                pose.tilt = 10 * beat
                x = CGFloat(4 * beat)
            case .lively:
                y = CGFloat(-9 * max(0, sin(clock * 4)) * max(0, sin(clock)))
                pose.tail = 21 * sin(clock * 5)
            }
        }
    }
}
