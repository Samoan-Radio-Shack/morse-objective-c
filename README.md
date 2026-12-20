# morse-objective-c

Converts text to Morse code and back from the command line, and can play it as tones. It's an Objective-C port of [morse](https://github.com/Samoan-Radio-Shack/morse), without the GUI, and builds on macOS with Apple's Foundation and on Linux and Windows with GNUstep.

```
$ build/morse encode "Hello World"
┌─ Input (Text) ────────────────────────────────────────
│  Hello World
├─ Output (Morse) ──────────────────────────────────────
│  .... . .-.. .-.. --- / .-- --- .-. .-.. -..
└────────────────────────────────────────────────────────
```

## Build it

**macOS:** install the command-line tools with `xcode-select --install`, then:

```bash
make
```

**Linux** (Debian or Ubuntu):

```bash
sudo apt-get install gnustep-devel
. /usr/share/GNUstep/Makefiles/GNUstep.sh
make
```

**Windows:** install [MSYS2](https://www.msys2.org), and in its UCRT64 shell:

```bash
pacman -S make mingw-w64-ucrt-x86_64-clang mingw-w64-ucrt-x86_64-lld mingw-w64-ucrt-x86_64-gnustep-make mingw-w64-ucrt-x86_64-gnustep-base
. "$(cygpath -u "$MINGW_PREFIX")/share/GNUstep/Makefiles/GNUstep.sh"
make
```

That builds `build/morse` (`build/morse.exe` on Windows). On Windows it needs the GNUstep DLLs from MSYS2's `ucrt64/bin` on the `PATH` to run outside that shell.

## Run it

```bash
build/morse encode "Hello World"
build/morse decode ".... . .-.. .-.. --- / .-- --- .-. .-.. -.."
build/morse encode --play "SOS"
build/morse --help
```

`.` is a dot and `-` a dash, one space separates letters, and ` / ` separates words. It knows A to Z in either case, 0 to 9, and `. , ? ! - / @ ( )`. [SPEC.md](SPEC.md) has every rule, and every error message.

## Sound

`--play` plays a 700 Hz tone at about 20 words a minute: through `afplay` on macOS, through Windows' own `PlaySound`, and on Linux through the first of `paplay`, `pw-play`, `aplay`, `play` and `ffplay` it finds. With none of those, it prints a warning and skips the sound.

## Tests

```bash
make test
```

They cover the conversion, the WAV it plays and the command line, and CI runs them on macOS, Ubuntu and Windows. None plays sound.

## License

MIT, as [morse](https://github.com/Samoan-Radio-Shack/morse) is. See [LICENSE](LICENSE).
