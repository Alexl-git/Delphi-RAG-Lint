---
rule: ota-notifier-not-removed
units: ToolsAPI
---

# ota-notifier-not-removed

The IDE keeps the notifier after your package is unloaded and then calls code that is no longer in memory. Keep the index and remove the notifier when your object goes.

## Wrong

```pascal
type
  TIdeWatcher = class
  public
    constructor Create(const ANotifier: IOTAIDENotifier);
  end;

constructor TIdeWatcher.Create(const ANotifier: IOTAIDENotifier);
begin
  inherited Create;
  (BorlandIDEServices as IOTAServices).AddNotifier(ANotifier);
end;
```

## Right

```pascal
type
  TIdeWatcher = class
  strict private
    FIndex: Integer;
  public
    constructor Create(const ANotifier: IOTAIDENotifier);
    destructor Destroy; override;
  end;

constructor TIdeWatcher.Create(const ANotifier: IOTAIDENotifier);
begin
  inherited Create;
  FIndex := (BorlandIDEServices as IOTAServices).AddNotifier(ANotifier);
end;

destructor TIdeWatcher.Destroy;
begin
  (BorlandIDEServices as IOTAServices).RemoveNotifier(FIndex);
  inherited;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
