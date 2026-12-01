import Foundation

/// Textos das regras (dias, horários, minutos) usados em RegrasView e EditarRegraView.
/// Os nomes dos dias ficam fixos em português, como o resto do app.
enum FormatoRegra {
    struct Dia: Identifiable {
        /// Padrão do Calendar: 1 = domingo … 7 = sábado.
        let numero: Int
        let letra: String
        let abreviado: String
        let nome: String
        var id: Int { numero }
    }

    static let dias: [Dia] = [
        Dia(numero: 1, letra: "D", abreviado: "Dom", nome: "Domingo"),
        Dia(numero: 2, letra: "S", abreviado: "Seg", nome: "Segunda-feira"),
        Dia(numero: 3, letra: "T", abreviado: "Ter", nome: "Terça-feira"),
        Dia(numero: 4, letra: "Q", abreviado: "Qua", nome: "Quarta-feira"),
        Dia(numero: 5, letra: "Q", abreviado: "Qui", nome: "Quinta-feira"),
        Dia(numero: 6, letra: "S", abreviado: "Sex", nome: "Sexta-feira"),
        Dia(numero: 7, letra: "S", abreviado: "Sáb", nome: "Sábado"),
    ]

    /// "Todos os dias", "Dias úteis", "Fins de semana" ou "Seg, Qua, Sex".
    static func resumoDias(_ selecionados: Set<Int>) -> String {
        if selecionados == Set(1...7) { return "Todos os dias" }
        if selecionados == Set(2...6) { return "Dias úteis" }
        if selecionados == Set([1, 7]) { return "Fins de semana" }
        if selecionados.isEmpty { return "Nenhum dia" }
        return dias.filter { selecionados.contains($0.numero) }
            .map(\.abreviado)
            .joined(separator: ", ")
    }

    /// Horário no formato do aparelho (ex.: "22:00").
    static func hora(_ hora: Int, _ minuto: Int) -> String {
        guard let data = Calendar.current.date(bySettingHour: hora, minute: minuto, second: 0, of: .now) else {
            return String(format: "%02d:%02d", hora, minuto)
        }
        return data.formatted(date: .omitted, time: .shortened)
    }

    /// "45 min", "1 h", "1 h 30 min".
    static func minutos(_ total: Int) -> String {
        let h = total / 60, m = total % 60
        switch (h, m) {
        case (0, _): return "\(m) min"
        case (_, 0): return "\(h) h"
        default: return "\(h) h \(m) min"
        }
    }

    /// Linha de resumo mostrada na lista de regras.
    static func resumo(_ regra: RegraBloqueio) -> String {
        switch regra.tipo {
        case .agendamento:
            let horario = "\(hora(regra.inicioHora, regra.inicioMinuto))–\(hora(regra.fimHora, regra.fimMinuto))"
            return "\(resumoDias(regra.diasDaSemana)) · \(horario)"
        case .limiteDiario:
            return "Até \(minutos(regra.limiteMinutos)) por dia"
        case .foco:
            return "Sessão de foco"
        }
    }

    static func itens(_ quantidade: Int) -> String {
        quantidade == 1 ? "1 item" : "\(quantidade) itens"
    }
}
