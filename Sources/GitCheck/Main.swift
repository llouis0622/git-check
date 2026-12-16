import AppKit
import GitCheckCore
import SwiftUI

@main
struct GitCheckApp: App {
    private let store = Store()

    init() {
        NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
    }

    var body: some Scene {
        WindowGroup("Git Check") {
            ContentView()
                .environment(store)
                .frame(minWidth: 900, minHeight: 500)
                .preferredColorScheme(.dark)
        }
        .defaultSize(width: 1400, height: 900)
    }
}

enum Palette {
    static let background = Color(white: 0.02)
    static let header = Color(white: 0.55)
    static let text = Color(white: 0.9)
    static let dim = Color(white: 0.6)
    static let selected = Color(white: 0.13)
    static let hover = Color(white: 0.08)
    static let lanes: [Color] = [
        Color(red: 0.30, green: 0.55, blue: 1.00),  // 파랑
        Color(red: 0.98, green: 0.76, blue: 0.10),  // 노랑
        Color(red: 0.85, green: 0.60, blue: 0.45),  // 살구
        Color(red: 0.93, green: 0.25, blue: 0.50),  // 분홍
        Color(red: 0.22, green: 0.74, blue: 0.62),  // 청록
        Color(red: 0.70, green: 0.42, blue: 0.95),  // 보라
        Color(red: 0.95, green: 0.38, blue: 0.33),  // 빨강
        Color(red: 0.50, green: 0.80, blue: 0.42),  // 초록
    ]
    static func lane(_ n: Int) -> Color { lanes[n % lanes.count] }
}
