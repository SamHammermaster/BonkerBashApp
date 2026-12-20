# Bundled fonts

Bonker Bash uses the same families as the web client (`Archivo Black` + `Rubik`).

These files were copied from the official Google Fonts OFL distributions:

- `ArchivoBlack-Regular.ttf` — SIL Open Font License, see `OFL-ArchivoBlack.txt`
- `Rubik-Variable.ttf` — variable weight axis covering the web weights 500–900, see `OFL-Rubik.txt`

If a future checkout is missing the `.ttf` files, download them again from:

- https://github.com/google/fonts/tree/main/ofl/archivoblack
- https://github.com/google/fonts/tree/main/ofl/rubik

Then drop the files in this folder. `FontRegistrar` registers every bundled `.ttf` at launch, and `Font.bbDisplay` / `Font.bbUI` look up `ArchivoBlack-Regular` and `Rubik`.
