<p align="center">
  <img src="docs/images/banner.png" alt="SidePane: o iPad como segunda tela do Mac, em qualquer rede" width="100%">
</p>

# SidePane

[English](README.md) · [Site](https://sidepane.aglv.dev)

O SidePane transforma o iPad numa segunda tela do Mac pela rede. Faz o que o Sidecar faz, mas sem Bluetooth, sem Handoff e sem o limite de uns 10 m. Funciona na mesma rede e, pelo Tailscale, em qualquer outro Wi-Fi.

O app do Mac cria uma tela virtual do tamanho do iPad, captura com ScreenCaptureKit, comprime com VideoToolbox e manda por UDP cifrado. O app do iPad decodifica em hardware e mostra cada frame assim que ele chega.

<p align="center">
  <img src="docs/images/ipad-sintetico.png" alt="Simulador do iPad mostrando o vídeo de teste sintético: um cronômetro em milissegundos, um contador de frames e uma barra que varre a tela" width="560">
</p>

> **Status: protótipo.** Pareamento, sessão cifrada e vídeo já rodam de ponta a ponta com a fonte sintética. Captura da tela virtual de verdade, toque como mouse e o fluxo da barra de menus ainda estão em andamento.

## Latência

Latência é a prioridade do projeto. A meta é ficar **abaixo de 35 ms** da tela do Mac até a tela do iPad.

Medido num Mac mini M4 com a fonte sintética e o cliente no simulador do iPad na mesma máquina (loopback, sem Wi-Fi no meio):

| Etapa | p50 |
| --- | --- |
| Encode HEVC, 2732×2048, 40 Mbps constantes | ~9,4 ms |
| Cifra, pacotes, remontagem e abertura | 0,12 ms |
| Decode em hardware | ~1,7 ms |
| **Captura → exibição** | **16,6 ms** (p95 17,8 ms) |

O encoder é o gargalo. Numa rede de verdade, a latência do Wi-Fi soma a esses números.

Regras que o código segue no caminho de cada frame:

- Nenhuma cópia de pixel. Captura, encode e decode trabalham sobre buffers com IOSurface.
- Frames são decodificados em ordem, numa fila curta. Fila cheia descarta tudo e pede keyframe.
- Sem keyframe periódico. Keyframe só no início e sob demanda depois de perda.
- As filas de vídeo rodam com QoS `userInteractive`, e frames grandes saem em poucas rajadas espaçadas para não estourar o buffer do Wi-Fi.
- Os testes de desempenho rodam em build release e falham quando um orçamento é ultrapassado.

## Arquitetura

```
Mac (SidePaneHost)                                    iPad (SidePane)
CGVirtualDisplay 2732×2048 @ 60 Hz
  → ScreenCaptureKit (420v, IOSurface)
  → VideoToolbox HEVC, constant bit rate
  → Annex B → pacotes (1200 B) → AES-GCM  ── UDP ──→ abre → remonta → VTDecompressionSession
                                                     → AVSampleBufferDisplayLayer
TCP :52360  ←── pareamento, hello, ping/pong, pedido de keyframe, input ──→
Bonjour _sidepane._tcp (TXT pk = fingerprint da chave do host)
```

| Pasta | Conteúdo |
| --- | --- |
| `Host/` | App de barra de menus do macOS: tela virtual, captura, encoder, servidor, pareamento, Keychain |
| `Client/` | App do iPadOS: descoberta, conexão, decoder, tela de stream, pareamento |
| `Packages/SidePaneKit/` | Pacote Swift 6 compartilhado: formato de fio, pacotes, cripto, sincronia de relógio, gestos |
| `docs/protocolo.md` | O contrato de sessão entre host e cliente |
| `docs/identidade/` | Camadas do ícone, símbolos da barra de menus e a spec da identidade visual |
| `site/` | Landing page, publicada na Cloudflare pelo `wrangler.jsonc` |

## Segurança

- **Pareamento.** Troca de chaves Curve25519 com commit-then-reveal: o iPad se compromete com o nonce dele antes de ver o do Mac, então um intermediário não consegue escolher um valor que faça os dois códigos de 6 dígitos baterem. Os dois lados mostram o mesmo código e você confirma nos dois.
- **Sessão.** O HKDF gera uma chave por sentido e outra para o vídeo. Toda mensagem de controle e todo datagrama de vídeo vão selados com AES-GCM, com nonce de contador de 64 bits. No controle, o contador precisa ser estritamente crescente; no vídeo, há uma replay window de 64 pacotes.
- **Sem vídeo antes da autenticação.** O host só começa a mandar vídeo depois de abrir a primeira mensagem cifrada do cliente.
- As chaves ficam no Keychain dos dois aparelhos. Aparelho não pareado recebe `bye` e é desconectado.

## Build

Requisitos: Xcode 27, [XcodeGen](https://github.com/yonaskolb/XcodeGen), macOS 15 ou mais novo no Mac e iPadOS 18 ou mais novo no iPad.

```sh
git clone https://github.com/adrianogl/sidepane.git
cd sidepane
echo 'DEVELOPMENT_TEAM = SEUTEAMID' > Config/Signing.local.xcconfig
xcodegen generate
open SidePane.xcodeproj
```

O `Config/Signing.local.xcconfig` está no gitignore. Qualquer Apple ID serve. Com conta gratuita, o app do iPad para de abrir depois de 7 dias; é só fazer o build e instalar de novo pelo Xcode.

Testes do pacote compartilhado:

```sh
cd Packages/SidePaneKit
swift test                       # testes unitários
swift test -c release            # inclui os orçamentos de desempenho
```

## Debug

Os dois apps aceitam launch arguments (Xcode › Scheme › Arguments, ou depois do caminho do binário):

| App | Argumento | Efeito |
| --- | --- | --- |
| Host | `-synthetic YES` | Transmite um padrão de teste 2732×2048 gerado no lugar da tela virtual |
| Host | `-pairingWindowOpen YES` | Abre a janela de pareamento no launch |
| Host | `-autoAcceptPairing YES` | Aceita o pareamento sem o clique de confirmação (só para teste) |
| Cliente | `-autoConnect <host[:porta]>` | Conecta num endereço no launch, sem passar pela lista de Macs |
| Cliente | `-autoAcceptPairing YES` | Aceita o código de pareamento sem o toque (só para teste) |
| Cliente | `-showTelemetryHUD YES` | Abre a tela de stream com a HUD de telemetria ligada e valores zerados, sem host (só em build debug) |

Ponta a ponta num Mac só, com o cliente no simulador:

```sh
"build/…/SidePane Host.app/Contents/MacOS/SidePane Host" -synthetic YES -pairingWindowOpen YES -autoAcceptPairing YES
xcrun simctl launch --console-pty booted dev.aglv.sidepane -autoConnect 127.0.0.1 -autoAcceptPairing YES
```

Os dois apps logam uma linha de stats a cada 2 segundos com o prefixo `SidePane:`: fps, bitrate, perda, descartes, percentis de encode e decode e a latência da captura até a exibição.

Com `-networkProbe YES`, o host troca o vídeo de cada sessão por um teste de rede de uns 60 segundos: manda pacotes a 5, 20, 50, 100 e 200 Mbps, em rajadas de 16 e de 2, e depois volta ao vídeo. O cliente conta o que chegou em cada fase e grava a perda em `Documents/probe.log`. O motivo de cada queda de conexão vai para `Documents/events.log`. Os dois arquivos ficam no container do app e saem com `xcrun devicectl device copy from --domain-type appDataContainer --domain-identifier dev.aglv.sidepane`.

## Permissões

| Permissão | App | Para quê |
| --- | --- | --- |
| Gravação de Tela | Host | Captura a tela virtual |
| Acessibilidade | Host | Transforma toque no iPad em evento de mouse. O host pede no primeiro toque; sem ela, o toque é ignorado |
| Rede Local | Host e cliente | Anúncio e descoberta pelo Bonjour |

## Problemas conhecidos

- No macOS 27.2, um `CGVirtualDisplay` nunca é removido. A tela continua lá depois de soltar o objeto, de fechar o host, de desligá-la (`SLSConfigureDisplayEnabled`) e de tentar espelhá-la ou movê-la, e a reconfiguração falha com o erro 1014. Encerrar a sessão do Mac limpa essas telas. O host reaproveita a tela que já criou para cada tamanho de iPad, então desligar e ligar a tela extra não cria outra, mas cada vez que o host abre fica uma tela a mais. Criar outra com o mesmo serial falha. O host desliga as telas virtuais que não estão em uso e guarda o tamanho do último iPad, para abrir já com a tela certa.
- Com Cursor e Teclado (Controle Universal), AirDrop ou Receptor AirPlay ligados, o Wi-Fi do iPad sai do canal do roteador para o AWDL e perde cerca de 25% dos pacotes, a qualquer taxa. O Handoff sozinho não afeta.
- Com "Desligar monitores com o iPad" ligado no menu (padrão), o host desliga os outros monitores quando o iPad conecta e torna a tela do iPad a principal. Ele religa os monitores quando o iPad desconecta, ao sair do app e ao receber SIGTERM, SIGINT ou SIGHUP. Se o host travar ou levar SIGKILL com o iPad conectado, os monitores ficam desligados: abra o SidePane Host de novo (ele religa ao abrir) ou desconecte e reconecte o cabo do monitor.
- `CGVirtualDisplay` é API privada, então o app do Mac não pode ir para a Mac App Store.
