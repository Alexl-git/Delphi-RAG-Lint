---
rule: form-no-ui-path
scope: project
---

# form-no-ui-path

No menu or button opens the form. It is created at every start and no user can ever see it.

## Wrong

```pascal
program Demo;

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  About in 'About.pas' {AboutForm};

begin
  Application.CreateForm(TFormMain, FormMain);
  Application.CreateForm(TAboutForm, AboutForm);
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
    btnAbout: TButton;
    procedure btnAboutClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  About;

procedure TFormMain.btnAboutClick(Sender: TObject);
begin
  AboutForm.Prepare;
  Caption := 'About';
end;

end.
```

```dfm
object FormMain: TFormMain
  object btnAbout: TButton
    OnClick = btnAboutClick
  end
end
```

```pascal
unit About;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TAboutForm = class(TForm)
  public
    procedure Prepare;
  end;

var
  AboutForm: TAboutForm;

implementation

{$R *.dfm}

procedure TAboutForm.Prepare;
begin
  Tag := 1;
end;

end.
```

```dfm
object AboutForm: TAboutForm
end
```

## Right

```pascal
program Demo;

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  About in 'About.pas' {AboutForm};

begin
  Application.CreateForm(TFormMain, FormMain);
  Application.CreateForm(TAboutForm, AboutForm);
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
    btnAbout: TButton;
    procedure btnAboutClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  About;

procedure TFormMain.btnAboutClick(Sender: TObject);
begin
  AboutForm.Prepare;
  AboutForm.ShowModal;
end;

end.
```

```dfm
object FormMain: TFormMain
  object btnAbout: TButton
    OnClick = btnAboutClick
  end
end
```

```pascal
unit About;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TAboutForm = class(TForm)
  public
    procedure Prepare;
  end;

var
  AboutForm: TAboutForm;

implementation

{$R *.dfm}

procedure TAboutForm.Prepare;
begin
  Tag := 1;
end;

end.
```

```dfm
object AboutForm: TAboutForm
end
```
