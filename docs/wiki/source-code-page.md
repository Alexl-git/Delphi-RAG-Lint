# Source files in another code page

Old Delphi projects have source files without a byte order mark that are no UTF-8. Such a file does not say in which code page it was written.
Since 2.13 you can tell drag-lint: a Russian, Greek or Japanese project is then found, shown and linted with its own letters, and since 2.14 its
files are changed in their own page. Without a declaration everything is read as before, in Windows-1252.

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

## Old form files

Delphi 2007 and older wrote the letters of a form as single bytes: `Caption = #207#235#224#242`, or the same bytes inside a binary form.
Delphi 2009 and newer write the numbers of Unicode letters. The file does not say which of the two it is, so since 2.14 drag-lint asks the project:

* the project is of Delphi 2007 or older (`ProjectVersion` of the `.dproj` below 12, a `.dproj` with the options of the old compiler, or only a
  `.cfg` / `.dof`), and it has a declared code page: numbers from 128 to 255 are bytes of that page. The form above has the caption that the
  author typed, a search for it finds it, and the reports show it;
* any other project: a number is a Unicode letter, as Delphi 2009 and newer read it.

Letters in a binary form are always bytes of the page, whatever the version of the project. Bytes that are no letter of the page stay numbers.

## Writing

Since 2.14 every command that changes a source file writes it in the page the file was read in: repairs of rules, rename, the other refactorings,
documentation comments, fonts and colours of forms, the text of a form in the field repository. Nothing outside the changed place is touched, not
one byte; the end of each line and a byte order mark stay as they are.

* A new letter that the page does not have is not replaced by a question mark. The command refuses, names the file, the line and the letter, and
  writes nothing.
* A form keeps the way it writes letters: bytes stay bytes, numbers stay numbers, and in an old project the numbers are those of the page. In a
  form of Delphi 2009 or newer a letter that the page lacks becomes its Unicode number.
* A file with letters whose page nobody declared can be changed as long as the change adds only ASCII. A change with other letters is refused, with
  the setting to make.
* A file with bytes that do not exist in its page is never written.

`undo-change` and `--undo` bring back the same bytes, where a command has them. The others keep the old file beside the new one: `.BCK1` (rename),
`.bak` (documentation), `.before-write-dfm-<time>` (fonts).

A command that opens no index, such as `font-replace`, takes the page from the project after `--project`.

## In the editors

RAD Studio, VS Code and every other editor give drag-lint the text, not the bytes, so an unsaved file needs no page. For the files on disk the
plugin, the language server, the DL Console and the MCP server take the page from the index of the project: index it once after you declared the
page. The language server notices an index that was made anew with another page.

RAD Studio itself opens a source file without a mark in the page of Windows. That is a matter of the IDE: when it shows wrong letters, save the
file as UTF-8 with a mark, or use a Windows with the page of the project.

## Limits

* The rules editor for conversions asks you for the page of a file it converts; it does not read the declaration.
* In a form of Delphi 2009 or newer the field repository writes some letters of the pages 1253 and 1257 as they stand, not as numbers.
* In lists of texts of a form (`Items.Strings`) with letters as numbers, a search does not find the words yet; each letter is read for itself.
