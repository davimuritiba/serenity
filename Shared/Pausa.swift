import Foundation
import ManagedSettings
import DeviceActivity

// "Pausa com intenção": na tela de bloqueio, "Preciso mesmo usar" registra um pedido
// (extensão Shield Action). O app abre a pausa: respiração, motivo e decisão. Se a pessoa
// liberar, o app fica livre por 15 min (mínimo do DeviceActivity) e o Monitor bloqueia de novo.

/// O que estava bloqueado quando a pessoa pediu a pausa. Só um dos três vem preenchido.
/// Tokens são opacos: o nome só aparece na interface via `Label(token)`.
struct AlvoBloqueio: Codable, Equatable, Hashable {
    var app: ApplicationToken?
    var site: WebDomainToken?
    var categoria: ActivityCategoryToken?
}

struct PedidoPausa: Codable, Equatable, Identifiable {
    var alvo: AlvoBloqueio
    var criadoEm: Date
    var id: Date { criadoEm }
}

struct Liberacao: Codable, Equatable {
    var alvo: AlvoBloqueio
    var ate: Date
}

enum MotivoImpulso: String, Codable, CaseIterable, Identifiable {
    case tedio, trabalho, mensagem, habito, outro

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .tedio: "Tédio"
        case .trabalho: "Trabalho ou estudo"
        case .mensagem: "Responder alguém"
        case .habito: "Foi automático"
        case .outro: "Outro motivo"
        }
    }

    var simbolo: String {
        switch self {
        case .tedio: "cloud"
        case .trabalho: "briefcase"
        case .mensagem: "bubble.left.and.bubble.right"
        case .habito: "arrow.triangle.2.circlepath"
        case .outro: "ellipsis"
        }
    }
}

/// Um impulso registrado. Fica só no aparelho (o alvo é um token deste iPhone).
struct RegistroImpulso: Codable, Identifiable, Equatable {
    var id = UUID()
    var data: Date
    var alvo: AlvoBloqueio
    var motivo: MotivoImpulso
    var liberou: Bool
}

enum PausaStore {
    /// Tempo de liberação. Não pode ser menor: é o mínimo de um DeviceActivitySchedule.
    static let minutosLiberacao = 15
    /// Pedido feito há mais tempo que isso é descartado (a pessoa já seguiu a vida).
    static let validadePedido: TimeInterval = 10 * 60
    /// Chave do ajuste "Pausa com intenção" (Perfil). Padrão: ligada.
    static let chaveAtivada = "pausa.ativada"

    private static let chavePedido = "pausa.pedido.v1"
    private static let chaveLiberacoes = "pausa.liberacoes.v1"
    private static let chaveImpulsos = "pausa.impulsos.v1"
    private static let diasDeImpulsos = 60

    static var ativada: Bool {
        AppGroup.defaults.object(forKey: chaveAtivada) as? Bool ?? true
    }

    // MARK: Pedido (Shield Action → app)

    static func registrarPedido(_ alvo: AlvoBloqueio, agora: Date = .now) {
        salvar(PedidoPausa(alvo: alvo, criadoEm: agora), chave: chavePedido)
    }

    static func pedidoPendente(agora: Date = .now) -> PedidoPausa? {
        guard let pedido: PedidoPausa = carregar(chavePedido) else { return nil }
        guard agora.timeIntervalSince(pedido.criadoEm) < validadePedido else {
            limparPedido()
            return nil
        }
        return pedido
    }

    static func limparPedido() {
        AppGroup.defaults.removeObject(forKey: chavePedido)
    }

    // MARK: Liberações temporárias

    static func liberacoesVigentes(agora: Date = .now) -> [Liberacao] {
        (carregar(chaveLiberacoes) ?? [Liberacao]()).filter { $0.ate > agora }
    }

    static func adicionarLiberacao(_ alvo: AlvoBloqueio, agora: Date = .now) -> Liberacao {
        let nova = Liberacao(alvo: alvo,
                             ate: agora.addingTimeInterval(TimeInterval(minutosLiberacao * 60)))
        salvar(liberacoesVigentes(agora: agora).filter { $0.alvo != alvo } + [nova],
               chave: chaveLiberacoes)
        return nova
    }

    /// Remove as vencidas (com uma margem, porque o sistema pode avisar o fim um pouco antes).
    /// Retorna `true` se removeu alguma.
    @discardableResult
    static func removerLiberacoesVencidas(agora: Date = .now, margem: TimeInterval = 60) -> Bool {
        let todas: [Liberacao] = carregar(chaveLiberacoes) ?? []
        let vigentes = todas.filter { $0.ate > agora.addingTimeInterval(margem) }
        guard vigentes.count != todas.count else { return false }
        salvar(vigentes, chave: chaveLiberacoes)
        return true
    }

    static func limparLiberacoes() {
        AppGroup.defaults.removeObject(forKey: chaveLiberacoes)
    }

    // MARK: Impulsos

    static func impulsos() -> [RegistroImpulso] {
        carregar(chaveImpulsos) ?? []
    }

    static func registrarImpulso(_ registro: RegistroImpulso, agora: Date = .now) {
        let limite = agora.addingTimeInterval(-TimeInterval(diasDeImpulsos) * 24 * 60 * 60)
        salvar(impulsos().filter { $0.data > limite } + [registro], chave: chaveImpulsos)
    }

    /// Ao sair ou excluir a conta.
    static func limparTudo() {
        limparPedido()
        limparLiberacoes()
        AppGroup.defaults.removeObject(forKey: chaveImpulsos)
    }

    // MARK: JSON no App Group

    private static func carregar<T: Decodable>(_ chave: String) -> T? {
        guard let data = AppGroup.defaults.data(forKey: chave) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func salvar<T: Encodable>(_ valor: T, chave: String) {
        guard let data = try? JSONEncoder().encode(valor) else { return }
        AppGroup.defaults.set(data, forKey: chave)
    }
}

extension DeviceActivityName {
    /// Atividade que devolve o bloqueio quando a liberação de 15 min termina.
    static let prefixoPausa = "pausa-"
    static func pausa() -> Self { Self(prefixoPausa + UUID().uuidString) }
    var ehFimDePausa: Bool { rawValue.hasPrefix(Self.prefixoPausa) }
}
