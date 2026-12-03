# Identidade visual do SidePane

Aprovada em 2026-12-02. Quadro de referência: `quadro.html` (também em https://claude.ai/artifact/GZryuoJagwcz1WUUWNRzdP).

## Intenção

O SidePane quase não tem interface: depois de conectar, o iPad mostra só a tela do Mac. A identidade aparece no ícone (Dock e tela inicial), no símbolo da barra de menus e em três telas do iPad. O objetivo é parecer um app nativo da Apple, que se reconhece como segunda tela à primeira vista.

Anti-objetivo: interface com personalidade que disputa atenção com a tela do Mac, ou termos de rede expostos para quem usa.

## Caminhos considerados

| # | Proposta | Status |
|---|---|---|
| 1 | Painel lateral: tela do Mac translúcida e painel aceso ao lado, em azul | **Escolhida** |
| 2 | Dobra: tela com uma aba que abre para o lado, verde-petróleo | Descartada |
| 3 | Sinal: iPad recebendo ondas, grafite e laranja | Descartada |
| 4 | Vidro: duas telas translúcidas sobrepostas | Descartada |
| 5 | Monograma S em blocos, preto e amarelo | Descartada |
| 6 | Cursor atravessando de uma tela para a outra | Descartada |

Dentro da 1, a escolha foi a **1E**: o desenho da 1A com o fundo mais profundo e o brilho forte da 1C saindo do painel.

## Ícone (1E)

Camadas em `camadas/`, na grade de 1024×1024, para importar no Icon Composer como `Resources/AppIcon.icon` (mesmo formato do Lume), compartilhado pelos dois apps:

| Camada | Arquivo | Conteúdo |
|---|---|---|
| Fundo | `0-fundo.svg` | Gradiente vertical `#3192EF` → `#1A3FB8`, brilho radial `#A8DCFF` a 80% centrado em (72%, 54%), raio 50% |
| Tela do Mac | `1-tela-mac.svg` | Retângulo branco a 28% de opacidade |
| Painel | `2-painel.svg` | Retângulo branco sólido com um traço `#1A3FB8` a 30% |

Modo escuro: fundo grafite `#2A2D34` → `#16181C`, tela e painel em `#6FB6FF`, sem brilho. Tingido: o sistema gera a partir das camadas, sem brilho.

## Barra de menus

Símbolo template (preto e alfa, o sistema inverte no escuro), 18×18 pt, em `camadas/menubar-*.svg`:

| Estado | Desenho |
|---|---|
| Desligado | Tela do Mac em contorno e painel em contorno a 50% |
| Aguardando | Painel em contorno tracejado |
| Conectado | Painel preenchido |

## Telas do iPad

Fonte e controles do sistema (SF Pro, SwiftUI padrão). Cor de destaque `#1F4FD1` no claro e `#6FB6FF` no escuro.

1. **Escolha um Mac:** um cartão por Mac, com a imagem do modelo (a que o próprio Mac manda na primeira sessão), o nome, o modelo e a origem ("nesta rede", "via Tailscale"), um selo de pareamento e um por caminho de conexão ("Cabo de rede", "Wi-Fi", "Tailscale"), com o caminho usado em destaque. Mac salvo que não aparece na rede fica apagado, com "Indisponível" e o Conectar desabilitado. "Adicionar endereço" fica ao lado do título e a opção da capa vem no fim, numa seção "Teclado". Com um Mac só, o cartão ocupa a largura do conteúdo, com a imagem à esquerda. Sem nenhum Mac depois de 8 s, a tela explica o que fazer e oferece "Adicionar endereço…".
2. **Confira o código:** código de 6 dígitos em monoespaçada, grande, na cor de destaque. Botões Cancelar e Parear.
3. **Reconectando:** fundo preto, indicador de progresso, "Reconectando ao <nome do Mac>". A última imagem fica congelada por trás até a conexão voltar.

## Textos

- Segunda pessoa, frases curtas, dizendo o que fazer: "Confira o código", "Toque em Parear".
- Erro diz o que aconteceu e o que fazer: "O Mac não respondeu. Veja se o SidePane está aberto nele."
- Termos de rede (UDP, porta, keyframe, bitrate) só aparecem na HUD de telemetria.

## Decisões do builder

- Valores exatos de cor e geometria das camadas: tirados do rascunho aprovado e convertidos para a grade de 1024.
- Ajuste fino do vidro e das sombras no Icon Composer fica a critério de quem monta, sem mudar forma nem cores.
