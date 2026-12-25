---
rule: form-autocreate-and-manual
scope: project
---

# form-autocreate-and-manual

The form created at start is lost when the variable is assigned again. It stays in memory, and two forms exist.

## Wrong

```pascal
program Demo;

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  Data in 'Data.pas' {DataForm};

begin
  Application.CreateForm(TFormMain, FormMain);
  Application.CreateForm(TDataForm, DataForm);
  Application.Run;
end.
```

```pascal
unit Main;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormMain = class(TForm)
    procedure FormClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  Data;

procedure TFormMain.FormClick(Sender: TObject);
begin
  DataForm := TDataForm.Create(Application);
  DataForm.Prepare;
  DataForm.Show;
end;

end.
```

```dfm
object FormMain: TFormMain
  OnClick = FormClick
end
```

```pascal
unit Data;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TDataForm = class(TForm)
  public
    procedure Prepare;
  end;

var
  DataForm: TDataForm;

implementation

{$R *.dfm}

procedure TDataForm.Prepare;
begin
  Tag := 1;
end;

end.
```

```dfm
object DataForm: TDataForm
end
```

## Right

```pascal
program Demo;

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  Data in 'Data.pas' {DataForm};

begin
  Application.CreateForm(TFormMain, FormMain);
  Application.CreateForm(TDataForm, DataForm);
  Application.Run;
end.
```

```pascal
unit Main;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormMain = class(TForm)
    procedure FormClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  Data;

procedure TFormMain.FormClick(Sender: TObject);
begin
  DataForm.Prepare;
  DataForm.Show;
end;

end.
```

```dfm
object FormMain: TFormMain
  OnClick = FormClick
end
```

```pascal
unit Data;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TDataForm = class(TForm)
  public
    procedure Prepare;
  end;

var
  DataForm: TDataForm;

implementation

{$R *.dfm}

procedure TDataForm.Prepare;
begin
  Tag := 1;
end;

end.
```

```dfm
object DataForm: TDataForm
end
```
