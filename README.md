<img src="icon/icon.png" width="128" alt="Bakbak icon: a speech bubble shaped like a talking mouth">

# Bakbak

Bakbak is a dictation app for the macOS menu bar. Hold Right Option, speak, let go, and the text is pasted into whatever text box you were in. It handles English, Hindi and Hinglish, and all of it runs on your Mac.

*Bakbak* (बकबक) is Hindi for chatter.

It's an early version that I built for my own Mac. There is no download, so you build it from source.

## What it does

- Picks the language for each dictation. You can also lock it to English, or to Hindi and Hinglish.
- Writes Hindi in English letters ("main bhi aa raha hoon"), or in Devanagari if you prefer.
- Remembers your corrections. If it gets a word wrong, choose "Correct last dictation…" in the menu, and it writes the right word next time. It also listens for that word from then on, which helps with names and technical terms.
- Turns spoken lists into real ones. Try "Number one, fix the bug. Number two, update the docs" or "I need the following things: milk, eggs and bread". You can switch this off in the menu.
- Puts your clipboard back after pasting, including images and files.
- Doesn't paste into password fields.
- Keeps the last transcript in the menu, in case a paste fails.
- Cancels when you press Esc.
- Lets you switch the hotkey to Right Command or Fn.

There is no limit on how long you can talk.

## Privacy

The app makes no network calls and has no analytics or accounts. Audio stays in memory and is dropped once it has been transcribed. The system log gets timings and memory use, never what you said. The words you correct are saved in the app's settings on your Mac until you remove them.

The setup script does go online once, to download the speech engine and its models.

## Install

You need macOS 14.4 or later, [Rust](https://rustup.rs), and Apple's Command Line Tools (`xcode-select --install`). You don't need the full Xcode.

```bash
git clone https://github.com/rrajan94/bakbak.git
cd bakbak
scripts/run.sh
```

The first run fetches [TinyASR](https://github.com/dkaraush/tinyasr) at a pinned commit and builds it. The script then builds Bakbak, installs it to `/Applications/Bakbak.app` and opens it. macOS will ask for two permissions:

1. Microphone, to hear you.
2. Accessibility, to notice the hotkey and paste the text.

Use `scripts/run.sh` for rebuilds too. It signs every build with the same local certificate, so macOS remembers the Accessibility permission. The certificate is created on your Mac, in a keychain of its own.

## Speed and size

Measured on an Apple M6 with 32 GB of memory:

| | |
|---|---|
| Key release to pasted text, clips up to 10 s | 0.2 to 0.6 s |
| Transcribing a 21 s clip, automatic language | about 0.5 s |
| Memory when idle | about 70 MB |
| Peak memory over the 40 test clips | 173 MB |
| Peak memory for a 10 minute recording | up to 339 MB |
| App size with both language models | 81 MB |

[`bench/results.md`](bench/results.md) has the transcripts of all 40 test clips, including the ones it got wrong.

## Known problems

- Hindi in English letters has no single correct spelling, and English words that aren't on Bakbak's list can look odd. You can add words in [`LatinWords.swift`](Sources/BakbakCore/LatinWords.swift).
- Very short phrases can land in the wrong language. "Me too" sometimes becomes "mi to", and a quick "main bhi" can become "Maybe". If you only speak English, choose "English only".
- Technical words are hit and miss. "Webhook" came out as "backbook" in one test. A correction fixes that one mistake, but if the word is misheard another way, you have to correct that too.
- A long dictation isn't saved anywhere until it has been transcribed, so a crash would lose it.

## How automatic language works

The Hindi model runs first. If its output has any Devanagari in it, that is the result. If not, the same audio goes to the English model. I also tried TinyASR's own language detector: it got 15 of my first 20 clips right, and this method got all 20.

Only one model is in memory at a time.

## Development

```bash
swift test
swift run -c release bakbak-bench record   # record the test sentences in your own voice
swift run -c release bakbak-bench run      # transcribe them and write bench/results.md
```

Run `scripts/setup.sh` before these if you haven't built the app yet. Recordings go in `samples/`, which git ignores.

| Folder | Contents |
|---|---|
| `Sources/Bakbak` | The app: hotkey, microphone, pasting, menu |
| `Sources/BakbakCore` | Logic that can be tested without a Mac's hardware, and the TinyASR wrapper |
| `Sources/bakbak-bench` | The recording and benchmark tool |
| `icon` | The app icon, and the Swift script that draws it |

## Planned

- A personal dictionary for names and technical words
- Meeting transcripts with speaker labels

## Credits

Speech recognition is by [TinyASR](https://github.com/dkaraush/tinyasr) (Apache 2.0), with [Silero VAD](https://github.com/snakers4/silero-vad) to detect speech.

## License

[MIT](LICENSE). TinyASR and the speech models are downloaded separately and keep their own licenses.
