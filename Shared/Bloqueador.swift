import ManagedSettings
import Foundation

/// O único lugar que mexe no `ManagedSettingsStore`. Cada regra usa uma store com nome
/// próprio, para que uma regra não desfaça o bloqueio de outra.
///
/// Guarda no App Group quais regras estão aplicadas agora, para poder reaplicá-las quando
/// uma liberação temporária (pausa com intenção) começa ou termina.
enum Bloqueador {
    private static let chaveAplicadas = "bloqueador.aplicadas.v1"

    static func store(_ id: UUID) -> ManagedSettingsStore {
        ManagedSettingsStore(named: .init(id.uuidString))
    }

    /// Aplica o bloqueio da regra, menos o que estiver liberado temporariamente.
    static func aplicar(_ regra: RegraBloqueio, agora: Date = .now) {
        let liberados = PausaStore.liberacoesVigentes(agora: agora).map(\.alvo)
        let appsLiberados = Set(liberados.compactMap(\.app))
        let sitesLiberados = Set(liberados.compactMap(\.site))
        let categoriasLiberadas = Set(liberados.compactMap(\.categoria))

        let sel = regra.selecao
        let apps = sel.applicationTokens.subtracting(appsLiberados)
        let sites = sel.webDomainTokens.subtracting(sitesLiberados)
        let categorias = sel.categoryTokens.subtracting(categoriasLiberadas)

        let s = store(regra.id)
        s.shield.applications = apps.isEmpty ? nil : apps
        // Um app liberado continua liberado mesmo se a regra bloqueia a categoria dele.
        s.shield.applicationCategories = categorias.isEmpty
            ? nil : .specific(categorias, except: appsLiberados)
        s.shield.webDomains = sites.isEmpty ? nil : sites
        marcar(regra.id, aplicada: true)
    }

    static func remover(_ id: UUID) {
        store(id).clearAllSettings()
        marcar(id, aplicada: false)
    }

    static func removerTodos() {
        for regra in RegrasStore.carregar() { remover(regra.id) }
        for id in aplicadas() { store(id).clearAllSettings() }
        AppGroup.defaults.removeObject(forKey: chaveAplicadas)
    }

    /// Reaplica as regras que estão bloqueando agora, levando em conta as liberações vigentes.
    /// Chamada quando uma liberação começa (app) ou termina (Monitor).
    static func reaplicarTodas(agora: Date = .now) {
        for id in aplicadas() {
            if let regra = RegrasStore.regra(id: id), regra.ativa {
                aplicar(regra, agora: agora)
            } else {
                remover(id)   // regra excluída ou desativada nesse meio-tempo
            }
        }
    }

    // MARK: Regras aplicadas (App Group)

    static func aplicadas() -> [UUID] {
        (AppGroup.defaults.stringArray(forKey: chaveAplicadas) ?? []).compactMap(UUID.init(uuidString:))
    }

    private static func marcar(_ id: UUID, aplicada: Bool) {
        var ids = Set(aplicadas())
        if aplicada { ids.insert(id) } else { ids.remove(id) }
        AppGroup.defaults.set(ids.map(\.uuidString), forKey: chaveAplicadas)
    }
}
