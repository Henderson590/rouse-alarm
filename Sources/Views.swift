import SwiftUI

struct AlarmList: View {
    @EnvironmentObject var store: AlarmStore
    @State private var editing: WakeAlarm?

    var body: some View {
        NavigationStack {
            List {
                if let problem = store.problem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                }
                Section {
                    ForEach(store.alarms) { alarm in
                        HStack {
                            Button { editing = alarm } label: {
                                VStack(alignment: .leading) {
                                    Text(timeText(alarm)).font(.system(size: 44, weight: .semibold, design: .rounded))
                                    Text("\(dayText(alarm)) · \(alarm.rings) rings, \(alarm.gapMinutes) min apart")
                                        .font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                            Spacer()
                            Toggle("On", isOn: Binding(
                                get: { alarm.enabled },
                                set: { on in var a = alarm; a.enabled = on; store.upsert(a) }))
                                .labelsHidden()
                        }
                    }
                    .onDelete(perform: store.delete)
                }
                Section("Test it before you trust it") {
                    Button("Ring in about 2 minutes") { store.testAlarm() }
                    Text("Lock your phone, leave it where you sleep, and wear your watch.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Loudness: check these once") {
                    Text("Settings › Sounds & Haptics: drag the alarm or ringtone volume all the way up, turn Change with Buttons off, and set Haptics to always play.")
                    Text("Settings › Face ID & Attention: turn Attention Aware Features off. It can quiet alarms.")
                    Text("Watch app › Sounds & Haptics: choose Prominent haptics.")
                }
                .font(.footnote)
            }
            .navigationTitle("Rouse")
            .toolbar {
                Button { editing = WakeAlarm() } label: { Image(systemName: "plus") }
            }
            .sheet(item: $editing) { AlarmEditor(alarm: $0) }
        }
    }

    private func timeText(_ a: WakeAlarm) -> String {
        let d = Calendar.current.date(from: DateComponents(hour: a.hour, minute: a.minute)) ?? Date()
        return d.formatted(date: .omitted, time: .shortened)
    }

    private func dayText(_ a: WakeAlarm) -> String {
        if a.weekdays.isEmpty { return "Once" }
        if a.weekdays.count == 7 { return "Every day" }
        return a.weekdays.sorted().map { Calendar.current.shortWeekdaySymbols[$0 - 1] }.joined(separator: " ")
    }
}

struct AlarmEditor: View {
    @EnvironmentObject var store: AlarmStore
    @Environment(\.dismiss) private var dismiss
    @State var alarm: WakeAlarm

    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: alarm.hour, minute: alarm.minute)) ?? Date() },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                alarm.hour = c.hour ?? 7
                alarm.minute = c.minute ?? 0
            })
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel).labelsHidden()
                Section("Repeat (none = once)") {
                    ForEach(1...7, id: \.self) { day in
                        Toggle(Calendar.current.weekdaySymbols[day - 1], isOn: Binding(
                            get: { alarm.weekdays.contains(day) },
                            set: { on in if on { alarm.weekdays.insert(day) } else { alarm.weekdays.remove(day) } }))
                    }
                }
                Section("Backup rings") {
                    Stepper("\(alarm.rings) rings", value: $alarm.rings, in: 2...8)
                    Stepper("\(alarm.gapMinutes) minutes apart", value: $alarm.gapMinutes, in: 2...5)
                }
            }
            .navigationTitle("Alarm")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { alarm.enabled = true; store.upsert(alarm); dismiss() }
                }
            }
        }
    }
}

/// The only way to call off the backup rings.
struct Puzzle: View {
    @EnvironmentObject var store: AlarmStore
    @State private var a = Int.random(in: 12...29)
    @State private var b = Int.random(in: 3...9)
    @State private var c = Int.random(in: 11...49)
    @State private var answer = ""
    @State private var done = 0
    @FocusState private var typing: Bool

    var body: some View {
        VStack(spacing: 24) {
            Text("Get up.").font(.system(size: 56, weight: .black, design: .rounded))
            Text("Solve 3 to cancel the backup rings. \(done)/3")
            Text("\(a) × \(b) + \(c)").font(.system(size: 44, weight: .bold, design: .monospaced))
            TextField("Answer", text: $answer)
                .keyboardType(.numberPad).focused($typing)
                .font(.largeTitle).multilineTextAlignment(.center)
                .textFieldStyle(.roundedBorder).frame(width: 200)
            Button("Check") {
                if Int(answer) == a * b + c { done += 1 }
                if done == 3 { store.solved(); return }
                a = Int.random(in: 12...29); b = Int.random(in: 3...9); c = Int.random(in: 11...49)
                answer = ""
            }
            .buttonStyle(.borderedProminent).controlSize(.large)
        }
        .padding()
        .onAppear { typing = true }
    }
}
