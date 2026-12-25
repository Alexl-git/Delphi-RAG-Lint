---
rule: middle-man
scope: project
---

# middle-man

The class only passes calls on. Every new member of the worker needs another forwarding method.

## Wrong

```pascal
type
  TEngine = class
  public
    procedure Start;
    procedure Stop;
    procedure Reset;
  end;
  TCar = class
  private
    FEngine: TEngine;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Start;
    procedure Stop;
    procedure Reset;
  end;

procedure TEngine.Start;
begin
  Writeln('start');
end;

procedure TEngine.Stop;
begin
  Writeln('stop');
end;

procedure TEngine.Reset;
begin
  Writeln('reset');
end;

constructor TCar.Create;
begin
  inherited Create;
  FEngine := TEngine.Create;
end;

destructor TCar.Destroy;
begin
  FEngine.Free;
  inherited;
end;

procedure TCar.Start;
begin
  FEngine.Start;
end;

procedure TCar.Stop;
begin
  FEngine.Stop;
end;

procedure TCar.Reset;
begin
  FEngine.Reset;
end;
```

## Right

```pascal
type
  TEngine = class
  public
    procedure Start;
  end;
  TCar = class
  private
    FEngine: TEngine;
  public
    constructor Create;
    destructor Destroy; override;
    property Engine: TEngine read FEngine;
  end;

constructor TCar.Create;
begin
  inherited Create;
  FEngine := TEngine.Create;
end;

destructor TCar.Destroy;
begin
  FEngine.Free;
  inherited;
end;

procedure TEngine.Start;
begin
  Writeln('start');
end;
```
