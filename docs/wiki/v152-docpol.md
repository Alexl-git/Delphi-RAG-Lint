# Documentation policy: document all real code

The documentation rules read the symbol store, so they run under `drag-lint lint-all --db <db>` (and `lint` when the file is indexed).

## missing-doc (OFF by default; opt in with `"enabled": ["missing-doc"]`)

A public or published declaration needs a DocInsight doc comment. Since 1.52 the policy is: document ALL real code.

| Declaration | missing-doc |
|---|---|
| Event handler in a PUBLISHED section (explicit `published`, or the unlabelled first section of a form / frame / data module) whose first parameter is `Sender: TObject` or that the .dfm binds -- with or without code | silent since 1.69 (owner ruling 2026-12-14; fired 1.52-1.68) |
| The same handler shape in a `public` / `protected` / `private` section, or in a plain (non-component) class | fires |
| DFM-bound handler whose body is empty (only comments) | silent |
| getter / setter of a documented property, `override` | silent (unchanged from 1.51.1) |

### Handler notes (1.69, optional)

A published handler needs no doc comment, but a form can keep a one- or two-line note per handler in ONE comment block placed right above the first visibility section that follows the published part (usually `private`):

```pascal
  TfrmMain = class(TForm)
    btnOK: TButton;
    procedure btnOKClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    // Handler notes:
    // btnOKClick: closes the dialog and saves the grid
    // FormCreate: loads the saved layout;
    //   falls back to the default layout when none is saved
  private
```

`// Name: text` starts the note of handler `Name`; a following line whose text starts with two or more blanks after `//` continues it (at most two lines). The `// Handler notes:` header is optional. The block must be plain `//` lines directly above the section keyword, or -- for a class with no later section (owner ruling 2026-12-15) -- directly above the class's own `end;`:

```pascal
  TfrmTail = class(TForm)
    procedure btnTailClick(Sender: TObject);
    // Handler notes:
    // btnTailClick: closes the form
  end;
```

The block above the section keyword is read first; the one above `end;` answers when that names no such handler. A note line anywhere else (above a declaration) is not read. MCP `get_symbol_doc` returns the note as the summary (with `"doc_source":"handler-notes"`) and the IDE / LSP hover shows it, when the handler has no `///` doc comment. The notes are read from the source when asked: no reindex is needed.

The exact form of the block is this lane's reading of the owner ruling ("a section on top of the first section that comes right after published"); see the 1.69 FPORM-B owner question if a different placement is wanted.

## doc-placeholder (ON, hint)

A summary that is a template placeholder (`/// <summary>Summary here ...</summary>`) is not a description. It does not count as documented: the declaration gets a `doc-placeholder` finding. Replace the text with what the routine does.

## doc-malformed-summary (OFF, hint)

A summary that opens like a declaration (`/// <summary>procedure Foo(AValue: Integer);</summary>`) repeats the signature instead of describing the routine. Opt in with `"enabled": ["doc-malformed-summary"]`. Prose such as "Function that returns ..." is not matched.
