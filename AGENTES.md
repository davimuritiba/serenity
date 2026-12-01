# Trabalho em paralelo: prompts para outros agentes

A base do app já existe (`Shared/`, serviços, extensões, componentes, raiz e abas). O que falta
são as **telas**, e cada grupo de telas mora numa pasta própria de `Serenity/Views/`. Por isso
os agentes A–E podem rodar **ao mesmo tempo** sem pisar um no outro.

Regra de ouro: **cada agente só cria/edita arquivos da sua pasta.** Se precisar mudar um serviço
ou componente, não muda: escreve o pedido no fim da resposta para eu (ou você) integrar.

---

## Cabeçalho comum (cole antes de cada prompt)

```
Projeto iOS "Serenity" em /Users/davimuritiba/workspace/serenity-app (SwiftUI, iOS 17+).
Leia antes: README.md, a especificação em
"/Users/davimuritiba/Downloads/Especificação App de Tarefas em SwiftUI (instruções para agente).pdf"
(seções "Funcionalidades do MVP", "Telas e navegação" e "Identidade visual e qualidade"),
e os arquivos em Serenity/Services/, Serenity/Componentes/ e Shared/.

Regras:
- Edite SOMENTE os arquivos da pasta indicada abaixo. Não mexa em Services/, Componentes/,
  Shared/, extensões, SerenityApp.swift nem project.yml. Se precisar de algo neles, descreva
  a mudança no fim da resposta.
- Substitua o placeholder (EmConstrucaoView) pela tela real, mantendo o nome da struct.
- Serviços vêm do ambiente: @Environment(AuthService.self), ScreenTimeService,
  ProgressoService, NotificacaoService. Use os componentes prontos: BotaoPrincipal,
  BotaoAssincrono, CampoComErro, Card, CardMetrica, AvisoAutorizacaoView, SelecaoAppsView,
  Espaco, cor .marca.
- Textos em português do Brasil, tom calmo. SF Symbols, Dynamic Type, modo escuro,
  VoiceOver (rótulo em botão de ícone), alvos de 44 pt, ProgressView e erro em toda ação
  de rede, botões desabilitados durante a ação, confirmationDialog em ação destrutiva.
- #Preview em toda view com .comServicosDePreview() (sem Firebase real).
- Sem force unwrap, sem print de dados pessoais.
- Se `xcodebuild -version` funcionar, gere com `xcodegen generate` e compile com
  `xcodebuild -scheme Serenity -destination 'generic/platform=iOS' build`. Se não
  houver Xcode, revise o código com cuidado e diga que não compilou.
- No fim: liste os arquivos criados e o que testar no iPhone.
```

---

## Agente A: Onboarding, conta e permissões (etapas 2–3)

```
Pasta: Serenity/Views/Onboarding/ e Serenity/Views/Auth/
Telas: OnboardingView (3 páginas TabView .page: "Bloqueie distrações", "Defina limites",
"Acompanhe sua evolução"; "Começar" grava @AppStorage("onboardingConcluido")),
LoginView (e-mail, senha com mostrar/ocultar, "Entrar", "Esqueci minha senha" em sheet,
link "Criar conta" que abre CadastroView numa NavigationStack), CadastroView (nome de usuário,
e-mail, senha, confirmação; validação ao digitar com Validacao.*, checagem de disponibilidade
do nome com auth.nomeDisponivel com debounce de ~500 ms; erros ErroAuth abaixo do campo
certo), EsqueciSenhaView (auth.redefinirSenha; mensagem de sucesso), PermissoesView
(explica Tempo de Uso e notificações ANTES do pedido do sistema; botão "Continuar" pede
notificacoes.pedirPermissao() e screenTime.pedirAutorizacao(); se negado, instruções e
"Tentar novamente" e um botão "Continuar sem bloquear por enquanto"; ao terminar grava
@AppStorage("permissoesVistas") = true).
```

## Agente B: Início e sessão de foco (etapa 5, parte foco)

```
Pasta: Serenity/Views/Inicio/
Telas: InicioView (saudação "Olá, <nomeUsuario>", CardMetrica da sequência
progresso.sequencia, botão grande "Focar agora" que abre SessaoFocoView em sheet, card da
sessão ativa screenTime.focoAtivo com contagem regressiva via TimelineView(.periodic) e
lista de screenTime.bloqueandoAgora; AvisoAutorizacaoView se !screenTime.autorizado),
SessaoFocoView (durações 15/25/45/60 e personalizada ≥15 com Stepper; SelecaoAppsView;
"Iniciar" chama screenTime.iniciarFoco; durante a sessão: anel de progresso (Circle trim)
com tempo restante e "Encerrar" com confirmationDialog → screenTime.interromperFoco;
.sensoryFeedback(.success) ao iniciar e ao concluir; quando o tempo acabar, chame
screenTime.recarregar() e progresso.recarregar()).
```

