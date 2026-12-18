# Protocolo de sessão do SidePane

Contrato entre o host (Mac) e o cliente (iPad). Os tipos citados estão no `SidePaneKit`.

## Relógio

Os dois lados medem tempo com `DispatchTime.now().uptimeNanoseconds` (base `mach_absolute_time`, em ns). O `captureTimestamp` do vídeo, o `hostTime` do `pong` e o `clientTime` do `ping` usam essa base. A `presentationTimeStamp` do ScreenCaptureKit está na mesma base (host time clock), então vale `UInt64(pts.seconds * 1e9)`.

## Descoberta

- O host anuncia o serviço Bonjour `_sidepane._tcp` (`SidePaneConstants.bonjourServiceType`) com o nome do computador.
- Registro TXT: `pk` = os 8 primeiros bytes do SHA-256 da chave pública de longo prazo do host, em hex minúsculo. Com isso o cliente casa o anúncio com um Mac já pareado.
- Registro TXT: `model` = o nome do modelo do Mac, como "Mac mini" (`machine_name` do `system_profiler SPHardwareDataType`). O cliente usa para escolher o símbolo do Mac antes do primeiro pareamento.
- Registro TXT: `wired` = o IPv4 da interface Ethernet do host, quando existe uma ativa (sem endereço 169.254). O host atualiza o anúncio quando o cabo entra ou sai e confere o IPv4 a cada 5 s, porque o DHCP pode trocar o endereço sem derrubar o link. Para um Mac já pareado, o cliente abre a sessão nesse IPv4, na porta `52360`, para o vídeo sair pela Ethernet do Mac e não pelo Wi-Fi dele. Se a conexão falhar com `unreachable`, tenta de novo pelo serviço Bonjour. O pareamento usa sempre o serviço Bonjour.
- O cliente também aceita endereço manual (IP ou nome do Tailscale), na porta TCP padrão `52360`. O host escuta sempre nessa porta, além de anunciá-la.

## Canal de controle (TCP)

Conexão aberta pelo cliente. Cada mensagem é um `ControlMessage` codificado e emoldurado por `ControlFraming` (u32 de tamanho). Até o `helloAck`, as mensagens vão em texto aberto. Depois dele, todo frame de controle vai cifrado: o payload emoldurado passa a ser `SessionCipher.seal(message.encoded())`.

### Pareamento (só com a janela de pareamento aberta no host)

1. Cliente → `pairRequest(deviceID, deviceName, publicKey, commitment)`. O `deviceName` é o modelo genérico do aparelho (`UIDevice.current.model`: "iPad" ou "iPhone"), igual no `hello`. O host usa esse nome nos textos do menu e no log. O `commitment` é `PairingCommitment.make(clientPublic:clientPairNonce:)`.
2. Host → `pairResponse(hostName, publicKey, hostPairNonce)`. Só envia depois de receber o `pairRequest`. Se a janela estiver fechada, manda `bye(closing)` e fecha a conexão.
3. Cliente → `pairReveal(clientPairNonce)`.
4. O host chama `PairingCommitment.verify`. Se falhar, manda `bye(closing)` e fecha. Os dois calculam `PairingSecret.derive` e `PairingCode.make` e mostram o código.
5. Cada lado manda `pairConfirm(accepted)` quando a pessoa toca em Parear ou Cancelar. O pareamento só é gravado quando os dois lados aceitaram: quem aceitou espera o `pairConfirm` do outro. Depois disso a conexão fecha, e o cliente reconecta com `hello`.

Gravação no Keychain:
- **Host:** a própria chave privada Curve25519 e, para cada `deviceID`, o nome do aparelho e a `pairingKey` de 32 bytes.
- **Cliente:** a própria chave privada, o próprio `deviceID` (UUID gerado uma vez) e, para cada host, o nome, a chave pública, o `pk` e a `pairingKey`. O último endereço na rede local e o último endereço do Tailscale ficam separados em `UserDefaults`, para que uma sessão em casa não apague o caminho de fora. Um endereço digitado que não é de nenhum Mac salvo é tentado primeiro como sessão: o `pk` do `helloAck` diz qual Mac salvo atendeu. O cliente só pede pareamento quando o Mac não conhece o iPad ou o iPad não conhece o Mac.

### Sessão

