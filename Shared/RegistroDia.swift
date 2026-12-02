import Foundation

struct RegistroDia: Codable, Identifiable, Equatable {
    var dia: String                 // "yyyy-MM-dd", fuso local
    var minutosFoco = 0
    var sessoesConcluidas = 0
    var sessoesInterrompidas = 0
    var limitesAtivos = 0           // limites diários vigentes no dia
    var limitesExcedidos = 0
    /// Pausa com intenção: quantas vezes a pessoa desistiu de abrir e quantas liberou.
    var impulsosResistidos = 0
    var pausasLiberadas = 0
    /// IDs das regras já contadas hoje. Evitam contar duas vezes quando a regra é
    /// reagendada no mesmo dia (o sistema chama `intervalDidStart` de novo).
    var regrasContadas: [String] = []
    var regrasExcedidas: [String] = []

    var id: String { dia }

    var dentroDosLimites: Bool { limitesAtivos > 0 && limitesExcedidos == 0 }

    init(dia: String, minutosFoco: Int = 0, sessoesConcluidas: Int = 0,
         sessoesInterrompidas: Int = 0, limitesAtivos: Int = 0, limitesExcedidos: Int = 0,
         impulsosResistidos: Int = 0, pausasLiberadas: Int = 0) {
        self.dia = dia
        self.minutosFoco = minutosFoco
        self.sessoesConcluidas = sessoesConcluidas
        self.sessoesInterrompidas = sessoesInterrompidas
        self.limitesAtivos = limitesAtivos
        self.limitesExcedidos = limitesExcedidos
        self.impulsosResistidos = impulsosResistidos
        self.pausasLiberadas = pausasLiberadas
    }

    /// Tolerante a campos ausentes, para que novas versões leiam dados antigos.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dia = try c.decode(String.self, forKey: .dia)
        minutosFoco = try c.decodeIfPresent(Int.self, forKey: .minutosFoco) ?? 0
        sessoesConcluidas = try c.decodeIfPresent(Int.self, forKey: .sessoesConcluidas) ?? 0
        sessoesInterrompidas = try c.decodeIfPresent(Int.self, forKey: .sessoesInterrompidas) ?? 0
        limitesAtivos = try c.decodeIfPresent(Int.self, forKey: .limitesAtivos) ?? 0
        limitesExcedidos = try c.decodeIfPresent(Int.self, forKey: .limitesExcedidos) ?? 0
        impulsosResistidos = try c.decodeIfPresent(Int.self, forKey: .impulsosResistidos) ?? 0
        pausasLiberadas = try c.decodeIfPresent(Int.self, forKey: .pausasLiberadas) ?? 0
        regrasContadas = try c.decodeIfPresent([String].self, forKey: .regrasContadas) ?? []
        regrasExcedidas = try c.decodeIfPresent([String].self, forKey: .regrasExcedidas) ?? []
    }

    mutating func contarLimiteAtivo(_ regra: UUID) {
        guard !regrasContadas.contains(regra.uuidString) else { return }
        regrasContadas.append(regra.uuidString)
        limitesAtivos += 1
    }

    mutating func contarLimiteExcedido(_ regra: UUID) {
        guard !regrasExcedidas.contains(regra.uuidString) else { return }
        regrasExcedidas.append(regra.uuidString)
        limitesExcedidos += 1
    }
}
