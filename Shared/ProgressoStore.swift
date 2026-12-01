import Foundation

enum ProgressoStore {
    private static let chave = "progresso.v1"
    /// Quantos dias manter no aparelho (o gráfico usa 30; o resto já foi ao Firestore).
    private static let diasMantidos = 90

    static func chaveDia(_ data: Date = .now, calendario: Calendar = .current) -> String {
        let c = calendario.dateComponents([.year, .month, .day], from: data)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func carregar() -> [String: RegistroDia] {
        guard let data = AppGroup.defaults.data(forKey: chave) else { return [:] }
        return (try? JSONDecoder().decode([String: RegistroDia].self, from: data)) ?? [:]
    }

    static func atualizar(_ data: Date = .now, _ mudanca: (inout RegistroDia) -> Void) {
        var todos = carregar()
        let dia = chaveDia(data)
        var registro = todos[dia] ?? RegistroDia(dia: dia)
        mudanca(&registro)
        todos[dia] = registro
        if todos.count > diasMantidos {
            // As chaves "yyyy-MM-dd" ordenam como datas.
            for antiga in todos.keys.sorted().prefix(todos.count - diasMantidos) {
                todos[antiga] = nil
            }
        }
        if let json = try? JSONEncoder().encode(todos) {
            AppGroup.defaults.set(json, forKey: chave)
        }
    }

    /// Acrescenta registros vindos de fora (Firestore) só nos dias que não existem aqui.
    static func mesclar(_ registros: [RegistroDia]) {
        var todos = carregar()
        for r in registros where todos[r.dia] == nil { todos[r.dia] = r }
        if let json = try? JSONEncoder().encode(todos) {
            AppGroup.defaults.set(json, forKey: chave)
        }
    }

    /// Apaga o progresso local (ao sair ou excluir a conta), para não misturar contas no aparelho.
    static func limpar() {
        AppGroup.defaults.removeObject(forKey: chave)
    }
}
