import Testing
import Foundation
@testable import Serenity

struct ValidacaoTests {
    @Test(arguments: ["ana", "ana_bia.92", "abcdefghijklmnopqrst"])
    func nomesValidos(_ nome: String) { #expect(Validacao.nomeUsuario(nome)) }

    @Test(arguments: ["ab", "Ana", "ana bia", "ana@", "abcdefghijklmnopqrstu"])
    func nomesInvalidos(_ nome: String) { #expect(!Validacao.nomeUsuario(nome)) }

    @Test func senha() {
        #expect(Validacao.senha("serenity1"))
        #expect(!Validacao.senha("curta1"))
        #expect(!Validacao.senha("somenteletras"))
        #expect(!Validacao.senha("12345678"))
    }

    @Test func email() {
        #expect(Validacao.email("ana@exemplo.com"))
        #expect(!Validacao.email("ana@"))
        #expect(!Validacao.email("ana exemplo.com"))
    }

    @Test func normalizar() {
        #expect(Validacao.normalizar("  Ana_Bia \n") == "ana_bia")
    }
}

struct RegraTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }()

    func data(_ s: String) -> Date {   // "2026-12-04 23:00"
        let f = DateFormatter()
        f.calendar = cal; f.timeZone = cal.timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: s)!
    }

    @Test func viraAMeiaNoite() {
        var r = RegraBloqueio(nome: "Noite", tipo: .agendamento)
        r.inicioHora = 22; r.fimHora = 7
        #expect(r.viraAMeiaNoite)
        r.inicioHora = 9; r.fimHora = 18
        #expect(!r.viraAMeiaNoite)
    }

    @Test func parteDepoisDaMeiaNoiteUsaDiaAnterior() {
        var r = RegraBloqueio(nome: "Noite", tipo: .agendamento)
        r.diasDaSemana = [6]   // só sexta
        let sabadoMadrugada = data("2026-12-05 02:00")   // 05/12/2026 é sábado
        #expect(r.aplica(em: sabadoMadrugada, parteDepoisDaMeiaNoite: true, calendario: cal))
        #expect(!r.aplica(em: sabadoMadrugada, parteDepoisDaMeiaNoite: false, calendario: cal))
    }

    @Test func horarios() {
        let h = { (hora: Int, minuto: Int) in hora * 60 + minuto }
        #expect(Horario.erro(inicio: h(9, 0), fim: h(18, 0)) == nil)
        #expect(Horario.erro(inicio: h(22, 0), fim: h(7, 0)) == nil)
        #expect(Horario.erro(inicio: h(22, 0), fim: 0) == nil)          // termina à meia-noite
        #expect(Horario.erro(inicio: h(9, 0), fim: h(9, 10)) != nil)    // 10 min
        #expect(Horario.erro(inicio: h(23, 50), fim: h(7, 0)) != nil)   // parte "-a" com 10 min
        #expect(Horario.erro(inicio: h(22, 0), fim: h(0, 10)) != nil)   // parte "-b" com 10 min
    }

    @Test func limiteForaDaFaixa() {
        var r = RegraBloqueio(nome: "Limite", tipo: .limiteDiario)
        r.limiteMinutos = 500
        #expect(r.erroDeValidacao != nil)
    }
}

struct RegistroDiaTests {
    @Test func naoContaOMesmoLimiteDuasVezes() {
        var r = RegistroDia(dia: "2026-12-01")
        let id = UUID()
        r.contarLimiteAtivo(id); r.contarLimiteAtivo(id)
        r.contarLimiteExcedido(id); r.contarLimiteExcedido(id)
        #expect(r.limitesAtivos == 1)
        #expect(r.limitesExcedidos == 1)
    }

    @Test func decodificaJSONSemCamposNovos() throws {
        let json = #"{"dia":"2026-12-01","minutosFoco":25}"#.data(using: .utf8)!
        let r = try JSONDecoder().decode(RegistroDia.self, from: json)
        #expect(r.minutosFoco == 25)
        #expect(r.regrasContadas.isEmpty)
    }
}

struct SequenciaTests {
    let cal = Calendar(identifier: .gregorian)

    func registros(_ dias: [(Int, Bool)], hoje: Date) -> [String: RegistroDia] {
        var r: [String: RegistroDia] = [:]
        for (atras, dentro) in dias {
            let d = cal.date(byAdding: .day, value: -atras, to: hoje)!
            let k = ProgressoStore.chaveDia(d, calendario: cal)
            r[k] = RegistroDia(dia: k, limitesAtivos: 1, limitesExcedidos: dentro ? 0 : 1)
        }
        return r
    }

    @Test func contaDiasSeguidos() {
        let hoje = Date.now
        let r = registros([(0, true), (1, true), (2, true), (3, false), (4, true)], hoje: hoje)
        #expect(CalculoProgresso.sequencia(r, hoje: hoje, calendario: cal) == 3)
    }

    @Test func limiteAtingidoHojeZera() {
        let hoje = Date.now
        let r = registros([(0, false), (1, true)], hoje: hoje)
        #expect(CalculoProgresso.sequencia(r, hoje: hoje, calendario: cal) == 0)
    }

    @Test func hojeSemDadosComecaDeOntem() {
        let hoje = Date.now
        let r = registros([(1, true), (2, true)], hoje: hoje)
        #expect(CalculoProgresso.sequencia(r, hoje: hoje, calendario: cal) == 2)
    }

    @Test func ultimosDiasPreencheZeros() {
        let hoje = Date.now
        let dias = CalculoProgresso.ultimosDias(7, registros([(0, true)], hoje: hoje), hoje: hoje, calendario: cal)
        #expect(dias.count == 7)
        #expect(dias.last?.limitesAtivos == 1)
        #expect(dias.first?.limitesAtivos == 0)
    }
}
