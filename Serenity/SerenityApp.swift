import SwiftUI

@main
struct SerenityApp: App {
    @State private var auth: AuthService
    @State private var screenTime = ScreenTimeService()
    @State private var progresso = ProgressoService()
    @State private var notificacoes = NotificacaoService()

    /// Emulador local (Debug), Firebase real ou nenhum. Ver `ConfiguracaoFirebase`.
    private let modoFirebase: ConfiguracaoFirebase.Modo
    @AppStorage(Aparencia.chave) private var aparencia: Aparencia = .automatica

    init() {
        Tipografia.configurarBarraDeNavegacao()
        let modo = ConfiguracaoFirebase.configurar()   // antes de qualquer uso do Firebase
        modoFirebase = modo
        if modo == .indisponivel {
            _auth = State(initialValue: AuthService(preview: .deslogado))
        } else {
            _auth = State(initialValue: AuthService())
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if modoFirebase != .indisponivel {
                    RaizView()
                        .environment(auth)
                        .environment(screenTime)
                        .environment(progresso)
                        .environment(notificacoes)
                        .tint(.marca)
                } else {
                    ContentUnavailableView("Firebase não configurado", systemImage: "gearshape.2",
                        description: Text("Compile em Debug para usar o Firebase local (docker compose up -d) ou coloque o GoogleService-Info.plist em Config/ e rode xcodegen generate de novo."))
                }
            }
            .aparenciaDoApp(aparencia)
        }
    }
}

/// Decide a etapa: onboarding → login/cadastro → permissões → app principal.
struct RaizView: View {
    @Environment(AuthService.self) private var auth
    @Environment(ScreenTimeService.self) private var screenTime
    @Environment(ProgressoService.self) private var progresso
    @Environment(NotificacaoService.self) private var notificacoes
    @Environment(\.scenePhase) private var fase
    @AppStorage("onboardingConcluido") private var onboardingConcluido = false
    /// A tela de permissões aparece uma vez; se o Tempo de Uso for negado, o app segue
    /// e as telas de bloqueio mostram `AvisoAutorizacaoView` com "Tentar novamente".
    @AppStorage("permissoesVistas") private var permissoesVistas = false
    /// Pedido feito em "Preciso mesmo usar" na tela de bloqueio (extensão Shield Action).
    @State private var pedidoPausa: PedidoPausa?
    @State private var simulouPausa = false

    var body: some View {
        Group {
            switch auth.estado {
            case .carregando:
                ProgressView()
            case .deslogado:
                if onboardingConcluido { LoginView() } else { OnboardingView() }
            case .logado:
                if screenTime.autorizado || permissoesVistas { PrincipalView() } else { PermissoesView() }
            }
        }
        .animation(.default, value: auth.estado)
        .onChange(of: auth.estado) { anterior, novo in
            // Saiu da conta por qualquer caminho (inclusive sessão recusada pelo servidor):
            // nada de bloqueios ou progresso de uma conta que não está mais aqui.
            if case .logado = anterior, novo == .deslogado {
                screenTime.limparTudo()
                progresso.limparLocal()
            }
            // A sessão costuma confirmar depois que o app já ficou ativo.
            verificarPedidoDePausa()
        }
        .fullScreenCover(item: $pedidoPausa) { pedido in
            PausaView(pedido: pedido) { pedidoPausa = nil }
        }
        .task(id: fase) {
            guard fase == .active else { return }
            screenTime.recarregar()
            verificarPedidoDePausa()
            await notificacoes.atualizarStatus()
            guard let uid = auth.perfil?.uid else { return }
            await auth.atualizarVerificacao()
            await progresso.baixar(uid: uid)
            await progresso.sincronizar(uid: uid)
        }
    }

    /// Abre a pausa se houver um pedido feito na tela de bloqueio (só com a conta ativa).
    private func verificarPedidoDePausa() {
        guard fase == .active, case .logado = auth.estado, pedidoPausa == nil else { return }
        #if DEBUG
        // `-simularPausa`: cria um pedido para ver a pausa no Simulador, onde a tela de
        // bloqueio do sistema não aparece.
        if ProcessInfo.processInfo.arguments.contains("-simularPausa"), !simulouPausa {
            simulouPausa = true
            PausaStore.registrarPedido(AlvoBloqueio())
        }
        #endif
        pedidoPausa = PausaStore.pedidoPendente()
    }
}

struct PrincipalView: View {
    var body: some View {
        TabView {
            InicioView().tabItem { Label("Início", systemImage: "leaf") }
            RegrasView().tabItem { Label("Regras", systemImage: "lock.shield") }
            ProgressoView().tabItem { Label("Progresso", systemImage: "chart.bar") }
            PerfilView().tabItem { Label("Perfil", systemImage: "person.crop.circle") }
        }
    }
}

#Preview("Logado") {
    PrincipalView().comServicosDePreview()
}
