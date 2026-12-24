# Sources of the files in `office/dados`

## `version.dll` (crash guard)

`protecao/version.c` and `version.def` build the DLL; `falso.s` and `teste.c` build the simulation (`AppVIsvSubsystems64.dll` here is a **fake of ours**,
a few bytes that reproduce the failing sequence, not Microsoft's file). With [llvm-mingw](https://github.com/mstorsjo/llvm-mingw) in the `PATH`:

```sh
cd protecao && sh compilar.sh
```

It writes `version.dll`, `AppVIsvSubsystems64.dll` and `teste2108.exe`. The committed files were built with llvm-mingw 20250709 (UCRT).

## `simbolos-office-arm64.ttf` (check mark of the AutoSave button)

`simbolos/gerar-fonte.py DejaVuSans.ttf output.ttf` (needs `fonttools`): a subset of DejaVu Sans with U+E10B drawn by us. The licence of
DejaVu/Bitstream Vera, which allows this under another name, is in [`simbolos/LICENSE-DejaVu.txt`](simbolos/LICENSE-DejaVu.txt).
