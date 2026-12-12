# Sufleris 1.2

Lietuviškas sufleris „Mac“ kompiuteriui su „Apple Silicon“. Skaitomą žodį paryškina po kamera, tekstą slenka pagal balsą. Perskaitytas ir būsimas eilutes galima peržiūrėti ratuku arba jutikliniu kilimėliu.

## Paleidimas

1. Atsisiųsk ir išskleisk [1.2 versijos ZIP failą](https://github.com/ponasObuolys/sufleris/releases/tag/v1.2) arba klonuok visą saugyklą.
2. Jei veikia ankstesnė versija, jos lange paspausk **⌘Q**. Dukart spustelėk **Paleisti.command** arba atidaryk **Sufleris.app**. Paleidimo failą laikyk šalia programos.
3. Paspausk **Keisti tekstą**, įklijuok scenarijų ir pasirink **Naudoti tekstą**.
4. Spausk **Pradėti** ir leisk naudoti mikrofoną. Tarpas pristabdo arba tęsia skaitymą.

Ratuku pasirink eilutę arba spustelėk norimą žodį. **⌘R** grąžina į pradžią, **⌘K** centruoja langą po kamera. Daugiau informacijos yra [atmintinėje](Atmintine.txt).

## Ko reikia kitame „Mac“

Ši programos kopija pasirašyta vietiniu parašu. Ji nėra notarizuota „Apple“. Atsisiuntus iš interneto „macOS“ gali paprašyti papildomo patvirtinimo. Galima programą susirinkti vietoje iš pateikto kodo.

Balso sekimas vyksta kompiuteryje. Jam reikalingos „Homebrew“ bibliotekos ir bent vienas daugiakalbis „Whisper“ modelis. Bibliotekos ir modelių svoriai į saugyklą neįtraukti. Šaltinio kompiuteryje jie jau įdiegti.

- Bibliotekos įdiegtos per `brew install whisper.cpp ggml` po `/opt/homebrew`. Išbandyta su „whisper.cpp“ 1.9.6 ir „ggml“ 1.2.0.
- Greitasis modelis laikomas `~/Tools/whisper-models/ggml-large-v3-turbo.bin`.
- Didesnis modelis laikomas `~/.local/share/whisper/ggml-large-v3.bin`.
- Modelių failus galima rasti [„whisper.cpp“ modelių rinkinyje](https://huggingface.co/ggerganov/whisper.cpp/tree/main).

## Surinkimas ir patikra

Reikia „Apple Command Line Tools“. Saugyklos kataloge paleisk šias komandas.

```bash
./Paleisti.command --check
./tests/run.sh
bash src/build.sh "$PWD/build/Sufleris.app"
open "$PWD/build/Sufleris.app"
```

Testai tikrina teksto sekimą, žymeklio judėjimą, pauzę ir slinkimą be mikrofono. Komanda `--check` patikrina programos parašą ir įspėja apie trūkstamus balso sekimo failus.

Garso patikrai į atskirą katalogą įdėk `test.txt` su tekstu ir `read.f32` su vieno kanalo 16 kHz Float32 LE garsu be antraštės. Paleisk `./Sufleris.app/Contents/MacOS/Sufleris --verify /kelias/iki/katalogo`. Rezultatus programa išves į terminalą.
