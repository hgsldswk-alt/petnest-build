import Foundation
import SwiftUI

@MainActor
struct NestView: View {
    @ObservedObject var model: NestModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag = CGSize.zero
    @State private var dragging = false
    @State private var showingWidgets = false
    @State private var showingJournal = false
    @State private var holdToss = false

    private var inFlight: Bool { holdToss && model.pet.walk != nil }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let pet = model.pet.projected(at: context.date)
            let room = PetState.Room.at(context.date)
            VStack(spacing: 12) {
                header(pet: pet, room: room)
                stage(pet: pet, room: room, date: context.date)
                    .layoutPriority(0)
                controls(pet: pet, date: context.date)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .coordinateSpace(name: "nest")
            .foregroundStyle(Color.nestInk)
            .background(Color.nestPaper.ignoresSafeArea())
            .sheet(isPresented: $showingWidgets) {
                WidgetPreview(pet: pet, date: context.date)
            }
            .sheet(isPresented: $showingJournal) {
                GrowthJournal(model: model)
            }
            .onChange(of: PetLife.calendar.startOfDay(for: context.date)) { _, _ in
                Task { await model.refresh() }
            }
        }
    }

    private func header(pet: PetState, room: PetState.Room) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(pet.displayName)的小窝").font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .accessibilityIdentifier("nest.title")
                Spacer()
                Label(pet.walk == nil ? room.title : String(localized: "散步中"),
                      systemImage: pet.walk == nil ? "house.fill" : "pawprint.fill")
                    .font(.subheadline.bold()).foregroundStyle(Color.nestTeal)
            }
            HStack(spacing: 12) {
                Label("心情 \(pet.mood)", systemImage: "heart.fill")
                Label("余粮 \(pet.rations)", systemImage: "takeoutbag.and.cup.and.straw.fill")
                Text(pet.feeling).foregroundStyle(Color.nestTeal)
                Spacer(minLength: 0)
                Button { showingWidgets = true } label: {
                    Image(systemName: "square.grid.2x2.fill")
                        .frame(width: 44, height: 44)
                        .background(Color.nestTeal.opacity(0.1), in: Circle())
                }
                .foregroundStyle(Color.nestTeal)
                .accessibilityLabel("小组件预览")
                .accessibilityIdentifier("nest.widgets")
                .disabled(!model.ready || model.busy || inFlight)
            }
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .monospacedDigit()
        }
        .lineLimit(1).minimumScaleFactor(0.68)
        .layoutPriority(1)
    }

    private func stage(pet: PetState, room: PetState.Room, date: Date) -> some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let size = min(w * 0.54, h * 0.56, 195)
            let centerY = h * 0.63
            let top = proxy.frame(in: .named("nest")).minY
            ZStack {
                NestScene(room: room)
                    .frame(width: min(w * 0.9, h * 0.87), height: h * 0.87)
                    .position(x: w/2, y: h * 0.46)
                Cushion()
                    .frame(width: min(w * 0.8, size * 1.55), height: size * 0.29)
                    .position(x: w/2, y: centerY + size * 0.43)
                if let walk = model.pet.walk, !inFlight {
                    WalkPreview(pet: pet, walk: walk) {
                        Task { try? await model.feed() }
                    }
                    .frame(maxWidth: 380)
                    .disabled(model.busy)
                    .transition(.opacity)
                }
                kitten(pet: pet, size: size, area: proxy.size, centerY: centerY, top: top,
                       sleeping: PetLife.asleep(at: date))
            }
            .frame(width: w, height: h)
        }
    }

    private func kitten(pet: PetState, size: CGFloat, area: CGSize, centerY: CGFloat,
                        top: CGFloat, sleeping: Bool) -> some View {
        let away = model.pet.walk != nil
        let limit = (area.width - size) / 2
        let x = min(max(drag.width, -limit), limit)
        let y = min(max(drag.height, -centerY + size/2), area.height - centerY - size/2)
        let progress: CGFloat = inFlight ? 0.58 : (away && !reduceMotion ? 1 : 0)
        let targetY = centerY - (centerY + top) * progress
        return PetPerformance(pet: pet, reaction: model.reaction, sleeping: sleeping,
                              held: dragging || away, reduceMotion: reduceMotion)
            .frame(width: size, height: size)
            .contentShape(Rectangle())
            .gesture(toss(height: area.height))
            .allowsHitTesting(!away && model.ready && !model.busy)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(pet.displayName)，\(pet.feeling)")
            .accessibilityHint("向上甩，或使用下方出门按钮")
            .accessibilityIdentifier(inFlight ? "nest.flying" : "nest.pet")
            .accessibilityHidden(away && !inFlight)
            .rotationEffect(.degrees(away || reduceMotion ? 0 : Double(x) * 0.08))
            .scaleEffect(dragging ? 1.06 : 1 - 0.92 * progress)
            .position(x: area.width/2 + (away ? 0 : x), y: away ? targetY : centerY + y)
            .opacity(away && !inFlight ? 0 : 1)
            .animation(reduceMotion ? .easeOut(duration: 0.12) :
                (away ? .easeIn(duration: 0.42) : .spring(response: 0.54, dampingFraction: 0.68)),
                       value: progress)
    }

    private func toss(height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named("nest"))
            .onChanged { value in
                dragging = true
                drag = value.translation
            }
            .onEnded { value in
                dragging = false
                let predicted = value.predictedEndTranslation
                let upwards = value.translation.height < -32 &&
                    predicted.height < -min(140, height * 0.36) &&
                    -predicted.height > abs(predicted.width)
                if upwards {
                    Task {
                        holdToss = NestStore.takingScreenshots
                        await model.leave()
                        if model.pet.walk == nil { holdToss = false }
                        resetPosition()
                    }
                } else { resetPosition() }
            }
    }

    private func resetPosition() {
        withAnimation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.66)) {
            drag = .zero
        }
    }

    private func controls(pet: PetState, date: Date) -> some View {
        let away = model.pet.walk != nil && !inFlight
        return VStack(spacing: 8) {
            Text(model.message ?? guidance(pet: pet, date: date, away: away))
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.8)
                .accessibilityIdentifier("nest.message")
            if model.ready {
                if !away && !inFlight { interactions }
                HStack(spacing: 12) {
                    Button {
                        Task { try? await model.feed() }
                    } label: {
                        Label(pet.rations == 0 ? String(localized: "免费喂食") : String(localized: "喂食"),
                              systemImage: "fish.fill")
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(Color.nestApricot, in: Capsule())
                    }
                    .accessibilityIdentifier("nest.feed")
                    Button {
                        Task {
                            if inFlight { holdToss = false }
                            else if away { await model.refresh(bringHome: true) }
                            else { await model.leave() }
                        }
                    } label: {
                        Label(away ? String(localized: "叫回家") : String(localized: "出门"),
                              systemImage: away ? "house.fill" : "figure.walk")
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .foregroundStyle(Color.white)
                            .background(Color.nestTeal, in: Capsule())
                    }
                    .accessibilityIdentifier(inFlight ? "nest.toss" : (away ? "nest.recall" : "nest.leave"))
                }
                .buttonStyle(.plain)
                .font(.headline)
                .lineLimit(1).minimumScaleFactor(0.72)
                .disabled(model.busy || dragging)
                Text(hint(pet: pet, away: away))
                    .font(.footnote).foregroundStyle(Color.nestTeal)
                    .multilineTextAlignment(.center)
            } else {
                Button("重新读取小窝") { Task { await model.refresh(visiting: true) } }
                    .buttonStyle(.borderedProminent).tint(Color.nestTeal)
                    .controlSize(.large).disabled(model.busy)
            }
        }
        .layoutPriority(1)
    }

    private var interactions: some View {
        HStack(spacing: 4) {
            playButton(.stroke, "摸摸", icon: "hand.raised.fill", id: "nest.stroke")
            playButton(.ball, "玩球", icon: "tennisball.fill", id: "nest.ball")
            playButton(.sit, "坐下", icon: "pawprint.fill", id: "nest.sit")
            Button { showingJournal = true } label: {
                Label("成长册", systemImage: "book.closed.fill")
                    .padding(.horizontal, 10)
                    .frame(minHeight: 44)
                    .background(Color.nestTeal.opacity(0.1), in: Capsule())
            }
            .accessibilityIdentifier("nest.journal")
        }
        .buttonStyle(.plain)
        .font(.system(.subheadline, design: .rounded, weight: .semibold))
        .foregroundStyle(Color.nestTeal)
        .lineLimit(1).minimumScaleFactor(0.72)
        .disabled(model.busy || dragging)
    }

    private func playButton(_ action: PetState.Play, _ title: LocalizedStringKey,
                            icon: String, id: String) -> some View {
        Button { model.play(action) } label: {
            Label(title, systemImage: icon)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityIdentifier(id)
    }

    private func hint(pet: PetState, away: Bool) -> String {
        if away { return String(localized: "轻点叫回家，可提前结束散步") }
        if let last = pet.lastMeal {
            return String(localized: "上次喂食 \(last.formatted(date: .abbreviated, time: .shortened))")
        }
        return String(localized: "向上甩出门散步 30 分钟 · 没有余粮也能免费喂")
    }

    private func guidance(pet: PetState, date: Date, away: Bool) -> String {
        if inFlight {
            return pet.life.name == nil ? String(localized: "团子飞向灵动岛！") :
                String(localized: "\(pet.displayName)飞向灵动岛！")
        }
        if away {
            return NestStore.localOnly ? String(localized: "实时活动预览") :
                String(localized: "回到桌面查看活动，点卡片叫它回家")
        }
        if let reaction = model.reaction { return reaction.line(for: pet) }
        if PetLife.asleep(at: date) { return String(localized: "睡着啦……早上六点见。") }
        if let occasion = pet.life.occasion(at: date) { return occasion.line }
        return pet.life.temperament.line
    }
}
