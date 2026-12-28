# Multitarefa – contexto completo do projeto

Este arquivo reúne tudo o que um assistente precisa para dar continuidade ao projeto sem perda de informação. Leia-o integralmente antes de qualquer alteração. O histórico detalhado das decisões está em `docs/HISTORICO.md`.

## Sobre o cliente e o produto

- **Proprietário:** agência **Impera Services**, que atende diversos clientes. Usa um MacBook com **macOS 27** (Liquid Glass nativo disponível). Conta do GitHub: **Tamiozzo22**.
- **Produto:** aplicativo nativo para macOS que organiza o trabalho em várias tarefas por rodadas cronometradas (método de rodízio criado pelo próprio usuário, que antes fazia isso com um "temporizador mental"), com área de notas no estilo Obsidian e aparência personalizável.
- **Repositório:** https://github.com/Tamiozzo22/Multitarefa (público). Download direto da versão mais recente: https://github.com/Tamiozzo22/Multitarefa/releases/download/latest/Multitarefa.dmg

## Regras de trabalho com este usuário (obrigatórias)

1. **Linguagem formal em todo texto do aplicativo, do README, das notas de versão, dos comentários e dos commits.** Nunca usar "pra", "pro", "tá", "de novo", "de vez", "app" (em textos de interface, prefira "aplicativo") etc. Exemplo: "Reiniciar e atualizar", não "Reiniciar pra atualizar". O usuário considera o uso coloquial em produtos inaceitável. No chat, a conversa pode ser coloquial.
2. **Apresentar um esboço e sugestões antes de grandes mudanças**; executar após a aprovação. Para pedidos claros, pode executar diretamente. Quando houver ambiguidade relevante, perguntar com opções (o usuário costuma escolher entre alternativas).
3. **Toda versão deve compilar no GitHub Actions sem erros nem avisos** antes de ser publicada. Não há compilador Swift no ambiente de nuvem do Claude; a compilação é feita exclusivamente pelo GitHub.
4. Ao concluir, explicar de forma objetiva o que mudou e como usar. O usuário atualiza pelo próprio aplicativo (Configurações → Buscar atualização).
5. O usuário "enjoa fácil" do visual: valoriza estética, Liquid Glass e opções de personalização.

## Arquitetura

- **Swift Package Manager** (`Package.swift`, swift-tools-version 5.9, modo de linguagem Swift 5), alvo executável `Multitarefa`, **macOS 14+**. Não há projeto Xcode: o `.app` é montado pelo script.
- **SwiftUI** com uso pontual de AppKit. Liquid Glass nativo (`glassEffect`, `GlassEffectContainer`, `.buttonStyle(.glass)`) protegido por `if #available(macOS 26.0, *)`, com alternativa de materiais translúcidos para versões anteriores.
- Dados salvos em `~/Library/Application Support/Multitarefa/`:
  - `state.json` – tarefas (fila, agendadas, arquivadas, concluídas, lixeira e tags);
  - `notes.json` – notas, pastas e lixeira de notas;
  - `update.log` – registro do atualizador;
  - a aparência fica em `UserDefaults` (chaves `appearance.*`).
- **Compatibilidade de dados:** todos os `Codable` usam `decodeIfPresent` com valores padrão. Ao adicionar campos, mantenha esse padrão para não perder dados de versões anteriores.

### Arquivos (`Sources/Multitarefa/`)

