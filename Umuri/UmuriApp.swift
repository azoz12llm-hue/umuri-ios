import SwiftUI

@main
struct UmuriApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.dark)
                .tint(DS.gold)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { store.reload() }
                }
                .onOpenURL { url in
                    store.handleDeepLink(url)
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @State private var tab = 0
    @State private var showQuickAdd = false

    var body: some View {
        TabView(selection: $tab) {
            HomeView(showQuickAdd: $showQuickAdd)
                .tabItem { Label("الرئيسية", systemImage: "house.fill") }
                .tag(0)
            FinanceView()
                .tabItem { Label("المالية", systemImage: "wallet.pass.fill") }
                .tag(1)
            MusterView()
                .tabItem { Label("التحضير", systemImage: "shield.lefthalf.filled") }
                .tag(2)
            BotView()
                .tabItem { Label("البوت", systemImage: "chart.xyaxis.line") }
                .tag(3)
            MoreView()
                .tabItem { Label("المزيد", systemImage: "square.grid.2x2.fill") }
                .tag(4)
        }
        .overlay(alignment: .top) {
            if let toast = store.toastMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DS.emerald)
                    Text(toast)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DS.beige)
                        .lineLimit(2)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Capsule().fill(DS.surface2)
                    .overlay(Capsule().stroke(DS.line, lineWidth: 1)))
                .padding(.top, 8)
                .padding(.horizontal, 16)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: store.toastMessage)
        .sheet(isPresented: $showQuickAdd) {
            QuickAddView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.dark)
        }
    }
}
