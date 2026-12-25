---
rule: foreign-form-control-access
scope: project
---

# foreign-form-control-access

The caller depends on the layout of the other form. Renaming or replacing the control breaks code in another unit.

## Wrong

```pascal
program Demo;

uses
  Vcl.Forms,
  Options in 'Options.pas' {FormOptions},
  Caller in 'Caller.pas';

begin
  Application.CreateForm(TFormOptions, FormOptions);
  Show;
  Application.Run;
end.
```

```pascal
unit Caller;

interface

procedure Show;

implementation

uses
  Options;

procedure Show;
begin
  FormOptions.edtName.Text := 'Ann';
  FormOptions.Show;
end;

end.
```

```pascal
unit Options;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormOptions = class(TForm)
    edtName: TEdit;
  public
    procedure SetUserName(const AName: string);
  end;

var
  FormOptions: TFormOptions;

implementation

{$R *.dfm}

procedure TFormOptions.SetUserName(const AName: string);
begin
  edtName.Text := AName;
end;

end.
```

```dfm
object FormOptions: TFormOptions
  ClientHeight = 100
  ClientWidth = 200
  object edtName: TEdit
  end
end
```

## Right

```pascal
program Demo;

uses
  Vcl.Forms,
  Options in 'Options.pas' {FormOptions},
  Caller in 'Caller.pas';

begin
  Application.CreateForm(TFormOptions, FormOptions);
  Show;
  Application.Run;
end.
```

```pascal
unit Caller;

interface

procedure Show;

implementation

uses
  Options;

procedure Show;
begin
  FormOptions.SetUserName('Ann');
  FormOptions.Show;
end;

end.
```

```pascal
unit Options;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormOptions = class(TForm)
    edtName: TEdit;
  public
    procedure SetUserName(const AName: string);
  end;

var
  FormOptions: TFormOptions;

implementation

{$R *.dfm}

procedure TFormOptions.SetUserName(const AName: string);
begin
  edtName.Text := AName;
end;

end.
```

```dfm
object FormOptions: TFormOptions
  ClientHeight = 100
  ClientWidth = 200
  object edtName: TEdit
  end
end
```
