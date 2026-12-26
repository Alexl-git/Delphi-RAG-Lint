---
rule: doc-example-does-not-compile
scope: project
---

# doc-example-does-not-compile

The method was called Add before. The example in its comment still calls the old name, and everybody who copies it gets an error. The mark checked="true" says that the example is meant to compile, so the rule compiles it.

## Wrong

```pascal
unit Shelves;

interface

type
  TShelf = class
  private
    FCount: Integer;
  public
    /// <summary>Puts pieces on the shelf.</summary>
    /// <example><code checked="true">
    /// var Shelf := TShelf.Create;
    /// Shelf.Add(3);
    /// Shelf.Free;
    /// </code></example>
    procedure Put(ACount: Integer);
  end;

implementation

procedure TShelf.Put(ACount: Integer);
begin
  Inc(FCount, ACount);
end;

end.
```

## Right

```pascal
unit Shelves;

interface

type
  TShelf = class
  private
    FCount: Integer;
  public
    /// <summary>Puts pieces on the shelf.</summary>
    /// <example><code checked="true">
    /// var Shelf := TShelf.Create;
    /// Shelf.Put(3);
    /// Shelf.Free;
    /// </code></example>
    procedure Put(ACount: Integer);
  end;

implementation

procedure TShelf.Put(ACount: Integer);
begin
  Inc(FCount, ACount);
end;

end.
```