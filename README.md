# <img src="docs/icon.png" width="40" alt="" align="top"> Detour

A Mac menu-bar app that sends **only Spotify** to your Bluetooth speaker. Every other sound (videos, calls, notifications) stays on your Mac.

<p align="center">
  <img src="docs/demo.gif" width="640" alt="Animation of the Detour logo: a road rises, then forks. The branch is labeled 'Spotify goes to your Bluetooth speaker' and the straight road 'Everything else stays on your Mac'.">
</p>

## How to use it

1. Connect your Bluetooth speaker (for example a JBL PartyBox) to your Mac.
2. Open Detour. The forked-road icon shows up in the menu bar.
3. Play something in Spotify. It plays on the speaker, and everything else stays on the Mac.

Click the icon to:
- **Turn it on or off.** Off means all sound plays on your Mac as normal.
- **Pick a speaker** if more than one is connected.
- **Open at login**, so it's always on.

You can control Spotify from your phone too (Spotify Connect → pick this Mac). The music still goes to the speaker, and your phone's own sounds stay on your phone.

## Install

Requires **macOS 14.4 or later**.

1. Download `Detour-x.y.z.dmg` from [Releases](../../releases) and drag **Detour** into **Applications**.
2. Open Detour. Detour isn't signed by Apple yet, so macOS blocks it the first time.
   - **macOS 15 and later:** open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to Detour.
   - **macOS 14:** right-click Detour in Applications and choose **Open**.
3. The first time Spotify plays, macOS asks to let Detour record audio from other apps. Click **Allow**. Detour uses it only to capture Spotify's sound and pass it to your speaker.

## How it works

- A Core Audio **process tap** captures Spotify's audio and mutes it on the Mac's speakers.
- A private **aggregate device** pairs that tap with your Bluetooth speaker, and Detour copies the audio across.
- macOS normally switches all sound to a Bluetooth speaker when it connects. While Detour is on, it keeps the Mac's main output on the Mac itself. When you turn Detour off, it switches the output back.

Bluetooth adds roughly 150–250 ms of delay. That's fine for music, but noticeable for Spotify video.

## Build from source

Only needs the Xcode Command Line Tools (`xcode-select --install`).

```bash
scripts/package.sh 0.1.0      # builds dist/Detour.app and dist/Detour-0.1.0.dmg
dist/Detour.app/Contents/MacOS/Detour --probe   # lists Spotify processes and output devices
```

To redraw the README animation: `swift scripts/make_demo_gif.swift docs/demo.gif`.

Every local build gets a new ad-hoc signature, so macOS asks for the audio permission again after each rebuild.

## Support Detour

Detour is free. If you find it useful, you can [sponsor it on GitHub](https://github.com/sponsors/anujbhatt), or click **Support Detour** in its menu.

## Not affiliated with Spotify

Detour is an independent project. Spotify is a trademark of Spotify AB.

## License

MIT
