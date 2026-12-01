import Foundation

/// Cálculos puros sobre os registros diários. Sem Firebase, para ser testável.
enum CalculoProgresso {
    /// Dias seguidos dentro dos limites. Hoje conta se já tem limite ativo e nenhum foi atingido.
    static func sequencia(_ registros: [String: RegistroDia], hoje: Date = .now,
                          calendario: Calendar = .current) -> Int {
        var total = 0
        if let r = registros[ProgressoStore.chaveDia(hoje, calendario: calendario)],
           r.limitesAtivos > 0 {
            if r.limitesExcedidos > 0 { return 0 }
            total = 1
        }
        var data = calendario.date(byAdding: .day, value: -1, to: hoje) ?? hoje
        while let r = registros[ProgressoStore.chaveDia(data, calendario: calendario)],
              r.dentroDosLimites {
            total += 1
            guard let anterior = calendario.date(byAdding: .day, value: -1, to: data) else { break }
            data = anterior
        }
        return total
    }

    /// Últimos n dias em ordem cronológica, preenchendo dias sem registro com zeros.
    static func ultimosDias(_ n: Int, _ registros: [String: RegistroDia],
                            hoje: Date = .now, calendario: Calendar = .current) -> [RegistroDia] {
        (0..<n).reversed().map { atras in
            let data = calendario.date(byAdding: .day, value: -atras, to: hoje) ?? hoje
            let chave = ProgressoStore.chaveDia(data, calendario: calendario)
            return registros[chave] ?? RegistroDia(dia: chave)
        }
    }

    /// Estado de um dia para a linha de quadradinhos do gráfico.
    enum EstadoDia { case dentro, excedido, semDados }

    static func estado(_ r: RegistroDia) -> EstadoDia {
        if r.limitesExcedidos > 0 { return .excedido }
        if r.limitesAtivos > 0 { return .dentro }
        return .semDados
    }
}
