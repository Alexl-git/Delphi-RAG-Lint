---
rule: di-resolve-in-hot-handler
units: System.Classes, Vcl.Controls, Spring.Container
scope: project
no-compile: needs Spring4D
---

# di-resolve-in-hot-handler

Paint runs many times a second while the user moves a window. Each time the container looks for the service again, and the picture stutters. Ask once, in the constructor.

## Wrong

```pascal
type
  ITheme = interface
    ['{9B8A7C6D-5E4F-4A3B-8C2D-1E0F9A8B7C01}']
    function BackColor: Integer;
  end;

  TPanelView = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

procedure TPanelView.Paint;
begin
  Canvas.Brush.Color := GlobalContainer.Resolve<ITheme>.BackColor;
  Canvas.FillRect(ClientRect);
end;
```

## Right

```pascal
type
  ITheme = interface
    ['{9B8A7C6D-5E4F-4A3B-8C2D-1E0F9A8B7C01}']
    function BackColor: Integer;
  end;

  TPanelView = class(TCustomControl)
  strict private
    FTheme: ITheme;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

constructor TPanelView.Create(AOwner: TComponent);
begin
  inherited;
  FTheme := GlobalContainer.Resolve<ITheme>;
end;

procedure TPanelView.Paint;
begin
  Canvas.Brush.Color := FTheme.BackColor;
  Canvas.FillRect(ClientRect);
end;
```
