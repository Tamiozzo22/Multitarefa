# Histórico de decisões do projeto Multitarefa

Registro cronológico dos pedidos do usuário e das decisões tomadas, para preservar o contexto do desenvolvimento.

## Origem da ideia (19/11/2026)

O usuário percebeu que, no passado, conseguia trabalhar em várias tarefas ao mesmo tempo usando um "temporizador mental": dedicava alguns minutos a uma tarefa, passava para a próxima e voltava depois. Pediu um aplicativo que reproduzisse esse método: cada tarefa adicionada recebe um cronômetro de 10 minutos; ao fim, toca um alarme e passa-se à próxima. A tarefa só sai da fila quando marcada como concluída (inclusive antes do fim do tempo) ou arquivada. Objetivo: publicar no GitHub e executar no MacBook.

Decisões iniciais:
- Foi apresentado um protótipo interativo e sugestões antes da construção (o usuário quer aprovar antes da execução).
- Plataforma: aplicativo nativo SwiftUI, compilado pelo GitHub Actions e distribuído pronto (sem instalar Xcode nem usar navegador).
- Ao voltar à tarefa, a contagem reinicia; o tempo total por tarefa é acumulado e exibido no histórico.
- Repositório público.

## Versão 1

Rodízio automático de 10 minutos, aviso de 1 minuto, campo "onde parei", concluir, arquivar, pular, pausar, notificações, barra de menus e salvamento automático.

Ajustes seguintes:
- Botão de download no README no estilo de um exemplo enviado pelo usuário (escuro com borda dourada).
- Ícone: cronômetro; o usuário escolheu a versão preta e amarela.
- Distribuição em DMG com atalho para Aplicativos (o usuário pediu explicitamente).

## Versão 2.0

Pedidos: troca de tarefa somente manual; editar a tarefa durante a execução (título, tempo, anotações); botão de configurações com busca de atualização que baixa e instala automaticamente; visual mais elaborado com Liquid Glass e logo da empresa.

Escolhas do usuário: ao fim do tempo o cronômetro para e espera; anotações em lista com data e hora; atualização instala e pede reinício; macOS 27.
Logo: foram feitas cinco variações da flor-de-lis original; escolhida a versão geométrica em dourado metálico.

## Versão 2.1

- Alarme repetido: se não houver ação no aplicativo em 5 segundos após o alarme, toca novamente.
- "Onde parei" passou a ser preenchido antes de iniciar a próxima tarefa, no balão da tarefa atual (para não consumir tempo da tarefa seguinte).
- Barra de rolagem visível.
- Tela de tags para catalogar e encontrar tarefas do histórico.
- Lixeira com retenção de 5 dias.

Correção: o botão "Reiniciar e atualizar" não funcionava; o instalador foi refeito (instala antes de encerrar, com registro em `update.log`).
**Regra estabelecida:** todos os textos do aplicativo e do projeto em linguagem formal (o usuário reprovou "pra atualizar").

## Versão 2.2

- Subtarefas visíveis no cartão da tarefa e nas linhas da fila (anotações estavam "muito escondidas").
- Notas de "onde parei" mantidas separadas das subtarefas (escolha do usuário).
- Tarefas agendadas para outros dias, com horário opcional; entram na fila automaticamente.
- Cor trocada de amarelo forte para âmbar fosco (#D99A2B), a pedido do usuário ("quase neon").
- Mais Liquid Glass (barra superior em cápsula, abas com seleção deslizante, grupos de vidro, vidro interativo).

## Versão 2.3

Pedido: área de anotações para os clientes da agência, como uma folha em branco, no estilo do app Notas e do Obsidian, com tags e pastas.
Escolhas: "cifrar" significava formatar o texto; editor Markdown visual; armazenamento dentro do aplicativo; todos os extras (links entre notas, vínculo com tarefas, fixar, busca) e "surpresas" (modelos, menções, exportação .md, arrastar para pastas, atalhos).

## Versão 2.4

Pedido: poder mudar cores, texturas e o visual com frequência ("enjoo fácil").
Implementado: seção Aparência com 9 temas, "Surpreenda-me", troca automática diária, cor de destaque e de fundo, estilos de fundo, texturas, tipo de vidro, cantos e fonte. Tema claro ficou como sugestão futura.

## Transferência (10/12/2026)

O usuário decidiu continuar o projeto em outra conta do Claude. Este histórico e o arquivo `CLAUDE.md` foram criados para que nenhuma informação se perca.

## Versão 2.5 (28/12/2026)

Pedido: uma aba exclusiva de Pomodoro, sem ligação com as tarefas.
Implementado: aba Pomodoro (⌘4) com foco, pausa curta e pausa longa (25/5/15 por padrão, configuráveis), ciclos até a pausa longa, início automático opcional, campo de intenção, som e notificação ao fim das fases, estatísticas do dia e dos últimos 7 dias, controles na barra de menus.
Infraestrutura: o workflow passou a usar `macos-15` com Xcode 26, porque os executores `macos-26` estavam sem capacidade.
