---
rule: doc-cref-unresolved
scope: project
library: yes
---

# doc-cref-unresolved

The method was called Clear before. The compiler does not read doc comments, so the old name stays there, and the link in the help leads nowhere.

## Wrong

```pascal
unit Carts;

interface

type
  TCart = class
  private
    FCount: Integer;
  public
    /// <summary>Adds one piece. To start again, call <see cref="TCart.Clear"/>.</summary>
    procedure Add;
    /// <summary>Takes all pieces out.</summary>
    procedure Empty;
  end;

implementation

procedure TCart.Add;
begin
  Inc(FCount);
end;

procedure TCart.Empty;
begin
  FCount := 0;
end;

end.
```

## Right

```pascal
unit Carts;

interface

type
  TCart = class
  private
    FCount: Integer;
  public
    /// <summary>Adds one piece. To start again, call <see cref="TCart.Empty"/>.</summary>
    procedure Add;
    /// <summary>Takes all pieces out.</summary>
    procedure Empty;
  end;

implementation

procedure TCart.Add;
begin
  Inc(FCount);
end;

procedure TCart.Empty;
begin
  FCount := 0;
end;

end.
```
