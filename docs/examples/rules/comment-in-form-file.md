---
rule: comment-in-form-file
wrong-no-compile: the linker refuses a form file with a comment
---

# comment-in-form-file

Form files know no comments. The build ends with "Error opening file" and the name of the form, without a line, and Delphi cannot open the form. Write the note into the unit.

## Wrong

```pascal
unit OrderNote;

interface

uses
  Vcl.Forms;

type
  TOrderNoteForm = class(TForm)
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderNoteForm: TOrderNoteForm
  Caption = 'Note'
  ClientHeight = 200 // room for the long note
  ClientWidth = 400
end
```

## Right

```pascal
unit OrderNote;

interface

uses
  Vcl.Forms;

type
  // The form file gives it a height of 200: room for the long note
  TOrderNoteForm = class(TForm)
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderNoteForm: TOrderNoteForm
  Caption = 'Note'
  ClientHeight = 200
  ClientWidth = 400
end
```
