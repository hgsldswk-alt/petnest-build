import Foundation
import SwiftUI

@MainActor
struct GrowthJournal: View {
    @ObservedObject var model: NestModel
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                let date = context.date
                let pet = model.pet.projected(at: date)
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        profile(pet, at: date)
                        growth(pet.life)
                        memories(pet)
                    }
                    .padding(20)
                }
                .background(Color.nestPaper.ignoresSafeArea())
            }
            .navigationTitle("成长册")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }.accessibilityIdentifier("journal.done")
                }
            }
            .sheet(isPresented: $editing) { ProfileEditor(model: model) }
        }
        .foregroundStyle(Color.nestInk)
        .tint(Color.nestTeal)
        .preferredColorScheme(.light)
    }

    private func profile(_ pet: PetState, at date: Date) -> some View {
        let life = pet.life
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Kitten(happy: true, stage: life.stage)
                    .padding(6).frame(width: 76, height: 76)
                    .background(Color.nestPaper, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: pet.displayName)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .lineLimit(1).minimumScaleFactor(0.65)
                    Text("相伴第 \(life.dayNumber(at: date)) 天")
                        .font(.subheadline.weight(.medium))
                }
                Spacer(minLength: 0)
                Button { editing = true } label: {
                    Image(systemName: "pencil")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.16), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("起名与生日")
                .accessibilityIdentifier("journal.edit")
                .disabled(!model.ready || model.busy)
            }
            if let occasion = life.occasion(at: date) {
                Label(occasion.line, systemImage: "party.popper.fill")
                    .foregroundStyle(Color.nestApricot).font(.subheadline.bold())
            }
            Divider().overlay(Color.nestPaper.opacity(0.35))
            HStack {
                Label("领养日", systemImage: "house.fill")
                Spacer()
                Text(life.adoptedAt.formatted(date: .abbreviated, time: .omitted))
            }
            HStack {
                Label("生日", systemImage: "birthday.cake.fill")
                Spacer()
                Text(life.birthday.displayDate.formatted(.dateTime.month(.wide).day()))
            }
        }
        .font(.subheadline.weight(.medium))
        .padding(16).foregroundStyle(Color.nestPaper)
        .background(Color.nestTeal, in: RoundedRectangle(cornerRadius: 24))
    }

    private func growth(_ life: PetLife) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(life.stage.title).font(.title3.bold()).accessibilityIdentifier("journal.stage")
                Text(life.temperament.title).font(.subheadline.bold())
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Color.nestApricot.opacity(0.4), in: Capsule())
                    .accessibilityIdentifier("journal.temperament")
                Spacer()
                if let next = life.stage.next {
                    Image(systemName: "arrow.right").accessibilityHidden(true)
                    Text(next.title).font(.subheadline.bold())
                }
            }
            Text(life.temperament.line).font(.subheadline).foregroundStyle(Color.nestTeal)
            HStack(spacing: 20) {
                counter("照顾天数", value: life.careDays, goal: life.stage.next?.goals.days)
                counter("互动次数", value: life.interactions, goal: life.stage.next?.goals.actions)
            }
            Text(life.stage.skill).font(.footnote)
            Text("每天照顾都算数，不必连续。常喂食、摸摸或玩球，性格也会慢慢变化。")
                .font(.footnote).foregroundStyle(Color.nestTeal)
        }
        .padding(.horizontal, 4)
    }

    private func counter(_ title: LocalizedStringKey, value: Int, goal: Int?) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(title)
                Spacer(minLength: 2)
                Text(verbatim: goal.map { "\(value)/\($0)" } ?? String(value)).monospacedDigit()
            }
            .font(.footnote.bold())
            .lineLimit(1).minimumScaleFactor(0.7)
            if let goal {
                ProgressView(value: Double(min(value, goal)), total: Double(goal))
                    .tint(Color.nestTeal)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func memories(_ pet: PetState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("我们的回忆").font(.title3.bold()).accessibilityIdentifier("journal.memories")
            ForEach(PetLife.Memory.Kind.allCases, id: \.self) { kind in
                if let memory = pet.life.memories.first(where: { $0.kind == kind }) {
                    NavigationLink {
                        MemoryDetail(memory: memory, name: pet.displayName)
                    } label: {
                        memoryRow(kind, date: memory.date)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("journal." + kind.rawValue)
                } else {
                    memoryRow(kind, date: nil)
                }
            }
        }
    }

    private func memoryRow(_ kind: PetLife.Memory.Kind, date: Date?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: kind.symbol).frame(width: 36, height: 36)
                .background(date == nil ? Color.nestInk.opacity(0.08) : Color.nestApricot, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title).font(.subheadline.bold())
                Text(date?.formatted(date: .abbreviated, time: .omitted) ?? kind.hint)
                    .font(.caption).foregroundStyle(Color.nestTeal)
            }
            Spacer(minLength: 0)
            Image(systemName: date == nil ? "lock" : "chevron.right")
                .font(.footnote.bold()).foregroundStyle(Color.nestTeal)
        }
        .padding(.vertical, 8).padding(.horizontal, 12)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

private extension PetLife.Birthday {
    var displayDate: Date {
        PetLife.calendar.date(from: DateComponents(year: 2000, month: month, day: day)) ?? .distantPast
    }
}

@MainActor
private struct ProfileEditor: View {
    @ObservedObject var model: NestModel
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var month: Int
    @State private var day: Int

    init(model: NestModel) {
        self.model = model
        let life = model.pet.life
        _name = State(initialValue: life.name ?? "")
        _month = State(initialValue: life.birthday.month)
        _day = State(initialValue: life.birthday.day)
    }

    private var lastDay: Int {
        switch month {
        case 2: return 29
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("名字") {
                    TextField("团子", text: $name)
                        .accessibilityIdentifier("profile.name")
                        .onChange(of: name) { _, text in
                            if text.count > 12 { name = String(text.prefix(12)) }
                        }
                    Text("最多 12 个字，留空使用默认名字。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("生日") {
                    Picker("月", selection: $month) {
                        ForEach(1...12, id: \.self) { Text(String($0)).tag($0) }
                    }
                    .onChange(of: month) { _, _ in day = min(day, lastDay) }
                    Picker("日", selection: $day) {
                        ForEach(1...lastDay, id: \.self) { Text(String($0)).tag($0) }
                    }
                    Text("默认和领养日同一天。修改生日不会让它提前长大。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if !model.ready, let message = model.message { Text(message) }
            }
            .scrollContentBackground(.hidden)
            .background(Color.nestPaper)
            .navigationTitle("起名与生日")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let parts = DateComponents(year: 2000, month: month, day: min(day, lastDay))
                        guard let date = PetLife.calendar.date(from: parts) else { return }
                        Task {
                            if await model.edit(name: name, birthday: PetLife.Birthday(date)) { dismiss() }
                        }
                    }
                    .disabled(!model.ready || model.busy)
                    .accessibilityIdentifier("profile.save")
                }
            }
        }
        .tint(Color.nestTeal)
    }
}
