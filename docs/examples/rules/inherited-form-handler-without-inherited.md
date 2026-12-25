---
rule: inherited-form-handler-without-inherited
scope: project
---

# inherited-form-handler-without-inherited

The new method replaces the handler of the ancestor form. What the ancestor prepared no longer happens.

## Wrong

```pascal
unit ChildView;

interface

uses
  System.Classes, Vcl.Forms, BaseView;

type
  TChildForm = class(TBaseForm)
    procedure FormCreate(Sender: TObject);
  end;

var
  ChildForm: TChildForm;

implementation

{$R *.dfm}

procedure TChildForm.FormCreate(Sender: TObject);
begin
  Color := 0;
end;

end.
```

```dfm
inherited ChildForm: TChildForm
  OnCreate = FormCreate
end
```

```pascal
unit BaseView;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TBaseForm = class(TForm)
    procedure FormCreate(Sender: TObject);
  end;

var
  BaseForm: TBaseForm;

implementation

{$R *.dfm}

procedure TBaseForm.FormCreate(Sender: TObject);
begin
  Caption := 'ready';
end;

end.
```

```dfm
object BaseForm: TBaseForm
  OnCreate = FormCreate
end
```

## Right

```pascal
unit ChildView;

interface

uses
  System.Classes, Vcl.Forms, BaseView;

type
  TChildForm = class(TBaseForm)
    procedure FormCreate(Sender: TObject);
  end;

var
  ChildForm: TChildForm;

implementation

{$R *.dfm}

procedure TChildForm.FormCreate(Sender: TObject);
begin
  inherited;
  Color := 0;
end;

end.
```

```dfm
inherited ChildForm: TChildForm
  OnCreate = FormCreate
end
```

```pascal
unit BaseView;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TBaseForm = class(TForm)
    procedure FormCreate(Sender: TObject);
  end;

var
  BaseForm: TBaseForm;

implementation

{$R *.dfm}

procedure TBaseForm.FormCreate(Sender: TObject);
begin
  Caption := 'ready';
end;

end.
```

```dfm
object BaseForm: TBaseForm
  OnCreate = FormCreate
end
```
