import Foundation
import Combine
import FamilyControls
import DeviceActivity

enum ErroRegra: LocalizedError {
    case invalida(String)
    case limiteDeRegras
    case semAutorizacao
    case focoEmAndamento
    case sistema(String)

    var errorDescription: String? {
        switch self {
        case .invalida(let msg): msg
        case .limiteDeRegras: "Você pode ter até \(ScreenTimeService.maxRegrasAtivas) regras ativas ao mesmo tempo."
        case .semAutorizacao: "Permita o Tempo de Uso para o Serenity bloquear apps."
        case .focoEmAndamento: "Já existe uma sessão de foco em andamento."
        case .sistema(let msg): "Não foi possível agendar o bloqueio. \(msg)"
        }
    }
}

@MainActor @Observable
final class ScreenTimeService {
    nonisolated static let maxRegrasAtivas = 10

    private(set) var autorizacao: AuthorizationStatus = AuthorizationCenter.shared.authorizationStatus
    private(set) var regras: [RegraBloqueio] = RegrasStore.carregar()
    var autorizado: Bool { autorizacao == .approved }

    @ObservationIgnored private let centro = DeviceActivityCenter()
    @ObservationIgnored private var observador: AnyCancellable?
    /// Em preview as mudanças ficam só na memória (nada de App Group nem DeviceActivity).
    @ObservationIgnored private var ehPreview = false

    var focoAtivo: RegraBloqueio? {
        regras.first { $0.tipo == .foco && ($0.fimDoFoco ?? .distantPast) > .now }
    }

    /// Regras de agendamento e limite (o foco aparece à parte, na aba Início).
    var regrasEditaveis: [RegraBloqueio] { regras.filter { $0.tipo != .foco } }

    /// Agendamentos que estão bloqueando neste momento.
    var bloqueandoAgora: [RegraBloqueio] {
        regras.filter { $0.ativa && $0.tipo == .agendamento && estaNoHorario($0) }
    }

