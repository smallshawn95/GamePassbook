import SwiftUI

struct RootView: View {
    var body: some View {
        MainTabView()
    }
}

#Preview {
    RootView()
        .environment(AppEnvironment.mock())
        .modelContainer(PreviewData.container)
}
