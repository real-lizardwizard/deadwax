# The app's fonts, as downloaded

The iPhone and Mac app's two faces, chosen by James on 1 Dec 2026 ("lets try m plus 1 regular", then "I like that a
lot, let's switch it all to m plus 1"): **M PLUS 1** for words and its fixed-width face, **M PLUS 1 Code**, for
readouts. `ios/scripts/make-fonts.py` makes `ios/App/Fonts` from these files and nothing else - nothing is fetched when
it runs. notes/ios.md, "The app's fonts: M PLUS 1 and M PLUS 1 Code (1 Dec)", has the rest.

Downloaded once, with James's yes ("Yes, download them"), from Google Fonts' repository, github.com/google/fonts, at
commit `1fff81abd4a2f26588c403bac6a2c0c12de95a1a` (`ofl/mplus1` and `ofl/mplus1code`), each checked against GitHub's
blob hash, and copied here byte for byte. Each is under the SIL Open Font License 1.1, its own `OFL.txt` beside it
("Copyright 2021 The M+ FONTS Project Authors"); the two `OFL.txt` are the same file.

| file | bytes | sha256 |
| --- | --- | --- |
| mplus1/MPLUS1[wght].ttf | 4196856 | 32dab296a06c3e87841ecd2bc9912434a964ad541e22ea19f764969dae93fced |
| mplus1/OFL.txt | 4387 | 04971e3fcee60b247395150d93b3616f6a0b092572332c96187b472976553abc |
| mplus1code/MPLUS1Code[wght].ttf | 3933000 | ff68678c5bd7e9d9d6ab6d57e4355aabe30f6b8f8bff9bd59baf6a7807dcfd36 |
| mplus1code/OFL.txt | 4387 | 04971e3fcee60b247395150d93b3616f6a0b092572332c96187b472976553abc |

Both are variable fonts: M PLUS 1 runs wght 100-900 with Thin (100) its default, M PLUS 1 Code 100-700 with Regular its
default. The app never takes them as they are: make-fonts.py pins each weight the app draws into a static face (M PLUS 1
at 400, 500, 600 and 700; M PLUS 1 Code at 400 and 700), so a weight missed can never draw Thin. They go whole, the
Japanese included: about 1.8 MB a face, 10.9 MB the six. tests/test_ios_palette.py holds every file here, and every face
made from them, to its hash.

The faces in `ios/App/Fonts` were made with **fontTools 4.68.0** (`pip install fonttools==4.68.0`, in the venv
make-fonts.py's docstring names): run again with that version, make-fonts.py writes them byte for byte. Another
version's instancer may write other bytes.
