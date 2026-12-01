import ManagedSettings
import Foundation

/// O único lugar que mexe no `ManagedSettingsStore`. Cada regra usa uma store com nome
/// próprio, para que uma regra não desfaça o bloqueio de outra.
enum Bloqueador {
    static func store(_ id: UUID) -> ManagedSettingsStore {
        ManagedSettingsStore(named: .init(id.uuidString))
    }

    static func aplicar(_ regra: RegraBloqueio) {
        let s = store(regra.id)
        let sel = regra.selecao
        s.shield.applications = sel.applicationTokens.isEmpty ? nil : sel.applicationTokens
        s.shield.applicationCategories = sel.categoryTokens.isEmpty
            ? nil : .specific(sel.categoryTokens)
        s.shield.webDomains = sel.webDomainTokens.isEmpty ? nil : sel.webDomainTokens
    }

    static func remover(_ id: UUID) {
        store(id).clearAllSettings()
    }

    static func removerTodos() {
        for regra in RegrasStore.carregar() { remover(regra.id) }
    }
}
