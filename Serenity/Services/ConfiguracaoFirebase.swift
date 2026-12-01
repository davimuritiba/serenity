import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

/// Decide onde o app se conecta. Chame `configurar()` uma vez, antes de qualquer uso do Firebase.
///
/// - **Emulador** (padrão no Debug): o Firebase local do `docker compose up -d`. O host vem do
///   Info.plist (`FirebaseEmuladorHost`, build setting `FIREBASE_EMULADOR_HOST`) ou da variável
///   de ambiente `SERENITY_EMULADOR_HOST`. No Simulador é `localhost`; num iPhone físico, use o
///   IP do Mac na mesma rede (ex.: 192.168.0.10).
/// - **Real**: Release com `Config/GoogleService-Info.plist`.
/// - **Indisponível**: nenhum dos dois; o app mostra um aviso.
enum ConfiguracaoFirebase {
    enum Modo: Equatable { case emulador(host: String), real, indisponivel }

    static let portaAuth = 9099
    static let portaFirestore = 8080
    /// Projetos "demo-*" funcionam só com o emulador, sem existir no Google.
    static let projetoDemo = "demo-serenity"

    static var hostEmulador: String? {
        let env = ProcessInfo.processInfo.environment["SERENITY_EMULADOR_HOST"]
        let plist = Bundle.main.object(forInfoDictionaryKey: "FirebaseEmuladorHost") as? String
        let host = (env?.isEmpty == false ? env : plist)?.trimmingCharacters(in: .whitespaces)
        return host?.isEmpty == false ? host : nil
    }

    private static var temArquivoReal: Bool {
        Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil
    }

    static func configurar() -> Modo {
        if let host = hostEmulador {
            if temArquivoReal {
                FirebaseApp.configure()
            } else {
                FirebaseApp.configure(options: opcoesDemo())
            }
            Auth.auth().useEmulator(withHost: host, port: portaAuth)
            // Explícito: com o SDK 11.15 o `useEmulator` do Firestore manteve o SSL ligado
            // ("Ssl handshake failed ... WRONG_VERSION_NUMBER"), e o emulador só fala HTTP.
            let ajustes = Firestore.firestore().settings
            ajustes.host = "\(host):\(portaFirestore)"
            ajustes.isSSLEnabled = false
            ajustes.cacheSettings = MemoryCacheSettings()   // nada de cache em disco entre resets do emulador
            Firestore.firestore().settings = ajustes
            return .emulador(host: host)
        }
        if temArquivoReal {
            FirebaseApp.configure()
            return .real
        }
        return .indisponivel
    }

    /// Opções falsas, mas no formato que o SDK valida. Só servem para o emulador.
    private static func opcoesDemo() -> FirebaseOptions {
        let opcoes = FirebaseOptions(googleAppID: "1:123456789012:ios:0123456789abcdef",
                                     gcmSenderID: "123456789012")
        opcoes.projectID = projetoDemo
        opcoes.apiKey = "chave-falsa-do-emulador"   // o emulador aceita qualquer valor
        opcoes.bundleID = Bundle.main.bundleIdentifier ?? "com.davimuritiba.serenity"
        return opcoes
    }
}
