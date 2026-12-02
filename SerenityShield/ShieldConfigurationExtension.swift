import ManagedSettings
import ManagedSettingsUI
import UIKit

/// Tela exibida ao abrir um app bloqueado. "Fechar" fecha o app; "Preciso mesmo usar" abre a
/// pausa com intenção (os toques são tratados pela extensão SerenityShieldAction).
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    private let frases = [
        "Respira. Você escolheu uma pausa.",
        "Seu tempo vale mais do que o scroll.",
        "Volte para o que importa.",
        "Um passo de cada vez. Você está indo bem."
    ]

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        tela(application.localizedDisplayName, alvo: AlvoBloqueio(app: application.token))
    }
    override func configuration(shielding application: Application,
                                in category: ActivityCategory) -> ShieldConfiguration {
        tela(application.localizedDisplayName,
             alvo: AlvoBloqueio(app: application.token, categoria: category.token))
    }
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        tela(webDomain.domain, alvo: AlvoBloqueio(site: webDomain.token))
    }
    override func configuration(shielding webDomain: WebDomain,
                                in category: ActivityCategory) -> ShieldConfiguration {
        tela(webDomain.domain, alvo: AlvoBloqueio(site: webDomain.token, categoria: category.token))
    }

    /// Estado da pausa para este alvo, lido do App Group (só leitura).
    private enum EstadoPausa { case disponivel, pedida, emFoco(ate: Date), desligada }

    private func estadoPausa(_ alvo: AlvoBloqueio, agora: Date = .now) -> EstadoPausa {
        guard PausaStore.ativada else { return .desligada }
        let fimDoFoco = RegrasStore.carregar().compactMap { regra -> Date? in
            guard regra.tipo == .foco, let fim = regra.fimDoFoco, fim > agora else { return nil }
            let sel = regra.selecao
            let contem = alvo.app.map(sel.applicationTokens.contains) == true
                || alvo.site.map(sel.webDomainTokens.contains) == true
                || alvo.categoria.map(sel.categoryTokens.contains) == true
            return contem ? fim : nil
        }.max()
        if let fimDoFoco { return .emFoco(ate: fimDoFoco) }
        if let pedido = PausaStore.pedidoPendente(agora: agora),
           pedido.alvo.app == alvo.app, pedido.alvo.site == alvo.site,
           agora.timeIntervalSince(pedido.criadoEm) < 2 * 60 {
            return .pedida
        }
        return .disponivel
    }

    private func tela(_ nome: String?, alvo: AlvoBloqueio) -> ShieldConfiguration {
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
        let app = nome ?? "Este app"
        var titulo = frases.randomElement() ?? "Hora de uma pausa."
        var subtitulo = "\(app) está bloqueado pelo Serenity."
        var botaoPausa: ShieldConfiguration.Label? = .init(text: "Preciso mesmo usar", color: lilas)

        switch estadoPausa(alvo) {
        case .disponivel:
            break
        case .pedida:
            titulo = "Sua pausa está pronta"
            subtitulo = "Toque na notificação do Serenity, ou abra o app, para respirar e decidir."
            botaoPausa = nil
        case .emFoco(let ate):
            subtitulo = "Você está em foco até \(ate.formatted(date: .omitted, time: .shortened)). Falta pouco."
            botaoPausa = nil
        case .desligada:
            botaoPausa = nil
        }

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: fundo,
            icon: icone,
            title: .init(text: titulo, color: texto),
            subtitle: .init(text: subtitulo, color: textoSecundario),
            primaryButtonLabel: .init(text: "Fechar", color: textoNoBotao),
            primaryButtonBackgroundColor: lilas,
            secondaryButtonLabel: botaoPausa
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
