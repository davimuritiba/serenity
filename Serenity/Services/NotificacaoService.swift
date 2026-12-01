import Foundation
import UIKit
import UserNotifications

/// Notificações locais (as remotas não são usadas). Quem dispara os avisos de limite e de
/// fim de foco é a extensão Monitor; aqui só cuidamos da permissão.
@MainActor @Observable
final class NotificacaoService {
    private(set) var status: UNAuthorizationStatus = .notDetermined

    var permitidas: Bool { status == .authorized || status == .provisional }

    func atualizarStatus() async {
        status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    func pedirPermissao() async {
        _ = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])
        await atualizarStatus()
    }

    /// Depois de negada, a permissão só muda nos Ajustes do iPhone.
    func abrirAjustes() {
        guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
