---
rule: inherited-wrong-method
---

# inherited-wrong-method

The override calls another method of the base class. The work of the base method is skipped and something else runs.

## Wrong

```pascal
type
  TBase = class
  public
    procedure Open; virtual;
    procedure Close; virtual;
  end;
  TFile2 = class(TBase)
  public
    procedure Close; override;
  end;

procedure TBase.Open;
begin
  Writeln('open');
end;

procedure TBase.Close;
begin
  Writeln('close');
end;

procedure TFile2.Close;
begin
  inherited Open;
end;
```

## Right

```pascal
type
  TBase = class
  public
    procedure Open; virtual;
    procedure Close; virtual;
  end;
  TFile2 = class(TBase)
  public
    procedure Close; override;
  end;

procedure TBase.Open;
begin
  Writeln('open');
end;

procedure TBase.Close;
begin
  Writeln('close');
end;

procedure TFile2.Close;
begin
  inherited Close;
  Writeln('file closed');
end;
```
