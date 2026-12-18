<p align="center">
  <img src="docs/images/banner.pt-BR.png" alt="SidePane: o iPad como segunda tela do Mac, em qualquer rede" width="100%">
</p>

# SidePane

[English](README.md) · [Site](https://sidepane.aglv.dev)

O SidePane transforma o iPad numa segunda tela do Mac pela rede. Faz o que o Sidecar faz, mas sem Bluetooth, sem Handoff e sem o limite de uns 10 m. Funciona na mesma rede e, pelo Tailscale, em qualquer outro Wi-Fi.

O app do Mac cria uma tela virtual do tamanho do iPad, captura com ScreenCaptureKit, comprime com VideoToolbox e manda por UDP cifrado. O app do iPad decodifica em hardware e mostra cada frame assim que ele chega.

<p align="center">
  <img src="docs/images/ipad.png" alt="iPad mostrando a tela do Mac com o painel lateral do SidePane aberto: som, microfone e câmera, qualidade do vídeo, apps no Mac e o desempenho de cada etapa" width="720">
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

Fora de casa, a conexão vai pelo [Tailscale](https://tailscale.com), que precisa estar instalado e ligado nos dois aparelhos. A cada sessão o Mac manda ao iPad o próprio nome no Tailscale (`<mac>.<rede>.ts.net`). Depois de uma conexão em casa, o cartão do Mac aparece como "via Tailscale" em qualquer outra rede, sem digitar endereço. Pelo Tailscale o vídeo vai a 12 Mbps. Se o app cair para o Tailscale estando em casa (a rede local falhou por um instante), ele testa o caminho local a cada 10 s e, quando responde duas vezes seguidas, reconecta por ele e volta aos 40 Mbps. Se essa volta cair de novo no Tailscale em menos de 1 minuto, o intervalo do teste dobra, e depois de 3 tentativas assim ele fica no Tailscale até o fim da sessão. Para conectar fora de casa sem ter conectado em casa antes, use "Adicionar endereço" com o nome ou o IP `100.x` do Mac. Se o iPad já for pareado com esse Mac, ele reconhece o Mac pela chave e não pede pareamento de novo.

Quando há um Mac pareado só e ele está disponível, a lista conecta sozinha depois de 3 s. O botão mostra a contagem ("Conectar em 3") e uma barra que enche. Tocar ou arrastar em outro ponto da tela cancela a contagem. Durante a conexão, o botão mostra um indicador de progresso.

## Painel lateral

Toque com três dedos na tela para abrir ou fechar o painel lateral. No iPhone, segurar dois dedos parados por 0,7 s também abre (ver [iPhone](#iphone)). No topo ficam o logo do app, a imagem e o nome do Mac e por onde a conexão passa (cabo de rede, Wi-Fi ou Tailscale). Embaixo vêm as seções e o botão Desconectar:

- **Trackpad.** Desligado, No painel, Flutuante e, no iPad, iPhone. "No painel" fixa um trackpad no rodapé do painel. "Flutuante" fecha o painel e deixa um trackpad translúcido sobre a imagem, que muda de lugar pela alça e de tamanho pelo canto. "iPhone" transforma o iPhone no trackpad do iPad (ver [iPhone](#iphone)). Os gestos são os do trackpad do Mac: um dedo move o cursor, toque clica, toque com dois dedos é o clique secundário, dois dedos rolam e toque duplo e segura arrasta.
- **Tela.** "Teclado na tela", com o botão Abrir/Fechar, ou "Use o teclado físico" quando há um teclado conectado. No iPad, as chaves "Capa com ⌘ e ⌥ trocados" e "Girar com o iPad"; no iPhone, a chave "Mais espaço". "Capa com ⌘ e ⌥ trocados" serve para quem trocou Command e Option em Ajustes › Geral › Teclado › Teclado Físico › Teclas Modificadoras: o Mac recebe as teclas como estão impressas na capa, e o ⌘Tab passa a trocar de app no Mac.
- **Som, Microfone e Câmera.** Três grupos, cada um com a sua chave: "Som do Mac no iPad", "Microfone do iPad no Mac" e "Câmera do iPad no Mac" (no iPhone, com "iPhone" no nome). Desligado, o grupo mostra só a chave.
  - Som: "Tocar em" mostra onde o som do Mac toca no aparelho (iPad, AirPods Pro, fone, AirPlay) e abre o seletor de saída do sistema. "Tocando no Mac" lista os apps do Mac que tocam som agora ("Spotify e Safari") ou "Nada". Se um app toca numa saída que o SidePane não deixa muda, um aviso amarelo diz qual ("O Zoom também toca no Mac") e pede para escolher a saída "Mesmo do sistema" no app (ver [Som do Mac no iPad](#som-do-mac-no-ipad)).
  - Microfone: a linha "Microfone" escolhe qual microfone do aparelho vai para o Mac: o próprio, um fone com fio ou USB ou fones Bluetooth, como AirPods, com a nota "Bluetooth, qualidade de ligação". "Usado por" mostra os apps do Mac que gravam do iPad ("Zoom", "Zoom e Chrome") ou "Nenhum app". Se um app grava de outro microfone, um aviso amarelo diz qual ("O Zoom usa outro microfone", "Microfone em uso: Microfone do MacBook Pro."), com o botão "Usar o do iPad no Mac" (ver [Microfone do iPad no Mac](#microfone-do-ipad-no-mac)).
  - Câmera: a linha "Câmera" escolhe Frontal, Traseira ou, nos aparelhos com essa lente, Ultra-angular. A prévia ao vivo da câmera em 16:9 fica embaixo, e fora do grupo vem a dica "No app de vídeo, escolha OBS Virtual Camera.".
- **Mac.** Só aparece quando o Mac manda os ajustes dele. "Desligar monitores do Mac" (com o aviso "Só durante a sessão"), "Área de transferência compartilhada" e o seletor "Qualidade do vídeo" ficam sincronizados com o menu do Mac: mudar em um lado muda no outro. A qualidade tem três modos, e a nota embaixo do seletor explica o escolhido:
  - "Automática": ajusta sozinha conforme a rede e mostra a taxa de agora (por exemplo, "Hoje: 60 fps, 40 Mbps").
  - "Fluidez": mantém 60 fps e usa no máximo 15 Mbps. Bom para Wi-Fi fraco.
  - "Nitidez": mantém a imagem nítida (25 a 40 Mbps) e aceita cair para 30 fps.

  "Apps no Mac" abre uma lista de todos os apps abertos no Mac, com a CPU do último segundo e a memória ocupada, atualizada a cada 2 s. Tem busca por nome, ordenação por CPU, Memória ou Nome, o ícone de cada app e um botão "Fechar" que pede confirmação. Se o app tiver documento aberto, o macOS pede para salvar. "Esquecer outros aparelhos" apaga o pareamento dos outros aparelhos do Mac, depois de uma confirmação; este aparelho continua pareado. Sem outros aparelhos, a linha mostra "Nenhum outro aparelho pareado".
- **Desempenho.** Mostra em qual etapa o vídeo está perdendo tempo. Três cards, Mac, Rede e iPad, trazem o dado de cada etapa: o Mac mostra o p50 do encode, a rede mostra a perda e o iPad mostra o p50 do decode. O card do Mac tem ainda a linha "CPU · RAM" com o uso de CPU e de memória do Mac, que fica amarela a partir de 85% de CPU. Cada card tem um ponto colorido do estado da etapa e, quando a etapa é a culpada, ganha destaque. Abaixo vem o gráfico do atraso empilhado por etapa, com uma linha guia em 50 ms, uma faixa de fps com marcas vermelhas onde houve perda e a média recente de cada etapa. A janela é de 1 min ou de 5 min, à escolha.

  Quando uma etapa passa do limite, o painel mostra o título do problema, o que está acontecendo e uma dica. Sem problema, mostra "Tudo certo". Se mais de uma etapa estiver ruim, vale a pior; em empate, Rede vem antes de Mac e de iPad. Os limites:
  - Mac, encoder lento: encode com p50 acima de 33 ms ou mais de 2% dos quadros pulados (crítico a partir de 50 ms ou 10%).
  - Mac, sem CPU: CPU a partir de 85% (crítico a partir de 95%). Só conta quando o vídeo sofre, ou seja, há quadros pulados no encoder ou o fps está mais de 5 abaixo do alvo.
  - Mac, sem memória: pressão de memória "warning" ou "critical" no macOS.
  - Rede: perda acima de 1%, reenvio acima de 5% dos pacotes, mais de 1 descarte por segundo no envio, ou o Mac ter baixado o alvo abaixo de 60 fps (crítico com perda acima de 5% ou reenvio acima de 20%).
  - iPad: decode ou exibição com p95 acima de 16,7 ms, ou mais de 1 quadro descartado por segundo (crítico acima de 33 ms ou de 5 quadros por segundo).

  Com o painel fechado, o problema aparece como uma pílula no canto superior direito da tela ("Lento no Mac", "Mac sem CPU", "Mac sem memória", "Lento na rede" ou "Lento no iPad"). Ela aparece quando o problema dura 3 s e some depois de 3 s sem problema. Algumas dicas trazem um botão:
  - "Desligar Mais espaço": só quando a causa é o encoder e o iPhone está com "Mais espaço" ligado.
  - "Ver apps no Mac": abre a lista de apps já ordenada pela causa, por Memória quando falta memória e por CPU nos outros casos.
  - "Abrir ajustes no Mac": aparece nos problemas de rede quando o AirDrop ou o Controle Universal estão ligados no Mac. Abre na tela do Mac os Ajustes de AirDrop e Handoff, ou Monitores quando só o Controle Universal está ligado. Depois do toque, o botão vira "Ajustes aberto na tela do Mac".

## Teclado na tela

Sem teclado físico, o botão "Teclado na tela" do painel lateral abre o teclado do sistema por cima da imagem, sem mudar o tamanho da tela do Mac. Funciona no iPad e no iPhone. O que se digita vai para o Mac como texto, então o resultado não depende do layout de teclado configurado no Mac; return e backspace vão como teclas. Com teclado físico conectado, o painel mostra "Use o teclado físico" no lugar do botão.

## Girar o iPad

Ao girar o iPad, a tela do Mac gira junto: em retrato, o iPad Air 13" recebe 2048×2732 px (1024×1366 pt em HiDPI). O giro acontece dentro da sessão, sem reconectar. A câmera e o som continuam ligados, os monitores desligados continuam desligados, e o vídeo para por um instante até chegar o frame-chave no tamanho novo. O Mac usa a mesma tela virtual nas duas orientações, só trocando o modo. Conectar com o iPad já em retrato abre a tela direto em retrato.

Para não girar, desligue "Girar com o iPad" no painel lateral. A escolha fica guardada no iPad e vale para o app todo. Com o iPad em retrato, a câmera vai para o Mac recortada em 16:9.

O macOS reorganiza as janelas sozinho quando a tela muda de tamanho: encolhe as que não cabem e move as que saem da tela. Ao voltar para paisagem, o layout anterior não volta.

## iPhone

O mesmo app roda no iPhone (testado no iPhone 16 Pro Max), em paisagem quando mostra a tela. A tela do Mac ocupa o iPhone inteiro: o vídeo vai até as bordas, e o painel lateral, os botões e os avisos ficam dentro da área segura, longe da Dynamic Island e dos cantos arredondados. A ilha e os cantos cobrem um pedaço da tela do Mac (o canto do menu Apple, o relógio e uma faixa na lateral).

- **Escala.** No padrão, o Mac usa 956×440 pontos. O macOS só desenha em 2x, então o vídeo sai em 1912×880 e o iPhone amplia 1,5 vez. A opção "Mais espaço" passa a tela para 1434×660 pontos, com vídeo de 2868×1320 pixel a pixel: cabe mais coisa, com texto menor. Ela fica na seção "Tela" da lista de Macs e, durante a sessão, no painel lateral; a troca acontece sem reconectar.
- **Painel lateral.** Segure dois dedos parados na tela por 0,7 s (o iPhone vibra de leve) para abrir ou fechar o painel lateral. O toque com três dedos também funciona. Rolagem e pinça com dois dedos não abrem o painel, porque mexer os dedos antes de 0,7 s cancela o gesto.
- **Um aparelho por vez.** O Mac mostra a tela em um aparelho só. Conexão automática (a volta para o app, a reconexão depois de queda e a contagem de 3 s da lista) não tira a tela de outro aparelho: o iPhone mostra "O Mac está mostrando a tela no iPad." com os botões OK e Usar aqui. Tocar em Conectar ou em Usar aqui toma a tela. O aparelho que perdeu a tela volta para a lista com o aviso "O Mac passou a mostrar a tela em outro aparelho." e não reconecta sozinho.
- **Trackpad do iPad.** Com "iPhone" escolhido no seletor de trackpad do iPad, abrir o SidePane no iPhone liga o modo trackpad direto: a tela toda do iPhone vira trackpad, sem vídeo, em pé ou deitado, e o cursor anda pela tela do iPad e pelo monitor do Mac. Sem essa opção, o aviso de tela ocupada oferece Usar como trackpad. Toque com três dedos no iPhone ou outra opção no iPad encerra o modo.
- **Instalação.** Com conta gratuita, instale pelo Xcode nos dois aparelhos com o mesmo bundle id (`dev.aglv.sidepane`): conta um App ID só. O perfil vale 7 dias em cada aparelho, contados a partir da instalação nele, e a conta gratuita aceita até 3 apps por aparelho e 10 App IDs novos por semana. No iPhone, ligue o Modo de Desenvolvedor (Ajustes › Privacidade e Segurança) e confie no desenvolvedor em Ajustes › Geral › VPN e Gerenciamento de Dispositivos. Cada aparelho é pareado em separado no menu do Mac ("Parear iPad ou iPhone…").
- **Câmera.** "Câmera do iPhone no Mac" usa a câmera frontal, como no iPad. A lente fica do lado da ilha, então o enquadramento sai fora do centro. Quando o iPhone não está servindo de tela, a Câmera de Continuidade do macOS é uma alternativa melhor: usa a câmera traseira, com Center Stage e Mesa, sem OBS. As duas não funcionam juntas, porque a Continuidade toma o iPhone.
- **Teclado.** O teclado na tela funciona como no iPad, e um teclado Bluetooth pareado com o iPhone também.
- **Taxa de quadros.** A tela virtual roda a 60 Hz, então o iPhone não recebe 120 Hz.

## Câmera do iPad no Mac

A câmera do iPad pode virar a webcam do Mac pelo OBS. Ligue em "Ligar câmera do iPad" no menu do Mac ou na chave "Câmera do iPad no Mac" do painel lateral; com a câmera ligada, o painel mostra uma prévia dela em 16:9. O iPad comprime a câmera em HEVC 1920×1080 a 30 fps e manda cifrada para o Mac.

Abaixo da chave, o seletor troca a câmera ao vivo, sem desligar: Frontal, Traseira e, só nos aparelhos com essa lente, Ultra-angular. O iPad lembra a escolha. A prévia sai espelhada com a frontal e sem espelho com a traseira, e o vídeo que vai para o Mac continua em 1920×1080. Embaixo do seletor fica a dica "No app de vídeo, escolha OBS Virtual Camera.". O painel não diz se algum app está usando a câmera: o próprio OBS mantém a câmera virtual ativa, e o macOS não separa esse uso do uso por um app.

O Mac não abre janela nem decodifica o vídeo. Ele repassa o HEVC como MPEG-TS por UDP para `udp://127.0.0.1:52370` e, com a câmera ligada, pede um keyframe a cada 2 s, para o OBS conseguir abrir o stream a qualquer momento. O OBS lê esse stream numa Fonte de Mídia e o entrega aos apps de vídeo pela Câmera Virtual; no Zoom, no Meet ou em qualquer outro app, escolha a câmera "OBS Virtual Camera".

Com o OBS instalado e fechado, o host liga o servidor WebSocket do OBS (porta 4455, com a senha do próprio OBS; se não houver senha, ele cria uma) e abre o OBS quando a câmera liga. Pelo WebSocket, o host usa a coleção de cenas "SidePane", criando-a na primeira vez, com a cena "Câmera do iPad" e a Fonte de Mídia "Vídeo da câmera do iPad", que lê o stream local sem buffer e com análise inicial curta, e liga a Câmera Virtual. A fonte "Janela da câmera do iPad" de versões anteriores é renomeada e, se ainda for captura de janela, trocada pela Fonte de Mídia. Se o OBS já estiver aberto na coleção "SidePane", o host só ajusta a fonte e liga a Câmera Virtual. Aberto em outra coleção ou com o WebSocket desligado, o host não mexe nele. Quando a câmera desliga, o host desliga a Câmera Virtual e fecha o OBS se foi ele que o abriu; o OBS que você abriu continua aberto. O servidor WebSocket do OBS escuta em todas as interfaces de rede, protegido pela senha.

Na primeira vez, o iPad pede permissão de câmera. Se ela for negada, o iPad avisa na tela e o menu do Mac mostra o erro; para liberar, vá em Ajustes › Privacidade e Segurança › Câmera no iPad. A câmera só funciona com o SidePane aberto no iPad e não volta sozinha depois de uma reconexão.

## Som do Mac no iPad

O som do Mac toca no iPad, junto com a imagem. Ele liga sozinho quando o vídeo começa e pode ser desligado no item "Som no iPad" do menu do Mac ou na chave "Som do Mac no iPad" do painel lateral. O iPad lembra a escolha e a aplica nas próximas conexões.

O host captura o som do sistema pelo ScreenCaptureKit, comprime em Opus a 128 kbps em pacotes de 10 ms e manda cifrado por UDP. O iPad guarda uns 40 ms de som antes de tocar, para absorver a variação da rede, e ajusta essa folga sozinho. Pacote perdido vira um trecho curto que some aos poucos, sem estalo.

Enquanto o som vai para o iPad, o Mac fica mudo: o host liga o mudo da saída de som padrão, ou zera o volume se ela não tiver mudo. O som volta ao que era quando o som do iPad desliga, quando o iPad desconecta ou quando o host fecha. Se o host cair sem restaurar, ele restaura ao abrir de novo. Algumas saídas não aceitam nem mudo nem volume, como monitor ligado por HDMI ou DisplayPort; nesse caso o som vai para o iPad assim mesmo, toca também no Mac, e o menu mostra um aviso.

Com o som ligado, a linha "Tocar em" do painel mostra a saída do aparelho (o próprio iPad, AirPods, fone ou AirPlay); tocar nela abre o seletor de saída do sistema, o único jeito que o iOS dá para trocar. A linha "Tocando no Mac" mostra os apps do Mac que estão com som saindo, pelo Core Audio (macOS 14 ou mais novo), atualizada a cada 2 s. O host só deixa muda a saída padrão do Mac: um app com outra saída escolhida (por exemplo, o Zoom com "Alto-falante do MacBook Pro") continua tocando no Mac, e o painel mostra o aviso amarelo "O Zoom também toca no Mac" com o nome do dispositivo e a dica de escolher "Mesmo do sistema" no app. Dispositivos virtuais, como o BlackHole, não geram aviso, porque não saem no Mac.

Os botões de volume do iPad (ou do iPhone) e as teclas de volume da capa de teclado acompanham o som. Com "Som do Mac no iPad" ligado, eles mudam só o volume do iPad, e o Mac continua mudo. Com a chave desligada, o volume do iPad fica parado no meio e cada toque vai para o Mac como tecla de volume.

## Microfone do iPad no Mac

O microfone do iPad (ou do iPhone) pode ser o microfone do Mac em chamadas. O SidePane não tem driver de áudio próprio: o host toca o microfone no BlackHole 2ch, um dispositivo de áudio virtual. Instale uma vez com `brew install blackhole-2ch` (se o item do microfone não habilitar no menu do Mac depois da instalação, espere alguns segundos ou reinicie o Core Audio). Depois, no Zoom, no Meet, no FaceTime ou em qualquer outro app, escolha "BlackHole 2ch" como microfone.

Ligue em "Ligar microfone do iPad" no menu do Mac ou na chave "Microfone do iPad no Mac" do painel lateral. Sem o BlackHole, o item do menu fica desabilitado, o menu mostra o comando de instalação com um botão que copia o comando, e o iPad mostra um aviso ao tentar ligar. O iPad manda a voz em Opus mono a 48 kbps, em pacotes de 10 ms, cifrada por UDP, e o Mac guarda uns 30 ms antes de tocar no BlackHole. A saída padrão do Mac não muda, a entrada padrão só muda quando você toca em "Usar o do iPad no Mac", e o Mac não pede permissão de microfone.

Com o microfone ligado, a linha "Microfone" do painel escolhe qual microfone do aparelho vai para o Mac. A lista traz os que o aparelho tem no momento: o embutido (com o nome "iPad" ou "iPhone"), fone com fio ou USB e fones Bluetooth, como AirPods. Bluetooth vai em qualidade de ligação, e a nota embaixo do nome avisa. O aparelho lembra a escolha e volta para o microfone embutido se o escolhido sumir.

Embaixo, a linha "Usado por" mostra quais apps do Mac gravam do BlackHole 2ch ("Zoom", "Zoom e Chrome") ou "Nenhum app". Se um app grava de outro microfone com o do iPad ligado, aparece o aviso amarelo "O Zoom usa outro microfone", com "Microfone em uso: Microfone do MacBook Pro.". Quando o microfone padrão do Mac não é o BlackHole, o aviso traz o botão "Usar o do iPad no Mac", que torna o BlackHole 2ch o microfone padrão; os apps que seguem o microfone do sistema passam a ouvir o iPad, e quem tem outro microfone escolhido precisa trocar no próprio app para BlackHole 2ch. Se o padrão já for o BlackHole, o aviso termina com "No Zoom, escolha BlackHole 2ch." e não tem botão. O Mac descobre quem grava de qual microfone pelo Core Audio (macOS 14 ou mais novo) e atualiza o painel a cada 2 s.

Com o microfone ligado, o iPad usa o processamento de voz (cancelamento de eco) no mesmo engine de áudio que toca o som do Mac, para a outra ponta da chamada não ouvir a própria voz voltando pelo alto-falante do iPad. O som do Mac no iPad falha por um instante quando o microfone liga ou desliga. Na primeira vez, o iPad pede permissão de microfone; se ela for negada, libere em Ajustes › Privacidade e Segurança › Microfone. O microfone só funciona com o SidePane aberto no iPad e não volta sozinho depois de uma reconexão. Se a saída padrão do Mac for o próprio BlackHole, o menu pede para escolher outra saída, para o som do Mac não ir para o microfone dos apps.

## Segurança

- **Pareamento.** Troca de chaves Curve25519 com commit-then-reveal: o iPad se compromete com o nonce dele antes de ver o do Mac, então um intermediário não consegue escolher um valor que faça os dois códigos de 6 dígitos baterem. Os dois lados mostram o mesmo código e você confirma nos dois.
- **Sessão.** O HKDF gera uma chave por sentido no controle e uma por sentido no vídeo (a tela do Mac desce com uma, a câmera do iPad sobe com a outra), além de uma por sentido para o áudio (o som do Mac e o microfone do iPad). Toda mensagem de controle e todo datagrama de vídeo e de som vão selados com AES-GCM, com nonce de contador de 64 bits. No controle, o contador precisa ser estritamente crescente; no vídeo e no som, há uma replay window de 64 pacotes.
- **Sem vídeo antes da autenticação.** O host só começa a mandar vídeo depois de abrir a primeira mensagem cifrada do cliente.
- As chaves ficam no Keychain dos dois aparelhos. Aparelho não pareado recebe `bye` e é desconectado.

## Instalar

No Mac:

1. Baixe o zip do app em [github.com/adrianogl/sidepane/releases/latest](https://github.com/adrianogl/sidepane/releases/latest) e arraste o SidePane Host para Aplicativos.
2. Abra o app. Na primeira vez, o macOS bloqueia, porque o app ainda não é notarizado: vá em Ajustes do Sistema › Privacidade e Segurança e clique em Abrir Mesmo Assim.
3. Permita Gravação de Tela e Acessibilidade (ver [Permissões](#permissões)).
4. Clique no ícone da barra de menus e em "Parear iPad ou iPhone…".

No iPad ou no iPhone, instale pelo Xcode (ver [Build](#build) e [iPhone](#iphone)).

Opcionais: o OBS leva a câmera do iPad para os apps de vídeo (ver [Câmera do iPad no Mac](#câmera-do-ipad-no-mac)) e o BlackHole leva o microfone (ver [Microfone do iPad no Mac](#microfone-do-ipad-no-mac)).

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
| Cliente | `-showTelemetryHUD YES` | Abre a tela de stream com o painel lateral aberto e as medidas de desempenho zeradas, sem host (só em build debug) |
| Cliente | `-mockHostList <pasta>` | Mostra quatro Macs de exemplo na lista, com as imagens PNG da pasta, sem rede (só em build debug) |
| Cliente | `-mockHostCount <n>` | Com `-mockHostList`, mostra só os primeiros `n` Macs; `0` mostra a lista vazia |
| Cliente | `-performancePreview YES` | Abre uma tela com a seção Desempenho em vários cenários de exemplo e a pílula de aviso, sem host (só em build debug) |
| Cliente | `-keyboardPreview YES` | Abre o teclado na tela e grava `keyboard-reference.png` e `keyboard-dictating.png` na pasta temporária do app (só em build debug) |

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

- No macOS 27.2, um `CGVirtualDisplay` nunca é removido. A tela continua lá depois de soltar o objeto, de fechar o host, de desligá-la (`SLSConfigureDisplayEnabled`) e de tentar espelhá-la ou movê-la, e a reconfiguração falha com o erro 1014. Encerrar a sessão do Mac limpa essas telas. O host reaproveita a tela que já criou para cada tamanho de iPad, então reconectar não cria outra, mas cada vez que o host abre pode ficar uma tela a mais. Criar uma tela com um serial ainda em uso falha, então o host usa o primeiro serial livre de 1 a 8. Assim o macOS não registra uma tela nova (e um perfil de cor novo) a cada abertura. O host desliga as telas virtuais que não estão em uso e guarda o tamanho do último iPad, para abrir já com a tela certa. Pelo mesmo motivo, ao fim da sessão o host desliga a tela extra em vez de removê-la: na hora, quando a pessoa toca em Desconectar no iPad, ou 30 s depois de uma queda ou de o app ir para o fundo, se o iPad não voltar antes. Na próxima conexão a mesma tela volta ligada, e o menu do Mac mostra "Aguardando o iPad ou o iPhone" nesse meio tempo. O host já abre com a tela estacionada, e a primeira conexão cria a tela.
- Com Cursor e Teclado (Controle Universal), AirDrop ou Receptor AirPlay ligados, o Wi-Fi do iPad sai do canal do roteador para o AWDL e perde cerca de 25% dos pacotes, a qualquer taxa. Desligue o Cursor e Teclado no iPad (Ajustes › Geral › AirPlay e Continuidade) e no Mac, o AirDrop nos dois e o Receptor AirPlay no Mac. O Handoff sozinho não afeta. O painel lateral detecta AirDrop e Controle Universal ligados no Mac, mostra o aviso na seção Desempenho e oferece o botão "Abrir ajustes no Mac".
- Com "Desligar monitores durante a sessão" ligado no menu (padrão), o host desliga os outros monitores quando o iPad conecta e torna a tela do iPad a principal. Ele religa os monitores quando o iPad desconecta, ao sair do app e ao receber SIGTERM, SIGINT ou SIGHUP. Se o host travar ou levar SIGKILL com o iPad conectado, os monitores ficam desligados: abra o SidePane Host de novo (ele religa ao abrir) ou desconecte e reconecte o cabo do monitor.
- Ao girar o iPad, o macOS reorganiza as janelas da tela do iPad (encolhe e move as que não cabem) e não restaura o layout ao voltar. O SidePane não salva posição de janela.
- `CGVirtualDisplay` é API privada, então o app do Mac não pode ir para a Mac App Store.
