import Foundation

/// Endereços usados nas telas do Perfil.
enum PerfilLinks {
    /// Placeholder: trocar pela URL pública da política de privacidade antes de publicar.
    static let politicaPrivacidade = URL(string: "https://example.com/serenity/privacidade")
}

enum PerfilAmbiente {
    /// Em #Preview o Firebase não está configurado; checagens automáticas de rede ficam desligadas.
    static var emPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    static var versaoApp: String? {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
    }
}