| Arquivo | Conteúdo |
|---|---|
| `MultitarefaApp.swift` | `@main`, `AppDelegate` (notificações, não encerra ao fechar a janela, instala atualização ao sair), janela principal, menus e atalhos, item da barra de menus. |
| `Models.swift` | `TaskItem` (com migração da v1), `Subtask`, `NoteEntry`, `TagDef`, `TaskOrigin`, `PendingSwitch`, `SavedState`, utilitário `Format`. |
| `TaskStore.swift` | Toda a lógica das tarefas: cronômetro, alarme repetido, troca manual com "onde parei", fila/agendadas/arquivadas/concluídas/lixeira, subtarefas, tags, agendamento e liberação automática, página e aba atuais. |
| `Services.swift` | Sons do sistema, notificações e persistência de `state.json`. |
| `Updater.swift` | Atualização automática pelo GitHub (ver seção própria). |
| `Theme.swift` | Cores dinâmicas (`Theme.yellow` = cor de destaque atual, apesar do nome), fundo, modificadores de vidro (`glassCard`, `glassButton`, `GlassGroup`), logo, anel do cronômetro, chips de tag. |
| `Appearance.swift` | Sistema de temas: `ThemeSettings`, 9 temas prontos, "Surpreenda-me", troca diária, texturas (Canvas). |
| `ContentView.swift` | Janela principal: barra superior, cartão da tarefa atual, balão "onde parei", abas (Fila, Agendadas, Arquivadas, Histórico, Lixeira) e suas listas. |
| `Subtasks.swift` | Componentes de subtarefas e seletor de agendamento. |
| `EditTaskView.swift` | Edição da tarefa (título, subtarefas, notas vinculadas, tags, duração, tempo restante, agendamento, notas de "onde parei", lixeira) e `WrapHStack`. |
| `TagsView.swift` | Tela de tags com filtros e busca. |
| `Notes.swift` | Modelos e `NotesStore` (notas, pastas, lixeira, links `[[ ]]`, menções, vínculos com tarefas, modelos de nota). |
| `MarkdownEditor.swift` | Editor Markdown visual sobre `NSTextView` (estilo aplicado ao digitar, checklists clicáveis, links, continuação de listas) e `EditorController` da barra de formatação. |
| `NotesView.swift` | Tela de Notas em três colunas (barra lateral, lista, editor). |
| `SettingsView.swift` | Configurações: Aparência e Atualizações. |
| `Pomodoro.swift` | `PomodoroStore` (fases, ciclos, estatísticas por dia em `UserDefaults`, chaves `pomodoro.*`) e a tela `PomodoroView`. Totalmente independente das tarefas. |

### Pontos técnicos importantes

- **Tema dinâmico:** `Theme.*` lê `Appearance.shared`. A janela principal é redesenhada por `.id(appearance.revision)` (com atraso de 0,12 s). Por isso, estados que precisam sobreviver à troca de tema ficam no `TaskStore` (por exemplo, `store.tab`), e os modificadores de vidro observam `Appearance` diretamente.
- **Troca de tarefa é sempre manual.** Quando o tempo acaba: o cronômetro para em 00:00, o alarme toca (3 toques) e repete a cada 5 s após terminar até haver uma ação do usuário; o ícone do Dock salta; o balão "onde parei" abre na tarefa atual antes da troca.
- **Agendadas:** sem horário, entram na fila à 0h do dia; com horário, na hora exata, com notificação. Verificação a cada 15 s.
- **Lixeiras** (tarefas e notas): retenção de 5 dias, depois exclusão definitiva automática.
- **Tags** são compartilhadas entre tarefas e notas (ficam no `TaskStore`).
- **Pomodoro** é independente das tarefas (pedido explícito do usuário): cronômetro próprio baseado em data de término (resiste à suspensão do Mac), pode rodar junto com o cronômetro das tarefas; a barra de menus mostra os dois quando ambos estão ativos.

## Compilação, versões e publicação

