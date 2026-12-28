import SwiftUI

@main
struct RouseApp: App {
    @StateObject private var store = AlarmStore()
    @Environment(\.scenePhase) private var phase
    private let tick = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some Scene {
        WindowGroup {
            AlarmList()
                .environmentObject(store)
                .fullScreenCover(isPresented: .constant(store.active != nil)) {
                    Puzzle().environmentObject(store)
                }
                .preferredColorScheme(.dark)
                .tint(.orange)
                .onReceive(tick) { _ in store.refresh() }
                .onChange(of: phase, initial: true) {
                    if phase == .active { Task { await store.sync() } }
                }
        }
    }
}
