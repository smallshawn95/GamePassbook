import SwiftUI

struct RootView: View {
    var body: some View {
        ContentUnavailableView(
            "app.name",
            systemImage: "gamecontroller",
            description: Text("app.tagline")
        )
    }
}

#Preview {
    RootView()
}
