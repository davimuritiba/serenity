import SwiftUI

/// Explica em linguagem simples o que o Serenity guarda e onde.
struct PrivacidadeView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Espaco.medio) {
                Text("Seu tempo de uso é seu. O Serenity guarda só o necessário para funcionar.")
                    .font(.destaque)
                    .padding(.bottom, Espaco.pequeno)

                bloco("Fica só neste iPhone", simbolo: "iphone", itens: [
                    "Quanto tempo você usa cada app. Esse dado vem do Tempo de Uso da Apple e nunca sai do iPhone: nem o Serenity consegue enviá-lo para fora.",
                    "Suas regras de bloqueio, limites diários e os apps escolhidos.",
                    "Uma cópia do seu perfil, para o app abrir mesmo sem internet."
                ])

                bloco("Vai para a sua conta (Firebase)", simbolo: "icloud", itens: [
                    "E-mail e nome de usuário.",
                    "Um resumo de cada dia: minutos de foco, sessões concluídas ou interrompidas e se você ficou dentro dos seus limites.",
                    "A senha é cuidada pelo Firebase Authentication. O Serenity nunca a guarda."
                ])

                bloco("O que não fazemos", simbolo: "hand.raised", itens: [
                    "Não mostramos anúncios.",
                    "Não usamos ferramentas de análise ou rastreamento.",
                    "Não vendemos nem compartilhamos seus dados."
                ])

                bloco("Você no controle", simbolo: "person.badge.shield.checkmark", itens: [
                    "Ao sair, os bloqueios e o progresso guardados neste iPhone são apagados.",
                    "Ao excluir a conta (em Perfil), apagamos seu perfil e seu progresso na nuvem e removemos todos os bloqueios do aparelho."
                ])

                if let url = PerfilLinks.politicaPrivacidade {
                    Link(destination: url) {
                        Label("Ler a política de privacidade completa", systemImage: "doc.text")
                            .frame(minHeight: 44)
                    }
                    .accessibilityHint("Abre no navegador")
                }
            }
            .padding(Espaco.medio)
        }
        .fundoSerenity()
        .navigationTitle("Privacidade")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func bloco(_ titulo: String, simbolo: String, itens: [String]) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Espaco.pequeno) {
                Label(titulo, systemImage: simbolo)
                    .font(.headline)
                    .foregroundStyle(.marca)
                    .accessibilityAddTraits(.isHeader)
                ForEach(itens, id: \.self) { texto in
                    HStack(alignment: .firstTextBaseline, spacing: Espaco.pequeno) {
                        Text("•").accessibilityHidden(true)
                        Text(texto).fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.subheadline)
                }
            }
        }
    }
}

#Preview {
    NavigationStack { PrivacidadeView() }
        .comServicosDePreview()
}
