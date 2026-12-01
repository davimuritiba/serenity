import Foundation

/// Regras de validação do cadastro. Sem dependências, para ser testável.
enum Validacao {
    static func nomeUsuario(_ s: String) -> Bool {
        s.range(of: "^[a-z0-9_.]{3,20}$", options: .regularExpression) != nil
    }

    static func senha(_ s: String) -> Bool {
        s.count >= 8
            && s.rangeOfCharacter(from: .letters) != nil
            && s.rangeOfCharacter(from: .decimalDigits) != nil
    }

    static func email(_ s: String) -> Bool {
        s.range(of: #"^[^@\s]+@[^@\s]+\.[^@\s]+$"#, options: .regularExpression) != nil
    }

    /// Normaliza o que a pessoa digitou (espaços nas pontas, maiúsculas).
    static func normalizar(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
