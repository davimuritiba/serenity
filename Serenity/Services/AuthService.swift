import Foundation
import FirebaseAuth
import FirebaseFirestore

struct PerfilUsuario: Codable, Equatable {
    var uid: String
    var nomeUsuario: String
    var email: String
    var criadoEm: Date
}

enum ErroAuth: LocalizedError, Equatable {
    case nomeUsuarioInvalido, nomeUsuarioEmUso, senhaFraca, senhasDiferentes
    case emailInvalido, emailEmUso, credenciaisInvalidas, semInternet
    case precisaReautenticar, muitasTentativas, desconhecido(String)

    var errorDescription: String? {
        switch self {
        case .nomeUsuarioInvalido: "Use de 3 a 20 caracteres: letras minúsculas, números, _ ou ."
        case .nomeUsuarioEmUso: "Esse nome de usuário já está em uso."
        case .senhaFraca: "A senha precisa ter 8 caracteres, com letras e números."
        case .senhasDiferentes: "As senhas não coincidem."
        case .emailInvalido: "E-mail inválido."
        case .emailEmUso: "Já existe uma conta com esse e-mail."
        case .credenciaisInvalidas: "E-mail ou senha incorretos."
        case .semInternet: "Sem conexão. Verifique sua internet."
        case .precisaReautenticar: "Por segurança, digite sua senha novamente."
        case .muitasTentativas: "Muitas tentativas. Aguarde alguns minutos e tente de novo."
        case .desconhecido(let msg): msg
        }
    }

    /// Converte erros do Firebase (SDK 11+, em que `AuthErrorCode` é um enum Int).
    static func de(_ error: Error) -> ErroAuth {
        if let e = error as? ErroAuth { return e }
        let ns = error as NSError
        if ns.domain == FirestoreErrorDomain, ns.code == FirestoreErrorCode.unavailable.rawValue {
            return .semInternet
        }
        guard ns.domain == AuthErrorDomain, let code = AuthErrorCode(rawValue: ns.code) else {
            return .desconhecido("Algo deu errado. Tente de novo.")
        }
        switch code {
        case .invalidEmail: return .emailInvalido
        case .emailAlreadyInUse: return .emailEmUso
        case .weakPassword: return .senhaFraca
        case .wrongPassword, .userNotFound, .invalidCredential: return .credenciaisInvalidas
        case .networkError: return .semInternet
        case .requiresRecentLogin: return .precisaReautenticar
        case .tooManyRequests: return .muitasTentativas
        default: return .desconhecido("Algo deu errado. Tente de novo.")
        }
    }
}

@MainActor @Observable
final class AuthService {
    enum Estado: Equatable { case carregando, deslogado, logado(PerfilUsuario) }

    private(set) var estado: Estado = .carregando
    private(set) var emailVerificado = true

    @ObservationIgnored private var listener: AuthStateDidChangeListenerHandle?
    @ObservationIgnored private var cadastrando = false
    /// Em preview nenhuma ação toca no Firebase: tudo é simulado (veja `simular`).
    @ObservationIgnored private var ehPreview = false
    /// Computado para não tocar no Firebase em previews.
    private var db: Firestore { Firestore.firestore() }

    var perfil: PerfilUsuario? {
        if case .logado(let p) = estado { return p } else { return nil }
    }

