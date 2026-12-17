import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        MainTabView()
            #if DEBUG
            .task { SampleData.seedIfRequested(into: modelContext) }
            #endif
    }
}

#Preview {
    RootView()
        .environment(AppEnvironment.mock())
        .modelContainer(PreviewData.container)
}
