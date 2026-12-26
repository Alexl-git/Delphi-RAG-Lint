---
rule: comment-names-missing-member
scope: project
library: yes
---

# comment-names-missing-member

The method was called Clear before. The compiler reads no comments, so the old name stays there, and the next reader searches for a method that does not exist.

## Wrong

```pascal
unit Carts;

interface

type
  TCart = class
  private
    FCount: Integer;
  public
    procedure Add;
    procedure Empty;
  end;

implementation

procedure TCart.Add;
begin
  // The counter starts again only in TCart.Clear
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
    procedure Add;
    procedure Empty;
  end;

implementation

procedure TCart.Add;
begin
  // The counter starts again only in TCart.Empty
  Inc(FCount);
end;

procedure TCart.Empty;
begin
  FCount := 0;
end;

end.
```
