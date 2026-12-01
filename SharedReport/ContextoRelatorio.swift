import DeviceActivity
import SwiftUI   // DeviceActivityReport fica no overlay SwiftUI do DeviceActivity

// Membro do app e da extensão SerenityReport: os dois precisam do mesmo Context.
extension DeviceActivityReport.Context {
    static let usoTotal = Self("Uso total")
}
