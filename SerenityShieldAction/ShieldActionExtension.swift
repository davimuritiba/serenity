import ManagedSettings
import UserNotifications
import Foundation

/// Botões da tela de bloqueio. "Fechar" fecha o app bloqueado. "Preciso mesmo usar" registra
/// um pedido de pausa no App Group e avisa por notificação: a extensão não pode abrir o
/// Serenity, então a pessoa toca na notificação (ou abre o app) para fazer a pausa.
final class ShieldActionExtension: ShieldActionDelegate {

    override func handle(action: ShieldAction, for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        responder(action, alvo: AlvoBloqueio(app: application), completionHandler)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        responder(action, alvo: AlvoBloqueio(site: webDomain), completionHandler)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        responder(action, alvo: AlvoBloqueio(categoria: category), completionHandler)
    }

    private func responder(_ action: ShieldAction, alvo: AlvoBloqueio,
                           _ completionHandler: @escaping (ShieldActionResponse) -> Void) {
        switch action {
        case .primaryButtonPressed:
            completionHandler(.close)
        case .secondaryButtonPressed:
            guard PausaStore.ativada else { completionHandler(.close); return }
            PausaStore.registrarPedido(alvo)
            let conteudo = UNMutableNotificationContent()
            conteudo.title = "Sua pausa está pronta"
            conteudo.body = "Toque aqui para respirar um pouco antes de decidir."
            conteudo.sound = .default
            conteudo.interruptionLevel = .timeSensitive
            let pedido = UNNotificationRequest(identifier: "pausa-com-intencao", content: conteudo, trigger: nil)
            UNUserNotificationCenter.current().add(pedido) { _ in
                // .defer mantém a tela de bloqueio e pede uma nova configuração, que agora
                // mostra "abra o Serenity" (para quem não permitiu notificações).
                completionHandler(.defer)
            }
        default:
            // Itens de submenu do botão secundário (iOS 27) e casos futuros: não usamos.
            completionHandler(.close)
        }
    }
}