1. O cliente abre um `NWListener` UDP numa porta qualquer e manda `hello(protocolVersion, deviceID, deviceName, clientNonce, videoPort, display, isAutomatic, role, video)`, com `clientNonce = SessionKeys.makeNonce()`. O `deviceName` é o modelo genérico ("iPad" ou "iPhone"). O `display` é um `ClientDisplay(pixelWidth, pixelHeight, scale)`: o tamanho nativo da tela do aparelho em pixels (`UIScreen.nativeBounds`) na orientação atual da interface (largura menor que altura em retrato), e a escala nativa arredondada. No iPhone com "Mais espaço" ligado, a escala vai como 2 em vez de 3. No fio vão depois do `videoPort`, como u16, u16 e u8. Depois vem o `isAutomatic`, como bool (u8 `0` ou `1`), e o `role` (`SessionRole`, u8): `0` é `screen`, a sessão com vídeo, e `1` é `trackpad`, o iPhone servindo de trackpad (ver [Trackpad virtual](#trackpad-virtual)). Outro valor é erro de decodificação (`ControlMessageError.unknownSessionRole`). Por último vem o `video` (`VideoSize`, u16 largura e u16 altura): o tamanho em pixels em que o aparelho quer receber o vídeo, ou `0 × 0` para receber no tamanho da tela (ver [Vídeo menor que a tela](#vídeo-menor-que-a-tela)).
   - `isAutomatic = 1` quando o app conectou sozinho: a contagem de 3 s da lista de Macs, a reconexão ao voltar para o app na tela do Mac e as novas tentativas depois de queda (`scheduleReconnect`), inclusive quando o cliente passa para o próximo endereço (cabo, Bonjour, Tailscale) dentro dessas tentativas.
   - `isAutomatic = 0` quando a pessoa tocou em algo: no Mac da lista, em Conectar no endereço digitado, em Tentar de novo ou em Usar aqui, e no `hello` que segue o pareamento.
2. O host rejeita na decodificação (`ControlMessageError.invalidDisplay`) um `display` com largura ou altura fora de 640...8192, número ímpar, escala fora de 1...3 ou tamanho que não divide pela escala. Nesse caso fecha com `bye(closing)`, como em qualquer mensagem inválida. Se a versão do protocolo for diferente, o host manda `bye(unsupportedVersion)` e fecha. Se não conhece o `deviceID`, manda `bye(unknownDevice)`. Se o `hello` tem `isAutomatic = 1` e há sessão ativa de outro aparelho (outro `deviceID`), manda `bye(busy)` com o nome desse aparelho e fecha, sem mexer na sessão ativa nem na tela. Se a sessão ativa pediu o iPhone como trackpad, o motivo é `useAsTrackpad` em vez de `busy`, e nesse caso o `hello` do iPhone (`deviceName` "iPhone") é recusado mesmo com `isAutomatic = 0`: tocar no Mac na lista do iPhone também entra como trackpad em vez de tomar a tela. Se o macOS não conseguiu criar a tela extra, manda `bye(displayUnavailable)`. A tela estacionada no fim de uma sessão não conta como desligada (ver [Tela extra ao fim da sessão](#tela-extra-ao-fim-da-sessão)). Nos outros casos responde `helloAck(hostNonce, hostFingerprint, displayWidth, displayHeight, video)`, com o `pk` do host, o tamanho em pixels da tela aplicada (`streamWidth`/`streamHeight`, ver [Tamanho da tela](#tamanho-da-tela)) e o tamanho do vídeo que vai de fato para o aparelho (u16, u16). Para o iPhone @3: `helloAck(..., 1912, 880, 1912 × 880)`. O cliente descobre a tela aplicada só pelo `displayWidth`/`displayHeight`; o `video` diz em que tamanho os frames chegam. O cliente usa o `pk` para escolher a `pairingKey` do Mac salvo certo, mesmo quando abriu a conexão esperando outro. Se o `pk` não for de nenhum Mac salvo, encerra como `notRecognized`.
3. Os dois derivam `SessionKeys.derive(pairingKey, hostNonce, clientNonce)`:
   - `clientToHost`: controle do cliente para o host. O host abre com `SessionOpener(requiresIncreasingCounter: true)`.
   - `hostToClient`: controle do host para o cliente. O cliente abre em modo estrito.
   - `videoHostToClient`: vídeo UDP do Mac para o iPad, com `VideoDatagramSealer` e `VideoDatagramOpener`.
   - `videoClientToHost`: vídeo UDP da câmera do iPad para o Mac (ver [Câmera do iPad](#câmera-do-ipad)), com os mesmos tipos.
   - `audioHostToClient`: som UDP do Mac para o iPad (ver [Som do Mac](#som-do-mac)), com `AudioDatagramSealer` e `AudioDatagramOpener`.
   - `audioClientToHost`: microfone UDP do iPad para o Mac (ver [Microfone do iPad](#microfone-do-ipad)), com os mesmos tipos. Rótulo do HKDF `audio-c2h`.
4. O cliente manda logo um `ping` cifrado. **O host só começa a mandar vídeo depois de abrir com sucesso a primeira mensagem cifrada do cliente.** Sem isso, qualquer um que conheça um `deviceID` faria o host mandar vídeo para um IP arbitrário.
5. Logo depois de autenticar, o host manda `hostDetails(modelName, tailscaleName, artwork)` cifrado: o nome do modelo, o nome do Mac no Tailscale (`DNSName` de `tailscale status --json`, vazio sem Tailscale) e a imagem do Mac (`NSImage.computerName`) em PNG de 256, 192 ou 128 px, o primeiro que couber em 60 000 bytes. O cliente guarda os dois por `pk` (imagem em `Application Support/HostArtwork/<pk>.png`) e mostra na lista de Macs. O `tailscaleName` vira o endereço do Tailscale desse Mac, e o iPad passa a alcançá-lo fora de casa sem digitar nada.
6. Vídeo: o host manda datagramas para o IP remoto da conexão TCP, na porta `videoPort`. O primeiro frame é sempre frame-chave.
7. Durante a sessão:
   - `ping(clientTime)` a cada 1 s, e o host responde `pong(clientTime, hostTime)` (ClockSync).
   - `keyframeRequest` quando o `VideoDatagramOpener` reporta `.lost` ou quando o decoder falha. O host atende no máximo um a cada 250 ms. O cliente não pede outro enquanto espera o frame-chave pedido, exceto se ele não chegar em 500 ms (`KeyframeRequestGate`).
   - `lossReport(received, lost)` a cada 1 s, com quantos frames o `VideoDatagramOpener` entregou e quantos reportou como `.lost` desde o último relatório (dois u32). A contagem começa no primeiro frame-chave da sessão, e período sem nenhum frame não gera relatório. O host calcula a perda como `lost / (received + lost)`: acima de 2% o link conta como pressionado, e deixa de contar depois de 5 relatórios seguidos com perda de no máximo 0,5%. O host também olha os próprios reenvios a cada 2 s, ignorando as duas primeiras janelas da sessão, que trazem o primeiro frame-chave. Com 2 janelas seguidas de pelo menos 1000 datagramas e mais de 10% de reenvio, o link conta como pressionado, até 3 janelas seguidas com no máximo 3% de reenvio. Janela com menos de 1000 datagramas conta como calma. Basta um dos dois sinais. Com o link pressionado, a qualidade desce um degrau (`QualityLadder`): 100% → 60% → 35% da taxa do perfil, com 30 fps só no último degrau. Desce o primeiro degrau na hora. Os seguintes exigem pelo menos 4 s no degrau atual e uma amostra ruim na hora (perda acima de 2% ou reenvio acima de 10%), não só o sinal ainda ligado. Sobe um degrau por vez depois de 10 s sem pressão. Se a pressão volta logo depois de subir ao topo, essa espera dobra, até 2 min, e volta a 10 s depois de um período calmo.
   - `input(InputEvent)` para cada evento de toque ou do trackpad (ver [Input](#input)).
   - `nack(frameID, fragments)` quando faltam pedaços de um frame (ver [Retransmissão](#retransmissão)).
   - `key(usage, isDown)` para cada tecla apertada ou solta no teclado físico (ver [Teclado](#teclado)).
   - `text(String)` para o texto digitado no teclado na tela (ver [Teclado na tela](#teclado-na-tela)).
   - `secretText` e `secretTextResult` para digitar a senha do Mac guardada no iPad (ver [Senha do Mac](#senha-do-mac)).
   - `cameraOn`, `cameraOff`, `cameraStatus` e `cameraKeyframeRequest` para a câmera do iPad (ver [Câmera do iPad](#câmera-do-ipad)).
   - `audioRequest`, `audioStatus` e `audioUnavailable` para o som do Mac (ver [Som do Mac](#som-do-mac)).
   - `micOn`, `micOff` e `micStatus` para o microfone do iPad (ver [Microfone do iPad](#microfone-do-ipad)).
   - `mediaUsage` e `useMicAsMacDefault` para mostrar quais apps do Mac tocam som e usam o microfone do iPad (ver [Uso de som e microfone no Mac](#uso-de-som-e-microfone-no-mac)).
   - `clipboardOffer`, `clipboardChunk` e `clipboardSync` para a área de transferência (ver [Área de transferência](#área-de-transferência)).
   - `displayChange` e `displayChanged` para girar a tela (ver [Giro da tela](#giro-da-tela)).
   - `hostStats`, `hostSettings`, `changeHostSetting`, `openMacSettings`, `appUsageRequest`, `appUsage`, `appIcon`, `quitApp` e `forgetOtherDevices` para a telemetria e os ajustes do Mac (ver [Telemetria e ajustes do Mac](#telemetria-e-ajustes-do-mac)).
   - `bye(closing)` para encerrar, ou `bye(ended)` quando a pessoa toca em Desconectar (ver [Tela extra ao fim da sessão](#tela-extra-ao-fim-da-sessão)).
8. Uma falha ao abrir mensagem de controle cifrada encerra a sessão. Um datagrama de vídeo que falha é só descartado.
9. O cliente só aceita datagramas de vídeo vindos do mesmo IP da conexão TCP, e de um fluxo por vez. Um fluxo novo do mesmo IP substitui o anterior.

### Tamanho da tela

Se o `display` do `hello` for diferente da tela atual (tamanho ou escala), o host recria a tela virtual, o capturador e o encoder nesse tamanho antes de mandar o `helloAck`. A tela virtual usa modo HiDPI com pontos = pixels / escala, e cada tela nova ganha um número de série novo, porque no macOS 27 a tela liberada pode continuar registrada e criar outra com o mesmo número falha. Com `-synthetic YES`, a fonte sintética é recriada no tamanho do vídeo. Se a sessão de outro aparelho (outro `deviceID`) estiver ativa, ela é fechada com `bye(replaced)`; se for o mesmo aparelho reconectando, com `bye(closing)`. Se a recriação falhar, o `hello` recebe `bye(displayUnavailable)`.

A tela virtual tem `pixels / escala` pontos e é HiDPI quando a escala é maior que 1. O macOS só desenha em 1x ou 2x, então o vídeo tem `pontos × 2` pixels quando a escala é 2 ou 3, e `pixels` quando é 1 (`ClientDisplay.streamWidth`/`streamHeight`). O `displayWidth`/`displayHeight` do `helloAck` e do `displayChanged` usam esse tamanho, e o capturador e o encoder também, a não ser que o aparelho peça um vídeo menor. No iPhone 16 Pro Max (2868×1320): @3 é 956×440 pt com vídeo de 1912×880, ampliado 1,5x no aparelho; @2 ("Mais espaço") é 1434×660 pt com vídeo de 2868×1320, pixel a pixel. No iPad (2732×2048 @2) o vídeo é 2732×2048.

Cada painel (largura × altura em paisagem) tem uma tela virtual só, com os modos das duas orientações vezes as escalas válidas para ele: 2 sempre, e 3 quando largura e altura dividem por 3. Trocar a escala ou a orientação no mesmo painel troca o modo da tela que já existe.

Se só a orientação muda (mesmo painel, largura e altura trocadas), o host não cria outra tela: troca o modo da tela virtual que já existe e recria só o capturador e o encoder. Antes de decidir, ele lê o modo atual da tela no sistema (`CGDisplayCopyDisplayMode`), porque `CGRestorePermanentDisplayConfiguration` pode ter voltado a tela para paisagem quando a sessão anterior caiu.

Durante a sessão, o aparelho pede outro tamanho com `displayChange`, seja para girar, seja para trocar a escala ("Mais espaço" no iPhone). Na mesma tela virtual, o host troca o modo (não cria outra) e responde com `displayChanged`. Exemplos da troca de escala no iPhone (`sequence` 1 e 2):

- para 2x: `1A 00 01 0B 34 05 28 02 00 00 00 00` → `1B 00 01 0B 34 05 28 0B 34 05 28`;
- de volta a 3x: `1A 00 02 0B 34 05 28 03 00 00 00 00` → `1B 00 02 07 78 03 70 07 78 03 70`.

O iPhone não está na tabela de painéis, então pede `video` `0 × 0` e o host responde com o vídeo no tamanho da tela.

O cliente desenha o vídeo em tela cheia com `resizeAspect`, sem proporção fixa.

### Vídeo menor que a tela

No iPad Air 13" (M4, `iPad16,10` e `iPad16,11`) com o "Mais espaço" do iPadOS ligado, o `UIScreen` informa 3180×2384, mas o painel tem 2732×2048 e o iPadOS reduz a imagem. Para não codificar pixels que o painel não mostra, o cliente pede o vídeo no tamanho do painel e o host captura já reduzido. A tela virtual continua igual: mesmos pontos (1590×1192) e mesmo modo HiDPI.

- O cliente tem uma tabela de modelo (`hw.machine`, via `uname`) para pixels do painel em paisagem (`PanelConstants`). Hoje só `iPad16,10` e `iPad16,11` → 2732×2048. Em retrato, largura e altura trocam.
- O cliente manda o tamanho do painel no `video` do `hello` e do `displayChange` só quando ele é menor que `streamWidth`/`streamHeight` da tela pedida. Modelo fora da tabela, ou painel do mesmo tamanho ou maior que a tela, manda `0 × 0`.
- O host aceita o `video` quando ele não é `0 × 0`, largura e altura estão em 320...8192 e são pares, não passa de `streamWidth`/`streamHeight` da tela e a proporção difere menos de 1% da proporção da tela (`ClientDisplay.videoSize(requested:)`). Fora disso, usa o tamanho da tela. O decoder não recusa a mensagem por causa do `video`; a validação é do host.
- O capturador (`SCStreamConfiguration.width`/`height`) e o encoder usam o tamanho de vídeo; o ScreenCaptureKit reduz a imagem. O `helloAck` e o `displayChanged` mandam a tela em `displayWidth`/`displayHeight` e o tamanho de vídeo em `video`.
- Um `hello` ou `displayChange` com a mesma tela e outro `video` conta como mudança: o host recria o capturador e o encoder sem trocar o modo da tela.
- O toque, o trackpad e a caneta vão normalizados (0...1) sobre a área da tela no aparelho, calculada pela proporção de `displayWidth`/`displayHeight`, e o Mac mapeia sobre `CGDisplayBounds` da tela virtual. O tamanho do vídeo não entra nessa conta, então o clique cai no mesmo ponto de antes. A diferença de proporção entre 2732×2048 e 3180×2384 é de 0,007%, menos de 0,1 pt de faixa no `resizeAspect`.

### Giro da tela

Ao girar o iPad, a tela virtual do Mac gira junto sem fechar a sessão. A câmera, o som e o arranjo de monitores continuam. A tela virtual é criada com `maxPixelsWide = maxPixelsHigh` igual ao lado maior do painel, e o host troca entre o modo de paisagem e o de retrato com `CGVirtualDisplay.apply(settings)` passando só o modo de destino. O `displayID` não muda.

| Mensagem | Tipo | Sentido | Campos |
|---|---|---|---|
| `displayChange(sequence, display, video)` | 26 | iPad → Mac | `sequence` (u16), `ClientDisplay` pedido (u16 largura, u16 altura, u8 escala), `video` pedido (u16, u16; `0 × 0` = tamanho da tela) |
| `displayChanged(sequence, displayWidth, displayHeight, video)` | 27 | Mac → iPad | `sequence` (u16), tamanho em pixels da tela aplicada (u16, u16), tamanho do vídeo que vai para o iPad (u16, u16) |

Layout no fio (big-endian):

| Mensagem | Bytes |
|---|---|
| `displayChange` | `26` · `sequence` u16 · `pixelWidth` u16 · `pixelHeight` u16 · `scale` u8 · `videoWidth` u16 · `videoHeight` u16 = 12 bytes |
| `displayChanged` | `27` · `sequence` u16 · `displayWidth` u16 · `displayHeight` u16 · `videoWidth` u16 · `videoHeight` u16 = 11 bytes |

Exemplos (retrato do iPad Air 13", `sequence` 0x0102, sem pedido de vídeo): `displayChange` = `1A 01 02 08 00 0A AC 02 00 00 00 00`, `displayChanged` = `1B 01 02 08 00 0A AC 08 00 0A AC`. Com o "Mais espaço" do iPadOS no `iPad16,10` em retrato (`sequence` 3): `displayChange` = `1A 00 03 09 50 0C 6C 02 08 00 0A AC` → `displayChanged` = `1B 00 03 09 50 0C 6C 08 00 0A AC`.

Regras:

1. As duas mensagens só valem cifradas, na sessão autenticada e ativa. Antes disso, chegam em texto aberto e caem na regra de mensagem inesperada (`bye(closing)`).
2. O `display` do `displayChange` passa pela mesma validação do `hello`. Se for inválido, a decodificação falha (`invalidDisplay`) e o host encerra a sessão.
3. A `sequence` começa em 1 a cada sessão e soma 1 a cada pedido, com estouro. O host devolve o mesmo valor no `displayChanged`.
4. O cliente só manda outro `displayChange` depois do `displayChanged` do anterior (`DisplayChangeTracker`). Um giro feito antes do `helloAck` vira vontade: o `hello` já leva esse tamanho e, se o `helloAck` vier com outro, o pedido sai logo depois. No host, um pedido que chega com outro em andamento substitui o pendente, e só o último recebe resposta, depois que o atual termina.
5. Se o `display` pedido já é a tela atual e o `video` validado é o tamanho do vídeo atual, a resposta vem na hora, sem mexer no vídeo.
6. O `displayChanged` leva sempre o tamanho da tela aplicada em `displayWidth`/`displayHeight` e o tamanho do vídeo que de fato vai para o aparelho em `video`. O cliente compara `displayWidth`/`displayHeight` com `streamWidth`/`streamHeight` do pedido: se for diferente, o host não conseguiu trocar e continua no tamanho anterior. No giro, o aparelho mostra "Não deu para girar a tela do Mac." e só pede de novo no próximo giro. Na troca de escala, mostra "Não deu para mudar o tamanho da tela do Mac." e a escolha de "Mais espaço" volta ao valor anterior.
7. O fluxo UDP, o `frameID` e o contador da cifra do vídeo continuam. O host para o pipeline antigo, troca o modo da tela, cria o capturador e o encoder novos, aplica o perfil e a redução atuais da sessão, manda o `displayChanged` e, por fim, liga o pipeline novo com frame-chave. Alguns P-frames antigos ainda podem chegar antes do frame-chave; o decoder troca de sessão quando os parameter sets mudam. O pedido de frame-chave vindo do `VideoSender` vai sempre para o pipeline atual.
8. Depois da troca, o host solta o botão do mouse, reinicia a captura do som (sem contar como falha), chama de novo o "Desligar monitores durante a sessão" se estiver ligado.
9. Se a troca falhar, o host liga de novo o pipeline antigo e responde com o tamanho antigo. Se nem isso der, fecha a sessão com `bye(displayUnavailable)`.
10. Se o `displayChanged` não chegar em 5 s, o cliente derruba a sessão e reconecta, e o `hello` novo já leva a orientação atual.
11. Do pedido até a resposta, o iPad solta o arrasto em andamento e ignora toque, trackpad e caneta. O teclado continua. Se passar de 1 s, o iPad mostra "Girando a tela do Mac…".
12. Com "Fixar paisagem" ligado no iPad (`UserDefaults`, `locksLandscape`), o app só aceita paisagem e não manda `displayChange`.
13. Com o iPad em retrato, a câmera é recortada para 16:9 no iPad (1080×608) antes de ir para o Mac.

### Motivo do `bye`

O `bye` leva um byte com o motivo (`ByeReason`). O cliente usa o motivo para decidir o que mostrar e se tenta de novo.

| Valor | Motivo | O que o cliente faz |
|---|---|---|
| 0 | `closing` | Fim normal ou erro de protocolo. Durante a sessão, reconecta |
| 1 | `unknownDevice` | Pede para parear de novo |
| 2 | `unsupportedVersion` | Pede para atualizar o SidePane |
| 3 | `displayUnavailable` | Avisa que o Mac não conseguiu criar a tela extra e tenta de novo a cada 1 s |
| 4 | `replaced` | Outro aparelho assumiu a tela. Volta para a lista e avisa, sem reconectar |
| 5 | `busy` | A conexão automática foi recusada porque outro aparelho está com a tela. Volta para a lista e avisa, sem reconectar |
| 6 | `useAsTrackpad` | Como `busy`, mas o aparelho com a tela pediu o iPhone como trackpad. O iPhone conecta de novo com `role = trackpad`, sem alerta. Outro iPad trata como `busy` |
| 7 | `trackpadEnded` | O iPad escolheu outra opção de trackpad. O iPhone sai do modo trackpad e volta para a lista, sem alerta e sem reconectar |
| 8 | `ended` | Só vai do cliente para o host: a pessoa tocou em Desconectar. O host desliga a tela extra na hora |

Bytes do `bye(replaced)`: `0B 04`. O host manda `replaced` quando fecha a sessão ativa porque um aparelho com outro `deviceID` abriu sessão, seja na autenticação, seja na recriação da tela pedida pelo `hello` desse outro aparelho. Isso só acontece com `hello` de `isAutomatic = 0`.

Só o `bye(busy)` e o `bye(useAsTrackpad)` levam mais um campo: depois do motivo vem o `deviceName` da sessão ativa, como string (u16 de tamanho + UTF-8). Bytes do `bye(busy)` com "iPad": `0B 05 00 04 69 50 61 64`; do `bye(useAsTrackpad)`: `0B 06 00 04 69 50 61 64`. O host confere de novo na autenticação, porque outro aparelho pode ter aberto sessão enquanto este esperava a tela ser recriada. O mesmo aparelho reconectando sozinho continua substituindo a própria sessão antiga.

No cliente, `replaced` e `busy` param toda reconexão automática: sem `scheduleReconnect`, sem passar para outro endereço e sem a contagem de 3 s da lista, nem ao voltar para o app. A contagem só volta a valer quando a pessoa conecta tocando em algo ou quando o app abre de novo. O `busy` mostra "O Mac está mostrando a tela no iPhone." (ou "em outro aparelho." quando o nome vem vazio), com os botões OK e Usar aqui. No iPhone aparece também Usar como trackpad, que conecta com `role = trackpad`. Usar aqui conecta de novo ao mesmo Mac com `isAutomatic = 0`, e o host substitui a outra sessão com `bye(replaced)`.

Um motivo desconhecido é erro de decodificação (`ControlMessageError.unknownByeReason`).

### Tela extra ao fim da sessão

Quando a sessão de tela termina, o host estaciona a tela virtual: desliga a tela no macOS (`SLSConfigureDisplayEnabled`), solta o pipeline e o input, e guarda o `CGVirtualDisplay` para reaproveitar.

- Com `bye(ended)` (Desconectar no iPad), estaciona na hora.
- Com qualquer outro fim (`bye(closing)` ao ir para o fundo ou trocar de Mac, queda, prazo estourado), estaciona 30 s depois, se nenhuma sessão de tela conectar antes. Um `hello` de tela nesse meio tempo cancela a espera.
- O fim de uma sessão de trackpad não estaciona nada.
- Com `-synthetic YES`, não há tela para estacionar.

Com a tela estacionada, o host continua aceitando conexões. O `hello` seguinte sempre passa pelo caminho de [Tamanho da tela](#tamanho-da-tela): o host religa a mesma tela, aplica o tamanho pedido e monta o pipeline antes do `helloAck`, mesmo quando o tamanho não mudou. Uma sessão que já recebeu o `helloAck` quando a tela é estacionada leva `bye(closing)` e reconecta. O host abre com a tela estacionada e não tem opção para desligá-la: a primeira conexão cria a tela por esse mesmo caminho. No menu do Mac, a tela estacionada aparece com o status "Aguardando o iPad ou o iPhone". O host só recusa conexões com `bye(displayUnavailable)` quando o macOS não conseguiu criar a tela.

### Prazos no host

- Conexão que não chega a `streaming` em 5 s é fechada sem `bye`. A exceção é a fase em que as pessoas conferem o código de pareamento: nela o prazo é a janela de pareamento (120 s).
- Em `streaming`, se o host passar 3 s sem abrir nenhuma mensagem cifrada do cliente, ele fecha a sessão e para o vídeo. O `ping` de 1 s mantém a sessão viva. Pelo Tailscale o prazo é 8 s.
- Link fraco: na rede local, com 1,5 s sem nenhuma mensagem do cliente, o host baixa a taxa para 12 Mbps (a do Tailscale) e estende o prazo para 8 s. Depois de 20 s seguidos com mensagens em dia, volta à taxa e ao prazo da rede local. É o caso do Wi-Fi que entrega o vídeo mas engasga no envio do iPad.
- O cliente desiste de uma sessão sem `pong` depois de 3 s (8 s pelo Tailscale). Se o vídeo continua chegando (datagrama no último 1 s), ele espera até 8 s também na rede local, porque o link está vivo e só o envio engasgou.
- Volta para a rede local: uma sessão pelo Tailscale testa por TCP, a cada 10 s, o endereço local do Mac: o primeiro endereço fora do Tailscale na rota ou, se a rota não tiver nenhum, o que o Bonjour achar durante a sessão para o mesmo `pk`. Com 2 respostas seguidas, o cliente sai da sessão (`leave`) e abre outra pelo endereço local, com `isAutomatic = 1` e o resto da rota como fallback. Se essa sessão cair de novo no Tailscale em menos de 60 s, conta uma falha: o intervalo dobra a cada falha, e com 3 falhas o cliente para de testar até sair da tela do Mac.
- O host aceita no máximo 4 conexões ainda sem sessão (fora a que está pareando). Quando chega uma quinta, ele fecha a mais antiga.
- Se o envio UDP falhar, o host fecha a sessão com `bye(closing)`, e o cliente reconecta.

## Input

O `input` só vale depois que a sessão está autenticada (primeira mensagem cifrada aberta) e só para a sessão ativa. O host ignora evento com campo não finito.

| `kind` | Valor | Gesto no iPad | O que o host injeta |
|---|---|---|---|
| `touchDown` | 1 | Início de toque ou de arrasto | `leftMouseDown` |
| `touchMove` | 2 | Arrasto | `leftMouseDragged` (ou `mouseMoved` sem botão apertado) |
| `touchUp` | 3 | Fim do toque ou do arrasto | `leftMouseUp` |
| `scroll` | 4 | Dois dedos, e a inércia depois de soltar | scroll em pixels, `wheel1 = deltaY`, `wheel2 = deltaX` |
| `secondaryClick` | 5 | Toque longo (500 ms) | `rightMouseDown` + `rightMouseUp` |
| `magnify` | 6 | Pinça com dois dedos (tela ou trackpad) | Gesto de ampliação: `began` no primeiro evento do gesto, `changed` nos seguintes |
| `rotate` | 7 | Rotação com dois dedos (tela ou trackpad) | Gesto de rotação, com as mesmas fases do `magnify` |
| `gestureEnd` | 8 | Fim da pinça ou da rotação (dedos saem, toque cancelado, terceiro dedo chega) | `ended` da ampliação e da rotação abertas |
| `spaceSwipe` | 9 | Três dedos com deslocamento | Atalho do Mission Control com control (ver abaixo) |
| `pencilDown` | 10 | A ponta do Pencil encosta | Proximidade de entrada se a caneta estava fora, depois `leftMouseDown` com tablet point (ver [Caneta](#caneta)) |
| `pencilMove` | 11 | Amostra com a ponta encostada, ou caneta pairando (flag `hovering`) | `leftMouseDragged` com tablet point, ou `mouseMoved` com tablet point e pressão 0 |
| `pencilUp` | 12 | A ponta sai, o toque é cancelado ou o hover termina | `leftMouseUp` se estava encostada; com `leavesProximity`, também a proximidade de saída |
| `pointerMove` | 13 | Um dedo no trackpad virtual | `mouseMoved` (ou `leftMouseDragged` com o botão apertado) a partir da posição atual do cursor, somando `deltaX`, `deltaY` |
| `pointerDown` | 14 | Toque no trackpad virtual, ou toque duplo e segura | `leftMouseDown` onde o cursor está |
| `pointerUp` | 15 | Fim do toque ou do arrasto no trackpad virtual | `leftMouseUp` onde o cursor está |
| `pointerSecondaryClick` | 16 | Toque com dois dedos no trackpad virtual | `rightMouseDown` + `rightMouseUp` onde o cursor está |

- `x` e `y` são normalizados de 0 a 1 sobre a área onde o vídeo aparece no iPad, sem as faixas pretas do `resizeAspect`. O cliente calcula essa área a partir do tamanho do `helloAck`.
- No `scroll`, `deltaX` e `deltaY` são o deslocamento dos dedos em pontos da área do vídeo, no sentido do dedo (rolagem natural). Como a tela virtual tem o mesmo tamanho em pontos do iPad, o host usa o valor direto, acumulando a fração entre eventos. A inércia é calculada no cliente, que continua mandando `scroll` com velocidade decrescente depois que os dedos saem da tela; um toque novo interrompe.
- `timestamp` está na base de relógio do cliente. O host usa só para contar cliques seguidos (duplo clique) com o intervalo de duplo clique do macOS.
- Dois dedos ficam pendentes até uma medida passar do limiar: translação do centro de 8 pt vira `scroll` (o primeiro leva o deslocamento todo desde o início); variação de 6% na distância entre os dedos, ou rotação de 12°, vira pinça ou rotação, desde que a medida em pontos seja maior que a translação. A decisão fica travada até todos os dedos saírem.
- No `magnify`, `deltaX` é a magnificação deste evento (`novaEscala/escalaAnterior − 1`). No `rotate`, `deltaX` são os graus deste evento, anti-horário positivo (convenção do `NSEvent`). O `rotate` só começa depois que a rotação acumulada passa de 12°, e o primeiro leva tudo o que acumulou. `deltaY` vale 0 nos dois.
- A fase do gesto é implícita: o host abre a ampliação ou a rotação no primeiro `magnify` ou `rotate` depois de um `gestureEnd` e manda `changed` nos seguintes. Sem `magnify` nem `rotate` por 300 ms, o host fecha os gestos abertos com `ended`. O host descarta `magnify` com `|deltaX| > 0,5` e `rotate` com `|deltaX| > 45`.
- Antes de abrir o gesto, o host move o cursor para o ponto da pinça, porque o gesto vai para a janela sob o cursor. A injeção usa um `CGEvent` com campos privados do CGS (55 = 29, 110 = 8 ou 5, 113 ampliação, 114 rotação, 132 fase) em `.cghidEventTap`. É API não documentada e pode quebrar numa atualização do macOS.
- Três dedos que se deslocam 60 pt, com o eixo dominante pelo menos 1,5 vez o outro, mandam um `spaceSwipe` e ficam ignorados até todos os dedos saírem. `x`, `y` é o centro inicial. `deltaX` é −1 (esquerda) ou +1 (direita) e `deltaY` é −1 (cima) ou +1 (baixo), um dos dois sempre 0; outro vetor é ignorado. Três dedos com um toque rápido, sem deslocamento, não mandam nada e abrem o painel do cliente. Quatro dedos ou mais não geram evento.
- O host traduz o `spaceSwipe` em atalho de teclado no sentido do macOS: dedos para a esquerda mandam Ctrl+→ (Space da direita), para a direita Ctrl+←, para cima Ctrl+↑ (Mission Control) e para baixo Ctrl+↓ (janelas do app). Antes, move o cursor até o ponto do swipe para a ação cair na tela do iPad, e ignora swipe repetido em menos de 300 ms. O host lê os IDs 79, 81, 32 e 33 de `com.apple.symbolichotkeys` na abertura e no primeiro `spaceSwipe` da sessão; com algum desligado, o menu avisa.
- Um terceiro dedo durante a pinça manda `gestureEnd`. Um dedo a mais durante um arrasto solta o botão. Toque cancelado pelo sistema também solta o botão e fecha a pinça.
- O host mapeia para `CGDisplayBounds` da tela virtual. Com `-synthetic YES` não há tela para mapear e o input é descartado.
- No primeiro `input`, o host pede a permissão de Acessibilidade (`AXIsProcessTrustedWithOptions`) sem bloquear. Sem permissão, descarta o evento, loga uma vez e confere de novo a cada 2 s.
- Quando a sessão ativa fecha ou é trocada, ou a tela de input muda, o host manda `leftMouseUp` se o botão estava apertado, `ended` dos gestos abertos e, se a caneta estava encostada ou em proximidade, `leftMouseUp` de caneta e a proximidade de saída.

### Trackpad

O cliente declara `UIApplicationSupportsIndirectInputEvents`, então o trackpad chega separado do toque e não passa pelo classificador de gestos. O cursor do iPad fica escondido sobre o vídeo, e o do Mac segue a mesma posição.

- Mover o cursor sem clicar manda `touchMove` com a posição; sem botão apertado, o host injeta `mouseMoved`.
- Clique primário manda `touchDown`, `touchMove` enquanto arrasta e `touchUp`.
- Clique secundário (dois dedos ou com control) manda `secondaryClick` no começo do clique.
- Rolagem com dois dedos manda `scroll` com o deslocamento do gesto, com a mesma inércia do toque.
- Pinça e rotação no trackpad chegam por `UIPinchGestureRecognizer` e `UIRotationGestureRecognizer` (só toque indireto) e mandam `magnify` e `rotate` com a variação de escala e de ângulo de cada evento, na posição do cursor. Quando os dois terminam, um único `gestureEnd`.
- O swipe de três dedos no trackpad não chega ao app (o iPadOS usa para a Home e o alternador de apps).

### Trackpad virtual

O seletor "Trackpad" no topo do painel lateral tem Desligado, No painel e Flutuante, e no iPad também iPhone. A escolha fica guardada no aparelho. "No painel" fixa a área de trackpad no rodapé do painel, com o resto rolando em cima. "Flutuante" fecha o painel e deixa um trackpad translúcido sobre a imagem: a alça no topo move, o canto redimensiona, e a posição fica guardada para paisagem e retrato. Fora da área o toque continua direto.

Na área de trackpad, `TrackpadGestureRecognizer` (no SidePaneKit) troca o toque direto por eventos relativos, com `x = y = 0`:

- Um dedo passando de 4 pt manda `pointerMove` com o deslocamento multiplicado pela aceleração: ganho de 1,4 mais 1/450 por pt/s, até 4,5.
- Toque de até 250 ms manda `pointerDown` + `pointerUp`. Outro toque que começa até 300 ms depois do anterior e se move vira arrasto: `pointerDown`, `pointerMove` com o botão apertado e `pointerUp` ao soltar.
- Dois dedos com toque rápido mandam `pointerSecondaryClick`. Passando de 8 pt, viram `scroll`, como no toque direto. Um segundo dedo durante o arrasto solta o botão.
- Três dedos ou mais são ignorados até todos saírem.

No host, os eventos relativos partem da posição atual do cursor (`CGEvent(source: nil).location`). Na sessão de tela, o cursor fica preso na tela virtual. Na sessão de trackpad, fica preso na união de todas as telas ativas, então atravessa a tela do iPad e o monitor do Mac.

**iPhone como trackpad do iPad.** Com "iPhone" escolhido, o iPad manda `trackpadRequest(enabled: true)` ao entrar na sessão e ao trocar a opção; outra opção manda `false`, e o host fecha a sessão de trackpad com `bye(trackpadEnded)`. O host guarda o pedido só enquanto a sessão de tela que pediu continua ativa. Quando o iPhone abre o app e a conexão automática chega com o iPad na tela, o host responde `bye(useAsTrackpad)`, e o iPhone conecta de novo com `role = trackpad`. A sessão de trackpad:

- passa pela mesma checagem de aparelho pareado e pela mesma cifra, mas não tem porta de vídeo, `VideoSender`, câmera, áudio nem área de transferência;
- fica separada da sessão ativa, então não toma a tela do iPad, e só o `input` dela vale (além de `ping` e `bye`);
- recebe `helloAck` com o tamanho da tela extra, ou com o tamanho do próprio `hello` quando o Mac não conseguiu criar a tela.

O iPhone nesse modo não mostra vídeo, em paisagem ou em retrato: a tela toda é trackpad. Um toque com três dedos encerra o modo e volta para a lista sem reconectar. O host manda `trackpadStatus(connected)` para a sessão de tela quando o trackpad conecta, quando cai e logo depois da autenticação, e o iPad mostra "iPhone conectado como trackpad" ou "Abra o SidePane no iPhone".

| Mensagem | Tipo | Direção | Campos |
|---|---|---|---|
| `trackpadRequest(enabled)` | 32 | iPad → Mac | bool (u8) |
| `trackpadStatus(connected)` | 33 | Mac → iPad | bool (u8) |

### Tema do Mac

O host manda `hostAppearance(isDark)` para a sessão de tela logo depois da autenticação e sempre que o Mac troca entre tema claro e escuro. O iPad usa o valor para pintar o teclado na tela e a barra de modificadores com o mesmo tema do Mac. Cliente antigo descarta a mensagem, porque não conhece o tipo.

| Mensagem | Tipo | Direção | Campos |
|---|---|---|---|
| `hostAppearance(isDark)` | 34 | Mac → iPad | bool (u8) |

### Caneta

O Apple Pencil (ou caneta compatível) vira caneta de tablet no Mac. Os kinds 10–12 levam, depois do `timestamp`, um `PencilState` de 9 bytes. Nos kinds 1–9 ele não vai no fio e o decoder devolve `PencilState.idle` (tudo zero). Uma mensagem de caneta tem 35 bytes em texto aberto. Nos kinds 10–12, `deltaX` e `deltaY` vão como 0.

| Campo | Tipo | Faixa | Significado |
|---|---|---|---|
| `pressure` | u16 | 0...65535 | `force / maximumPossibleForce`, com clamp em 0...1. Vale 0 com a caneta pairando. Com `maximumPossibleForce <= 0` ou `force == 0`, vale 65535 com a ponta encostada (caneta sem sensor de pressão) |
| `tiltX` | i16 | -32767...32767 | -1...1, positivo com o topo da caneta para a direita. -32768 é decodificado como -32767 (-1) |
| `tiltY` | i16 | -32767...32767 | -1...1, positivo com o topo da caneta para baixo (para quem segura) |
| `rotation` | u16 | 0...65535 | 0...<360°, a partir de `rollAngle` (Pencil Pro). 0 nos outros |
| `flags` | u8 | bits 0–1 | bit 0 `hovering`, bit 1 `leavesProximity`. Bit desconhecido lança `ControlMessageError.invalidPencilFlags` |

- O cliente calcula a inclinação: `tiltX = cos(altitude)·cos(azimute)` e `tiltY = cos(altitude)·sin(azimute)`, com `azimuthAngle(in: view)` (y para baixo, a mesma convenção do Mac). A conversão fica em `PencilConversion`.
- Com a ponta encostada, o cliente manda um `pencilMove` para cada toque de `coalescedTouches` (até 240 Hz), com `preciseLocation(in:)` e o `timestamp` de cada amostra. Não manda `predictedTouches` nem reenvia propriedades estimadas. O `PencilThrottle` descarta `pencilMove` a menos de 3 ms do anterior; `pencilDown` e `pencilUp` sempre passam. Os eventos de um `touchesMoved` saem num único `send` (frames emendados, cada um cifrado separadamente).
- No fim do toque, o cliente manda os `pencilMove` coalescidos que faltam e o `pencilUp`. O `pencilUp` leva `leavesProximity` enquanto não houve hover de caneta na sessão: num iPad ou caneta sem hover, cada levantada encerra a proximidade. Toque cancelado manda `pencilUp` com `leavesProximity`.
- Hover: um `UIHoverGestureRecognizer` só para `.pencil` manda `pencilMove` com `hovering`, pressão 0 e a inclinação do recognizer, e `pencilUp` com `leavesProximity` quando termina. Fica calado com a ponta encostada. O recognizer do trackpad aceita só `.indirectPointer` e continua mandando `touchMove`. A altura do hover (`zOffset`) não vai no fio.
- Toque duplo no Pencil (`UIPencilInteraction`): manda `secondaryClick` no ponto do `hoverPose`, ou na última posição da caneta. Nada quando `UIPencilInteraction.preferredTapAction == .ignore`. O aperto do Pencil Pro é ignorado.
- Dedo com caneta: enquanto a ponta está encostada, toque de dedo que começa fica ignorado até sair. Se a caneta encosta com dedos na tela, o cliente cancela os dedos no classificador (o botão é solto) e eles ficam ignorados até sair. O UIKit descarta a palma.
- Quando o view sai da janela com a caneta encostada ou pairando, o cliente manda `pencilUp` com `leavesProximity`.

O host passa todo `input` pelo `PencilTracker`, com os estados `outOfProximity`, `hovering` e `touching`:

| Estado | Evento | Ações | Estado novo |
|---|---|---|---|
| `outOfProximity` | `pencilMove` com `hovering` | proximidade de entrada, hover | `hovering` |
| `outOfProximity` ou `hovering` | `pencilDown` | proximidade de entrada (só a partir de `outOfProximity`), down | `touching` |
| `touching` | `pencilDown` repetido ou `pencilMove` sem `hovering` | drag | `touching` |
| `hovering` | `pencilMove` com `hovering` | hover | `hovering` |
| `touching` | `pencilMove` com `hovering` | nenhuma (amostra atrasada) | `touching` |
| `outOfProximity` ou `hovering` | `pencilMove` sem `hovering` | nenhuma | igual |
| `touching` | `pencilUp` | up, mais proximidade de saída com `leavesProximity` | `hovering` ou `outOfProximity` |
| `hovering` | `pencilUp` com `leavesProximity` | proximidade de saída | `outOfProximity` |
| `touching` | kind 1–9 | descarta o evento do dedo | `touching` |
| `hovering` | kind 1–9 | proximidade de saída, depois o evento do dedo | `outOfProximity` |
| `outOfProximity` | kind 1–9 | o evento do dedo | `outOfProximity` |
| qualquer um | reset (sessão fechada ou trocada, tela mudou) | up se `touching`, proximidade de saída se não estava em `outOfProximity` | `outOfProximity` |

- Injeção (`TabletInjector`): a proximidade é um `CGEvent` do tipo `tabletProximity` com vendor, tablet, pointer, device e system tablet ID, tipo e serial do ponteiro, máscara de capacidades 0x25C7 (device ID, x, y, botões, tiltX, tiltY, pressão, rotação), `PointerType = 1` (caneta) e `EnterProximity` 1 ou 0. Os valores ficam em `TabletConstants`. O mesmo `deviceID` vai em todos os eventos de ponto.
- Os eventos de ponto são os de mouse (`leftMouseDown`, `leftMouseDragged`, `leftMouseUp`, `mouseMoved`) com `mouseEventSubtype = tabletPoint`, `mouseEventPressure`, `tabletEventPointPressure`, `tabletEventTiltX` e `tabletEventTiltY` (-1...1), `tabletEventRotation` (graus), `tabletEventPointX` e `tabletEventPointY` (ponto global arredondado), `tabletEventDeviceID`, `tabletEventPointButtons` (1 com a ponta encostada) e `mouseEventClickState`.
- O `pencilDown` usa o mesmo contador de cliques do toque, então dois toques de caneta são duplo clique. Antes dele, o host solta o botão se o dedo o segurava.
- Em DEBUG, o host loga uma linha por segundo com a taxa de amostras com a ponta encostada (`SidePane: pencil samples/s=…`).
- `-tabletProbe YES` no host: 3 s depois de abrir, desenha na tela principal um S de 2 s a 240 Hz, com pressão subindo de 0 a 1 e voltando e inclinação girando 360°, sai da proximidade e encerra o app. Serve para validar a injeção sem iPad.

### Apps testados com o gesto sintético (macOS 27.2)

| App | Ampliação | Rotação |
|---|---|---|
| Preview | amplia e reduz no ponto do cursor | gira (o Preview arredonda para 90° no fim) |
| Safari | amplia | não testado |
| Mapas | não testado (abertura do app presa no pedido de localização) | não testado |

## Teclado

`key(usage: u16, isDown: bool)` leva o código HID da tecla (página 0x07, `UIKey.keyCode`), não o caractere. O host converte para o virtual key do macOS e o layout configurado no Mac decide o caractere. Código sem correspondência é ignorado.

- Modificadores (control, shift, option, command, nos dois lados) viram `flagsChanged`, e o host aplica as flags dos modificadores apertados em cada tecla.
- Caps lock alterna no aperto e ignora a soltura.
- Setas levam `maskNumericPad` e `maskSecondaryFn`; F1–F20, home, end, page up/down, delete para frente e insert levam `maskSecondaryFn`.
- O host repete a última tecla apertada enquanto ela não solta, com o atraso e o intervalo de repetição do macOS, marcando `keyboardEventAutorepeat`.
- Quando a sessão ativa fecha ou é substituída, o host solta as teclas apertadas. O cliente manda a soltura de todas as teclas quando a view sai da janela.
- O iPadOS consome alguns atalhos antes do app (⌘Tab, ⌘Espaço, a tecla Globo), e eles não chegam ao Mac. O cliente oferece dois contornos: ⌥Tab e ⌥Espaço viram ⌘Tab e ⌘Espaço enquanto o ⌥ estiver pressionado, e a opção "Capa com ⌘ e ⌥ trocados" desfaz a troca feita em Ajustes › Teclas Modificadoras, para o ⌘ físico chegar ao Mac como ⌘ sem o iPadOS reconhecer o atalho.

## Teclado na tela

Para quando não há teclado físico. O painel lateral tem "Teclado na tela", que abre o teclado do sistema por cima da imagem, sem mudar o tamanho da tela do Mac. Com teclado físico conectado, o sistema não mostra o teclado na tela, e o painel mostra "Use o teclado físico".

| Mensagem | Tipo | Sentido | Campos |
|---|---|---|---|
| `text(String)` | 31 | iPad → Mac | texto UTF-8 com prefixo de tamanho u16, de 1 a 1024 bytes (`ControlConstants.maxTextByteCount`) |

Exemplo: `text("ã")` = `1F 00 02 C3 A3`. Texto vazio ou acima do limite falha na decodificação com `invalidTextLength` e fecha a sessão, como qualquer mensagem inválida. Só vale cifrada, na sessão ativa.

- Caractere comum vai como `text`, então o resultado independe do layout de teclado configurado no Mac. O cliente quebra texto longo (ditado, colar) em mensagens de até 1024 bytes, sem cortar caractere (`SoftKeyboard`).
- Return e backspace vão como `key(usage, isDown)`, aperto e soltura.
- O host injeta o `text` com `CGEvent(keyboardEventSource:virtualKey:keyDown:)` e `keyboardSetUnicodeString`, aperto e soltura, sem flags, em pedaços de até 20 unidades UTF-16 sem cortar caractere, na mesma fila do teclado físico.

## Senha do Mac

O painel lateral tem a seção "Senha do Mac". A senha fica no Keychain do iPad, um item por Mac (conta = `pk` do host, serviço `dev.aglv.sidepane.mac-password`), com `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly` e `SecAccessControl` `.biometryCurrentSet`: só sai do Keychain com Touch ID ou Face ID, não vai para backup e deixa de abrir quando uma digital ou rosto novo é cadastrado. O Mac nunca guarda a senha.

| Mensagem | Tipo | Sentido | Campos |
|---|---|---|---|
| `secretText(String)` | 46 | iPad → Mac | texto UTF-8 com prefixo de tamanho u16, de 1 a 128 caracteres (`ControlConstants.maxSecretTextCharacters`) |
| `secretTextResult(SecretTextResult)` | 47 | Mac → iPad | u8: `0` `typed`, `1` `noSecureField`, `2` `unsupportedCharacter` |

Exemplos: `secretText("a")` = `2E 00 01 61`, `secretTextResult(noSecureField)` = `2F 01`. Texto vazio ou acima do limite falha com `invalidSecretTextLength`, resultado desconhecido com `unknownSecretTextResult`. Só vale cifrada, na sessão ativa.

- O iPad só manda `secretText` depois que a biometria libera o item. Cancelar a biometria não manda nada.
- Com o Terminal ou o iTerm2 em primeiro plano, o host responde `noSecureField` sem digitar. Com "Secure Keyboard Entry" ligado, esses apps deixam o Secure Event Input ligado até num prompt comum do shell, e o Return executaria a senha como comando.
- O host confere `IsSecureEventInputEnabled()` na hora de digitar, não quando a mensagem chega. Sem campo de senha em foco, responde `noSecureField` e não digita nada. O diálogo do sistema (SecurityAgent) e campos de senha de apps e sites ligam esse estado; o prompt do `sudo` no terminal não liga, e por isso o `sudo` fica de fora.
- O host digita por código de tecla, não por `keyboardSetUnicodeString`. Monta o mapa caractere → teclas a partir do layout ativo no Mac (`TISCopyCurrentKeyboardLayoutInputSource` e `UCKeyTranslate`, teclas 0 a 50, com e sem shift e option, mais tecla morta seguida de outra tecla). Escolhe a sequência com menos teclas e, no empate, com menos modificadores. Se algum caractere não tiver tecla no layout, responde `unsupportedCharacter` sem digitar parte da senha.
- Antes de digitar, o host solta as teclas presas do teclado físico. Shift e option vão como `flagsChanged` antes e depois de cada tecla, com 8 ms entre eventos, e Return no fim. O host confere `IsSecureEventInputEnabled()` de novo antes de cada evento: se o campo de senha perder o foco no meio, para ali, sem Return, e responde `noSecureField`. Se chegar ao fim, responde `typed`. Os eventos usam o mesmo tipo de teclado (`LMGetKbdType()`) que montou o mapa.
- O iPad recusa salvar ou enviar senha com mais de 128 caracteres, para não derrubar a sessão com uma mensagem inválida.
- Nenhum dos lados loga o conteúdo de `secretText`.

## Vídeo

- O payload do frame vem em Annex B (start code `00 00 00 01`). O frame-chave traz VPS/SPS/PPS (HEVC) ou SPS/PPS (H.264) antes do slice.
- O cliente detecta o codec pelo tipo de NAL do primeiro frame-chave: HEVC quando existe NAL com `(byte >> 1) & 0x3F == 32` (VPS), H.264 nos outros casos.
- O cliente converte para AVCC (prefixo de 4 bytes), monta o `CMVideoFormatDescription` a partir dos parameter sets, decodifica com `VTDecompressionSession` e exibe com `AVSampleBufferDisplayLayer` usando `DisplayImmediately`.
- O host passa ao encoder um `presentationTimeStamp` que avança pelo intervalo real entre capturas, limitado a 100 ms (`PresentationTimeline`). Sem esse limite, o controle de taxa em bit rate constante acumula a banda do tempo parado (sessão pausada ou tela estática) e a gasta nos primeiros frames. O `captureTimestamp` do pacote continua sendo o horário real da captura.
- Envio espaçado: o host manda cada frame em rajadas de até 16 datagramas, espalhadas por `max(3 ms, bytes × 8 / 200 Mbps)`. Um frame-chave de 800 KB leva ~32 ms em vez de sair de uma vez e estourar o buffer do Wi-Fi. Frames que chegam durante o envio esperam numa fila de até 3; se ela encher, o host descarta a fila e pede frame-chave ao encoder.

### Teste de rede

Com `-networkProbe YES` no host, a sessão autenticada não recebe vídeo enquanto o teste roda. O host manda pelo mesmo fluxo UDP datagramas de 1200 bytes, sem criptografia: `SPPB` (4 bytes), índice da fase (u8) e número de sequência (u32), e o resto zerado. São 10 fases de 5 s, com 1 s de intervalo: 5, 20, 50, 100 e 200 Mbps em rajadas de 16 datagramas e depois as mesmas taxas em rajadas de 2. No fim vêm 20 datagramas com fase `0xFF`, o host pede frame-chave e o vídeo volta. O cliente reconhece o prefixo antes de abrir o datagrama e, a cada troca de fase, registra recebidos, esperados (maior sequência + 1) e fora de ordem.

### Retransmissão

`nack(frameID: u32, count: u16, fragments: [u16])` pede ao host os pedaços que faltam de um frame. Lista vazia pede o frame inteiro (nenhum pedaço dele chegou). O host guarda os últimos 16 frames enviados e cifra de novo os pedaços pedidos com contador novo; frame fora desse histórico é ignorado.

- O cliente entrega os frames ao decoder em ordem de `frameID`. Um frame completo espera enquanto um mais antigo está incompleto.
- A cada 5 ms o cliente confere os frames pendentes. Pedaço faltando abaixo do maior índice recebido já entra no `nack`, porque o host manda em ordem. O resto do frame entra quando já chegou pacote de frame mais novo ou quando o frame ficou 8 ms sem receber nada.
- O mesmo frame só é pedido de novo depois de 25 ms, com no máximo 512 pedaços por `nack`.
- Frame incompleto há mais de 100 ms (contando do primeiro pacote dele, ou do primeiro pacote de um frame mais novo quando nenhum pedaço dele chegou) vira `.lost`: o cliente marca a referência como quebrada, pede frame-chave e libera os frames seguintes.
- Fila em ordem: se ainda houver um decode em andamento quando chega um frame novo, ele entra numa fila de até 30 frames, decodificados na ordem de chegada. Frame-chave esvazia a fila. Fila cheia descarta tudo e pede frame-chave, porque descartar um P-frame quebra a cadeia de referência.

## Câmera do iPad

A câmera do iPad escolhida no painel sobe para o Mac, que repassa o vídeo sem decodificar para um stream MPEG-TS local. O OBS lê esse stream numa Fonte de Mídia e entrega como câmera virtual. A prévia aparece no painel lateral do iPad. As mensagens só valem na sessão autenticada e ativa, e todas vão cifradas no canal de controle.

| Mensagem | Tipo | Sentido | Campos |
|---|---|---|---|
| `cameraOn(videoPort)` | 16 | Mac → iPad | porta UDP do Mac para a câmera (u16) |
| `cameraOff` | 17 | Mac → iPad | nenhum |
| `cameraStatus(status)` | 18 | iPad → Mac | `CameraStatus` (u8) |
| `cameraKeyframeRequest` | 19 | Mac → iPad | nenhum |

| `CameraStatus` | Valor | Significado |
|---|---|---|
| `off` | 0 | A câmera desligou no iPad |
| `requested` | 1 | A pessoa tocou em Ligar câmera no iPad e deu a permissão |
| `on` | 2 | O iPad está capturando e mandando vídeo para a porta do `cameraOn` |
| `denied` | 3 | O iPad não tem permissão de câmera |
| `unavailable` | 4 | A câmera, o encoder ou o envio UDP falhou |

Status desconhecido é erro de decodificação (`ControlMessageError.unknownCameraStatus`).

Ligar pelo menu do Mac ("Ligar câmera do iPad", só habilitado com iPad conectado):

1. O Mac abre um `NWListener` UDP numa porta qualquer e manda `cameraOn(videoPort)`.
2. O iPad pede a permissão de câmera, se ainda não pediu. Sem permissão, manda `cameraStatus(denied)` e mostra o aviso na tela.
3. Com permissão, o iPad liga a captura e o encoder e manda `cameraStatus(on)`. Se algo falhar, manda `cameraStatus(unavailable)`.
4. Com `on`, o Mac começa o stream local e abre o OBS. Com `denied` ou `unavailable`, fecha a porta e mostra o erro no menu.

Ligar pelo botão do iPad: o iPad pede a permissão e manda `cameraStatus(requested)`; o Mac segue do passo 1. Sem permissão, o iPad manda `cameraStatus(denied)` direto. O switch fica no painel aberto pelo toque com três dedos.

Desligar: o menu do Mac manda `cameraOff`, fecha a porta e para o stream local. O botão do iPad para a captura e manda `cameraStatus(off)`. Quando a sessão cai ou é substituída, os dois lados desligam a câmera, e ela não volta sozinha na reconexão.

Vídeo da câmera:

- A pessoa escolhe a câmera no painel, abaixo do switch: Frontal, Traseira e, só nos aparelhos com essa lente traseira, Ultra-angular (`AVCaptureDevice.DiscoverySession` com `.builtInWideAngleCamera` e `.builtInUltraWideCamera`). Sem escolha salva, vai a frontal. A escolha fica salva no aparelho (`cameraLens` no `UserDefaults`) e vale na hora, com a câmera ligada: o iPad troca o `AVCaptureDeviceInput` da sessão sem parar a captura nem o encoder, refaz o `RotationCoordinator` para a lente nova e pede um frame-chave. A troca não passa pelo protocolo; o Mac continua recebendo HEVC 1920×1080 16:9 do mesmo jeito.
- A prévia no painel sai espelhada com a câmera frontal e sem espelho com as traseiras. O vídeo mandado ao Mac fica com o espelhamento padrão do `AVCaptureVideoDataOutput` para cada câmera, como antes da escolha de lente.
- O iPad captura com `AVCaptureSession`, preset 1920×1080 a 30 fps, com a rotação de `AVCaptureDevice.RotationCoordinator` para ficar na horizontal. Comprime em HEVC com VideoToolbox no próprio iPad: encoder de hardware, tempo real, sem reordenação de frames, 8 Mbps, controle de taxa de baixa latência quando o aparelho aceita.
- O iPad manda os datagramas de `NWConnection` UDP para o IP remoto da conexão TCP, na porta do `cameraOn`. O formato do pacote e a cifra são os do vídeo do Mac (`VideoPacketHeader`, `VideoDatagramSealer`), com a chave `videoClientToHost`. O primeiro frame é sempre frame-chave.
- O payload do frame não é Annex B: cada NAL vai com prefixo de tamanho de 4 bytes big-endian, como o `CMBlockBuffer` do encoder. O frame-chave traz VPS, SPS e PPS antes dos slices, no mesmo formato.
- O Mac só aceita datagramas vindos do mesmo IP da conexão TCP, de um fluxo por vez, e remonta com `VideoDatagramOpener`.
- Não há retransmissão: o Mac ignora os `nack` do `Reassembler`. Frame incompleto há mais de 100 ms vira `.lost`; o Mac manda `cameraKeyframeRequest` (no máximo um a cada 250 ms, `KeyframeRequestGate`) e descarta os frames até o próximo frame-chave.
- Cada frame vira Annex B com AUD no começo (`HEVCAnnexB`) e entra no `MPEGTSMuxer`: PAT e PMT (HEVC, stream type 0x24, PID 0x0100) no início e antes de todo frame-chave, um PES por frame com PTS em 90 kHz a partir da hora de chegada no Mac, PCR no PID do vídeo a cada frame. Os pacotes de 188 bytes saem em datagramas UDP de até 7 pacotes para `udp://127.0.0.1:52370`.
- O host pede frame-chave quando o stream local fica pronto e quando os envios voltam a funcionar depois de recusados (o OBS começou a ouvir a porta). Com a câmera ligada, o host pede um frame-chave a cada 2 s, para o OBS conseguir abrir a fonte a qualquer momento.
- O OBS abre sozinho ao ligar a câmera. Na coleção SidePane, a fonte da câmera é a Fonte de Mídia "Vídeo da câmera do iPad" (`ffmpeg_source`) com `input` = `udp://127.0.0.1:52370`, `input_format` = `mpegts`, decodificação por hardware, sem buffer (`buffering_mb` 0, `fflags=nobuffer`) e com análise inicial curta (`probesize` 256 KB, `analyzeduration` 100 ms), porque o padrão do ffmpeg guarda uns 5 s de vídeo antes do primeiro frame. A fonte antiga "Janela da câmera do iPad" é renomeada (`SetInputName`) e, se ainda for Window Capture, trocada pela Fonte de Mídia. A câmera virtual do OBS liga e desliga junto com a câmera.

## Som do Mac

O som do sistema do Mac toca no iPad. As mensagens só valem na sessão autenticada e ativa, e todas vão cifradas no canal de controle.

| Mensagem | Tipo | Sentido | Campos |
|---|---|---|---|
| `audioRequest(enabled)` | 20 | Mac → iPad | ligar ou desligar (bool) |
| `audioStatus(enabled, port)` | 21 | iPad → Mac | ligado (bool) e porta UDP do iPad para o som (u16, 0 quando desligado) |
| `audioUnavailable` | 22 | Mac → iPad | nenhum |

Fluxo:

1. O iPad guarda a escolha em `UserDefaults` (padrão ligado). Logo depois do `helloAck`, se a escolha for ligado, abre um `NWListener` UDP numa porta qualquer, prepara o player e manda `audioStatus(true, port)`.
2. Com `audioStatus(true, port)`, o Mac começa a capturar o som do sistema e manda os datagramas para o IP remoto da conexão TCP, nessa porta. Um `audioStatus(true)` com outra porta só troca o destino.
3. Ligar ou desligar pelo botão do iPad muda a escolha guardada e manda `audioStatus` com o estado novo. Desligado, a porta vai como 0 e o iPad fecha o listener.
4. Ligar ou desligar pelo menu do Mac ("Som no iPad") manda `audioRequest(enabled)`. O iPad guarda a escolha e responde com `audioStatus`, como no passo 3. O menu mostra o estado do último `audioStatus`.
5. Se a captura ou o envio falhar no Mac, o Mac para o som e manda `audioUnavailable`. O iPad fecha o listener e avisa na tela, sem mudar a escolha guardada. Se o player ou o listener falhar no iPad, ele manda `audioStatus(false, 0)` e avisa na tela.
6. Quando a sessão cai ou é substituída, o Mac para o som. Na reconexão, o iPad repete o passo 1 com a escolha guardada.

Captura e compressão no Mac:

- Um `SCStream` só para o som, separado do stream da tela, com `capturesAudio`, `excludesCurrentProcessAudio`, 48 kHz e 2 canais. O filtro é a tela virtual (ou a primeira tela, sem tela virtual), mas o som de um filtro de tela inclui todos os apps, inclusive processos sem janela. O stream separado liga e desliga sem mexer na captura da tela e funciona também com `-synthetic YES`.
- O ScreenCaptureKit entrega blocos de 20 ms em float não intercalado. O host corta em frames de 10 ms (480 amostras) e comprime em Opus a 128 kbps com `AVAudioConverter`, um pacote Opus por frame.
- Se o stream parar com erro, o host tenta de novo a cada 500 ms, até 5 vezes seguidas, antes de mandar `audioUnavailable`.

Datagrama de som, cifrado com `SessionCipher` e a chave `audioHostToClient` (o contador continua entre ligar e desligar na mesma sessão):

| Campo | Tamanho |
|---|---|
| versão (`wireVersion`) | u8 |
| número de sequência | u32, começa em 0 e aumenta 1 por frame na sessão |
| `captureTimestamp` | u64, ns na base de relógio do host, do primeiro sample do frame |
| payload Opus | até `maxAudioPayload` (1159 bytes); na prática ~160 bytes |

O iPad abre com `AudioDatagramOpener` (replay window de 64 pacotes) e só aceita datagramas do IP da conexão TCP, de um fluxo por vez.

Reprodução no iPad:

- Cada pacote é decodificado com `AVAudioConverter` ao chegar e entra num jitter buffer indexado pela sequência. A reprodução começa com 4 frames (40 ms) no buffer.
- Pacote que chega depois da vez dele é descartado. Frame que falta com pacotes mais novos no buffer é perda: toca o último frame com fade até zero, e silêncio se faltar mais de um em seguida. Buffer vazio na hora de tocar é falta de folga: o alvo sobe 10 ms, até 100 ms. Depois de 5 s sem falta de folga, o alvo desce 10 ms, até 20 ms. Se o buffer passar 1 s com mais de 3 frames acima do alvo, um frame é descartado para recuperar o atraso. Mais de 5 frames seguidos sem pacote voltam ao estado inicial, esperando o buffer encher de novo.
- O som toca por `AVAudioEngine` com `AVAudioSourceNode`, num engine único do app (`ClientAudioEngine`) que também captura o microfone. Com o microfone desligado, a sessão de áudio é `.playback` com `.mixWithOthers` e buffer de I/O de 5 ms, sem processamento de voz. Com o microfone ligado, muda para `.playAndRecord` (ver [Microfone do iPad](#microfone-do-ipad)). A câmera não mexe na sessão de áudio (`automaticallyConfiguresApplicationAudioSession = false`).

Silêncio no Mac:

- Enquanto o som vai para o iPad, o host liga `kAudioDevicePropertyMute` na saída padrão. Sem mute ajustável, zera `kAudioDevicePropertyVolumeScalar` (no elemento principal ou nos canais 1 e 2). Antes de mexer, grava em `UserDefaults` (`silencedOutput`) o UID do dispositivo e o valor anterior.
- O host restaura o valor gravado quando o som desliga, quando a sessão cai, ao fechar (`willTerminate`) e nos sinais SIGTERM, SIGINT e SIGHUP. Ao abrir, restaura o que tiver ficado gravado de uma execução que caiu.
- Se a saída padrão mudar com o som ligado, o host restaura a anterior e silencia a nova.
- Saída sem mute e sem volume ajustável (monitor por HDMI ou DisplayPort, por exemplo): o som vai para o iPad assim mesmo, o host registra no log e o menu mostra "O Mac não deixa silenciar esta saída de som, então ele também toca."

Perfis de taxa:

| Perfil | Vídeo | Som |
|---|---|---|
| Rede local | 40 Mbps, 60 fps | Opus 128 kbps, frames de 10 ms |
| Tailscale | 12 Mbps, 60 fps | Opus 128 kbps, frames de 10 ms |
| Link fraco (rede local sem mensagem do cliente por 1,5 s) | 12 Mbps, 60 fps | sem mudança |
| Degraus por perda ou reenvio | 60% da taxa a 60 fps, depois 35% a 30 fps | sem mudança |

Saída no iPad: com o som ligado, a linha "Tocar em" do painel mostra a saída atual (`AVAudioSession.currentRoute.outputs`; alto-falante e receptor embutidos aparecem com o nome do aparelho) e atualiza a cada `routeChangeNotification`. Tocar na linha abre o seletor de saída do sistema (`AVRoutePickerView`); o iOS não deixa o app escolher a saída de outro jeito. A troca não passa pelo protocolo. Os apps do Mac que tocam som vêm no `mediaUsage` (ver [Uso de som e microfone no Mac](#uso-de-som-e-microfone-no-mac)).

## Microfone do iPad

O microfone do iPad (ou do iPhone) vira microfone do Mac em chamadas. O host toca o áudio no BlackHole 2ch, um dispositivo de áudio virtual que a pessoa instala com `brew install blackhole-2ch`, e o app de chamada escolhe "BlackHole 2ch" como microfone. As mensagens só valem na sessão autenticada e ativa, e todas vão cifradas no canal de controle.

| Mensagem | Tipo | Sentido | Campos |
|---|---|---|---|
| `micOn(port)` | 28 | Mac → iPad | porta UDP do Mac para o mic (u16) |
| `micOff(reason)` | 29 | Mac → iPad | `MicOffReason` (u8) |
| `micStatus(status)` | 30 | iPad → Mac | `MicStatus` (u8) |

Exemplos de bytes: `micOn(52001)` = `1C CB 21`; `micOff(.blackHoleMissing)` = `1D 01`; `micStatus(.on)` = `1E 02`.

| `MicStatus` | Valor | Significado |
|---|---|---|
| `off` | 0 | O mic desligou no iPad |
| `requested` | 1 | A pessoa tocou em Ligar microfone no iPad e deu a permissão |
| `on` | 2 | O iPad está capturando e mandando para a porta do `micOn` |
| `denied` | 3 | O iPad não tem permissão de microfone |
| `unavailable` | 4 | A captura, o encoder ou o envio UDP falhou no iPad |

| `MicOffReason` | Valor | Significado |
|---|---|---|
| `stopped` | 0 | Desligado pelo menu do Mac |
| `blackHoleMissing` | 1 | O BlackHole 2ch não está instalado |
| `outputFailed` | 2 | O Mac não conseguiu tocar no BlackHole ou abrir a porta |

Valor desconhecido é erro de decodificação (`ControlMessageError.unknownMicStatus` e `.unknownMicOffReason`).

Ligar pelo menu do Mac ("Ligar microfone do iPad", habilitado só com o aparelho conectado e o BlackHole presente):

1. O Mac localiza o BlackHole pelo UID `BlackHole2ch_UID`, liga o player nele, abre um `NWListener` UDP numa porta qualquer e manda `micOn(port)`. Se o BlackHole sumiu nesse meio-tempo, manda `micOff(blackHoleMissing)`. Se o player ou o listener falhar, manda `micOff(outputFailed)` e mostra o erro.
2. O iPad pede a permissão de microfone, se ainda não pediu. Sem permissão, manda `micStatus(denied)` e mostra o aviso.
3. Com permissão, o iPad configura a sessão de áudio, liga a captura e o envio e manda `micStatus(on)`. Se algo falhar, manda `micStatus(unavailable)`.
4. Com `on`, o menu mostra o mic ligado. Com `denied` ou `unavailable`, o Mac fecha a porta, para o player e mostra o erro.

Ligar pelo botão do iPad: o iPad pede a permissão; com ela, manda `micStatus(requested)` e o Mac segue do passo 1. Sem permissão, manda `micStatus(denied)` direto. Sem o BlackHole, o Mac responde `micOff(blackHoleMissing)`, e o iPad mostra "Instale o BlackHole no Mac para usar o microfone do iPad." O switch fica no painel (toque com três dedos), entre os de som e câmera.

`micOn` repetido com a mesma porta enquanto o mic está ligado: o iPad responde `micStatus(on)` de novo. Com outra porta, troca o destino e responde `on`. O Mac ignora `micStatus(on)` sem listener aberto.

Desligar: o menu do Mac manda `micOff(stopped)`, fecha a porta e para o player. O botão do iPad para a captura e manda `micStatus(off)`. Uma falha no Mac durante o uso (BlackHole removido, engine sem conseguir voltar) manda `micOff(outputFailed)` ou `micOff(blackHoleMissing)`. Quando a sessão cai ou é substituída, os dois lados desligam o mic, e ele não volta sozinho na reconexão.

Captura no iPad:

- Reprodução do som do Mac e captura do microfone ficam no mesmo `AVAudioEngine` (`ClientAudioEngine`), porque o cancelamento de eco do iOS só cancela o que toca pelo mesmo unit de I/O com processamento de voz.
- Com o mic ligado, a sessão é `.playAndRecord`, modo `.voiceChat`, `[.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP, .allowBluetoothHFP]`, buffer de I/O preferido de 5 ms e `setVoiceProcessingEnabled(true)` no `inputNode`, com ducking mínimo do áudio de outros apps. Ligar ou desligar o mic recria o engine, e o som do Mac falha por algumas centenas de ms nessa troca.
- Escolha do microfone: com o mic ligado, o painel lista as entradas que o aparelho tem no momento (`AVAudioSession.availableInputs`): o microfone embutido, com o nome do aparelho ("iPad" ou "iPhone"), fone com fio ou USB e fones Bluetooth HFP, como AirPods, com a nota "Bluetooth, qualidade de ligação". A escolha fica salva no aparelho pelo UID da porta (`micPreferredInput` no `UserDefaults`) e vira `setPreferredInput` cada vez que o engine liga com captura. Se a entrada salva não estiver disponível, o iPad prefere o microfone embutido; quando ela volta (`routeChangeNotification` com `newDeviceAvailable`), passa a usá-la de novo. Sem escolha salva, o iOS decide a rota como antes. A troca de entrada muda o formato do `inputNode` (Bluetooth HFP sai em 16 ou 24 kHz), e o engine é recriado como em qualquer mudança de formato.
- Um `AVAudioSinkNode` no `inputNode` copia o canal 0 num buffer pré-alocado, com o timestamp do primeiro sample (`mHostTime` menos `inputLatency`). Uma fila `userInteractive` drena a cada 5 ms, converte para 48 kHz mono se precisar e corta em frames de 480 amostras com o `AudioFrameSlicer`.
- Cada frame vira um pacote Opus mono a 48 kbps (`AVAudioConverter`). O iPad manda sem parar, inclusive no silêncio.
- Log a cada 5 s: `mic sent packets/s kbps capture_buffer_ms block_frames dropped opus_bytes`.

Datagrama do mic: o mesmo `AudioPacket` do som do Mac, cifrado com `SessionCipher` e a chave `audioClientToHost`.

| Campo | Tamanho |
|---|---|
| versão (`wireVersion`) | u8 |
| número de sequência | u32, começa em 0 na sessão, +1 por frame, continua entre ligar e desligar |
| `captureTimestamp` | u64, ns na base de relógio do host, do primeiro sample do frame. O iPad converte com `ClockSync.clientToHost`; vai 0 se ainda não houver offset |
| payload Opus | até `maxAudioPayload` (1159 bytes); na prática ~60 bytes |

- O selo (`AudioDatagramSealer`) e o opener (`AudioDatagramOpener`, janela de replay de 64) duram a sessão inteira, não um ciclo de ligar e desligar. O contador do AES-GCM nunca volta a 0 com a mesma chave.
- O iPad manda por `NWConnection` UDP com `serviceClass = .interactiveVoice` para o IP remoto da conexão TCP, na porta do `micOn`.
- O Mac só aceita datagramas do IP da conexão TCP, de um fluxo por vez. Sem retransmissão; a perda é ocultada no jitter buffer.

Saída no BlackHole (Mac):

- O host decodifica cada pacote ao chegar e põe num jitter buffer que começa com 3 frames (30 ms), entre 2 e 8. A ocultação é a mesma do som do Mac: fade no primeiro frame perdido e silêncio depois.
- O player é um `AVAudioEngine` próprio com `AVAudioSourceNode` em 48 kHz e 2 canais, com a amostra mono copiada nos dois. O `outputNode` recebe `auAudioUnit.setDeviceID` do BlackHole antes de conectar, o buffer do dispositivo vai para 240 frames (5 ms) e o mixer liga na saída com o formato do BlackHole. A saída e a entrada padrão do Mac não mudam, e o host nunca abre o `inputNode`, então o Mac não pede permissão de microfone.
- Mudança de configuração do engine: o host acha o BlackHole de novo pelo UID e religa. Se não conseguir, manda `micOff(outputFailed)`; se o BlackHole sumiu, `micOff(blackHoleMissing)`.
- O host observa a lista de dispositivos (`kAudioHardwarePropertyDevices`) e habilita o item do menu assim que o BlackHole aparece, sem reiniciar. Sem o BlackHole, o menu mostra o comando de instalação e um botão que copia o comando.
- Se a saída padrão do Mac for o próprio BlackHole, o host não a silencia no som do Mac e o menu pede para escolher outra saída, para o som do Mac não ir para o microfone dos apps.
- O som do Mac é capturado com `excludesCurrentProcessAudio`, então o que o host toca no BlackHole não volta para o iPad.
- Log a cada 5 s: `mic received late concealed skipped underruns target depth capture_to_arrival_ms output_ms mouth_to_blackhole_ms`, com p50 e p95. `output_ms` soma a profundidade do buffer × 10 ms com latência, safety offset e buffer do BlackHole.
- Modo de teste: `-micToneTest YES` toca um seno de 440 Hz no BlackHole pelo mesmo caminho de reprodução, sem sessão.

## Uso de som e microfone no Mac

O painel do iPad mostra, na seção Som, quais apps do Mac tocam som e em qual saída e, na seção Microfone, quais apps estão gravando e de qual microfone. O host amostra o estado e manda para o cliente. As mensagens só valem em sessão `screen` autenticada; o host ignora `useMicAsMacDefault` em sessão de trackpad.

| Mensagem | Tipo | Sentido | Campos |
|---|---|---|---|
| `mediaUsage(MacMediaUsage)` | 44 | Mac → iPad | ver layout abaixo |
| `useMicAsMacDefault` | 45 | iPad → Mac | nenhum |

Layout no fio do `mediaUsage`, na ordem:

| Campo | Formato |
|---|---|
| tipo | u8 `44` |
| `micApps`: apps que gravam do BlackHole | contagem u8 · para cada um, nome (u16 + UTF-8) |
| `otherMicApps`: apps que gravam de outro microfone | contagem u8 · para cada um, nome do app (u16 + UTF-8) e nome do dispositivo (u16 + UTF-8) |
| `isBlackHoleDefaultInput` | bool (u8 `0` ou `1`) |
| `defaultInputName` | u16 + UTF-8 |
| `outputApps`: apps que tocam na saída padrão ou num dispositivo virtual | contagem u8 · para cada um, nome (u16 + UTF-8) |
| `otherOutputApps`: apps que tocam em outro dispositivo de saída | contagem u8 · para cada um, nome do app (u16 + UTF-8) e nome do dispositivo (u16 + UTF-8) |

Exemplo sem nenhum app e com padrão de nome vazio: `2C 00 00 00 00 00 00 00`. Exemplo com o Zoom ("Zo") gravando do BlackHole, BlackHole como padrão de nome vazio, "Sp" tocando na saída padrão e "Zo" tocando no dispositivo "Mac": `2C 01 00 02 5A 6F 00 01 00 00 01 00 02 53 70 01 00 02 5A 6F 00 03 4D 61 63`. `useMicAsMacDefault` = `2D`. Uma mensagem sem as duas listas de saída (protocolo 25) falha com `truncated`.

Limites na decodificação: até 16 apps em cada uma das quatro listas (`ControlConstants.maxMediaAppCount`, acima disso `tooManyMediaApps`) e até 128 bytes UTF-8 em cada nome, inclusive o do dispositivo padrão (`maxMediaNameByteCount`, acima disso `mediaNameTooLong`). O host corta os nomes em 128 bytes sem quebrar caractere e manda só os 16 primeiros de cada lista. Com tudo no limite, a mensagem tem perto de 12,6 KB.

Quando o host manda: logo depois de autenticar a sessão de tela (junto do `hostSettings`), depois a cada 2 s, na mesma batida do `hostStats`, só se o estado mudou desde o último envio, e logo depois de atender um `useMicAsMacDefault`. A amostra roda numa fila `utility` própria (`MediaUsageMonitor`), fora da fila de controle e da main.

Como o host detecta:

- Apps gravando: a lista de processos do Core Audio (`kAudioHardwarePropertyProcessObjectList`, macOS 14 ou mais novo). Para cada processo com `kAudioProcessPropertyIsRunningInput` = 1, o host lê o PID, o bundle ID e os dispositivos de entrada (`kAudioProcessPropertyDevices` no escopo de entrada). Um dispositivo com UID `BlackHole2ch_UID` põe o app na primeira lista; qualquer outro põe o app na segunda, com o nome do dispositivo (`kAudioObjectPropertyName`). App que aparece nas duas fica só na primeira. Nomes repetidos saem uma vez, na ordem em que aparecem.
- Nome do app: o processo vale se for um app visível (`NSRunningApplication` com `activationPolicy == .regular`). Senão, o host procura o processo responsável (`responsibility_get_pid_responsible_for_pid`, via `dlsym`) e, se ainda não achar, o app visível cujo bundle ID é prefixo do bundle ID do processo (`com.google.Chrome.helper` vira Google Chrome). O próprio host e processos sem app visível (daemons do sistema) ficam de fora.
- Microfone padrão: `kAudioHardwarePropertyDefaultInputDevice`, comparado com o UID do BlackHole, e o nome dele.
- Apps tocando: na mesma lista de processos, os que têm `kAudioProcessPropertyIsRunningOutput` = 1, com os dispositivos de saída (`kAudioProcessPropertyDevices` no escopo de saída) e a mesma regra de nome de app. Um dispositivo igual à saída padrão (`kAudioHardwarePropertyDefaultOutputDevice`), que é a que o host deixa muda, ou com `kAudioDevicePropertyTransportType` virtual (BlackHole, dispositivos de app como o do Zoom), põe o app em `outputApps`: o som não sai do Mac. Qualquer outro dispositivo põe o app em `otherOutputApps`, com o nome do dispositivo. App que toca nos dois aparece nas duas listas.

`useMicAsMacDefault`: o host define o BlackHole como microfone padrão do Mac (`kAudioHardwarePropertyDefaultInputDevice`) e manda um `mediaUsage` novo. Apps que usam o microfone do sistema passam a gravar do iPad; apps com um microfone escolhido continuam nele.

O que o iPad mostra, cada seção só com a chave ligada e só depois do primeiro `mediaUsage`:

- Som, linha "Tocando no Mac": todos os apps de `outputApps` e de `otherOutputApps`, sem repetir ("Spotify e Safari"), ou "Nada".
- Som, aviso amarelo, um por dispositivo de `otherOutputApps`: título "O Zoom também toca no Mac" e texto "Saída: Alto-falantes do MacBook Pro. O SidePane não deixa essa saída muda. No Zoom, escolha a saída "Mesmo do sistema".".
- Microfone, linha "Usado por": os apps de `micApps` ("Zoom", "Zoom e Chrome") ou "Nenhum app".
- Microfone, aviso amarelo, um por dispositivo de `otherMicApps`: título "O Zoom usa outro microfone" e texto "Microfone em uso: Microfone do MacBook Pro.". Se o padrão do Mac não for o BlackHole, o último aviso traz o botão "Usar o do iPad no Mac", que manda `useMicAsMacDefault`. Se já for, o texto termina com "No Zoom, escolha BlackHole 2ch." e não tem botão.

O host não informa o uso da câmera. O `kCMIODevicePropertyDeviceIsRunningSomewhere` da "OBS Virtual Camera" fica em 1 enquanto o próprio OBS alimenta a câmera virtual, com ou sem app usando, e o macOS não tem API pública que separe os dois casos. Com a câmera ligada, o iPad mostra sempre, abaixo do grupo da câmera, a dica cinza "No app de vídeo, escolha OBS Virtual Camera."

## Área de transferência

O que se copia no Mac chega ao iPad, e o contrário, enquanto a sessão está aberta. Vale para texto e imagem (PNG ou JPEG). Arquivos do Finder, RTF, HTML e mais de um item por cópia ficam fora. As mensagens só valem na sessão autenticada e ativa, cifradas no canal de controle como as outras.

| Mensagem | Tipo | Sentido | Campos |
|---|---|---|---|
| `clipboardOffer(transferID, kind, totalLength)` | 23 | os dois | id da transferência (u32), `ClipboardKind` (u8), tamanho total do item (u32) |
| `clipboardChunk(transferID, offset, data)` | 24 | os dois | id (u32), posição do primeiro byte (u32), bytes (u16 de tamanho + bytes) |
| `clipboardSync(enabled)` | 25 | Mac → iPad | opção ligada (bool) |

Layout no fio (big-endian):

| Mensagem | Bytes |
|---|---|
| `clipboardOffer` | `23` · `transferID` u32 · `kind` u8 · `totalLength` u32 = 10 bytes |
| `clipboardChunk` | `24` · `transferID` u32 · `offset` u32 · `length` u16 · `data` = 11 + até 32 768 bytes |
| `clipboardSync` | `25` · `enabled` u8 = 2 bytes |

O item vai em pedaços porque o `ControlDeframer` rejeita frame acima de 64 KiB e o campo de bytes tem tamanho u16. O maior frame é um `clipboardChunk` cheio: 32 779 bytes de texto aberto mais `SessionCipher.overhead` (24).

| `ClipboardKind` | Valor | Conteúdo | Teto (`totalLength`) |
|---|---|---|---|
| `text` | 1 | UTF-8 | 1...4 194 304 (4 MiB) |
| `png` | 2 | PNG | 1...16 777 216 (16 MiB) |
| `jpeg` | 3 | JPEG | 1...16 777 216 (16 MiB) |

Erros de decodificação, que fecham a sessão como qualquer mensagem inválida: `unknownClipboardKind`, `invalidClipboardLength` (zero ou acima do teto do tipo) e `invalidClipboardChunk` (`data` vazio ou maior que 32 768 bytes).

Transferência:

- O `transferID` começa em 1 em cada sessão e cresce 1 por item, separado em cada sentido.
- Quem envia manda o `clipboardOffer` e depois os pedaços em ordem, com `offset` contíguo. O item termina quando os bytes recebidos somam `totalLength`. Não há mensagem de fim.
- Uma oferta nova descarta o item incompleto do mesmo sentido. Uma cópia nova no meio do envio para o envio atual e começa outro, com outro `transferID`.
- Quem recebe ignora em silêncio um pedaço com `transferID` diferente do atual ou sem oferta antes.
- `offset` fora de ordem ou bytes além de `totalLength` descartam o item e vão para o log, sem fechar a sessão. Texto que não é UTF-8 válido no fim da montagem também é descartado.
- Um pedaço sai a cada 10 ms na rede local (cerca de 26 Mbps, 16 MiB em ~5 s) e a cada 40 ms no Tailscale (cerca de 6,5 Mbps, 16 MiB em ~21 s). Assim um `pong`, um `input` ou um `key` espera no máximo um pedaço no TCP. O timer roda no queue do canal de controle e para quando a sessão fecha.

Ligar e desligar:

1. O host guarda a opção "Área de transferência compartilhada" do menu em `UserDefaults` (`clipboardEnabled`, padrão ligado).
2. Logo depois do `hostDetails`, o host manda `clipboardSync(enabled)`. Mudar no menu manda `clipboardSync` com o valor novo na sessão ativa.
3. O iPad não lê nem manda nada antes do primeiro `clipboardSync` da sessão.
4. Desligado, o host para o polling e o envio em andamento, descarta o item incompleto e ignora `clipboardOffer` e `clipboardChunk` que ainda cheguem. O iPad faz o mesmo ao receber `clipboardSync(false)`.
5. Ao religar, o que foi copiado enquanto estava desligado não é enviado: os dois lados tomam o `changeCount` atual como base.

Detecção no Mac:

- Timer de 500 ms na main thread, só com sessão ativa e opção ligada. Ele lê só o `NSPasteboard.general.changeCount`. No começo da sessão o `changeCount` atual vira a base, e o que foi copiado com o iPad desconectado não vai.
- Quando o `changeCount` muda, o host lê o pasteboard. Item com algum tipo da lista de privacidade não sai do Mac, e o log registra só "concealed item skipped". Cópia de arquivo (`public.file-url`) também não sai.
- Texto (`public.utf8-plain-text`) ganha de imagem. PNG e JPEG vão como estão. Outro tipo de imagem (TIFF, HEIC) vira PNG com `NSBitmapImageRep`, numa fila `.utility`. PNG acima de 16 MiB tenta JPEG com qualidade 0,85. Se ainda passar do teto, ou se o texto passar de 4 MiB, o item não sai e o menu mostra o aviso até o próximo envio ou a troca de sessão.
- Lista de privacidade: `org.nspasteboard.ConcealedType`, `org.nspasteboard.TransientType`, `org.nspasteboard.AutoGeneratedType`, `com.agilebits.onepassword`, `de.petermaurer.TransientPasteboardType`, `com.typeit4me.clipping`, `Pasteboard generator type` e `net.antelle.keeweb`.
- Ao receber, o host limpa o pasteboard e grava o tipo recebido, mais TIFF para imagem e `org.nspasteboard.source` com o bundle id do host.

Detecção no iPad:

- O iPadOS mostra o aviso "SidePane colou de …" quando o app lê conteúdo copiado em outro app. Ler `changeCount`, `hasStrings` e `hasImages` não dispara o aviso.
- O iPad só lê o pasteboard quando a sessão abre, no primeiro `clipboardSync(true)`, e só se o `changeCount` for diferente do último tratado e houver texto ou imagem. Não há polling com o app aberto. Um `clipboardSync(true)` no meio da sessão só toma o `changeCount` atual como base.
- O último `changeCount` tratado fica em `UserDefaults` (`clipboardHandledChangeCount`), porque o `changeCount` do sistema sobrevive entre aberturas do app. Uma cópia feita antes de abrir o SidePane vai na primeira sessão.
- Ordem de leitura: texto, depois `public.png`, `public.jpeg` e, por fim, `image?.pngData()`. Tetos e JPEG de reserva iguais aos do Mac.
- Se a leitura voltar vazia (a pessoa negou em Ajustes › SidePane › Colar de Outros Apps), o `changeCount` fica marcado como tratado e o iPad avisa uma vez por execução.
- Ao receber, o iPad grava com `setItems(_:options: [.localOnly: true])`, para o item vindo do Mac não sair pela cópia universal.

Eco: `ClipboardEchoGuard` guarda o `changeCount` resultante de cada escrita (o detector ignora esse valor) e o SHA-256 de `kind` + bytes do último item mandado ou recebido. Um item novo com o mesmo digest não é mandado, o que cobre o caso em que a cópia universal entrega de novo ao Mac o mesmo conteúdo. O log mostra só o tipo e o tamanho em bytes, nunca o conteúdo.

## Telemetria e ajustes do Mac

O painel do iPad mostra o estado do stream e do Mac, deixa trocar alguns ajustes do host e lista os apps abertos. As mensagens só valem cifradas, na sessão autenticada. Todas pertencem à sessão `screen`: o host não manda `hostStats`, `hostSettings`, `appUsage` nem `appIcon` para uma sessão `trackpad`, e ignora `appUsageRequest` e `quitApp` vindos dela. O cliente também só manda esses pedidos quando o `role` é `screen`. `changeHostSetting`, `openMacSettings` e `forgetOtherDevices` só valem para a sessão ativa (a de tela). Uma mensagem de controle que o host não trata nessa fase fecha a conexão sem `bye`.

| Mensagem | Tipo | Sentido | Campos |
|---|---|---|---|
| `hostStats(stats)` | 35 | Mac → iPad | `HostStreamStats` (ver abaixo) |
| `hostSettings(settings)` | 36 | Mac → iPad | `HostSettings` (ver abaixo) |
| `changeHostSetting(change)` | 37 | iPad → Mac | `kind` (u8) e o valor |
| `openMacSettings(pane)` | 38 | iPad → Mac | `MacSettingsPane` (u8) |
| `appUsageRequest` | 39 | iPad → Mac | nenhum |
| `appUsage(apps)` | 40 | Mac → iPad | contagem (u8) e `AppUsage` repetido |
| `quitApp(pid)` | 41 | iPad → Mac | `pid` (i32) |
| `forgetOtherDevices` | 42 | iPad → Mac | nenhum |
| `appIcon(pid, icon)` | 43 | Mac → iPad | `pid` (i32) e PNG (u16 de tamanho + bytes) |

### `hostStats`

O host manda um `hostStats` a cada 2 s durante o stream (o mesmo intervalo das estatísticas do `VideoSender`). Os campos vão nesta ordem, em big-endian. `Float` vai como o `bitPattern` de 32 bits.

| Campo | Tipo no fio | Significado |
|---|---|---|
| `framesPerSecond` | Float | Frames enviados por segundo na janela |
| `targetFrameRate` | u8 | fps alvo do perfil e do degrau de qualidade atuais |
| `targetBitRate` | u32 | taxa alvo em bit/s, saturada em `UInt32.max` |
| `encodeP50Micros` | u32 | mediana da duração do encode, em µs |
| `encodeP95Micros` | u32 | p95 da duração do encode, em µs |
| `encoderSkipsPerSecond` | Float | frames que o encoder pulou por segundo |
| `retransmitPercent` | Float | datagramas retransmitidos sobre o total enviado, em % |
| `sendDropsPerSecond` | Float | frames descartados no envio por segundo |
| `macCPUPercent` | Float | uso de CPU do Mac inteiro, em % |
| `memoryUsedBytes` | u64 | memória em uso no Mac |
| `memoryTotalBytes` | u64 | memória física do Mac |
| `memoryPressure` | u8 | `MacMemoryPressure`: 0 `normal`, 1 `warning`, 2 `critical` |

Valor de `memoryPressure` fora de 0...2 é erro de decodificação (`ControlMessageError.unknownMemoryPressure`).
De onde o host tira os valores novos (`MacResourceSampler`):

- `macCPUPercent`: `host_statistics` com `HOST_CPU_LOAD_INFO`. O valor é a variação entre duas leituras seguidas: `(user + system + nice)` dividido pelo total de ticks, incluindo `idle`. Na primeira leitura da sessão, ou se o contador não avançou, vai 0.
- `memoryUsedBytes`: `host_statistics64` com `HOST_VM_INFO64`. Soma `internal_page_count` (menos `purgeable_count`), `wire_count` e `compressor_page_count`, vezes `vm_kernel_page_size`. Se a chamada falhar, vai 0.
- `memoryTotalBytes`: `ProcessInfo.physicalMemory`.
- `memoryPressure`: `sysctl kern.memorystatus_vm_pressure_level`. Nível 4 ou mais vira `critical`, nível 2 ou 3 vira `warning`, o resto (e falha na leitura) vira `normal`.

### Diagnóstico no cliente

O cliente monta um `PerformanceSample` com o último `hostStats` e a telemetria local (perda, decode, exibição) e calcula um `PerformanceDiagnosis` com três estágios: `mac`, `network` e `device`, cada um `good`, `warning` ou `critical`. Sem nenhum frame decodificado, o diagnóstico é `idle` (tudo `good`). Sem `hostStats` ainda, o estágio `mac` fica `good`. O estágio culpado é o pior nível, e no empate vale a ordem `network`, `mac`, `device`. O alerta só aparece depois de 3 s com o mesmo culpado (`PerformanceAlertTracker`) e só some depois de 3 s sem culpado.

O nível do estágio `mac` é o pior entre três causas:

| Causa (`MacPerformanceCause`) | `warning` | `critical` |
|---|---|---|
| `encoder` | pulos acima de 2% dos frames tentados, ou `encodeP50Micros` acima de 33,3 ms | pulos acima de 10%, ou `encodeP50Micros` acima de 50 ms |
| `cpu` | `macCPUPercent` ≥ 85 | `macCPUPercent` ≥ 95 |
| `memory` | `memoryPressure` = `warning` | `memoryPressure` = `critical` |

- A CPU só conta quando o vídeo sofre: `encoderSkipsPerSecond > 0` ou `framesPerSecond < targetFrameRate - 5`. Com o stream em dia, CPU alta não vira alerta.
- A memória não tem essa condição: a pressão do sistema já é o sinal.
- `macCause` devolve a causa de maior nível. No empate vale a ordem `encoder`, `memory`, `cpu`. Se nenhuma passa de `good`, devolve `encoder`.
- O painel mostra "CPU x% · RAM y%" quando `memoryTotalBytes` é maior que 0, com `y = memoryUsedBytes / memoryTotalBytes`.

### Ajustes do host

O host manda `hostSettings` para a sessão de tela:

1. logo depois do `clipboardSync` que segue o `hostDetails`;
2. quando um ajuste muda, no menu do Mac ou por `changeHostSetting` (desligar monitores, área de transferência, modo de qualidade);
3. depois de `forgetOtherDevices`;
4. quando o estado de AirDrop ou do Controle Universal muda no Mac. O host confere a cada `hostStats`.

Layout no fio de `hostSettings`: `36` · `silencesDisplays` bool · `sharesClipboard` bool · `quality` u8 · `isAirDropOn` bool · `isUniversalControlOn` bool · contagem u8 · nomes (cada um com u16 de tamanho + UTF-8).

| Campo | Significado |
|---|---|
| `silencesDisplays` | "Desligar monitores durante a sessão" ligado |
| `sharesClipboard` | área de transferência compartilhada ligada |
| `quality` | `VideoQualityMode`: 0 `auto`, 1 `smooth` (fluidez), 2 `sharp` (nitidez) |
| `isAirDropOn` | AirDrop não está em "Off" no `com.apple.sharingd` |
| `isUniversalControlOn` | o `Disable` de `com.apple.universalcontrol` não é verdadeiro |
| `otherDeviceNames` | nomes dos outros aparelhos pareados, ordenados, até 16, cada um cortado em 64 caracteres. O aparelho da própria sessão fica de fora |

Bool fora de 0 e 1 é `invalidBool`, `quality` desconhecido é `unknownQualityMode` e mais de 16 nomes é `tooManyDeviceNames`.

`changeHostSetting`: `37` · `kind` u8 · valor. O valor é um bool para `kind` 0 (`silencesDisplays`) e 1 (`sharesClipboard`), e um `VideoQualityMode` (u8) para `kind` 2 (`quality`). `kind` desconhecido é `unknownHostSettingKind`. O host aplica a mudança como se fosse feita no menu e devolve o `hostSettings` novo. Na mudança de `quality`, o host aplica o modo ao encoder da sessão na hora. O cliente já reflete o valor localmente antes da resposta.

`openMacSettings`: `38` · `MacSettingsPane` u8, com 0 `airDrop` e 1 `displays`. Valor desconhecido é `unknownMacSettingsPane`. O host abre o painel correspondente nos Ajustes do Sistema, na tela do Mac. O cliente usa quando o diagnóstico culpa AirDrop ou o Controle Universal.

`forgetOtherDevices`: o host apaga o pareamento de todos os aparelhos, menos o da sessão, fecha as sessões deles com `bye(closing)` e manda o `hostSettings` novo.

### Apps abertos no Mac

1. O iPad manda `appUsageRequest` quando a pessoa abre a lista de apps do Mac, e de novo para atualizar.
2. O host mede a CPU de cada app por 1 s (duas leituras de `proc_pid_rusage`, tempo de usuário mais sistema) e responde `appUsage`. Se já houver uma medição em andamento, o pedido é ignorado e não há resposta.
3. Entram só apps com `activationPolicy == .regular`, sem o próprio SidePane e sem o Finder, ordenados por CPU decrescente e limitados a 128.
4. Para cada app, `AppUsage` leva `pid` (i32), `name` (string), `cpuPercent` (Float, % de um núcleo, então passa de 100 com vários núcleos) e `memoryBytes` (u64, `ri_phys_footprint`).
5. O `name` é `localizedName`, ou o bundle ID, ou o `pid`, sem caracteres de controle nas pontas, e cortado em 128 bytes UTF-8 sem partir um scalar.

Layout no fio do `appUsage`: `40` · contagem u8 · para cada app: `pid` i32 · `name` (u16 + UTF-8) · `cpuPercent` Float · `memoryBytes` u64. Mais de 128 apps é `tooManyApps`, e nome que não é UTF-8 válido é `invalidUTF8`.

Ícones: depois do `appUsage`, o host manda um `appIcon` para cada app da lista que ainda não teve ícone enviado nessa sessão. Cada `pid` vai uma vez só por sessão. O ícone é um PNG quadrado de 64, 48 ou 32 px, o primeiro que cabe em 8 KB (8192 bytes). App sem ícone que caiba não gera `appIcon`. Layout: `43` · `pid` i32 · `icon` (u16 + bytes). Ícone maior que 8192 bytes é `appIconTooLarge`.

`quitApp(pid)`: `41` · `pid` i32. O host só atende se a sessão é de tela e o `pid` estava no último `appUsage` mandado para ela. Fora disso, ignora em silêncio. Atendendo, chama `NSRunningApplication.terminate()`, um pedido educado de encerramento: o app pode recusar ou abrir um diálogo de salvar. O cliente tira o app da lista local na hora, sem esperar confirmação.

## Portas e constantes

| Constante | Valor |
|---|---|
| Porta TCP de controle | 52360 |
| Intervalo de ping | 1 s |
| Intervalo mínimo entre frames-chave pedidos | 250 ms |
| Intervalo do `lossReport` | 1 s |
| Janela de pareamento | 120 s |
| Versão do protocolo (`protocolVersion`) | 27 |
| Prazo do `displayChanged` no iPad | 5 s |
| Prazo do handshake no host | 5 s |
| Sessão ociosa no host | 3 s |
| Espera para estacionar a tela extra depois de uma queda | 30 s |
| Tamanho aceito no `hello` | 640...8192 px por lado, par |
| Escala aceita no `hello` | 1...3 (o vídeo sai em 2x quando a escala é 3) |
| Porta UDP da câmera no Mac | qualquer, informada no `cameraOn` |
| Câmera do iPad | HEVC 1920×1080, 30 fps, 8 Mbps |
| Porta UDP do som no iPad | qualquer, informada no `audioStatus` |
| Som do Mac | Opus 48 kHz estéreo, 128 kbps, frames de 10 ms |
| Jitter buffer do som | começa em 40 ms, entre 20 e 100 ms |
| Porta UDP do mic no Mac | qualquer, informada no `micOn` |
| Mic do iPad | Opus 48 kHz mono (`micChannelCount` 1), 48 kbps, frames de 10 ms |
| Jitter buffer do mic | começa em 30 ms, entre 20 e 80 ms |
| UID do BlackHole | `BlackHole2ch_UID` |
| Apps por lista no `mediaUsage` | até 16 |
| Nome no `mediaUsage` | até 128 bytes UTF-8 |
| Pedaço da área de transferência | até 32 768 bytes |
| Intervalo entre pedaços | 10 ms na rede local, 40 ms no Tailscale |
| Teto da área de transferência | texto 4 MiB, imagem 16 MiB |
| Polling do pasteboard no Mac | 500 ms |
| Texto por mensagem `text` | 1...1024 bytes UTF-8 |
| Intervalo do `hostStats` | 2 s |
| Apps no `appUsage` | até 128, nome até 128 bytes UTF-8 |
| Ícone no `appIcon` | PNG de até 8 KB (8192 bytes) |
| Outros aparelhos no `hostSettings` | até 16, nome até 64 caracteres |
| Amostra de CPU por app | 1 s |
