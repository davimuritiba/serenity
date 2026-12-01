import Foundation

/// Regras de horário sem dependência do Screen Time, para serem testáveis.
enum Horario {
    /// Duração mínima de um `DeviceActivitySchedule`.
    static let minimoMinutos = 15

    /// `inicio` e `fim` em minutos desde 00:00. Retorna a mensagem de erro ou `nil`.
    /// Horários que viram a meia-noite viram duas atividades (início→23:59 e 00:00→fim)
    /// e cada uma precisa ter ao menos 15 min; fim exatamente 00:00 gera só a primeira.
    static func erro(inicio: Int, fim: Int) -> String? {
        if fim > inicio {
            return fim - inicio < minimoMinutos
                ? "O bloqueio precisa durar pelo menos \(minimoMinutos) minutos." : nil
        }
        let antes = 24 * 60 - inicio
        let depois = fim
        if antes < minimoMinutos || (depois > 0 && depois < minimoMinutos) {
            return "Cada parte do horário (antes e depois da meia-noite) precisa ter ao menos \(minimoMinutos) minutos."
        }
        return nil
    }
}