    init() {
        // O status pode chegar atrasado na abertura do app; o publisher traz o valor real.
        observador = AuthorizationCenter.shared.$authorizationStatus
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                MainActor.assumeIsolated { self?.autorizacao = status }
            }
    }

    /// Para #Preview: regras de exemplo e autorização simulada.
    init(preview regras: [RegraBloqueio], autorizado: Bool = true) {
        self.regras = regras
        autorizacao = autorizado ? .approved : .denied
        ehPreview = true
    }

    func pedirAutorizacao() async {
        if ehPreview { autorizacao = .approved; return }
        try? await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        autorizacao = AuthorizationCenter.shared.authorizationStatus
    }

    /// Relê o App Group (a extensão Monitor pode ter mudado algo) e fecha focos vencidos.
    func recarregar() {
        guard !ehPreview else { return }
        finalizarFocosVencidos()
        // Rede de segurança da pausa: se o Monitor não devolveu o bloqueio, o app devolve.
        if PausaStore.removerLiberacoesVencidas(margem: 0) { Bloqueador.reaplicarTodas() }
        regras = RegrasStore.carregar()
    }

    // MARK: Pausa com intenção

    /// Se o alvo está numa sessão de foco ativa, até quando. Foco é compromisso: não libera.
    func fimDoFocoQueBloqueia(_ alvo: AlvoBloqueio, agora: Date = .now) -> Date? {
        regras.compactMap { regra -> Date? in
            guard regra.tipo == .foco, let fim = regra.fimDoFoco, fim > agora else { return nil }
            let sel = regra.selecao
            let contem = alvo.app.map(sel.applicationTokens.contains) == true
                || alvo.site.map(sel.webDomainTokens.contains) == true
                || alvo.categoria.map(sel.categoryTokens.contains) == true
            return contem ? fim : nil
        }.max()
    }

    /// Libera o alvo por `PausaStore.minutosLiberacao` minutos. O Monitor bloqueia de novo
    /// no fim; `recarregar()` faz o mesmo se a extensão não rodar.
    @discardableResult
    func liberarTemporariamente(_ alvo: AlvoBloqueio) throws -> Liberacao {
        if let fim = fimDoFocoQueBloqueia(alvo) {
            throw ErroRegra.invalida("Você está numa sessão de foco até \(fim.formatted(date: .omitted, time: .shortened)).")
        }
        let liberacao = PausaStore.adicionarLiberacao(alvo)
        if ehPreview { return liberacao }

        Bloqueador.reaplicarTodas()
        let campos: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        let cal = Calendar.current
        do {
            try centro.startMonitoring(.pausa(), during: DeviceActivitySchedule(
                intervalStart: cal.dateComponents(campos, from: .now),
                intervalEnd: cal.dateComponents(campos, from: liberacao.ate),
                repeats: false))
        } catch {
            // Sem como agendar o fim: não libera (melhor que liberar para sempre).
            PausaStore.limparLiberacoes()
            Bloqueador.reaplicarTodas()
            throw ErroRegra.sistema(error.localizedDescription)
        }
        return liberacao
    }

    // MARK: Regras (agendamento e limite diário)

    func salvar(_ regra: RegraBloqueio) throws {
        if let erro = regra.erroDeValidacao { throw ErroRegra.invalida(erro) }
        // Desativar (ou salvar desativada) não precisa de autorização: só para de monitorar.
        guard autorizado || !regra.ativa else { throw ErroRegra.semAutorizacao }
        let outrasAtivas = regras.filter { $0.ativa && $0.id != regra.id }.count
        if regra.ativa && outrasAtivas >= Self.maxRegrasAtivas { throw ErroRegra.limiteDeRegras }

        if ehPreview {
            if let i = regras.firstIndex(where: { $0.id == regra.id }) { regras[i] = regra } else { regras.append(regra) }
            return
        }
        let anterior = RegrasStore.regra(id: regra.id)
        RegrasStore.salvar(regra)
        do {
            try agendar(regra)
        } catch {
            // Volta ao estado anterior para não deixar uma regra salva e não agendada.
            if let anterior { RegrasStore.salvar(anterior); try? agendar(anterior) }
            else { RegrasStore.remover(id: regra.id) }
            regras = RegrasStore.carregar()
            throw ErroRegra.sistema(error.localizedDescription)
        }
        regras = RegrasStore.carregar()
    }

    func alternar(_ regra: RegraBloqueio, ativa: Bool) throws {
        var nova = regra
        nova.ativa = ativa
        try salvar(nova)
    }

    func excluir(_ regra: RegraBloqueio) {
        if ehPreview { regras.removeAll { $0.id == regra.id }; return }
        RegrasStore.remover(id: regra.id)     // remove antes de parar o monitoramento
        parar(regra.id)
        Bloqueador.remover(regra.id)
        regras = RegrasStore.carregar()
    }

    /// Remove tudo do aparelho (usado ao sair ou excluir a conta).
    func limparTudo() {
        if ehPreview { regras = []; return }
        PausaStore.limparTudo()
        Bloqueador.removerTodos()
        centro.stopMonitoring()
        RegrasStore.salvar([RegraBloqueio]())
        regras = []
    }

    private func parar(_ id: UUID) {
        centro.stopMonitoring([.para(id), .para(id, parte: "-a"), .para(id, parte: "-b")])
    }

    private func agendar(_ regra: RegraBloqueio) throws {
        parar(regra.id)
        Bloqueador.remover(regra.id)
        guard regra.ativa else { return }

        let meiaNoite = DateComponents(hour: 0, minute: 0)
        let fimDoDia = DateComponents(hour: 23, minute: 59, second: 59)

        switch regra.tipo {
        case .agendamento:
            let ini = DateComponents(hour: regra.inicioHora, minute: regra.inicioMinuto)
            let fim = DateComponents(hour: regra.fimHora, minute: regra.fimMinuto)
            if regra.viraAMeiaNoite {
                try centro.startMonitoring(.para(regra.id, parte: "-a"),
                    during: DeviceActivitySchedule(intervalStart: ini, intervalEnd: fimDoDia, repeats: true))
                // Fim exatamente à meia-noite (ex.: 22h–00h): não há parte depois da meia-noite.
                if regra.fimHora * 60 + regra.fimMinuto > 0 {
                    try centro.startMonitoring(.para(regra.id, parte: "-b"),
                        during: DeviceActivitySchedule(intervalStart: meiaNoite, intervalEnd: fim, repeats: true))
                }
            } else {
                try centro.startMonitoring(.para(regra.id),
                    during: DeviceActivitySchedule(intervalStart: ini, intervalEnd: fim, repeats: true))
            }
            if estaNoHorario(regra) { Bloqueador.aplicar(regra) }   // já dentro do horário

        case .limiteDiario:
            let sel = regra.selecao
            func evento(_ minutos: Int) -> DeviceActivityEvent {
                DeviceActivityEvent(applications: sel.applicationTokens,
                                    categories: sel.categoryTokens,
                                    webDomains: sel.webDomainTokens,
                                    threshold: DateComponents(minute: minutos))
            }
            var eventos: [DeviceActivityEvent.Name: DeviceActivityEvent] =
                [.limite: evento(regra.limiteMinutos)]
            if regra.limiteMinutos > 5 { eventos[.aviso] = evento(regra.limiteMinutos - 5) }
            try centro.startMonitoring(.para(regra.id),
                during: DeviceActivitySchedule(intervalStart: meiaNoite, intervalEnd: fimDoDia, repeats: true),
                events: eventos)

        case .foco:
            break   // use iniciarFoco
        }
    }

    func estaNoHorario(_ regra: RegraBloqueio, agora: Date = .now) -> Bool {
        let c = Calendar.current.dateComponents([.hour, .minute], from: agora)
        let atual = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let ini = regra.inicioHora * 60 + regra.inicioMinuto
        let fim = regra.fimHora * 60 + regra.fimMinuto
        if regra.viraAMeiaNoite {
            if atual >= ini { return regra.aplica(em: agora, parteDepoisDaMeiaNoite: false) }
            if atual < fim { return regra.aplica(em: agora, parteDepoisDaMeiaNoite: true) }
            return false
        }
        return atual >= ini && atual < fim && regra.aplica(em: agora, parteDepoisDaMeiaNoite: false)
    }

    // MARK: Sessão de foco

    func iniciarFoco(selecao: FamilyActivitySelection, minutos: Int) throws {
        guard autorizado else { throw ErroRegra.semAutorizacao }
        guard focoAtivo == nil else { throw ErroRegra.focoEmAndamento }
        let minutos = max(RegraBloqueio.minimoMinutosAtividade, minutos)   // mínimo do DeviceActivity
        let fim = Date.now.addingTimeInterval(TimeInterval(minutos * 60))
        var regra = RegraBloqueio(nome: "Sessão de foco", tipo: .foco, selecao: selecao)
        regra.fimDoFoco = fim
        regra.duracaoFocoMinutos = minutos
        if let erro = regra.erroDeValidacao { throw ErroRegra.invalida(erro) }
        if ehPreview { regras.append(regra); return }

        RegrasStore.salvar(regra)
        Bloqueador.aplicar(regra)

        let campos: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        let cal = Calendar.current
        do {
            try centro.startMonitoring(.para(regra.id), during: DeviceActivitySchedule(
                intervalStart: cal.dateComponents(campos, from: .now),
                intervalEnd: cal.dateComponents(campos, from: fim),
                repeats: false))
        } catch {
            Bloqueador.remover(regra.id)
            RegrasStore.remover(id: regra.id)
            regras = RegrasStore.carregar()
            throw ErroRegra.sistema(error.localizedDescription)
        }
        regras = RegrasStore.carregar()
    }

    /// Encerramento antecipado pelo usuário (com confirmação na interface).
    func interromperFoco(_ regra: RegraBloqueio) {
        excluir(regra)
        guard !ehPreview else { return }
        ProgressoStore.atualizar { $0.sessoesInterrompidas += 1 }
    }

    /// Rede de segurança: se a extensão não fechou um foco que já acabou, o app fecha
    /// e conta como concluído. A extensão ignora regras já removidas, então não conta duas vezes.
    private func finalizarFocosVencidos(agora: Date = .now) {
        for regra in RegrasStore.carregar() where regra.tipo == .foco {
            guard let fim = regra.fimDoFoco, fim.addingTimeInterval(60) < agora else { continue }
            RegrasStore.remover(id: regra.id)
            parar(regra.id)
            Bloqueador.remover(regra.id)
            ProgressoStore.atualizar(fim) {
                $0.sessoesConcluidas += 1
                $0.minutosFoco += regra.duracaoFocoMinutos
            }
        }
    }
}
