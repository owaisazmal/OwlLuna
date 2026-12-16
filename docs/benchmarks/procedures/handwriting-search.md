# Handwriting recognition and search

Can you find a handwritten phrase later? This measures how long a new page takes to become searchable, how much of its handwriting is read, and whether a search for its words lists it. Every result is split by style (print, cursive) and language (English, German, French and Spanish, the languages OwlLuna is in).

## What is timed and scored

OwlLuna reads a notebook's handwriting when the notebook is closed: the save finishes, the library indexes the notebook, and Vision reads each page whose ink changed. `HandwritingSearchBench` takes the same path: `LibraryStore.indexHandwriting`, `HandwritingIndexer`, then the library search (`PageSearch.notebookIDs`, then `PageSearch.hits`). When no notebook on the shelf has the words exactly, the search looks again for whole words a letter or two off (one at 5 letters or more, two at 8 or more), as handwriting is often misread. Runs before 2026-12-08 searched for exact words only.

- `searchable-time-<style>-<language>` starts when the new page's save is written and stops when a library search for one of the page's words returns it. The library's 250 ms pause after typing isn't included. A page over 30 s counts in `stalls over 30 s`. One with no text after 240 s fails `searchable-pages-…`, as does one none of its words find.
- `word-accuracy-…` is the share of transcript words read exactly, in order, per page. Both texts are lower-cased and anything not a letter or digit becomes a space. Accents are kept. Words are matched along the cheapest word-by-word alignment.
- `character-error-rate-…` is the edits (insert, delete, replace) that turn what was read into the transcript, per transcript character, on the same folded text.
- `search-found-…` and `search-first-…` count the search terms whose page the library search lists, and lists first. Each term is on one page only. Hits come notebook by notebook in the order they were made (by title in the real-handwriting test), then in page order, as there is no ranking.
- `search-time-<style>` is one library search over that style's libraries, 4 notebooks of 3 pages each.
- `word-accuracy-<style>-<font>` is word accuracy for one font across the four languages.
- `vision-first-read` is the first Vision read in the test process, one printed line, while Vision loads as it does after a launch. The timed pages come after it.

## Fixtures

Synthetic handwriting, made in the test from fonts that come with iOS: Bradley Hand and Noteworthy for print, Snell Roundhand and Zapfino for cursive. Each word is drawn, thinned to its centre line and written as pen strokes, with a seeded change of slant, size, spacing and height per word and a slow waver along the line. The same seed gives the same pages. No dataset or font file is in the repository. Each font gets its own library: one notebook per language, three blank Letter pages each. The transcripts and terms are below and in `OwlLunaTests/Bench/HandwritingFixture.swift`.

To see the pages and what was read, set `TEST_RUNNER_OWLLUNA_BENCH_PAGES` to a folder the test can write to. Each page leaves a PNG and a text file there, and each font its library, which the real-handwriting test below can read.

## Run it

`<destination>` is any iPad that Xcode lists, by name or UDID; xcodebuild wants it written as `id=<UDID>`. The script runs the tests and collects the results; the raw form follows it. Both styles take 5 to 9 minutes on a busy machine, mostly Vision.

```bash
python3 Scripts/benchmarks/run.py <destination> --only handwriting-search
```

```bash
TEST_RUNNER_OWLLUNA_BENCH=1 xcodebuild test -project OwlLuna.xcodeproj -scheme OwlLuna -destination 'id=<UDID>' -parallel-testing-enabled NO -only-testing:OwlLunaTests/HandwritingSearchBench
```

## By hand: real handwriting

1. Write it out on an iPad: make one notebook per language and style you can write, named `Bench <language> <style>`, such as `Bench en print` or `Bench de cursive`. Plain paper, the Pen.
2. Copy pages 1 to 3 of that language from the table, one per page, in your usual hand. A `/` is a new line.
3. Close the notebook and start a stopwatch as you tap. In the library, search the first term of page 3 and stop when page 3 shows under Pages. Do this once per notebook.
4. Settings › Backup › Back Up Library…, and save the file to a Mac. Extract it with `aa extract -i <file>.owllunabackup -d ~/hw-real`, then:

