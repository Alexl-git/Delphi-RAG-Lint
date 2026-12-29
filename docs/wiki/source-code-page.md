# Source files in another code page

Old Delphi projects have source files without a byte order mark that are no UTF-8. Such a file does not say in which code page it was written.
Since 2.13 you can tell drag-lint: a Russian, Greek or Japanese project is then found, shown and linted with its own letters. Without a
declaration everything is read as before, in Windows-1252.

## What decides

The first line that applies wins. A file with only ASCII characters needs no page.

| | what | shown as |
|---|---|---|
| 1 | a byte order mark (UTF-8, UTF-16) | `bom` |
| 2 | the setting `source.codePageFiles`: a mask for single files or folders | `file-setting` |
| 3 | the bytes are valid UTF-8 | `utf8` |
| 4 | the directive `{$CODEPAGE cp1251}` of Free Pascal at the top of the file. Delphi 13 does not know the directive | `directive` |
| 5 | `--codepage <number>` of this run, else the setting `source.codePage` | `setting` |
| 6 | `DCC_CodePage` of the `.dproj` (Project > Options > Delphi Compiler > Compiling > Code page), with the platform and the configuration of the index; `--codepage:<number>` in `DCC_AdditionalSwitches` goes before it, as in the compiler | `dproj` |
| 7 | `--codepage:<number>` in the `.cfg` of a program without a `.dproj` | `cfg` |
| 8 | nothing: Windows-1252 | `default` |

If the project is compiled with the right page in Delphi 13, line 6 is there already and you have nothing to do.

## Declare it

```
drag-lint settings set source.codePage 1251 --project App.dproj
drag-lint index --project App.dproj --db _D-RAG\App.sqlite
```

The run parses only the files whose page changed; all others are skipped. `system` instead of a number is the page of the computer that indexes.
Single files get their page in `_D-RAG\drag-lint-project.json`, by hand; a mask without a folder matches the name in every folder:

```
{ "source": { "codePage": "1251", "codePageFiles": { "dos\\*.pas": 866, "Japan.pas": 932 } } }
```

`drag-lint index --project App.dproj --codepage 1251` tries a page for one run. The next run without it goes back to what the project declares.
`index --all` takes the page of each project from its settings.

A number that is no code page of source files is an error (exit 2), and nothing is indexed.

## What a run says

```
code-pages= 1251 (dproj): 212 files; 866 (file-setting): 3 files
```

The line counts files that are neither ASCII nor UTF-8. When nothing is declared and the bytes look like another page, one note on stderr
says how many files, which page they look like, and the exact command that names it. The guess is a guess: it knows Cyrillic in 1251, 866 and
KOI8-R, Japanese and Chinese, and the language in the version information of the project. It changes nothing by itself. `source.codePage 1252`
ends the note when the files are Western.

```
drag-lint info --db _D-RAG\App.sqlite --code-pages
```

lists each of these files with its page and what decided it. When the project declares another page than the index was made with, `info` answers
`reparse-owed` with the number of files. `--json` has the same as `code_pages` and `code_page_files`; `index --json` has `code_pages`.

A file with bytes that do not exist in its page (a broken two-byte pair) is indexed; the line and `info` say so, and nothing writes that file.

## Writing

In 2.13 the commands that change source files write a file without a mark in the ANSI page of Windows only. A file that is declared in another
page is left alone, and the command says why: nothing is lost, and nothing is written. On a PC whose Windows has the page of the project (a Russian
Windows and 1251) everything is written as before. Until writing in every page is there: change such a file in the editor, or save it as UTF-8
with a byte order mark.

The windows of the IDE plugin, the console and the language server show texts of the index with the right letters; what they read from a file
themselves still follows the page of Windows.