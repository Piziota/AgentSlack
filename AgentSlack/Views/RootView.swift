import SwiftUI

struct RootView: View {
    @Environment(WorkspaceStore.self) private var store

    var body: some View {
        WorkspaceHomeView()
            .tint(AppTheme.accent)
            .overlay(alignment: .top) {
                if let banner = store.banner {
                    Text(banner)
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.top, 8)
                        .onTapGesture { store.banner = nil }
                        .task {
                            try? await Task.sleep(nanoseconds: 3_000_000_000)
                            if store.banner == banner {
                                store.banner = nil
                            }
                        }
                }
            }
    }
}
