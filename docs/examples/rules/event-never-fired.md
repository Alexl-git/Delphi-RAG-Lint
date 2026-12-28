---
rule: event-never-fired
units: System.Classes
scope: project
library: yes
---

# event-never-fired

You double-click the event in the Object Inspector, write the handler, and nothing happens. The property is there, the field is there, and the line that calls it was forgotten. Call the event at the place it is named after, or remove the property.

## Wrong

```pascal
type
  TLoader = class
  private
    FOnDone: TNotifyEvent;
  public
    procedure Load;
    property OnDone: TNotifyEvent read FOnDone write FOnDone;
  end;

procedure TLoader.Load;
begin
  Writeln('loaded');
end;
```

## Right

```pascal
type
  TLoader = class
  private
    FOnDone: TNotifyEvent;
  public
    procedure Load;
    property OnDone: TNotifyEvent read FOnDone write FOnDone;
  end;

procedure TLoader.Load;
begin
  Writeln('loaded');
  if Assigned(FOnDone) then
    FOnDone(Self);
end;
```
