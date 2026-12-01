import ManagedSettings
import ManagedSettingsUI
import UIKit

/// Tela exibida ao abrir um app bloqueado. O botão "Fechar" usa o comportamento padrão
/// do sistema (fecha o app), então não há extensão Shield Action no MVP.
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    private let frases = [
        "Respira. Você escolheu uma pausa.",
        "Seu tempo vale mais do que o scroll.",
        "Volte para o que importa.",
        "Um passo de cada vez. Você está indo bem."
    ]

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        tela(application.localizedDisplayName)
    }
    override func configuration(shielding application: Application,
                                in category: ActivityCategory) -> ShieldConfiguration {
        tela(application.localizedDisplayName)
    }
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        tela(webDomain.domain)
    }
    override func configuration(shielding webDomain: WebDomain,
                                in category: ActivityCategory) -> ShieldConfiguration {
        tela(webDomain.domain)
    }

    private func tela(_ nome: String?) -> ShieldConfiguration {
        // Paleta "Crepúsculo", sempre na versão noturna: a tela de bloqueio é um momento de pausa.
        // O iOS usa sempre a fonte do sistema aqui; só as cores mudam.
        let fundo = UIColor(hex: 0x11111D)
        let lilas = UIColor(hex: 0xA99BFF)
        let texto = UIColor(hex: 0xECEAF7)
        let textoSecundario = UIColor(hex: 0x9B98B7)
        let textoNoBotao = UIColor(hex: 0x16132E)
        // "LogoShield" fica no Assets da extensão; até existir, usa um símbolo do sistema.
        let icone = UIImage(named: "LogoShield")
            ?? UIImage(systemName: "leaf.circle.fill")?
                .withTintColor(lilas, renderingMode: .alwaysOriginal)
        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: fundo,
            icon: icone,
            title: .init(text: frases.randomElement() ?? "Hora de uma pausa.", color: texto),
            subtitle: .init(text: "\(nome ?? "Este app") está bloqueado pelo Serenity.",
                            color: textoSecundario),
            primaryButtonLabel: .init(text: "Fechar", color: textoNoBotao),
            primaryButtonBackgroundColor: lilas
        )
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat(hex >> 16 & 0xFF) / 255,
                  green: CGFloat(hex >> 8 & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