```bash
TEST_RUNNER_OWLLUNA_BENCH=1 TEST_RUNNER_OWLLUNA_BENCH_REAL_LIBRARY=$HOME/hw-real xcodebuild test -project OwlLuna.xcodeproj -scheme OwlLuna -destination 'id=<UDID>' -parallel-testing-enabled NO -only-testing:OwlLunaTests/HandwritingSearchBench/testRealHandwritingLibrary
```

It scores the text OwlLuna read when the notebook was closed, reading again only a page that has none, and runs every search in the table. Its results have `-real-` in the id and `handwriting=real`; hand the log in with your CSV. Put the stopwatch times in the CSV from [manual-run.md](manual-run.md) as `timing` rows in ms with the id `searchable-time-hand-<style>-<language>`, such as `searchable-time-hand-cursive-de`, and `handwriting=real` in `conditions`. Don't share handwriting you wouldn't want in a public repository.

| Page | Write | Search for |
| --- | --- | --- |
| en 1 | Photosynthesis turns light into sugar. / Chlorophyll absorbs red and blue light. / Oxygen leaves through small pores. / Review chapter four before Friday. | chlorophyll, pores, "red and blue" |
| en 2 | The steam engine changed how factories worked. / Coal mines grew quickly in the north. / Children often worked long shifts. / Essay draft due next Tuesday. | factories, coal, "long shifts" |
| en 3 | Newton's second law links force and mass. / Acceleration doubles when force doubles. / Friction slows the wooden block. / Bring a calculator to the lab. | friction, calculator, "second law" |
| de 1 | Die Zelle ist die kleinste Einheit des Lebens. / Mitochondrien liefern Energie. / Der Zellkern enthält die Erbinformation. / Hausaufgabe bis Donnerstag abgeben. | Mitochondrien, Zellkern, "kleinste Einheit" |
| de 2 | Goethe schrieb den Faust in zwei Teilen. / Gretchen zweifelt an seinem Glauben. / Die Sprache ist reich an Bildern. / Zitate für den Aufsatz sammeln. | Gretchen, Aufsatz, "zwei Teilen" |
| de 3 | Die Brücke über den Fluss ist zwölf Meter lang. / Wir berechnen die größte Belastung. / Stahl dehnt sich bei Wärme aus. / Skizze bis Montag fertig machen. | Brücke, Belastung, "zwölf Meter" |
| fr 1 | Le marché de la ville ouvre à sept heures. / Les fraises coûtent trois euros le kilo. / Le boulanger vend aussi des crêpes. / Acheter du fromage pour samedi. | fraises, boulanger, "sept heures" |
| fr 2 | Victor Hugo a écrit Les Misérables. / Jean Valjean vole un morceau de pain. / La police le poursuit pendant des années. / Lire la deuxième partie avant mercredi. | Valjean, poursuit, "morceau de pain" |
| fr 3 | Une réaction chimique libère de la chaleur. / Le magnésium brûle avec une flamme blanche. / Il faut porter des lunettes de protection. / Noter la température chaque minute. | magnésium, lunettes, "flamme blanche" |
| es 1 | El río Amazonas cruza varios países. / La selva guarda muchas especies raras. / Los árboles producen lluvia y sombra. / Estudiar el mapa para el examen. | Amazonas, selva, "árboles producen" |
| es 2 | Cervantes escribió Don Quijote en dos partes. / Sancho Panza acompaña al caballero. / Los molinos parecen gigantes enormes. / Traer el libro el lunes por la mañana. | Sancho, molinos, "dos partes" |
| es 3 | La señal viaja por el cable de cobre. / Medimos la corriente con un amperímetro. / La resistencia aumenta con el calor. / Entregar el informe antes del viernes. | señal, amperímetro, "informe antes" |

## Known limits

- Synthetic handwriting shows how recognition reads these faces, not how it reads a person. Label it so, and set real runs beside it.
- Times depend on the hardware Vision runs on and on what else is running.
- OwlLuna doesn't tell Vision the language. Vision picks one, and now and then reads a line in the wrong script.
- The synthetic pen is 2.6 pt wide. A heavier line read noticeably worse in cursive, so a writer's pen width matters.
- A page can only be found from the library once its notebook is closed. Find in Notebook reads open pages on its own and isn't timed here.
- Search ignores accents but word accuracy doesn't, so a search can find a word scored as wrong.
- Each library has 12 pages, so search time and false matches say little about a large library.
- The real-handwriting test needs the extracted backup in a folder the test can read.
