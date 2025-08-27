import SwiftUI

public struct ContentView: View {
    public var body: some View {
        HomeView()
            .onAppear {
                // Initialize database on app launch
                _ = DatabaseManager.shared
            }
    }
    
    public init() {}
}