    init() {
        listener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in await self?.atualizar(user) }
        }
    }

    /// Nomes que o preview trata como já usados.
    private static let nomesEmUsoPreview: Set<String> = ["ana_bia", "serenity"]

    /// Para #Preview: não toca no Firebase. Senha "errada1234" simula senha incorreta e
    /// os nomes "ana_bia" e "serenity" simulam nome em uso.
    init(preview estado: Estado, emailVerificado: Bool = true) {
        self.estado = estado
        self.emailVerificado = emailVerificado
        ehPreview = true
    }

    /// Espera um pouco (para ver o carregamento no preview) e falha com `erro`, se houver.
    private func simular(_ erro: ErroAuth? = nil) async throws {
        try? await Task.sleep(for: .milliseconds(600))
        if let erro { throw erro }
    }

    /// Login obrigatório: só entra no app com uma conta que existe no servidor e tem perfil.
    private func atualizar(_ user: User?) async {
        guard !cadastrando else { return }
        guard let user else { estado = .deslogado; return }

        // A sessão fica salva no aparelho; confere com o servidor se a conta ainda vale
        // (excluída, desativada ou com a senha trocada em outro lugar → volta para o login).
        do {
            try await user.reload()
        } catch where Self.sessaoInvalida(error) {
            encerrarSessaoLocal()
            return
        } catch {
            // Erro de rede: decide abaixo, com o perfil guardado.
        }
        emailVerificado = Auth.auth().currentUser?.isEmailVerified ?? user.isEmailVerified

        do {
            let doc = try await db.collection("usuarios").document(user.uid).getDocument()
            if doc.exists, let perfil = try? doc.data(as: PerfilUsuario.self) {
                CachePerfil.salvar(perfil)
                estado = .logado(perfil)
            } else {
                encerrarSessaoLocal()   // conta sem perfil: força novo login ou cadastro
            }
        } catch {
            // Sem internet: entra só se esta conta já foi confirmada antes neste aparelho.
            if let guardado = CachePerfil.carregar(uid: user.uid) {
                estado = .logado(guardado)
            } else {
                estado = .deslogado
            }
        }
    }

    private func encerrarSessaoLocal() {
        try? Auth.auth().signOut()
        CachePerfil.limpar()
        estado = .deslogado
    }

    /// Erros do Auth que significam "esta sessão não vale mais" (e não "sem internet").
    private static func sessaoInvalida(_ error: Error) -> Bool {
        let ns = error as NSError
        guard ns.domain == AuthErrorDomain, let codigo = AuthErrorCode(rawValue: ns.code) else { return false }
        switch codigo {
        case .userNotFound, .userDisabled, .userTokenExpired, .invalidUserToken, .invalidCredential:
            return true
        default:
            return false
        }
    }

    func cadastrar(nomeUsuario: String, email: String,
                   senha: String, confirmacao: String) async throws {
        let nome = Validacao.normalizar(nomeUsuario)
        let email = Validacao.normalizar(email)
        guard Validacao.nomeUsuario(nome) else { throw ErroAuth.nomeUsuarioInvalido }
        guard Validacao.email(email) else { throw ErroAuth.emailInvalido }
        guard Validacao.senha(senha) else { throw ErroAuth.senhaFraca }
        guard senha == confirmacao else { throw ErroAuth.senhasDiferentes }
        if ehPreview {
            try await simular(Self.nomesEmUsoPreview.contains(nome) ? .nomeUsuarioEmUso : nil)
            estado = .logado(PerfilUsuario(uid: "preview", nomeUsuario: nome, email: email, criadoEm: .now))
            return
        }

        cadastrando = true
        defer { cadastrando = false }
        do {
            let reserva = db.collection("nomesUsuario").document(nome)
            if try await reserva.getDocument().exists { throw ErroAuth.nomeUsuarioEmUso }

            let resultado = try await Auth.auth().createUser(withEmail: email, password: senha)
            let perfil = PerfilUsuario(uid: resultado.user.uid, nomeUsuario: nome,
                                       email: email, criadoEm: .now)
            let lote = db.batch()
            lote.setData(["uid": perfil.uid], forDocument: reserva)
            try lote.setData(from: perfil,
                             forDocument: db.collection("usuarios").document(perfil.uid))
            do {
                try await lote.commit()
            } catch {
                try? await resultado.user.delete()   // desfaz: nome foi pego no meio-tempo
                throw ErroAuth.nomeUsuarioEmUso
            }
            try? await resultado.user.sendEmailVerification()
            CachePerfil.salvar(perfil)
            emailVerificado = false
            estado = .logado(perfil)
        } catch {
            throw ErroAuth.de(error)
        }
    }

    /// Checagem ao digitar no cadastro. `nil` = não deu para checar (ex.: sem internet).
    func nomeDisponivel(_ nomeUsuario: String) async -> Bool? {
        let nome = Validacao.normalizar(nomeUsuario)
        guard Validacao.nomeUsuario(nome) else { return false }
        if ehPreview {
            try? await simular()
            return !Self.nomesEmUsoPreview.contains(nome)
        }
        guard let doc = try? await db.collection("nomesUsuario").document(nome).getDocument() else {
            return nil
        }
        return !doc.exists
    }

    func entrar(email: String, senha: String) async throws {
        if ehPreview {
            try await simular(senha == "errada1234" ? .credenciaisInvalidas : nil)
            estado = .logado(.exemplo)
            return
        }
        do {
            try await Auth.auth().signIn(withEmail: Validacao.normalizar(email), password: senha)
        } catch { throw ErroAuth.de(error) }
    }

    func redefinirSenha(email: String) async throws {
        let email = Validacao.normalizar(email)
        guard Validacao.email(email) else { throw ErroAuth.emailInvalido }
        if ehPreview { try await simular(); return }
        do { try await Auth.auth().sendPasswordReset(withEmail: email) }
        catch { throw ErroAuth.de(error) }
    }

    func reenviarVerificacao() async throws {
        if ehPreview { try await simular(); return }
        do { try await Auth.auth().currentUser?.sendEmailVerification() }
        catch { throw ErroAuth.de(error) }
    }

    /// Recarrega o usuário para saber se o e-mail já foi verificado.
    func atualizarVerificacao() async {
        if ehPreview { try? await simular(); emailVerificado = true; return }
        guard let user = Auth.auth().currentUser else { return }
        try? await user.reload()
        emailVerificado = Auth.auth().currentUser?.isEmailVerified ?? emailVerificado
    }

    func alterarSenha(atual: String, nova: String, confirmacao: String) async throws {
        guard Validacao.senha(nova) else { throw ErroAuth.senhaFraca }
        guard nova == confirmacao else { throw ErroAuth.senhasDiferentes }
        if ehPreview { try await simular(atual == "errada1234" ? .credenciaisInvalidas : nil); return }
        do {
            try await reautenticar(senha: atual)
            try await Auth.auth().currentUser?.updatePassword(to: nova)
        } catch { throw ErroAuth.de(error) }
    }

    /// Lote: cria a nova reserva, apaga a antiga e atualiza o perfil. Se o nome já existir,
    /// a regra do Firestore nega o "update" da reserva e o lote inteiro falha.
    func alterarNomeUsuario(_ novo: String) async throws {
        guard var perfil else { return }
        let nome = Validacao.normalizar(novo)
        guard Validacao.nomeUsuario(nome) else { throw ErroAuth.nomeUsuarioInvalido }
        guard nome != perfil.nomeUsuario else { return }
        if ehPreview {
            try await simular(Self.nomesEmUsoPreview.contains(nome) ? .nomeUsuarioEmUso : nil)
            perfil.nomeUsuario = nome
            estado = .logado(perfil)
            return
        }
        do {
            let nova = db.collection("nomesUsuario").document(nome)
            if try await nova.getDocument().exists { throw ErroAuth.nomeUsuarioEmUso }
            let lote = db.batch()
            lote.setData(["uid": perfil.uid], forDocument: nova)
            lote.deleteDocument(db.collection("nomesUsuario").document(perfil.nomeUsuario))
            lote.updateData(["nomeUsuario": nome],
                            forDocument: db.collection("usuarios").document(perfil.uid))
            do { try await lote.commit() }
            catch {
                if (error as NSError).code == FirestoreErrorCode.permissionDenied.rawValue {
                    throw ErroAuth.nomeUsuarioEmUso
                }
                throw error
            }
            perfil.nomeUsuario = nome
            CachePerfil.salvar(perfil)
            estado = .logado(perfil)
        } catch { throw ErroAuth.de(error) }
    }

    /// Quem chama deve limpar os bloqueios (`ScreenTimeService.limparTudo()`) e o progresso local antes.
    func sair() throws {
        if ehPreview { estado = .deslogado; return }
        try Auth.auth().signOut()
        CachePerfil.limpar()
    }

    /// Apaga progresso, reserva do nome, perfil e por fim a conta.
    func excluirConta(senha: String) async throws {
        if ehPreview {
            try await simular(senha == "errada1234" ? .credenciaisInvalidas : nil)
            estado = .deslogado
            return
        }
        guard let user = Auth.auth().currentUser, let perfil else { return }
        do {
            try await reautenticar(senha: senha)
            let ref = db.collection("usuarios").document(user.uid)
            let dias = try await ref.collection("progresso").getDocuments()
            for doc in dias.documents { try await doc.reference.delete() }
            if !perfil.nomeUsuario.isEmpty {
                try await db.collection("nomesUsuario").document(perfil.nomeUsuario).delete()
            }
            try await ref.delete()
            try await user.delete()
            CachePerfil.limpar()
        } catch { throw ErroAuth.de(error) }
    }

    private func reautenticar(senha: String) async throws {
        guard let user = Auth.auth().currentUser, let email = user.email else { return }
        let cred = EmailAuthProvider.credential(withEmail: email, password: senha)
        try await user.reauthenticate(with: cred)
    }
}

/// Último perfil conhecido, para abrir o app sem internet. Não guarda senha.
private enum CachePerfil {
    private static let chave = "perfil.cache.v1"

    static func salvar(_ p: PerfilUsuario) {
        if let data = try? JSONEncoder().encode(p) { UserDefaults.standard.set(data, forKey: chave) }
    }
    static func carregar(uid: String) -> PerfilUsuario? {
        guard let data = UserDefaults.standard.data(forKey: chave),
              let p = try? JSONDecoder().decode(PerfilUsuario.self, from: data),
              p.uid == uid else { return nil }
        return p
    }
    static func limpar() { UserDefaults.standard.removeObject(forKey: chave) }
}
