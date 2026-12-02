import Foundation

/// Padrões dos impulsos de um período: quantos foram vencidos, o motivo e o horário
/// mais comuns e o alvo (app/site) que mais puxa. Puro, para ser testável: o alvo é
/// genérico (no app é `AlvoBloqueio`; nos testes, uma String).
struct ResumoImpulsos<Alvo: Hashable> {
    struct Item {
        var alvo: Alvo
        var motivo: MotivoImpulso
        var liberou: Bool
        var data: Date
    }

    enum Periodo: String {
        case madrugada, manha = "manhã", tarde, noite

        init(hora: Int) {
            switch hora {
            case 0..<6: self = .madrugada
            case 6..<12: self = .manha
            case 12..<18: self = .tarde
            default: self = .noite
            }
        }

        /// "de manhã", "à tarde", "à noite", "de madrugada"
        var expressao: String {
            switch self {
            case .madrugada: "de madrugada"
            case .manha: "de manhã"
            case .tarde: "à tarde"
            case .noite: "à noite"
            }
        }
    }

    let total: Int
    let resistidos: Int
    let motivoMaisComum: MotivoImpulso?
    /// Parte dos impulsos com o motivo mais comum, de 0 a 100.
    let percentualDoMotivo: Int
    let periodoMaisComum: Periodo?
    let alvoMaisComum: Alvo?
    let vezesDoAlvo: Int

    var percentualResistidos: Int {
        total == 0 ? 0 : Int((Double(resistidos) / Double(total) * 100).rounded())
    }

    init(_ itens: [Item], calendario: Calendar = .current) {
        total = itens.count
        resistidos = itens.filter { !$0.liberou }.count

        let motivo = Self.maisComum(itens.map(\.motivo), desempate: MotivoImpulso.allCases)
        motivoMaisComum = motivo?.valor
        percentualDoMotivo = total == 0 ? 0
            : Int((Double(motivo?.vezes ?? 0) / Double(total) * 100).rounded())

        let periodos = itens.map { Periodo(hora: calendario.component(.hour, from: $0.data)) }
        periodoMaisComum = Self.maisComum(periodos, desempate: [.noite, .tarde, .manha, .madrugada])?.valor

        let alvo = Self.maisComum(itens.map(\.alvo), desempate: [])
        alvoMaisComum = alvo?.valor
        vezesDoAlvo = alvo?.vezes ?? 0
    }

    /// Valor mais frequente. Empate: o primeiro em `desempate`; sem ordem, o que apareceu primeiro.
    private static func maisComum<T: Hashable>(_ valores: [T], desempate: [T]) -> (valor: T, vezes: Int)? {
        guard !valores.isEmpty else { return nil }
        var contagem: [T: Int] = [:]
        for v in valores { contagem[v, default: 0] += 1 }
        let maximo = contagem.values.max() ?? 0
        let empatados = Set(contagem.filter { $0.value == maximo }.keys)
        let escolhido = desempate.first(where: empatados.contains)
            ?? valores.first(where: empatados.contains)
        return escolhido.map { ($0, maximo) }
    }
}
