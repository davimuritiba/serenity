import Foundation

enum AppGroup {
    /// Lido do Info.plist (chave `AppGroupID`, preenchida pelo build setting `APP_GROUP_ID`),
    /// para que app e extensões usem sempre o mesmo grupo.
    static let id: String = Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String
        ?? "group.com.davimuritiba.serenity"

    static var defaults: UserDefaults {
        guard let d = UserDefaults(suiteName: id) else {
            // Só acontece se o id for inválido (ex.: igual ao bundle ID): erro de configuração.
            fatalError("App Group \(id) não configurado em Signing & Capabilities")
        }
        return d
    }
}
