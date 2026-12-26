---
rule: component-missing-free-notification
units: System.Classes, Vcl.Controls
---

# component-missing-free-notification

When somebody deletes the linked control, the field still points to it. The next access crashes, often in the form designer. FreeNotification asks the control to say goodbye.

## Wrong

```pascal
type
  THintLink = class(TComponent)
  strict private
    FControl: TControl;
  published
    property Control: TControl read FControl write FControl;
  end;
```

## Right

```pascal
type
  THintLink = class(TComponent)
  strict private
    FControl: TControl;
    procedure SetControl(AControl: TControl);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  published
    property Control: TControl read FControl write SetControl;
  end;

procedure THintLink.SetControl(AControl: TControl);
begin
  if Assigned(FControl) then
    FControl.RemoveFreeNotification(Self);
  FControl := AControl;
  if Assigned(FControl) then
    FControl.FreeNotification(Self);
end;

procedure THintLink.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FControl) then
    FControl := nil;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
