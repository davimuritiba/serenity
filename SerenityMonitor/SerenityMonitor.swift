import DeviceActivity
import ManagedSettings
import UserNotifications
import Foundation

// Roda em segundo plano, com ~6 MB de memória: nada de Firebase, imagens ou lógica pesada.
final class SerenityMonitor: DeviceActivityMonitor {

    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        guard let regra = regra(de: activity), regra.ativa else { return }
        switch regra.tipo {
        case .agendamento:
            if regra.aplica(em: .now, parteDepoisDaMeiaNoite: activity.ehDepoisDaMeiaNoite) {
                Bloqueador.aplicar(regra)
            }
        case .limiteDiario:
            Bloqueador.remover(regra.id)                              // novo dia: libera
            ProgressoStore.atualizar { $0.contarLimiteAtivo(regra.id) }
        case .foco:
            Bloqueador.aplicar(regra)
        }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        if activity.ehFimDePausa {
            // Os 15 min da pausa com intenção acabaram: tudo volta a ser bloqueado.
            PausaStore.removerLiberacoesVencidas()
            Bloqueador.reaplicarTodas()
            return
        }
        guard let regra = regra(de: activity) else { return }   // já excluída pelo app
        Bloqueador.remover(regra.id)
        if regra.tipo == .foco {
            ProgressoStore.atualizar {
                $0.sessoesConcluidas += 1
                $0.minutosFoco += regra.duracaoFocoMinutos
            }
            RegrasStore.remover(id: regra.id)
            notificar("Sessão concluída",
                      "Parabéns! Você completou \(regra.duracaoFocoMinutos) minutos de foco.")
        }
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name,
                                         activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        guard let regra = regra(de: activity), regra.ativa else { return }
        switch event {
        case .aviso:
            notificar("Faltam 5 minutos", "Seu limite de \(regra.nome) está quase acabando.")
        case .limite:
            Bloqueador.aplicar(regra)
            ProgressoStore.atualizar { $0.contarLimiteExcedido(regra.id) }
            notificar("Limite atingido", "\(regra.nome) fica bloqueado até amanhã.")
        default:
            break
        }
    }

    private func regra(de activity: DeviceActivityName) -> RegraBloqueio? {
        activity.regraID.flatMap { RegrasStore.regra(id: $0) }
    }

    private func notificar(_ titulo: String, _ corpo: String) {
        let c = UNMutableNotificationContent()
        c.title = titulo
        c.body = corpo
        c.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }
}
