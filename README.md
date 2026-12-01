# Serenity

App iOS de bem-estar digital (SwiftUI + Screen Time API + Firebase). A especificação
completa está no PDF "Especificação App de Tarefas em SwiftUI (instruções para agente)".

## Estado atual

| Etapa | Situação |
|---|---|
| 0. Configuração | `project.yml` (XcodeGen) cria os 4 targets, entitlements, App Group e o pacote do Firebase. Falta a parte manual abaixo. |
| 1. Base compartilhada (`Shared/`) | Pronta |
| 2–8. Serviços e extensões | Prontos: `AuthService`, `ScreenTimeService`, `ProgressoService`, `NotificacaoService`, `SerenityMonitor`, `SerenityShield`, `SerenityReport` |
| Telas | Prontas (agentes A–E). Os 4 targets e os testes compilam no Xcode 27.2 sem erros nem avisos |
| Testes | `SerenityTests/` (Swift Testing): 15 testes passando no Simulador iOS 27.2 |
| Backend de desenvolvimento | Firebase local em Docker (Auth + Firestore), usado automaticamente no Debug |

## Firebase local (Docker), para desenvolver

O build **Debug** conecta no Firebase Emulator Suite, que roda num container. Não precisa de
conta no Google nem de `GoogleService-Info.plist`.

```bash
docker compose up -d        # sobe Auth (9099), Firestore (8080) e a interface (4000)
docker compose down         # para e salva os dados em .firebase-dados/
```

- **Interface web:** http://localhost:4000 mostra os usuários, os documentos e os
  e-mails de verificação e de redefinição de senha (o emulador não envia e-mail de verdade;
  o link aparece lá e no log do container: `docker compose logs -f firebase`).
- **Regras:** `firestore.rules` é aplicado igual ao de produção.
- **Contas:** não há conta pronta. O app sempre começa no login; crie a sua em "Criar conta"
  (ela existe só no emulador).
- **iPhone físico:** o aparelho não enxerga o `localhost` do Mac. Em `project.yml`, troque
  `FIREBASE_EMULADOR_HOST: localhost` (config Debug) pelo IP do Mac na mesma rede
  (Ajustes do Sistema → Wi-Fi → Detalhes) e rode `xcodegen generate`. Na primeira abertura o
  iPhone pede permissão de rede local: aceite.
- **Zerar os dados:** `docker compose down && rm -rf .firebase-dados && docker compose up -d`.

A escolha fica em `Serenity/Services/ConfiguracaoFirebase.swift`: Debug usa o emulador; Release
usa o Firebase real (com `Config/GoogleService-Info.plist`) ou mostra "Firebase não configurado".

## Configuração (uma vez)

1. **Instale o Xcode** pela App Store e aponte as ferramentas para ele:
   `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`
2. **XcodeGen:** `brew install xcodegen`
3. Em `project.yml`, preencha `DEVELOPMENT_TEAM` (seu Team ID pago) e, se quiser, `BUNDLE_PREFIX`.
4. **Firebase real** (só para Release/TestFlight; para desenvolver, veja "Firebase local" acima):
   crie o projeto, adicione um app iOS com o bundle ID `<BUNDLE_PREFIX>.serenity`,
   baixe o `GoogleService-Info.plist` e coloque em `Config/`. Ative *E-mail/senha* em
   Authentication. Crie o Firestore em modo de produção e cole `firestore.rules` em Regras.
5. Gere e abra o projeto: `xcodegen generate && open Serenity.xcodeproj`
6. No Xcode, confira em *Signing & Capabilities* que os 4 targets usam seu time
   (Family Controls e App Groups já vêm dos entitlements gerados).
7. Rode no **iPhone físico** (o Simulador não bloqueia apps de verdade).

Compilar pelo terminal: `xcodebuild -scheme Serenity -destination 'generic/platform=iOS' build`

## Mudanças em relação ao código da especificação

- `AppGroup.id` vem do Info.plist (build setting `APP_GROUP_ID`), uma fonte só para app e extensões.
- `RegistroDia` conta cada limite uma vez por dia (`regrasContadas`/`regrasExcedidas`): reagendar
  uma regra no mesmo dia dispara `intervalDidStart` de novo e contava em dobro. Decodificação
  tolerante a campos ausentes.
- `Horario.erro` recusa horários com menos de 15 min, inclusive cada metade de um horário que vira
  a meia-noite (ex.: 23:50–07:00), que o DeviceActivity rejeitaria com erro. Fim exatamente 00:00
  agenda só a parte "-a".
- `ScreenTimeService`: observa o status de autorização (ele chega atrasado na abertura), limita a
  10 regras ativas, desfaz a regra salva se o agendamento falhar, e fecha focos vencidos que a
  extensão não fechou (sem contar duas vezes).
- `AuthService`: sem internet na abertura não desloga mais (usa o último perfil conhecido);
  `alterarNomeUsuario`, `nomeDisponivel`, `reenviarVerificacao`, `emailVerificado`; init de preview
  sem Firebase.
- Ao sair/excluir conta, o progresso local também é apagado (`ProgressoService.limparLocal()`), para
  não sincronizar o progresso de uma conta em outra.
- Tela de permissões aparece uma vez; se o Tempo de Uso for negado o app segue e as telas de
  bloqueio mostram `AvisoAutorizacaoView` (senão a pessoa ficava presa, sem conseguir sair da conta).
- `ResumoUso.apps` usa a struct `UsoApp` em vez de tupla.