## Agente C: Regras (etapas 4 e 5, parte limites)

```
Pasta: Serenity/Views/Regras/
Telas: RegrasView (NavigationStack; lista de screenTime.regrasEditaveis separada em
"Bloqueios agendados" e "Limites diários"; Toggle de ativa chamando
screenTime.alternar(_:ativa:) e mostrando o erro em alerta se falhar; swipe para excluir com
confirmationDialog → screenTime.excluir; botão "+" com Menu "Bloqueio agendado" / "Limite
diário"; estado vazio com ContentUnavailableView; AvisoAutorizacaoView se não autorizado),
EditarRegraView (nome; SelecaoAppsView; para agendamento: chips dos dias da semana
(1 = domingo … 7 = sábado, rótulos D S T Q Q S S com accessibilityLabel do nome completo)
e DatePicker só hora para início e fim, com nota "termina no dia seguinte" quando
regra.viraAMeiaNoite; para limite: Stepper de 5 em 5 entre 5 e 480 min; mostre
regra.erroDeValidacao ao vivo e desabilite "Salvar" enquanto houver erro; "Salvar" chama
screenTime.salvar e mostra ErroRegra em alerta).
```

## Agente D: Progresso (etapa 7)

```
Pasta: Serenity/Views/Progresso/
Telas: ProgressoView (Picker segmentado Hoje/Semana que troca o filtro do
DeviceActivityReport(.usoTotal, filter: DeviceActivityFilter(segment: .daily(during: ...)))
– dia: Calendar.current.dateInterval(of: .day, for: .now), semana: .weekOfYear –
com .frame(minHeight: 300); cards: progresso.sequencia, progresso.minutosFocoSemana,
progresso.sessoesSemana; chame progresso.recarregar() no .task e em .refreshable),
GraficoProgressoView (Swift Charts: BarMark de minutos de foco por dia com seletor 7/30
dias usando progresso.semana / progresso.mes, eixo X com dia abreviado em pt-BR; e uma
linha de 30 quadradinhos, um por dia de progresso.mes, cor por CalculoProgresso.estado:
verde dentro, vermelho excedido, cinza sem dados, com legenda e accessibilityLabel por dia).
Observação: o relatório do sistema não aparece no Simulador nem em preview; mostre um
texto explicativo nesses casos.
```

## Agente E: Perfil e acabamento (etapa 8)

```
Pasta: Serenity/Views/Perfil/
Telas: PerfilView (Form: nome de usuário e e-mail de auth.perfil; aviso se
!auth.emailVerificado com "Reenviar e-mail" → auth.reenviarVerificacao; links para
AlterarNomeUsuarioView (auth.alterarNomeUsuario), AlterarSenhaView (auth.alterarSenha com
atual/nova/confirmação), Notificações (status de notificacoes e botão
notificacoes.abrirAjustes), PrivacidadeView (texto simples: o que fica no aparelho, o que
vai ao Firebase, que o tempo de uso por app nunca sai do iPhone) e link para a política de
privacidade (URL placeholder em constante); "Sair" com confirmação; "Excluir conta" em
vermelho, pedindo a senha e confirmação).
IMPORTANTE ao sair e ao excluir: chamar screenTime.limparTudo() e progresso.limparLocal()
ANTES de auth.sair() / depois de auth.excluirConta(senha:) ter sucesso.
```

---

## Depois que o Xcode estiver instalado (um agente por vez)

**F: Compilar e corrigir.** "Rode `xcodegen generate`, compile os 4 targets e rode os testes
(`xcodebuild test -scheme Serenity -destination 'platform=iOS Simulator,name=iPhone 16'`).
Corrija erros e avisos novos com a menor mudança possível e liste cada correção em uma linha."

**G: Revisão contra a especificação.** "Compare o app com a tabela 'Funcionalidades do MVP'
e o 'Roteiro de teste manual' do PDF. Liste o que falta ou diverge, por funcionalidade, sem
editar código."

**H (opcional, design): ícones.** "Crie o AppIcon 1024×1024 e o asset LogoShield (para
SerenityShield/Assets.xcassets) no estilo calmo da marca #3A8C8C, só formas simples."
