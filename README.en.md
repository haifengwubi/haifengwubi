# Haifeng Wubi (海峰五笔)

A free, open-source Wubi input method for typing more than 100,000 Chinese characters on Windows, macOS and Linux.

Website and downloads: <https://okuc.net/haifengwubi/> (in Chinese)

Author: SUN Haifeng (孙海峰)　·　中文: [README.md](README.md)

## What it does

Wubi (五笔) types Chinese characters by their shape, not their pronunciation. Each character is split into components, the components are assigned to 25 letter keys, and no character takes more than four keystrokes. Two encodings are in common use, Wubi 86 and Wubi 98. Haifeng Wubi provides both.

- **Characters**: 102,381 Han characters, radicals and strokes from 16 blocks of Unicode 18.0, and 3,607 symbols from 38 blocks. Both encodings cover exactly the same characters.
- **Phrases**: four sizes of lexicon, each containing the smaller ones: characters only; small, 18,234 phrases; medium, 72,034 phrases (the default); large, 168,654 phrases.
- **Native on each system**: Text Services Framework on Windows, InputMethodKit on macOS, IBus and Fcitx 5 on Linux. It appears in the system's own list of input methods.
- **Offline**: it does not connect to the network and does not collect any data.

## Installation

| System | Package |
|---|---|
| Windows 10 and 11 (x64, Arm64) | `HaifengWubi-Setup.exe` |
| macOS 11 and later (Apple silicon, Intel) | `HaifengWubi-macOS.zip` |
| Linux, IBus | `ibus-table-wubi-haifeng` as deb and rpm |
| Linux, Fcitx 5 | `fcitx5-table-wubi-haifeng` as deb and rpm |

Download them from the [website](https://okuc.net/haifengwubi/) or the [GitHub releases page](https://github.com/haifengwubi/haifengwubi/releases). The files are the same, and `SHA256SUMS.txt` lists their checksums.

**Windows**: run the installer and press Win+Space to switch to “海峰五笔” (Haifeng Wubi). The encoding and the lexicon are chosen in “海峰五笔设置” (Haifeng Wubi Settings) in the Start menu. The installer is not code-signed; if “Windows protected your PC” appears, check where the file came from, then click “More info → Run anyway”. To uninstall, use Settings → Apps.

It can also be installed from the terminal, without this warning: right-click the Start button, open “Terminal” (“Windows PowerShell” on Windows 10), paste the line below and press Enter.

```powershell
$f="$env:TEMP\HaifengWubi-Setup.exe"; irm https://okuc.net/haifengwubi/download/HaifengWubi-Setup.exe -OutFile $f; if($?){start $f}
```

While Smart App Control is on in Windows 11, unsigned programs can be neither installed nor run, and those already installed stop working. Haifeng Wubi can only be used with it turned off.

**macOS**: run `curl -fsSL https://okuc.net/haifengwubi/mac.sh | bash` in Terminal; or unzip the package and double-click “海峰五笔”. Either way it installs for the current user only and needs no administrator password. The package has no Apple developer signature, so the system blocks the first double-click: go to System Settings → Privacy & Security and click “Open Anyway”. The Terminal command is not blocked.

**Linux**: after installing the IBus package, log out and back in, then add “WuBiHaifeng86” or “WuBiHaifeng98” (海峰五笔86, 海峰五笔98) under Chinese in the input source settings. After installing the Fcitx 5 package, restart Fcitx 5 and add “Haifeng Wubi 86” or “Haifeng Wubi 98” in its configuration. On Arch Linux, install `ibus-table-chinese` instead.

## In Linux distributions

The 86 table has been part of [ibus-table-chinese](https://github.com/mike-fabian/ibus-table-chinese), the collection of Chinese tables that Linux distributions package, since November 2010. Version 1.8.17 (26 December 2026) carries Haifeng Wubi 10.0.1 in both encodings, and 1.8.16 carries 10.0.0; earlier versions have the 86 table published in 2005.

| Distribution | Package |
|---|---|
| Fedora, CentOS Stream, Rocky Linux | [`ibus-table-chinese-wubi-haifeng`](https://packages.fedoraproject.org/pkgs/ibus-table-chinese/ibus-table-chinese-wubi-haifeng/) |
| Debian, Ubuntu | [`ibus-table-wubi`](https://packages.debian.org/sid/all/ibus-table-wubi/filelist) |
| Arch Linux | [`ibus-table-chinese`](https://archlinux.org/packages/extra/any/ibus-table-chinese/) |

The “Wubi (Large)” table of [fcitx5-table-extra](https://github.com/fcitx/fcitx5-table-extra) was taken from the 86 table in June 2012.

## Code tables

The eight text files in `tables/` are the only source of the data: four lexicon sizes for each encoding, one “code<Tab>text” entry per line, in the order in which candidates are shown. The tables for all platforms are generated from them, converted back and compared:

```sh
python3 tools/hfwb.py check
```

The corpora, dictionaries and lists used for the lexicon, with their licenses, are listed in [SOURCES.md](SOURCES.md) (in Chinese).

## History

In 2004 and 2005, SUN Haifeng organized volunteers from an online forum of Wubi users and from Shenzhen University to compile Wubi and stroke codes for all Han characters. Version 8.0 (November 2004) covered the more than 70,000 Han characters then in Unicode with the 86 encoding. The source tables were published in August 2005, and version 9.0 (2006) completed the 98 encoding. Version 10 (December 2026) is a new compilation for Unicode 18.0 and the first version published on GitHub.

## Code signing policy

The Windows installers are not code-signed at present.

What would be signed, team roles, the privacy policy and the system changes made by the installer are described in [CODE_SIGNING_POLICY.md](CODE_SIGNING_POLICY.md#code-signing-policy).

## Feedback

Please report wrong codes, missing characters and program errors in [Issues](https://github.com/haifengwubi/haifengwubi/issues), in Chinese or English.

## License

The code tables and programs are released under the [BSD 3-Clause License](LICENSE) and may be used, modified and redistributed, also in commercial products. The Windows input method is based on Microsoft's SampleIME (MIT License). Third-party code and data are listed in [NOTICE.md](NOTICE.md) (in Chinese).

The names “海峰五笔” (Haifeng Wubi) and “海峰笔画” (Haifeng Stroke) and their logos are not covered by the license. Unmodified copies may keep the name; modified versions should use another name or state that they are based on Haifeng Wubi.
