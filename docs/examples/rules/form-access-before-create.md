---
rule: form-access-before-create
scope: project
---

# form-access-before-create

The other form is created after this one. Its variable is still nil, and the program stops at start.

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
    procedure FormCreate(Sender: TObject);
    procedure FormClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  Data;

procedure TFormMain.FormCreate(Sender: TObject);
begin
  Caption := DataForm.Caption;
end;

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
  OnCreate = FormCreate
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
    procedure FormCreate(Sender: TObject);
    procedure FormClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  Data;

procedure TFormMain.FormCreate(Sender: TObject);
begin
  Caption := 'Start';
end;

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
  OnCreate = FormCreate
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
