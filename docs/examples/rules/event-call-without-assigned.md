---
rule: event-call-without-assigned
units: System.Classes
---

# event-call-without-assigned

Nobody has to connect the event. Without a handler the call jumps to address 0, and the user of your component gets an access violation.

## Wrong

```pascal
type
  TImporter = class
  strict private
    FOnDone: TNotifyEvent;
  public
    procedure Run;
    property OnDone: TNotifyEvent read FOnDone write FOnDone;
  end;

procedure TImporter.Run;
begin
  Writeln('importing');
  FOnDone(Self);
end;
```

## Right

```pascal
type
  TImporter = class
  strict private
    FOnDone: TNotifyEvent;
  public
    procedure Run;
    property OnDone: TNotifyEvent read FOnDone write FOnDone;
  end;

procedure TImporter.Run;
begin
  Writeln('importing');
  if Assigned(FOnDone) then
    FOnDone(Self);
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
