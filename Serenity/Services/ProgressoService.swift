import Foundation
import FirebaseFirestore

@MainActor @Observable
final class ProgressoService {
    private(set) var registros: [String: RegistroDia]

    var hoje: RegistroDia {
        let chave = ProgressoStore.chaveDia()
        return registros[chave] ?? RegistroDia(dia: chave)
    }
    var sequencia: Int { CalculoProgresso.sequencia(registros) }
    var semana: [RegistroDia] { CalculoProgresso.ultimosDias(7, registros) }
    var mes: [RegistroDia] { CalculoProgresso.ultimosDias(30, registros) }
    var minutosFocoSemana: Int { semana.reduce(0) { $0 + $1.minutosFoco } }
    var sessoesSemana: Int { semana.reduce(0) { $0 + $1.sessoesConcluidas } }

    /// Impulsos da pausa com intenção (só no aparelho; nunca vão ao Firebase).
    private(set) var impulsos: [RegistroImpulso]

    var impulsosSemana: [RegistroImpulso] {
        let inicio = Calendar.current.date(byAdding: .day, value: -6,
                                           to: Calendar.current.startOfDay(for: .now)) ?? .now
        return impulsos.filter { $0.data >= inicio }
    }

    /// Em preview não há Firebase: `baixar` e `sincronizar` não fazem nada.
    @ObservationIgnored private let ehPreview: Bool

    init() {
        registros = ProgressoStore.carregar()
        impulsos = PausaStore.impulsos()
        ehPreview = false
    }

    /// Para #Preview e testes: não lê o App Group nem toca no Firebase.
    init(preview registros: [String: RegistroDia], impulsos: [RegistroImpulso] = []) {
        self.registros = registros
        self.impulsos = impulsos
        ehPreview = true
    }

    func recarregar() {
        guard !ehPreview else { return }
        registros = ProgressoStore.carregar()
        impulsos = PausaStore.impulsos()
    }

    /// Envia os últimos 30 dias ao Firestore. Chamar ao abrir o app e ao voltar ao primeiro plano.
    func sincronizar(uid: String) async {
        guard !ehPreview else { return }
        recarregar()
        let db = Firestore.firestore()
        let lote = db.batch()
        var algum = false
        for registro in mes where registro != RegistroDia(dia: registro.dia) {
            let ref = db.collection("usuarios").document(uid)
                .collection("progresso").document(registro.dia)
            guard (try? lote.setData(from: registro, forDocument: ref, merge: true)) != nil else { continue }
            algum = true
        }
        if algum { try? await lote.commit() }
    }

    /// Traz os dias que estão no Firestore e faltam no aparelho (ex.: depois de sair e entrar,
    /// ou de reinstalar). Dias que já existem aqui não mudam: o aparelho é a fonte mais nova.
    func baixar(uid: String, dias: Int = 30) async {
        guard !ehPreview, let inicio = Calendar.current.date(byAdding: .day, value: -(dias - 1), to: .now) else { return }
        let ref = Firestore.firestore().collection("usuarios").document(uid).collection("progresso")
        guard let snap = try? await ref
            .whereField(FieldPath.documentID(), isGreaterThanOrEqualTo: ProgressoStore.chaveDia(inicio))
            .getDocuments() else { return }
        let remotos = snap.documents.compactMap { try? $0.data(as: RegistroDia.self) }
        ProgressoStore.mesclar(remotos)
        recarregar()
    }

    /// `sincronizar` com prazo: o commit do Firestore não retorna enquanto está offline.
    func sincronizar(uid: String, limite: Duration) async {
        await withTaskGroup(of: Void.self) { grupo in
            grupo.addTask { await self.sincronizar(uid: uid) }
            grupo.addTask { try? await Task.sleep(for: limite) }
            await grupo.next()
            grupo.cancelAll()
        }
    }

    /// Ao sair: tenta enviar o que falta e apaga o progresso local.
    func encerrarSessao(uid: String?) async {
        if let uid { await sincronizar(uid: uid, limite: .seconds(5)) }
        limparLocal()
    }

    /// Ao excluir a conta (os dados remotos já foram apagados).
    func limparLocal() {
        if !ehPreview { ProgressoStore.limpar() }
        registros = [:]
        impulsos = []
    }
}
