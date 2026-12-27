---
rule: dfm-colour-ignored-by-style
scope: project
library: yes
---

# dfm-colour-ignored-by-style

The style draws the edit in its own colours: nobody sees the yellow, and the hint it should give is lost. Take seClient and seFont out of StyleElements and set both colours.

## Wrong

```pascal
program Demo;

uses
  Vcl.Forms,
  Vcl.Themes,
  Vcl.Styles,
  Orders in 'Orders.pas' {OrderForm};

begin
  TStyleManager.TrySetStyle('Windows Modern Dark');
  Application.CreateForm(TOrderForm, OrderForm);
  Application.Run;
end.
```

```pascal
unit Orders;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    NameEdit: TEdit;
    procedure NameEditChange(Sender: TObject);
  end;

var
  OrderForm: TOrderForm;

implementation

{$R *.dfm}

procedure TOrderForm.NameEditChange(Sender: TObject);
begin
  Caption := NameEdit.Text;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Color = clYellow
    OnChange = NameEditChange
  end
end
```

```text Demo.dproj
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Demo.dpr</MainSource>
    <Custom_Styles>&quot;Windows Modern Dark|VCLSTYLE|$(BDSCOMMONDIR)\Styles\WindowsModernDark.vsf&quot;</Custom_Styles>
  </PropertyGroup>
  <ItemGroup>
    <DCCReference Include="Orders.pas"><Form>OrderForm</Form></DCCReference>
  </ItemGroup>
</Project>
```

## Right

```pascal
program Demo;

uses
  Vcl.Forms,
  Vcl.Themes,
  Vcl.Styles,
  Orders in 'Orders.pas' {OrderForm};

begin
  TStyleManager.TrySetStyle('Windows Modern Dark');
  Application.CreateForm(TOrderForm, OrderForm);
  Application.Run;
end.
```

```pascal
unit Orders;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    NameEdit: TEdit;
    procedure NameEditChange(Sender: TObject);
  end;

var
  OrderForm: TOrderForm;

implementation

{$R *.dfm}

procedure TOrderForm.NameEditChange(Sender: TObject);
begin
  Caption := NameEdit.Text;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Color = clYellow
    Font.Color = clBlack
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
    StyleElements = [seBorder]
    OnChange = NameEditChange
  end
end
```

```text Demo.dproj
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Demo.dpr</MainSource>
    <Custom_Styles>&quot;Windows Modern Dark|VCLSTYLE|$(BDSCOMMONDIR)\Styles\WindowsModernDark.vsf&quot;</Custom_Styles>
  </PropertyGroup>
  <ItemGroup>
    <DCCReference Include="Orders.pas"><Form>OrderForm</Form></DCCReference>
  </ItemGroup>
</Project>
```
