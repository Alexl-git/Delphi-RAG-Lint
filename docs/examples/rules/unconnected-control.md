---
rule: unconnected-control
units: Vcl.Forms, Vcl.StdCtrls
---

# unconnected-control

The user ticks Whole words, and the search does not know it: no line of the program reads the box.

## Wrong

```pascal
type
  TSearchForm = class(TForm)
    WholeWordsBox: TCheckBox;
  public
    function FindOptions: string;
  end;

{$R *.dfm}

function TSearchForm.FindOptions: string;
begin
  Result := 'all';
end;
```

```dfm
object SearchForm: TSearchForm
  object WholeWordsBox: TCheckBox
    Caption = 'Whole words'
  end
end
```

## Right

```pascal
type
  TSearchForm = class(TForm)
    WholeWordsBox: TCheckBox;
  public
    function FindOptions: string;
  end;

{$R *.dfm}

function TSearchForm.FindOptions: string;
begin
  if WholeWordsBox.Checked then
    Result := 'words'
  else
    Result := 'all';
end;
```

```dfm
object SearchForm: TSearchForm
  object WholeWordsBox: TCheckBox
    Caption = 'Whole words'
  end
end
```
