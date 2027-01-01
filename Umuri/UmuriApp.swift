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
    @State private var showDataWarning = false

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
        .toolbarBackground(DS.surface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .overlay(alignment: .top) {
            if let toast = store.toastMessage {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DS.onHeroEmerald)
                    Text(toast)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DS.onHero)
                        .lineLimit(2)
                    if let undoId = store.toastUndoTxnId {
                        Button("تراجع") {
                            store.toastMessage = nil
                            store.toastUndoTxnId = nil
                            store.undo(txnId: undoId)
                        }
                        .font(.subheadline.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(DS.onHeroGold.opacity(0.22)))
                        .foregroundStyle(DS.onHeroGold)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(
                    Capsule()
                        .fill(DS.hero)
                        .overlay(Capsule().stroke(DS.onHeroGold.opacity(0.5), lineWidth: 0.85))
                        .shadow(color: DS.heroDeep.opacity(0.35), radius: 10, y: 4)
                )
                .padding(.top, 8)
                .padding(.horizontal, 16)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: store.toastMessage)
        .onAppear { showDataWarning = store.dataWarning != nil }
        .onChange(of: store.dataWarning) { _, warning in
            if warning != nil { showDataWarning = true }
        }
        .alert("تنبيه حماية البيانات", isPresented: $showDataWarning) {
            if let latest = DataFile.listBackups().first {
                Button("استرجاع آخر نسخة احتياطية") {
                    store.showToast(store.restoreBackup(latest))
                }
            }
            Button("البدء من جديد", role: .destructive) {
                store.startFreshAfterCorruption()
            }
            Button("لاحقاً", role: .cancel) {}
        } message: {
            Text(store.dataWarning ?? "")
        }
        .sheet(isPresented: $showQuickAdd) {
            QuickAddView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
        }
    }
}
