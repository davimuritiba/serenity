import Foundation

enum RegrasStore {
    private static let chave = "regras.v1"

    static func carregar() -> [RegraBloqueio] {
        guard let data = AppGroup.defaults.data(forKey: chave) else { return [] }
        return (try? JSONDecoder().decode([RegraBloqueio].self, from: data)) ?? []
    }

    static func salvar(_ regras: [RegraBloqueio]) {
        guard let data = try? JSONEncoder().encode(regras) else { return }
        AppGroup.defaults.set(data, forKey: chave)
    }

    static func regra(id: UUID) -> RegraBloqueio? {
        carregar().first { $0.id == id }
    }

    static func salvar(_ regra: RegraBloqueio) {
        var todas = carregar()
        if let i = todas.firstIndex(where: { $0.id == regra.id }) {
            todas[i] = regra
        } else {
            todas.append(regra)
        }
        salvar(todas)
    }

    static func remover(id: UUID) {
        salvar(carregar().filter { $0.id != id })
    }
}
