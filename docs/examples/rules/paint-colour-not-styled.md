---
rule: paint-colour-not-styled
scope: project
---

# paint-colour-not-styled

clWindow is the colour of Windows. Under a dark style the badge is a white box between dark controls.

## Wrong

```pascal
program Demo;

uses
  Vcl.Forms,
  Vcl.Themes,
  Vcl.Styles,
  Badges in 'Badges.pas';

begin
  TStyleManager.TrySetStyle('Windows Modern Dark');
  Application.Run;
end.
```

```pascal
unit Badges;

interface

uses
  Vcl.Controls;

type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

implementation

uses
  Vcl.Graphics, Vcl.Themes;

procedure TBadge.Paint;
begin
  Canvas.Brush.Color:= clWindow;
  Canvas.FillRect(ClientRect);
end;

end.
```

```text Demo.dproj
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Demo.dpr</MainSource>
    <Custom_Styles>&quot;Windows Modern Dark|VCLSTYLE|$(BDSCOMMONDIR)\Styles\WindowsModernDark.vsf&quot;</Custom_Styles>
  </PropertyGroup>
  <ItemGroup>
    <DCCReference Include="Badges.pas"/>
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
  Badges in 'Badges.pas';

begin
  TStyleManager.TrySetStyle('Windows Modern Dark');
  Application.Run;
end.
```

```pascal
unit Badges;

interface

uses
  Vcl.Controls;

type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

implementation

uses
  Vcl.Graphics, Vcl.Themes;

procedure TBadge.Paint;
begin
  Canvas.Brush.Color:= StyleServices.GetSystemColor(clWindow);
  Canvas.FillRect(ClientRect);
end;

end.
```

```text Demo.dproj
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Demo.dpr</MainSource>
    <Custom_Styles>&quot;Windows Modern Dark|VCLSTYLE|$(BDSCOMMONDIR)\Styles\WindowsModernDark.vsf&quot;</Custom_Styles>
  </PropertyGroup>
  <ItemGroup>
    <DCCReference Include="Badges.pas"/>
  </ItemGroup>
</Project>
```
