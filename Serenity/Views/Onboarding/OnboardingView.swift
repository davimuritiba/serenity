import SwiftUI

/// Três páginas que explicam o app na primeira abertura. "Começar" (ou "Pular") grava
/// `onboardingConcluido`, e a `RaizView` passa para o login.
struct OnboardingView: View {
    @AppStorage("onboardingConcluido") private var onboardingConcluido = false
    @State private var pagina = 0

    private let paginas: [PaginaOnboarding] = [
        PaginaOnboarding(
            simbolo: "lock.shield",
            titulo: "Bloqueie distrações",
            texto: "Escolha apps e sites e os horários em que eles ficam fora do alcance, como à noite ou durante o trabalho."
        ),
        PaginaOnboarding(
            simbolo: "hourglass",
            titulo: "Defina limites",
            texto: "Dê a cada grupo de apps um tempo por dia. Avisamos 5 minutos antes e, ao chegar no limite, eles descansam até a meia-noite."
        ),
        PaginaOnboarding(
            simbolo: "chart.line.uptrend.xyaxis",
            titulo: "Acompanhe sua evolução",
            texto: "Veja seu tempo de uso, suas sessões de foco e quantos dias seguidos você ficou dentro dos limites. O uso de cada app nunca sai do seu iPhone."
        ),
    ]

    private var ehUltima: Bool { pagina >= paginas.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Pular", action: concluir)
                    .frame(minWidth: 44, minHeight: 44)
                    .opacity(ehUltima ? 0 : 1)
                    .disabled(ehUltima)
                    .accessibilityHidden(ehUltima)
                    .accessibilityHint("Vai direto para a tela de entrar")
            }
            .padding(.horizontal, Espaco.medio)

            TabView(selection: $pagina) {
                ForEach(paginas.indices, id: \.self) { indice in
                    PaginaOnboardingView(pagina: paginas[indice]).tag(indice)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            BotaoPrincipal(ehUltima ? "Começar" : "Continuar") {
                if ehUltima {
                    concluir()
                } else {
                    withAnimation { pagina += 1 }
                }
            }
            .padding(.horizontal, Espaco.grande)
            .padding(.vertical, Espaco.medio)
        }
        .background {
            ZStack {
                Color.fundo
                LinearGradient(colors: [Color.marca.opacity(0.18), Color.clear],
                               startPoint: .top, endPoint: .center)
            }
            .ignoresSafeArea()
        }
    }

    private func concluir() {
        onboardingConcluido = true
    }
}

private struct PaginaOnboarding {
    let simbolo: String
    let titulo: String
    let texto: String
}

private struct PaginaOnboardingView: View {
    let pagina: PaginaOnboarding
    @ScaledMetric(relativeTo: .largeTitle) private var tamanhoIcone: CGFloat = 64

    var body: some View {
        // ScrollView para fontes grandes não cortarem o texto; centralizado quando cabe.
        GeometryReader { geometria in
            ScrollView {
                VStack(spacing: Espaco.grande) {
                    Image(systemName: pagina.simbolo)
                        .font(.system(size: tamanhoIcone))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.marca)
                        .padding(Espaco.grande)
                        .background(Color.marca.opacity(0.12), in: Circle())
                        .accessibilityHidden(true)

                    VStack(spacing: Espaco.pequeno) {
                        Text(pagina.titulo)
                            .font(.titulo)
                            .accessibilityAddTraits(.isHeader)
                        Text(pagina.texto)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, Espaco.grande)
                .padding(.bottom, 48)   // espaço para os pontinhos de página
                .frame(maxWidth: .infinity, minHeight: geometria.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

#Preview {
    OnboardingView().comServicosDePreview(estado: .deslogado)
}
