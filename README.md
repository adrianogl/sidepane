<p align="center">
  <img src="docs/images/banner.png" alt="SidePane: iPad as a second Mac display, over any network" width="100%">
</p>

# SidePane

[Português](README.pt-BR.md) · [Site](https://sidepane.aglv.dev)

SidePane turns an iPad into a second display for a Mac over the network. It does what Sidecar does without Bluetooth, Handoff or the 10 m range limit. It works on the same network and, through Tailscale, from any other Wi-Fi.

The Mac app creates a virtual display the size of the iPad, captures it with ScreenCaptureKit, encodes it with VideoToolbox and sends it over encrypted UDP. The iPad app decodes it in hardware and shows each frame as soon as it arrives.

<p align="center">
  <img src="docs/images/ipad.png" alt="iPad showing the Mac screen with the SidePane side panel open: sound, microphone and camera, video quality, apps on the Mac and the performance of each stage" width="720">
</p>

> **Status: prototype in daily use.** Virtual display, touch, the keyboard and trackpad cover, the menu bar and reconnection work on a real iPad. Use away from home over a phone hotspot is still being validated.

## Latency

Latency is the main design goal. The target is **under 35 ms** from the Mac's screen to the iPad's.

Measured on a Mac mini M4 with a 13" iPad over home Wi-Fi, with continuous animation on screen (testufo.com), for 1 minute:

| Metric | Value |
| --- | --- |
| Virtual display | 3180×2384, HEVC at 40 Mbps |
| fps on the iPad | 60.0 |
| Encode | p50 ~12 ms, p95 ~14 ms |
| Hardware decode | p50 ~3.8 ms |
| **Capture → display** | **p50 13.9 ms, p95 16.0 ms** |
| Loss | 0 |

These numbers depend on AWDL being off (see [Known issues](#known-issues)).

Measured with the synthetic source and the client in the iPad simulator on the same machine (loopback, so no Wi-Fi):

| Stage | p50 |
| --- | --- |
| HEVC encode, 2732×2048, 40 Mbps CBR | ~9.4 ms |
| Seal, packetize, reassemble, open | 0.12 ms |
| Hardware decode | ~1.7 ms |
| **Capture → display** | **16.6 ms** (p95 17.8 ms) |

The encoder is the slowest stage.

Rules the code follows on the frame path:

- No pixel copies. Capture, encode and decode all work on IOSurface-backed buffers.
- Frames are decoded in order from a short queue. A full queue is flushed and a keyframe is requested.
- No periodic keyframes. Keyframes go out at the start and on request after loss.
- Video queues run at `userInteractive` QoS, and large frames are paced in a few bursts so they don't overflow the Wi-Fi buffer.
- Performance tests run in release builds and fail when a budget is exceeded.

## Architecture

```
Mac (SidePaneHost)                                    iPad (SidePane)
CGVirtualDisplay at the iPad's native size @ 60 Hz
  → ScreenCaptureKit (420v, IOSurface)
  → VideoToolbox HEVC, constant bit rate
  → Annex B → packetize (1200 B) → AES-GCM  ── UDP ──→ open → reassemble → VTDecompressionSession
                                                        → AVSampleBufferDisplayLayer
TCP :52360  ←── pairing, hello, ping/pong, keyframe requests, input ──→
Bonjour _sidepane._tcp (TXT pk = host key fingerprint, wired = Ethernet IP, model)
```

| Folder | What's in it |
| --- | --- |
| `Host/` | macOS menu bar app: virtual display, capture, encoder, server, pairing, Keychain |
| `Client/` | iPadOS app: discovery, connection, decoder, stream view, pairing |
| `Packages/SidePaneKit/` | Shared Swift 6 package: wire format, packetizer, crypto, clock sync, gesture classifier |
| `docs/protocolo.md` | The session contract between host and client (Portuguese) |
| `docs/identidade/` | Icon layers, menu bar symbols and the visual identity spec |
| `site/` | Landing page, deployed to Cloudflare with `wrangler.jsonc` |

## Connecting

On the same network, the iPad finds the Mac over Bonjour. If the Mac is on Ethernet and its IP is in the same subnet as the iPad's Wi-Fi, the iPad connects straight to that IP and falls back to the Bonjour address if it can't.

Away from home, the connection goes over [Tailscale](https://tailscale.com), which has to be installed and on in both devices. On every session the Mac sends the iPad its Tailscale name (`<mac>.<tailnet>.ts.net`). After one connection at home, the Mac's card shows "via Tailscale" on any other network, with no address to type. Over Tailscale, video runs at 12 Mbps. If the app falls back to Tailscale while at home (the local network failed for a moment), it tests the local path every 10 s and, once it answers twice in a row, reconnects through it and goes back to 40 Mbps. If that return falls back to Tailscale again within a minute, the test interval doubles, and after 3 such tries it stays on Tailscale until the session ends. To connect away from home without having connected at home first, use "Adicionar endereço" with the Mac's name or `100.x` IP. If the iPad is already paired with that Mac, it recognizes the Mac by its key and doesn't ask to pair again.

When only one Mac is paired and it's available, the list connects on its own after 3 s. The button shows the countdown ("Conectar em 3") and a bar that fills up. Tapping or dragging anywhere else on the screen cancels it. While connecting, the button shows a progress spinner.

## Side panel

Tap the screen with three fingers to open or close the side panel. On the iPhone, holding two fingers still for 0.7 s also opens it (see [iPhone](#iphone)). The top shows the app logo, the Mac's picture and name, and how the connection runs (Ethernet, Wi-Fi or Tailscale). Below that come the sections and the Desconectar button:

- **Trackpad.** Desligado, No painel, Flutuante and, on the iPad, iPhone. "No painel" pins a trackpad to the bottom of the panel. "Flutuante" closes the panel and leaves a translucent trackpad over the picture, moved by its handle and resized by its corner. "iPhone" turns the iPhone into the iPad's trackpad (see [iPhone](#iphone)). Gestures match the Mac trackpad: one finger moves the pointer, a tap clicks, a two-finger tap is a secondary click, two fingers scroll, and double-tap and hold drags.
- **Tela.** "Teclado na tela", with an Abrir/Fechar button, or "Use o teclado físico" when a keyboard is attached. On the iPad, the "Capa com ⌘ e ⌥ trocados" and "Girar com o iPad" switches; on the iPhone, the "Mais espaço" switch. "Capa com ⌘ e ⌥ trocados" is for those who swapped Command and Option in Settings › General › Keyboard › Hardware Keyboard › Modifier Keys: the Mac receives the keys as printed on the cover, and ⌘Tab switches apps on the Mac.
- **Som, Microfone and Câmera.** Three groups, each with its own switch: "Som do Mac no iPad", "Microfone do iPad no Mac" and "Câmera do iPad no Mac" (on the iPhone, they say "iPhone"). When off, a group shows only its switch.
  - Sound: "Tocar em" shows where the Mac sound plays on the device (iPad, AirPods Pro, headphones, AirPlay) and opens the system output picker. "Tocando no Mac" lists the Mac apps playing sound right now ("Spotify e Safari") or "Nada". If an app plays on an output SidePane doesn't mute, a yellow notice names it ("O Zoom também toca no Mac") and asks you to pick the "Mesmo do sistema" output in that app (see [Mac sound on the iPad](#mac-sound-on-the-ipad)).
  - Microphone: the "Microfone" row picks which of the device's microphones goes to the Mac: the built-in one, a wired or USB headset, or Bluetooth headphones such as AirPods, with the note "Bluetooth, qualidade de ligação". "Usado por" shows the Mac apps recording from the iPad ("Zoom", "Zoom e Chrome") or "Nenhum app". If an app records from another microphone, a yellow notice names it ("O Zoom usa outro microfone", "Microfone em uso: Microfone do MacBook Pro."), with the "Usar o do iPad no Mac" button (see [iPad microphone on the Mac](#ipad-microphone-on-the-mac)).
  - Camera: the "Câmera" row picks Frontal, Traseira or, on devices with that lens, Ultra-angular. The live 16:9 camera preview sits below it, and the hint "No app de vídeo, escolha OBS Virtual Camera." comes under the group.
- **Mac.** Only shows up when the Mac sends its settings. "Desligar monitores do Mac" (with the "Só durante a sessão" note), "Área de transferência compartilhada" and the "Qualidade do vídeo" selector stay in sync with the Mac menu: changing one side changes the other. Quality has three modes, and the note under the selector explains the chosen one:
  - "Automática": adjusts by itself to the network and shows the current rate (for example, "Hoje: 60 fps, 40 Mbps").
  - "Fluidez": keeps 60 fps and uses at most 15 Mbps. Good for weak Wi-Fi.
  - "Nitidez": keeps the picture sharp (25 to 40 Mbps) and accepts dropping to 30 fps.

  "Apps no Mac" opens a list of every app open on the Mac, with the CPU of the last second and the memory in use, refreshed every 2 s. It has search by name, sorting by CPU, Memória or Nome, each app's icon and a "Fechar" button that asks for confirmation. If the app has an open document, macOS asks to save. "Esquecer outros aparelhos" removes the pairing of the Mac's other devices, after a confirmation; this device stays paired. With no other devices, the row reads "Nenhum outro aparelho pareado".
- **Desempenho.** Shows which stage is costing the video time. Three cards, Mac, Rede and iPad, show each stage's data: the Mac shows the encode p50, the network shows loss and the iPad shows the decode p50. The Mac card also has a "CPU · RAM" line with the Mac's CPU and memory use, which turns yellow from 85% CPU. Each card has a colored dot for the stage's state and, when the stage is the culprit, it is highlighted. Below comes the delay chart stacked by stage, with a guide line at 50 ms, an fps strip with red marks where there was loss, and each stage's recent average. The window is 1 min or 5 min, your choice.

  When a stage crosses its limit, the panel shows the problem's title, what is happening and a tip. With no problem, it shows "Tudo certo". If more than one stage is bad, the worst one wins; on a tie, Rede comes before Mac and iPad. The limits:
  - Mac, slow encoder: encode p50 above 33 ms or more than 2% of frames skipped (critical from 50 ms or 10%).
  - Mac, out of CPU: CPU from 85% (critical from 95%). It only counts when the video suffers, meaning the encoder is skipping frames or fps is more than 5 below the target.
  - Mac, out of memory: macOS memory pressure at "warning" or "critical".
  - Network: loss above 1%, retransmits above 5% of packets, more than 1 send drop per second, or the Mac having lowered the target below 60 fps (critical with loss above 5% or retransmits above 20%).
  - iPad: decode or display p95 above 16.7 ms, or more than 1 dropped frame per second (critical above 33 ms or 5 frames per second).

  With the panel closed, the problem shows up as a pill in the top right corner of the screen ("Lento no Mac", "Mac sem CPU", "Mac sem memória", "Lento na rede" or "Lento no iPad"). It appears once the problem lasts 3 s and goes away after 3 s without one. Some tips come with a button:
  - "Desligar Mais espaço": only when the cause is the encoder and the iPhone has "Mais espaço" on.
  - "Ver apps no Mac": opens the app list already sorted by the cause, by Memória when memory is short and by CPU otherwise.
  - "Abrir ajustes no Mac": shows up on network problems when AirDrop or Universal Control is on at the Mac. It opens the AirDrop & Handoff settings on the Mac screen, or Displays when only Universal Control is on. After the tap, the button turns into "Ajustes aberto na tela do Mac".

## On-screen keyboard

Without a hardware keyboard, the "Teclado na tela" button in the side panel opens the system keyboard over the picture, without resizing the Mac screen. It works on both iPad and iPhone. What you type goes to the Mac as text, so the result doesn't depend on the Mac's keyboard layout; return and backspace go as keys. With a hardware keyboard attached, the panel shows "Use o teclado físico" instead of the button.

## Rotating the iPad

When the iPad rotates, the Mac screen rotates with it: in portrait, the 13" iPad Air gets 2048×2732 px (1024×1366 pt in HiDPI). Rotation happens inside the session, without reconnecting. Camera and sound stay on, monitors that were off stay off, and video pauses briefly until the keyframe at the new size arrives. The Mac keeps the same virtual display for both orientations and only switches its mode. Connecting with the iPad already in portrait opens the screen in portrait.

To stop rotating, turn off "Girar com o iPad" in the side panel. The choice is saved on the iPad and applies to the whole app. With the iPad in portrait, the camera is cropped to 16:9 before it goes to the Mac.

macOS rearranges windows on its own when the screen changes size: it shrinks the ones that don't fit and moves the ones that fall off the screen. Going back to landscape doesn't bring the previous layout back.

## iPhone

The same app runs on the iPhone (tested on an iPhone 16 Pro Max), in landscape when it shows the screen. The Mac screen fills the whole iPhone: the video reaches the edges, while the side panel, buttons and notices stay inside the safe area, clear of the Dynamic Island and the rounded corners. The island and the corners do cover part of the Mac screen (the Apple menu corner, the clock and a strip on one side).

- **Scale.** By default the Mac uses 956×440 points. macOS only draws at 2x, so the video goes out at 1912×880 and the iPhone scales it up 1.5x. The "Mais espaço" option switches the screen to 1434×660 points, with a pixel-for-pixel 2868×1320 video: more fits, with smaller text. It lives in the "Tela" section of the Mac list and, during a session, in the side panel; switching happens without reconnecting.
- **Side panel.** Hold two fingers still on the screen for 0.7 s (the iPhone gives a light tap) to open or close the side panel. The three-finger tap also works. Two-finger scrolling and pinching don't open the panel, because moving the fingers before 0.7 s cancels the gesture.
- **iPad trackpad.** With "iPhone" picked in the iPad's trackpad selector, opening SidePane on the iPhone goes straight into trackpad mode: the whole iPhone screen is a trackpad, with no video, in portrait or landscape, and the pointer moves across the iPad screen and the Mac monitor. Without that option, the busy notice offers Usar como trackpad. A three-finger tap on the iPhone, or another option on the iPad, ends the mode.
- **One device at a time.** The Mac shows its screen on one device only. An automatic connection (coming back to the app, reconnecting after a drop, or the list's 3 s countdown) doesn't take the screen from another device: the iPhone shows "O Mac está mostrando a tela no iPad." with OK and Usar aqui buttons. Tapping Conectar or Usar aqui takes the screen over. The device that lost it goes back to the list with the notice "O Mac passou a mostrar a tela em outro aparelho." and doesn't reconnect on its own.
- **Installing.** With a free account, install from Xcode on both devices with the same bundle id (`dev.aglv.sidepane`), which counts as a single App ID. The profile lasts 7 days on each device, counted from the install on that device, and a free account allows up to 3 apps per device and 10 new App IDs per week. On the iPhone, turn on Developer Mode (Settings › Privacy & Security) and trust the developer in Settings › General › VPN & Device Management. Each device is paired separately from the Mac menu ("Parear iPad ou iPhone…").
- **Camera.** "Câmera do iPhone no Mac" uses the front camera, like on the iPad. The lens sits on the island side, so the framing is off-center. When the iPhone isn't acting as a display, macOS Continuity Camera is a better option: it uses the rear camera, with Center Stage and Desk View, and no OBS. The two don't work together, because Continuity takes over the iPhone.
- **Keyboard.** The on-screen keyboard works as it does on the iPad, and so does a Bluetooth keyboard paired with the iPhone.
- **Frame rate.** The virtual display runs at 60 Hz, so the iPhone doesn't get 120 Hz.

## iPad camera on the Mac

The iPad's camera can become the Mac's webcam through OBS. Turn it on with "Ligar câmera do iPad" in the Mac menu or with the "Câmera do iPad no Mac" switch in the side panel; while the camera is on, the panel shows a 16:9 preview of it. The iPad compresses the camera to HEVC 1920×1080 at 30 fps and sends it encrypted to the Mac.

Below the switch, the selector changes the camera live, without turning it off: Frontal (front), Traseira (back) and, only on devices with that lens, Ultra-angular (ultra wide). The iPad remembers the choice. The preview is mirrored with the front camera and not mirrored with the back one, and the video sent to the Mac stays 1920×1080. Under the selector sits the hint "No app de vídeo, escolha OBS Virtual Camera." (pick OBS Virtual Camera in your video app). The panel doesn't say whether an app is using the camera: OBS itself keeps the virtual camera active, and macOS can't tell that apart from an app using it.

The Mac opens no window and doesn't decode the video. It forwards the HEVC as MPEG-TS over UDP to `udp://127.0.0.1:52370` and, while the camera is on, asks for a keyframe every 2 s so OBS can open the stream at any moment. OBS reads that stream in a Media Source and hands it to video apps through its Virtual Camera; in Zoom, Meet or any other app, pick the "OBS Virtual Camera" camera.

If OBS is installed and closed, the host turns on OBS's WebSocket server (port 4455, with OBS's own password; if there is none, it creates one) and opens OBS when the camera turns on. Over the WebSocket, the host uses the "SidePane" scene collection, creating it the first time, with a "Câmera do iPad" scene and the "Vídeo da câmera do iPad" Media Source, which reads the local stream with no buffering and a short initial probe, and starts the Virtual Camera. The "Janela da câmera do iPad" source from earlier versions is renamed and, if it is still a window capture, replaced by the Media Source. If OBS is already open on the "SidePane" collection, the host only adjusts the source and starts the Virtual Camera. If it is open on another collection or with the WebSocket off, the host leaves it alone. When the camera turns off, the host turns off the Virtual Camera and closes OBS if it was the one that opened it; an OBS you opened yourself stays open. OBS's WebSocket server listens on every network interface, protected by the password.

The first time, the iPad asks for camera permission. If it's denied, the iPad shows a notice and the Mac menu shows the error; to allow it, go to Settings › Privacy & Security › Camera on the iPad. The camera only works with SidePane open on the iPad and doesn't come back on its own after a reconnect.

## Mac sound on the iPad

The Mac's sound plays on the iPad, in step with the picture. It turns on by itself when the video starts and can be turned off with "Som no iPad" in the Mac menu or with the "Som do Mac no iPad" switch in the side panel. The iPad remembers the choice and applies it on the next connections.

The host captures system audio with ScreenCaptureKit, compresses it to Opus at 128 kbps in 10 ms packets and sends it encrypted over UDP. The iPad holds about 40 ms of audio before playing, to absorb network jitter, and adjusts that margin on its own. A lost packet becomes a short fade-out instead of a click.

While the sound goes to the iPad, the Mac stays silent: the host mutes the default output, or sets its volume to zero if it has no mute. The previous state comes back when the iPad sound turns off, when the iPad disconnects or when the host quits. If the host crashes without restoring, it restores on the next launch. Some outputs accept neither mute nor volume, such as a monitor on HDMI or DisplayPort; in that case the sound still goes to the iPad, also plays on the Mac, and the menu shows a warning.

With the sound on, the panel's "Tocar em" row shows the device's output (the iPad itself, AirPods, headphones or AirPlay); tapping it opens the system output picker, the only way iOS offers to switch. The "Tocando no Mac" row shows the Mac apps with sound coming out, read through Core Audio (macOS 14 or later) and refreshed every 2 s. The host only mutes the Mac's default output: an app with another output picked (say, Zoom on "MacBook Pro Speakers") keeps playing on the Mac, and the panel shows the yellow notice "O Zoom também toca no Mac" with the device name and the hint to pick "Mesmo do sistema" in the app. Virtual devices such as BlackHole raise no notice, since they don't play out of the Mac.

The iPad's (or iPhone's) volume buttons and the keyboard cover's volume keys follow the sound. With "Som do Mac no iPad" on, they change only the iPad's volume and the Mac stays muted. With the switch off, the iPad's volume stays pinned at the middle and each press goes to the Mac as a volume key.

## iPad microphone on the Mac

The iPad's (or iPhone's) microphone can be the Mac's microphone in calls. SidePane has no audio driver of its own: the host plays the microphone into BlackHole 2ch, a virtual audio device. Install it once with `brew install blackhole-2ch` (if the Mac menu doesn't show the mic item enabled after installing, wait a few seconds or restart Core Audio). Then, in Zoom, Meet, FaceTime or any other app, pick "BlackHole 2ch" as the microphone.

Turn it on with "Ligar microfone do iPad" in the Mac menu or with the "Microfone do iPad no Mac" switch in the side panel. Without BlackHole, the menu item stays disabled, the menu shows the install command with a button that copies it, and the iPad shows a notice when you try to turn it on. The iPad sends its voice as Opus mono at 48 kbps in 10 ms packets, encrypted over UDP, and the Mac keeps about 30 ms of buffer before playing it into BlackHole. The Mac's default output doesn't change, its default input only changes when you tap "Usar o do iPad no Mac", and the Mac doesn't ask for microphone permission.

With the mic on, the panel's "Microfone" row picks which of the device's microphones goes to the Mac. The list shows what the device has right now: the built-in one (named "iPad" or "iPhone"), a wired or USB headset, and Bluetooth headphones such as AirPods. Bluetooth runs at call quality, and the note under its name says so. The device remembers the choice and falls back to the built-in microphone if the chosen one goes away.

Below that, the "Usado por" row shows which Mac apps record from BlackHole 2ch ("Zoom", "Zoom e Chrome") or "Nenhum app". If an app records from another microphone while the iPad's is on, a yellow notice says "O Zoom usa outro microfone", with "Microfone em uso: Microfone do MacBook Pro.". When the Mac's default microphone isn't BlackHole, the notice carries the "Usar o do iPad no Mac" button, which makes BlackHole 2ch the default; apps that follow the system microphone start hearing the iPad, and apps with another microphone picked need to switch to BlackHole 2ch themselves. If the default already is BlackHole, the notice ends with "No Zoom, escolha BlackHole 2ch." and has no button. The Mac learns who records from which microphone through Core Audio (macOS 14 or later) and refreshes the panel every 2 s.

While the mic is on, the iPad uses voice processing (echo cancellation) on the same audio engine that plays the Mac sound, so the other side of the call doesn't hear its own voice coming back from the iPad speaker. The Mac sound on the iPad cuts out for a moment when the mic turns on or off. The first time, the iPad asks for microphone permission; if it's denied, go to Settings › Privacy & Security › Microphone. The mic only works with SidePane open on the iPad and doesn't come back on its own after a reconnect. If the Mac's default output is BlackHole itself, the menu asks you to pick another output so the Mac sound doesn't go into the apps' microphone.

## Security

- **Pairing.** Curve25519 key agreement with commit-then-reveal: the iPad commits to its nonce before seeing the Mac's, so a man in the middle can't pick a value that makes both 6-digit codes match. Both sides show the same code and the user confirms on both.
- **Session.** HKDF derives one control key per direction and one video key per direction (the Mac screen goes down with one, the iPad camera goes up with the other), plus one per direction for audio (the Mac sound and the iPad microphone). Every control message and every video and audio datagram is sealed with AES-GCM using a 64-bit counter nonce. Control counters must be strictly increasing; video and audio use a 64-packet replay window.
- **No video before auth.** The host only starts sending video after it opens the client's first encrypted message.
- Keys live in the Keychain on both devices. Unpaired devices get a `bye` and are disconnected.

## Installing

On the Mac:

1. Download the app zip from [github.com/adrianogl/sidepane/releases/latest](https://github.com/adrianogl/sidepane/releases/latest) and drag SidePane Host to Applications.
2. Open the app. The first time, macOS blocks it because the app isn't notarized yet: go to System Settings › Privacy & Security and click Open Anyway.
3. Allow Screen Recording and Accessibility (see [Permissions](#permissions)).
4. Click the menu bar icon and "Parear iPad ou iPhone…".

On the iPad or iPhone, install from Xcode (see [Building](#building) and [iPhone](#iphone)).

Optional: OBS takes the iPad camera to video apps (see [iPad camera on the Mac](#ipad-camera-on-the-mac)) and BlackHole takes the microphone (see [iPad microphone on the Mac](#ipad-microphone-on-the-mac)).

## Building

Requirements: Xcode 27, [XcodeGen](https://github.com/yonaskolb/XcodeGen), macOS 15 or later on the Mac, iPadOS 18 or later on the iPad.

```sh
git clone https://github.com/adrianogl/sidepane.git
cd sidepane
echo 'DEVELOPMENT_TEAM = YOURTEAMID' > Config/Signing.local.xcconfig
xcodegen generate
open SidePane.xcodeproj
```

`Config/Signing.local.xcconfig` is gitignored. Any Apple ID works. With a free account, the iPad app stops opening after 7 days; build and install it again from Xcode.

Run the shared package tests:

```sh
cd Packages/SidePaneKit
swift test                       # unit tests
swift test -c release            # includes the performance budgets
```

iPad app tests, in the simulator:

```sh
xcodebuild test -scheme SidePane -destination 'platform=iOS Simulator,name=iPad Air 13-inch (M4)'
```

## Debugging

Both apps take launch arguments (Xcode › Scheme › Arguments, or after the binary path):

| App | Argument | Effect |
| --- | --- | --- |
| Host | `-synthetic YES` | Streams a generated 2732×2048 test pattern instead of the virtual display |
| Host | `-pairingWindowOpen YES` | Opens the pairing window at launch |
| Host | `-autoAcceptPairing YES` | Accepts pairing without the confirmation click (testing only) |
| Host | `-displayChangeDelay <s>` | Delays the reply to an iPad rotation by `s` seconds, to test the 5 s deadline (debug builds only) |
| Client | `-autoConnect <host[:port]>` | Connects to an address at launch, skipping the host list |
| Client | `-autoAcceptPairing YES` | Accepts the pairing code without the tap (testing only) |
| Client | `-showTelemetryHUD YES` | Opens the stream screen with the side panel open and zeroed performance measurements, without a host (debug builds only) |
| Client | `-mockHostList <folder>` | Shows four sample Macs in the list, with the PNG images from the folder, no network (debug builds only) |
| Client | `-mockHostCount <n>` | With `-mockHostList`, shows only the first `n` Macs; `0` shows the empty list |
| Client | `-performancePreview YES` | Opens a screen with the Desempenho section in several sample scenarios and the warning pill, without a host (debug builds only) |
| Client | `-keyboardPreview YES` | Opens the on-screen keyboard and writes `keyboard-reference.png` and `keyboard-dictating.png` to the app's temporary folder (debug builds only) |

End-to-end on one Mac, with the client in the simulator:

```sh
"build/…/SidePane Host.app/Contents/MacOS/SidePane Host" -synthetic YES -pairingWindowOpen YES -autoAcceptPairing YES
xcrun simctl launch --console-pty booted dev.aglv.sidepane -autoConnect 127.0.0.1 -autoAcceptPairing YES
```

Every 2 seconds, the host logs a stats line with the `SidePane:` prefix (fps, bitrate, retransmissions, encode percentiles) and the client writes its own to `Documents/events.log` (fps, bitrate, loss, drops, decode and capture-to-display latency).

With `-networkProbe YES`, the host replaces each session's video with a network test of about 60 seconds: it sends packets at 5, 20, 50, 100 and 200 Mbps, in bursts of 16 and of 2, then goes back to video. The client counts what arrived in each phase and writes the loss to `Documents/probe.log`. The reason for every dropped connection goes to `Documents/events.log`. Both files live in the app container and come out with `xcrun devicectl device copy from --domain-type appDataContainer --domain-identifier dev.aglv.sidepane`.

## Permissions

| Permission | App | Why |
| --- | --- | --- |
| Screen Recording | Host | Captures the virtual display and the Mac sound |
| Accessibility | Host | Turns iPad touches into mouse events. The host asks on the first touch; without it, touches are ignored |
| Local Network | Host and client | Bonjour advertising and discovery |
| Camera | Client | Sends the iPad's front camera to the Mac. The iPad asks the first time the camera turns on |
| Microphone | Client | Sends the iPad's voice to the Mac. The iPad asks the first time the mic turns on |

## Known issues

- On macOS 27.2, a `CGVirtualDisplay` is never removed: releasing it, quitting the host, disabling it (`SLSConfigureDisplayEnabled`) and mirroring or moving it all leave the screen in place, and reconfiguration fails with error 1014. Logging out clears them. The host reuses the screen it already created for each iPad size, so reconnecting doesn't add more, but each host launch can leave one behind. Creating one with a serial that is still in use fails, so the host takes the first free serial from 1 to 8; that keeps macOS from storing a new display (and a new color profile) on every launch. The host turns off virtual screens it isn't using and remembers the last iPad size, so it starts with the right screen. For the same reason, when a session ends the host turns the extra display off instead of removing it: right away when you tap Desconectar on the iPad, or 30 s after a dropped connection or the app going to the background, unless the iPad comes back first. The next connection turns the same screen back on, and the Mac menu shows "Aguardando o iPad ou o iPhone" in the meantime. The host starts with the screen parked, and the first connection creates it.
- With Cursor and Keyboard (Universal Control), AirDrop or AirPlay Receiver on, the iPad's Wi-Fi leaves the router's channel for AWDL and loses about 25% of packets at any rate. Turn off Cursor and Keyboard on the iPad (Settings › General › AirPlay & Continuity) and on the Mac, AirDrop on both and AirPlay Receiver on the Mac. Handoff alone doesn't affect it. The side panel detects AirDrop and Universal Control on at the Mac, shows the warning in the Desempenho section and offers the "Abrir ajustes no Mac" button.
- With "Desligar monitores durante a sessão" on in the menu (the default), the host turns the other monitors off when the iPad connects and makes the iPad screen the main display. It turns them back on when the iPad disconnects, on quit, and on SIGTERM, SIGINT or SIGHUP. If the host crashes or gets SIGKILL while the iPad is connected, the monitors stay off: open SidePane Host again (it turns them on at launch) or unplug and replug the monitor cable.
- When the iPad rotates, macOS rearranges the windows on the iPad screen (shrinks and moves the ones that don't fit) and doesn't restore the layout when it rotates back. SidePane doesn't save window positions.
- `CGVirtualDisplay` is a private API, so the Mac app can't go to the Mac App Store.
