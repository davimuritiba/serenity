import SwiftUI
import UIKit

/// Tema do app, escolhido no Perfil. "Automática" segue o iPhone.
/// Todas as cores da marca (Recursos/Assets) já têm versão clara e escura.
enum Aparencia: String, CaseIterable, Identifiable {
    case automatica, clara, escura

    static let chave = "aparencia"

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .automatica: "Automática"
        case .clara: "Clara"
        case .escura: "Escura"
        }
    }

    var simbolo: String {
        switch self {
        case .automatica: "circle.lefthalf.filled"
        case .clara: "sun.max"
        case .escura: "moon"
        }
    }

    private var estiloUIKit: UIUserInterfaceStyle {
        switch self {
        case .automatica: .unspecified
        case .clara: .light
        case .escura: .dark
        }
    }

    /// Aplica em todas as janelas do app. Pela janela (e não por `preferredColorScheme`)
    /// o tema vale também para folhas, alertas e o seletor de apps do sistema, e voltar
    /// para "Automática" funciona sem reiniciar o app.
    @MainActor
    func aplicar() {
        for cena in UIApplication.shared.connectedScenes {
            guard let janelas = (cena as? UIWindowScene)?.windows else { continue }
            for janela in janelas { janela.overrideUserInterfaceStyle = estiloUIKit }
        }
    }
}

extension View {
    /// Mantém as janelas no tema escolhido (`@AppStorage(Aparencia.chave)`).
    func aparenciaDoApp(_ aparencia: Aparencia) -> some View {
        onAppear { aparencia.aplicar() }
            .onChange(of: aparencia) { _, nova in nova.aplicar() }
    }
}