- `scripts/build-app.sh` compila universal (arm64 + x86_64), monta o `.app`, aplica versão, ícone e logo, assina ad hoc, gera `dist/Multitarefa.dmg` (com atalho para Aplicativos) e `dist/version.json`.
- **Versão** = conteúdo do arquivo `VERSION` + número da execução do GitHub Actions (ex.: `2.4.16`). O atualizador compara apenas o número da compilação (`build`).
- `.github/workflows/build.yml`: executa em **`macos-15` com o Xcode 26 mais recente selecionado** (mesmo SDK do macOS 26, com Liquid Glass) a cada push na `main` (e por `workflow_dispatch`). A publicação só ocorre na `main`: apaga e recria o release **`latest`** com `Multitarefa.dmg` e `version.json`, mantendo o link de download fixo.
- **Fluxo usado em todas as versões:** criar uma branch (`v7`, `v8`…), enviar, disparar o workflow nela para testar a compilação (`gh api -X POST repos/Tamiozzo22/Multitarefa/actions/workflows/build.yml/dispatches -f ref=<branch>`), conferir que não há `error:` nem `warning:` no log, então fazer merge *fast-forward* na `main` e enviar (gera o release).
- Commits que não devem gerar release (documentação apenas) podem levar `[skip ci]` na mensagem.
- **Cuidados conhecidos:**
  - Os executores `macos-26` do GitHub ficavam frequentemente indisponíveis ("capacity constraints"), cancelando a execução sem erro de código. Por isso, desde a versão 2.5 o workflow usa `macos-15` com Xcode 26. Se ocorrer cancelamento por capacidade, basta executar novamente.
  - A exclusão de branches remotas foi bloqueada (HTTP 403) pela integração; branches antigas (`v2` a `v6`) permanecem no repositório sem prejuízo.
  - Commits devem ser feitos como `Tamiozzo22 <Tamiozzo22@users.noreply.github.com>`.

## Atualizador automático

- Consulta `releases/download/latest/version.json`; se o `build` remoto for maior que o local, baixa o DMG, monta com `hdiutil`, copia o `.app` para `~/Library/Application Support/Multitarefa/Update/`.
- "Reiniciar e atualizar": substitui o aplicativo instalado com o aplicativo ainda aberto (copia para `.Multitarefa-novo.app`, troca por renomeação), agenda a reabertura, fecha folhas abertas, encerra (com `exit(0)` de garantia após 2 s). Ao fechar o aplicativo com atualização baixada, a instalação também ocorre.
- O aplicativo não é assinado por desenvolvedor Apple: na primeira instalação manual, o usuário libera em Ajustes do Sistema → Privacidade e Segurança → Abrir Mesmo Assim. Atualizações pelo próprio aplicativo não exigem isso.

## Identidade visual

- **Ícone:** cronômetro amarelo (`#FFC72C`) sobre fundo preto (`Resources/AppIcon.png`). Pendência oferecida e ainda não decidida: refazer o ícone no âmbar fosco.
- **Logo:** flor-de-lis geométrica em dourado metálico com "IMPERA SERVICES" (`Resources/logo.png`; fontes vetoriais em `Resources/brand/`). O logo original do cliente era uma flor-de-lis dourada mais ornamentada; o usuário escolheu a versão geométrica entre cinco propostas.
- **Cor padrão do aplicativo:** âmbar fosco `#D99A2B` (o usuário rejeitou o amarelo forte por parecer "neon"). Fundo escuro.
- **Botão de download do README:** `Resources/download-button.svg`, escuro com borda dourada.

## Funcionalidades atuais (versão 2.5)

Tarefas em rodadas (10 min por padrão, ajustável por tarefa), troca manual com alarme persistente, "onde parei" antes da troca, iniciar qualquer tarefa da fila, subtarefas com progresso, notas por tarefa com data e hora, edição durante a execução, tarefas agendadas (data e horário opcional), arquivadas, histórico com tempo total, tags com cores, lixeira de 5 dias, barra de menus, notificações, atalhos de teclado, área de Notas (Markdown visual, pastas e subpastas, tags, fixadas, busca, `[[links]]`, "Mencionada em", modelos de cliente/reunião/checklist, exportação .md, vínculo com tarefas), aparência personalizável (9 temas, aleatório, troca diária, cor de destaque, fundo, estilo, textura, vidro, cantos, fonte), aba Pomodoro independente (foco, pausas, ciclos, estatísticas de 7 dias) e atualização automática.

## Ideias pendentes e sugestões já oferecidas

- Tema claro (oferecido; exige revisão de todas as cores de texto).
- Ícone no âmbar fosco.
- Estatísticas do dia / relatório de tempo por tarefa ou cliente.
- Duração padrão das rodadas configurável nas Configurações.
- Fundo personalizado na janela do DMG.
