import SwiftUI

// Dados de exemplo para #Preview (sem Firebase real).

extension PerfilUsuario {
    static let exemplo = PerfilUsuario(uid: "preview", nomeUsuario: "ana_bia",
                                       email: "ana@exemplo.com", criadoEm: .now)
}

extension RegistroDia {
    /// 30 dias variados: alguns dentro dos limites, alguns excedidos, alguns sem dados.
    static var exemplos30Dias: [String: RegistroDia] {
        var r: [String: RegistroDia] = [:]
        for atras in 0..<30 {
            guard let data = Calendar.current.date(byAdding: .day, value: -atras, to: .now) else { continue }
            let k = ProgressoStore.chaveDia(data)
            if atras % 9 == 8 { continue }   // sem dados
            r[k] = RegistroDia(dia: k,
                               minutosFoco: [0, 25, 50, 15, 45][atras % 5],
                               sessoesConcluidas: atras % 3,
                               sessoesInterrompidas: atras % 7 == 0 ? 1 : 0,
                               limitesAtivos: 1,
                               limitesExcedidos: atras % 6 == 5 ? 1 : 0)
        }
        return r
    }
}

extension RegraBloqueio {
    static var exemploNoite: RegraBloqueio {
        RegraBloqueio(nome: "Noite sem redes", tipo: .agendamento)
    }
    static var exemploLimite: RegraBloqueio {
        var r = RegraBloqueio(nome: "Redes sociais", tipo: .limiteDiario)
        r.limiteMinutos = 45
        return r
    }
}

extension View {
    /// Injeta serviços de exemplo, sem Firebase nem Screen Time de verdade.
    /// - estado: se há usuário logado.
    /// - autorizado: simula a permissão do Tempo de Uso.
    /// - emailVerificado: `false` mostra o aviso de verificação no Perfil.
    /// - regras: regras de exemplo da aba Regras.
    @MainActor
    func comServicosDePreview(estado: AuthService.Estado = .logado(.exemplo),
                              autorizado: Bool = true,
                              emailVerificado: Bool = true,
                              regras: [RegraBloqueio] = [.exemploNoite, .exemploLimite]) -> some View {
        self
            .environment(AuthService(preview: estado, emailVerificado: emailVerificado))
            .environment(ScreenTimeService(preview: regras, autorizado: autorizado))
            .environment(ProgressoService(preview: RegistroDia.exemplos30Dias))
            .environment(NotificacaoService())
            .tint(.marca)
    }
}
