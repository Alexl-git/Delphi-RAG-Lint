---
rule: hanging-handler
scope: project
also: unconnected-control
---

# hanging-handler

The method looks like an event handler, but no event calls it. A button that lost its handler does nothing, and the code suggests that it works.

## Wrong

```pascal
unit Ex_hanging_handler;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearchForm = class(TForm)
    btnClear: TButton;
    procedure btnClearClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TSearchForm.btnClearClick(Sender: TObject);
begin
  Caption := 'Search';
end;

end.
```

```dfm
object SearchForm: TSearchForm
  object btnClear: TButton
  end
end
```

## Right

```pascal
unit Ex_hanging_handler;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearchForm = class(TForm)
    btnClear: TButton;
    procedure btnClearClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TSearchForm.btnClearClick(Sender: TObject);
begin
  Caption := 'Search';
end;

end.
```

```dfm
object SearchForm: TSearchForm
  object btnClear: TButton
    OnClick = btnClearClick
  end
end
```
