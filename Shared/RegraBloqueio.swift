import Foundation
import FamilyControls
import DeviceActivity

enum TipoRegra: String, Codable, Sendable {
    case agendamento   // bloqueia num intervalo de horário
    case limiteDiario  // bloqueia após X minutos de uso no dia
    case foco          // sessão de foco imediata
}

struct RegraBloqueio: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var nome: String
    var tipo: TipoRegra
    var selecao = FamilyActivitySelection()
    var ativa: Bool = true

    // Agendamento. Dias no padrão do Calendar: 1 = domingo ... 7 = sábado
    var diasDaSemana: Set<Int> = [2, 3, 4, 5, 6]
    var inicioHora = 22, inicioMinuto = 0
    var fimHora = 7, fimMinuto = 0

    // Limite diário
    var limiteMinutos = 30

    // Foco
    var fimDoFoco: Date?
    var duracaoFocoMinutos = 25

    static let minimoMinutosAtividade = Horario.minimoMinutos
    static let limiteMinimo = 5, limiteMaximo = 480

    var viraAMeiaNoite: Bool {
        (fimHora, fimMinuto) <= (inicioHora, inicioMinuto)
    }

    var quantidadeSelecionada: Int {
        selecao.applicationTokens.count
            + selecao.categoryTokens.count
            + selecao.webDomainTokens.count
    }

    /// Para a parte depois da meia-noite, vale o dia da semana ANTERIOR.
    func aplica(em data: Date, parteDepoisDaMeiaNoite: Bool,
                calendario: Calendar = .current) -> Bool {
        let referencia = parteDepoisDaMeiaNoite
            ? calendario.date(byAdding: .day, value: -1, to: data) ?? data
            : data
        return diasDaSemana.contains(calendario.component(.weekday, from: referencia))
    }

    /// Mensagem em português se a regra não pode ser agendada; `nil` se está tudo certo.
    /// O DeviceActivity recusa intervalos menores que 15 min, inclusive em cada metade
    /// de um horário que vira a meia-noite (ex.: 23:50–07:00 gera uma parte de 9 min).
    var erroDeValidacao: String? {
        if nome.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Dê um nome à regra." }
        if quantidadeSelecionada == 0 { return "Escolha pelo menos um app, categoria ou site." }
        switch tipo {
        case .agendamento:
            if diasDaSemana.isEmpty { return "Escolha pelo menos um dia da semana." }
            return Horario.erro(inicio: inicioHora * 60 + inicioMinuto, fim: fimHora * 60 + fimMinuto)
        case .limiteDiario:
            if !(Self.limiteMinimo...Self.limiteMaximo).contains(limiteMinutos) {
                return "O limite deve ficar entre \(Self.limiteMinimo) e \(Self.limiteMaximo) minutos."
            }
        case .foco:
            break
        }
        return nil
    }
}

// Nomes usados no DeviceActivityCenter
extension DeviceActivityName {
    /// parte: "" (normal), "-a" (até 23:59) ou "-b" (a partir de 00:00)
    static func para(_ id: UUID, parte: String = "") -> DeviceActivityName {
        DeviceActivityName(id.uuidString + parte)
    }
    var regraID: UUID? { UUID(uuidString: String(rawValue.prefix(36))) }
    var ehDepoisDaMeiaNoite: Bool { rawValue.hasSuffix("-b") }
}

extension DeviceActivityEvent.Name {
    static let limite = Self("limite")
    static let aviso = Self("aviso")   // 5 min antes do limite
}
