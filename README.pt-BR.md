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

> **Status: protótipo em uso.** Tela virtual, toque, teclado e trackpad da capa, barra de menus e reconexão funcionam num iPad real. Falta validar o uso fora de casa pelo hotspot do celular.

## Latência

Latência é a prioridade do projeto. A meta é ficar **abaixo de 35 ms** da tela do Mac até a tela do iPad.

Medido num Mac mini M4 com um iPad de 13" pelo Wi-Fi de casa, com uma animação contínua na tela (testufo.com), por 1 minuto:

| Medida | Valor |
| --- | --- |
| Tela virtual | 3180×2384, HEVC a 40 Mbps |
| fps no iPad | 60,0 |
| Encode | p50 ~12 ms, p95 ~14 ms |
| Decode em hardware | p50 ~3,8 ms |
| **Captura → exibição** | **p50 13,9 ms, p95 16,0 ms** |
| Perda | 0 |

Esses números dependem de desligar o AWDL (ver [Problemas conhecidos](#problemas-conhecidos)).

Medido com a fonte sintética e o cliente no simulador do iPad na mesma máquina (loopback, sem Wi-Fi no meio):

| Etapa | p50 |
| --- | --- |
| Encode HEVC, 2732×2048, 40 Mbps constantes | ~9,4 ms |
| Cifra, pacotes, remontagem e abertura | 0,12 ms |
| Decode em hardware | ~1,7 ms |
| **Captura → exibição** | **16,6 ms** (p95 17,8 ms) |

O encoder é a etapa mais lenta.

Regras que o código segue no caminho de cada frame:

- Nenhuma cópia de pixel. Captura, encode e decode trabalham sobre buffers com IOSurface.
- Frames são decodificados em ordem, numa fila curta. Fila cheia descarta tudo e pede keyframe.
- Sem keyframe periódico. Keyframe só no início e sob demanda depois de perda.
- As filas de vídeo rodam com QoS `userInteractive`, e frames grandes saem em poucas rajadas espaçadas para não estourar o buffer do Wi-Fi.
- Os testes de desempenho rodam em build release e falham quando um orçamento é ultrapassado.

## Arquitetura

```
Mac (SidePaneHost)                                    iPad (SidePane)
CGVirtualDisplay no tamanho nativo do iPad @ 60 Hz
  → ScreenCaptureKit (420v, IOSurface)
  → VideoToolbox HEVC, constant bit rate
  → Annex B → pacotes (1200 B) → AES-GCM  ── UDP ──→ abre → remonta → VTDecompressionSession
                                                     → AVSampleBufferDisplayLayer
TCP :52360  ←── pareamento, hello, ping/pong, pedido de keyframe, input ──→
Bonjour _sidepane._tcp (TXT pk = fingerprint da chave do host, wired = IP da Ethernet, model)
```

| Pasta | Conteúdo |
| --- | --- |
| `Host/` | App de barra de menus do macOS: tela virtual, captura, encoder, servidor, pareamento, Keychain |
| `Client/` | App do iPadOS: descoberta, conexão, decoder, tela de stream, pareamento |
| `Packages/SidePaneKit/` | Pacote Swift 6 compartilhado: formato de fio, pacotes, cripto, sincronia de relógio, gestos |
| `docs/protocolo.md` | O contrato de sessão entre host e cliente |
| `docs/identidade/` | Camadas do ícone, símbolos da barra de menus e a spec da identidade visual |
| `site/` | Landing page, publicada na Cloudflare pelo `wrangler.jsonc` |

## Conexão

Na mesma rede, o iPad acha o Mac pelo Bonjour. Se o Mac estiver no cabo de rede e o IP dele estiver na mesma sub-rede do Wi-Fi do iPad, o iPad conecta direto nesse IP; se não der, usa o endereço do Bonjour.

Fora de casa, a conexão vai pelo [Tailscale](https://tailscale.com), que precisa estar instalado e ligado nos dois aparelhos. A cada sessão o Mac manda ao iPad o próprio nome no Tailscale (`<mac>.<rede>.ts.net`). Depois de uma conexão em casa, o cartão do Mac aparece como "via Tailscale" em qualquer outra rede, sem digitar endereço. Pelo Tailscale o vídeo vai a 12 Mbps. Para conectar fora de casa sem ter conectado em casa antes, use "Adicionar endereço" com o nome ou o IP `100.x` do Mac. Se o iPad já for pareado com esse Mac, ele reconhece o Mac pela chave e não pede pareamento de novo.

## Girar o iPad

Ao girar o iPad, a tela do Mac gira junto: em retrato, o iPad Air 13" recebe 2048×2732 px (1024×1366 pt em HiDPI). O giro acontece dentro da sessão, sem reconectar. A câmera e o som continuam ligados, os monitores desligados continuam desligados, e o vídeo para por um instante até chegar o frame-chave no tamanho novo. O Mac usa a mesma tela virtual nas duas orientações, só trocando o modo. Conectar com o iPad já em retrato abre a tela direto em retrato.

Para não girar, toque com três dedos e use "Fixar paisagem". A escolha fica guardada no iPad e vale para o app todo; "Girar com o iPad" desfaz. Com o iPad em retrato, a câmera vai para o Mac recortada em 16:9.

O macOS reorganiza as janelas sozinho quando a tela muda de tamanho: encolhe as que não cabem e move as que saem da tela. Ao voltar para paisagem, o layout anterior não volta. A janela "Câmera do iPad" recolhida volta para a borda direita nova.

## iPhone

O mesmo app roda no iPhone (testado no iPhone 16 Pro Max), sempre em paisagem. A tela do Mac ocupa o iPhone inteiro: o vídeo vai até as bordas, e a HUD, os botões e os avisos ficam dentro da área segura, longe da Dynamic Island e dos cantos arredondados. A ilha e os cantos cobrem um pedaço da tela do Mac (o canto do menu Apple, o relógio e uma faixa na lateral).

- **Escala.** No padrão, o Mac usa 956×440 pontos. O macOS só desenha em 2x, então o vídeo sai em 1912×880 e o iPhone amplia 1,5 vez. A opção "Mais espaço" passa a tela para 1434×660 pontos, com vídeo de 2868×1320 pixel a pixel: cabe mais coisa, com texto menor. Ela fica na seção "Tela" da lista de Macs e, durante a sessão, na HUD; a troca acontece sem reconectar.
- **HUD.** Segure dois dedos parados na tela por 0,7 s (o iPhone vibra de leve) para abrir ou fechar a HUD. O toque com três dedos também funciona. Rolagem e pinça com dois dedos não abrem a HUD, porque mexer os dedos antes de 0,7 s cancela o gesto.
- **Um aparelho por vez.** Quando o iPhone conecta, o iPad sai da sessão e volta para a lista com o aviso "O Mac passou a mostrar a tela em outro aparelho.", sem reconectar sozinho. "Tentar de novo" faz o caminho inverso.
- **Instalação.** Com conta gratuita, instale pelo Xcode nos dois aparelhos com o mesmo bundle id (`dev.aglv.sidepane`): conta um App ID só. O perfil vale 7 dias em cada aparelho, contados a partir da instalação nele, e a conta gratuita aceita até 3 apps por aparelho e 10 App IDs novos por semana. No iPhone, ligue o Modo de Desenvolvedor (Ajustes › Privacidade e Segurança) e confie no desenvolvedor em Ajustes › Geral › VPN e Gerenciamento de Dispositivos. Cada aparelho é pareado em separado no menu do Mac ("Parear iPad ou iPhone…").
- **Câmera.** "Ligar câmera do iPhone" usa a câmera frontal, como no iPad. A lente fica do lado da ilha, então o enquadramento sai fora do centro. Quando o iPhone não está servindo de tela, a Câmera de Continuidade do macOS é uma alternativa melhor: usa a câmera traseira, com Center Stage e Mesa, sem OBS. As duas não funcionam juntas, porque a Continuidade toma o iPhone.
- **Fora do iPhone.** Teclado na tela e 120 Hz. Um teclado Bluetooth pareado com o iPhone funciona.

## Câmera do iPad no Mac

A câmera frontal do iPad pode virar a webcam do Mac pelo OBS. Ligue em "Ligar câmera do iPad" no menu do Mac ou, no iPad, toque com três dedos e use o botão "Ligar câmera". O iPad comprime a câmera em HEVC 1920×1080 a 30 fps e manda cifrada para o Mac, que mostra o vídeo numa janela chamada "Câmera do iPad". A janela abre com 640×360, mantém a proporção 16:9 ao redimensionar e lembra o último tamanho e a posição. O OBS captura no tamanho da janela: aumente-a se quiser mais resolução. Arraste a janela para além da borda direita da tela e ela se recolhe, deixando só uma tira à mostra; um clique na tira traz a janela de volta. Com o OBS instalado e fechado, o host liga o servidor WebSocket do OBS (porta 4455, com a senha do próprio OBS; se não houver senha, ele cria uma) e abre o OBS quando a câmera liga. Pelo WebSocket, o host usa a coleção de cenas "SidePane", criando-a na primeira vez, com a cena "Câmera do iPad" capturando a janela, e liga a Câmera Virtual; nos apps de vídeo, escolha a câmera "OBS Virtual Camera". Se o OBS já estiver aberto na coleção "SidePane", o host só ajusta a captura e liga a Câmera Virtual. Aberto em outra coleção ou com o WebSocket desligado, o host não mexe nele. Quando a câmera desliga, o host desliga a Câmera Virtual e fecha o OBS se foi ele que o abriu; o OBS que você abriu continua aberto. O servidor WebSocket do OBS escuta em todas as interfaces de rede, protegido pela senha. A janela pode ficar atrás de outras, mas não minimizada, e fecha quando a câmera desliga ou o iPad desconecta.

Na primeira vez, o iPad pede permissão de câmera. Se ela for negada, o iPad avisa na tela e o menu do Mac mostra o erro; para liberar, vá em Ajustes › Privacidade e Segurança › Câmera no iPad. A câmera só funciona com o SidePane aberto no iPad e não volta sozinha depois de uma reconexão.

## Som do Mac no iPad

O som do Mac toca no iPad, junto com a imagem. Ele liga sozinho quando o vídeo começa e pode ser desligado no item "Som no iPad" do menu do Mac ou, no iPad, com o toque de três dedos e o botão "Desligar som". O iPad lembra a escolha e a aplica nas próximas conexões.

O host captura o som do sistema pelo ScreenCaptureKit, comprime em Opus a 128 kbps em pacotes de 10 ms e manda cifrado por UDP. O iPad guarda uns 40 ms de som antes de tocar, para absorver a variação da rede, e ajusta essa folga sozinho. Pacote perdido vira um trecho curto que some aos poucos, sem estalo.

Enquanto o som vai para o iPad, o Mac fica mudo: o host liga o mudo da saída de som padrão, ou zera o volume se ela não tiver mudo. O som volta ao que era quando o som do iPad desliga, quando o iPad desconecta ou quando o host fecha. Se o host cair sem restaurar, ele restaura ao abrir de novo. Algumas saídas não aceitam nem mudo nem volume, como monitor ligado por HDMI ou DisplayPort; nesse caso o som vai para o iPad assim mesmo, toca também no Mac, e o menu mostra um aviso.

## Microfone do iPad no Mac

O microfone do iPad (ou do iPhone) pode ser o microfone do Mac em chamadas. O SidePane não tem driver de áudio próprio: o host toca o microfone no BlackHole 2ch, um dispositivo de áudio virtual. Instale uma vez com `brew install blackhole-2ch` (se o item do microfone não habilitar no menu do Mac depois da instalação, espere alguns segundos ou reinicie o Core Audio). Depois, no Zoom, no Meet, no FaceTime ou em qualquer outro app, escolha "BlackHole 2ch" como microfone.

Ligue em "Ligar microfone do iPad" no menu do Mac ou, no iPad, toque com três dedos e use o botão "Ligar microfone". Sem o BlackHole, o item do menu fica desabilitado, o menu mostra o comando de instalação com um botão que copia o comando, e o botão do iPad mostra um aviso. O iPad manda a voz em Opus mono a 48 kbps, em pacotes de 10 ms, cifrada por UDP, e o Mac guarda uns 30 ms antes de tocar no BlackHole. A saída e a entrada padrão do Mac não mudam, e o Mac não pede permissão de microfone.

Com o microfone ligado, o iPad usa o processamento de voz (cancelamento de eco) no mesmo engine de áudio que toca o som do Mac, para a outra ponta da chamada não ouvir a própria voz voltando pelo alto-falante do iPad. O som do Mac no iPad falha por um instante quando o microfone liga ou desliga. Na primeira vez, o iPad pede permissão de microfone; se ela for negada, libere em Ajustes › Privacidade e Segurança › Microfone. O microfone só funciona com o SidePane aberto no iPad e não volta sozinho depois de uma reconexão. Se a saída padrão do Mac for o próprio BlackHole, o menu pede para escolher outra saída, para o som do Mac não ir para o microfone dos apps.

## Segurança

- **Pareamento.** Troca de chaves Curve25519 com commit-then-reveal: o iPad se compromete com o nonce dele antes de ver o do Mac, então um intermediário não consegue escolher um valor que faça os dois códigos de 6 dígitos baterem. Os dois lados mostram o mesmo código e você confirma nos dois.
- **Sessão.** O HKDF gera uma chave por sentido no controle e uma por sentido no vídeo (a tela do Mac desce com uma, a câmera do iPad sobe com a outra), além de uma por sentido para o áudio (o som do Mac e o microfone do iPad). Toda mensagem de controle e todo datagrama de vídeo e de som vão selados com AES-GCM, com nonce de contador de 64 bits. No controle, o contador precisa ser estritamente crescente; no vídeo e no som, há uma replay window de 64 pacotes.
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

Testes do app do iPad, no simulador:

```sh
xcodebuild test -scheme SidePane -destination 'platform=iOS Simulator,name=iPad Air 13-inch (M4)'
```

## Debug

Os dois apps aceitam launch arguments (Xcode › Scheme › Arguments, ou depois do caminho do binário):

| App | Argumento | Efeito |
| --- | --- | --- |
| Host | `-synthetic YES` | Transmite um padrão de teste 2732×2048 gerado no lugar da tela virtual |
| Host | `-pairingWindowOpen YES` | Abre a janela de pareamento no launch |
| Host | `-autoAcceptPairing YES` | Aceita o pareamento sem o clique de confirmação (só para teste) |
| Host | `-displayChangeDelay <s>` | Atrasa a resposta ao giro do iPad em `s` segundos, para testar o prazo de 5 s (só em build de debug) |
| Cliente | `-autoConnect <host[:porta]>` | Conecta num endereço no launch, sem passar pela lista de Macs |
| Cliente | `-autoAcceptPairing YES` | Aceita o código de pareamento sem o toque (só para teste) |
| Cliente | `-showTelemetryHUD YES` | Abre a tela de stream com a HUD de telemetria ligada e valores zerados, sem host (só em build debug) |
| Cliente | `-mockHostList <pasta>` | Mostra quatro Macs de exemplo na lista, com as imagens PNG da pasta, sem rede (só em build debug) |
| Cliente | `-mockHostCount <n>` | Com `-mockHostList`, mostra só os primeiros `n` Macs; `0` mostra a lista vazia |

Ponta a ponta num Mac só, com o cliente no simulador:

```sh
"build/…/SidePane Host.app/Contents/MacOS/SidePane Host" -synthetic YES -pairingWindowOpen YES -autoAcceptPairing YES
xcrun simctl launch --console-pty booted dev.aglv.sidepane -autoConnect 127.0.0.1 -autoAcceptPairing YES
```

A cada 2 segundos, o host loga uma linha de stats com o prefixo `SidePane:` (fps, bitrate, reenvios, percentis de encode) e o cliente grava a dele em `Documents/events.log` (fps, bitrate, perda, descartes, decode e a latência da captura até a exibição).

Com `-networkProbe YES`, o host troca o vídeo de cada sessão por um teste de rede de uns 60 segundos: manda pacotes a 5, 20, 50, 100 e 200 Mbps, em rajadas de 16 e de 2, e depois volta ao vídeo. O cliente conta o que chegou em cada fase e grava a perda em `Documents/probe.log`. O motivo de cada queda de conexão vai para `Documents/events.log`. Os dois arquivos ficam no container do app e saem com `xcrun devicectl device copy from --domain-type appDataContainer --domain-identifier dev.aglv.sidepane`.

## Permissões

| Permissão | App | Para quê |
| --- | --- | --- |
| Gravação de Tela | Host | Captura a tela virtual e o som do Mac |
| Acessibilidade | Host | Transforma toque no iPad em evento de mouse. O host pede no primeiro toque; sem ela, o toque é ignorado |
| Rede Local | Host e cliente | Anúncio e descoberta pelo Bonjour |
| Câmera | Cliente | Manda a câmera frontal do iPad para o Mac. O iPad pede quando a câmera liga pela primeira vez |
| Microfone | Cliente | Manda a voz do iPad para o Mac. O iPad pede quando o microfone liga pela primeira vez |

## Problemas conhecidos

- No macOS 27.2, um `CGVirtualDisplay` nunca é removido. A tela continua lá depois de soltar o objeto, de fechar o host, de desligá-la (`SLSConfigureDisplayEnabled`) e de tentar espelhá-la ou movê-la, e a reconfiguração falha com o erro 1014. Encerrar a sessão do Mac limpa essas telas. O host reaproveita a tela que já criou para cada tamanho de iPad, então desligar e ligar a tela extra não cria outra, mas cada vez que o host abre fica uma tela a mais. Criar outra com o mesmo serial falha. O host desliga as telas virtuais que não estão em uso e guarda o tamanho do último iPad, para abrir já com a tela certa.
- Com Cursor e Teclado (Controle Universal), AirDrop ou Receptor AirPlay ligados, o Wi-Fi do iPad sai do canal do roteador para o AWDL e perde cerca de 25% dos pacotes, a qualquer taxa. Desligue o Cursor e Teclado no iPad (Ajustes › Geral › AirPlay e Continuidade) e no Mac, o AirDrop nos dois e o Receptor AirPlay no Mac. O Handoff sozinho não afeta.
- Com "Desligar monitores durante a sessão" ligado no menu (padrão), o host desliga os outros monitores quando o iPad conecta e torna a tela do iPad a principal. Ele religa os monitores quando o iPad desconecta, ao sair do app e ao receber SIGTERM, SIGINT ou SIGHUP. Se o host travar ou levar SIGKILL com o iPad conectado, os monitores ficam desligados: abra o SidePane Host de novo (ele religa ao abrir) ou desconecte e reconecte o cabo do monitor.
- Ao girar o iPad, o macOS reorganiza as janelas da tela do iPad (encolhe e move as que não cabem) e não restaura o layout ao voltar. O SidePane não salva posição de janela.
- `CGVirtualDisplay` é API privada, então o app do Mac não pode ir para a Mac App Store.
