import DeviceActivity
import ExtensionKit   // fornece o main() do @main da extensão
import SwiftUI

// Os dados de uso NÃO saem desta extensão (regra de privacidade da Apple):
// nada de App Group, Firebase ou rede aqui. O Context `.usoTotal` vem de SharedReport/.

@main
struct SerenityReport: DeviceActivityReportExtension {
    var body: some DeviceActivityReportScene {
        RelatorioUso { RelatorioUsoView(resumo: $0) }
    }
}

struct UsoApp: Identifiable {
    var nome: String
    var duracao: TimeInterval
    var id: String { nome }
}

struct ResumoUso {
    var total: TimeInterval = 0
    var apps: [UsoApp] = []
}

struct RelatorioUso: DeviceActivityReportScene {
    let context: DeviceActivityReport.Context = .usoTotal
    let content: (ResumoUso) -> RelatorioUsoView

    func makeConfiguration(
        representing data: DeviceActivityResults<DeviceActivityData>) async -> ResumoUso {
        var porApp: [String: TimeInterval] = [:]
        var resumo = ResumoUso()
        for await dado in data {
            for await segmento in dado.activitySegments {
                resumo.total += segmento.totalActivityDuration
                for await categoria in segmento.categories {
                    for await app in categoria.applications {
                        let nome = app.application.localizedDisplayName ?? "App"
                        porApp[nome, default: 0] += app.totalActivityDuration
                    }
                }
            }
        }
        resumo.apps = porApp.sorted { $0.value > $1.value }
            .prefix(10).map { UsoApp(nome: $0.key, duracao: $0.value) }
        return resumo
    }
}

struct RelatorioUsoView: View {
    let resumo: ResumoUso

    private func formatar(_ t: TimeInterval) -> String {
        Duration.seconds(t).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(formatar(resumo.total))
                // New York, como os títulos do app (a extensão não enxerga Marca.swift).
                .font(.system(.largeTitle, design: .serif, weight: .semibold))
                .accessibilityLabel("Tempo de uso total: \(formatar(resumo.total))")
            if resumo.apps.isEmpty {
                Text("Ainda não há uso registrado neste período.")
                    .foregroundStyle(.secondary)
            }
            ForEach(resumo.apps) { app in
                HStack {
                    Text(app.nome)
                    Spacer()
                    Text(formatar(app.duracao))
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding()
    }
}

#Preview {
    RelatorioUsoView(resumo: ResumoUso(total: 9_000, apps: [
        UsoApp(nome: "Instagram", duracao: 4_200),
        UsoApp(nome: "YouTube", duracao: 2_700),
        UsoApp(nome: "Safari", duracao: 1_200)
    ]))
}
