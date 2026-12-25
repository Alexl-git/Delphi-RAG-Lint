---
rule: virtual-method-in-constructor
scope: project
---

# virtual-method-in-constructor

A constructor calls a virtual method before the descendant's constructor has run, so an override works with fields that are not set yet.

## Wrong

```pascal
type
  TShape = class
  public
    constructor Create;
    procedure Draw; virtual;
  end;

  TCircle = class(TShape)
  public
    procedure Draw; override;
  end;

constructor TShape.Create;
begin
  inherited Create;
  Draw;
end;

procedure TShape.Draw;
begin
  Writeln('shape');
end;

procedure TCircle.Draw;
begin
  Writeln('circle');
end;
```

## Right

```pascal
type
  TShape = class
  public
    procedure AfterConstruction; override;
    procedure Draw; virtual;
  end;

  TCircle = class(TShape)
  public
    procedure Draw; override;
  end;

procedure TShape.AfterConstruction;
begin
  inherited;
  Draw;
end;

procedure TShape.Draw;
begin
  Writeln('shape');
end;

procedure TCircle.Draw;
begin
  Writeln('circle');
end;
```
