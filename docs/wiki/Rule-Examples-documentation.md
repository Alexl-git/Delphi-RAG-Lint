# Rule examples: documentation

All groups: [Rule examples](Rule-Examples).

## comment-names-missing-member

A comment names Class.Member and the class has no such member (renamed, moved or removed)

The method was called Clear before. The compiler reads no comments, so the old name stays there, and the next reader searches for a method that does not exist.

Default: OFF, hint.

**Wrong**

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

**Right**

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

## doc-cref-unresolved

A cref in a doc comment names a type or member that is declared nowhere (renamed or removed)

The method was called Clear before. The compiler does not read doc comments, so the old name stays there, and the link in the help leads nowhere.

Default: ON, warning.

**Wrong**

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

**Right**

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

## doc-drift

DocInsight comment has drifted from the code it documents (--fix repairs the mechanically-safe subset)

The comment promises a result that the routine does not have. A wrong comment is worse than none: the reader believes it and looks for his error elsewhere.

Default: ON, warning.

**Wrong**

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal">The total in cents.</param>
/// <returns>True when the total was printed.</returns>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

**Right**

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

## doc-engine-refresh

Engine-written doc text (managed facts block or marked \<summary>) is behind the index -- run lint --fix or document --apply to refresh it

drag-lint wrote the facts block itself, and the code has changed since. The reader sees a caller that is gone. `drag-lint document --apply` writes the block again; do not edit it by hand.

Default: ON, info.

**Wrong**

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal">The total in cents.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// Called from: Invoices.PrintInvoice (Invoices.pas)
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

**Right**

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

## doc-example-does-not-compile

An example in a doc comment that is marked checked="true" does not compile against the project

The method was called Add before. The example in its comment still calls the old name, and everybody who copies it gets an error. The mark checked="true" says that the example is meant to compile, so the rule compiles it.

Default: OFF, warning.

**Wrong**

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

**Right**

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

## doc-malformed-summary

Doc summary opens like a declaration (procedure Foo(...)) instead of a description

The tool tip shows the declaration already. The comment repeats it and does not say what the routine is for.

Default: OFF, hint.

**Wrong**

```pascal
unit Totals;

interface

/// <summary>procedure PrintTotal(ATotal: Integer);</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

**Right**

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

## doc-orphan-block

Managed facts block is attached to no declaration -- a previous --apply stacked it above an existing block

Two blocks of facts stand above one routine. The first belongs to a routine that was deleted or moved, but the reader takes its facts for true. Delete the first one.

Default: ON, warning.

**Wrong**

```pascal
unit Totals;

interface

/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// Called from: Offers.PrintOffer (Offers.pas)
/// <!-- drag-lint:auto END -->
/// </remarks>

/// <summary>Prints the total of an order.</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// Called from: Invoices.PrintInvoice (Invoices.pas)
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

**Right**

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// Called from: Invoices.PrintInvoice (Invoices.pas)
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

## doc-param-no-description

A \<param> tag is present but has no description -- the parameter's meaning is still undocumented

The tag looks like documentation, but it says only what the declaration says already. Is the total in cents or in euros? That is the question.

Default: ON, warning.

**Wrong**

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal"></param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

**Right**

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

## doc-param-not-in-signature

A \<param> tag names a parameter the routine does not declare

The parameter was renamed, the comment was not. The tool tip in the editor shows a parameter that does not exist, and the real one has no description.

Default: ON, error.

**Wrong**

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ASum">The total in cents.</param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

**Right**

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

## doc-placeholder

Doc summary is a template placeholder (Summary here ...), not a description

The template was inserted and never filled in. The routine counts as documented, so nobody comes back to it.

Default: ON, hint.

**Wrong**

```pascal
unit Totals;

interface

/// <summary>Summary here</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

**Right**

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

## missing-doc

Public declaration has no DocInsight doc-comment

Callers have to read the body to learn what a public routine expects and returns.

Default: OFF, warning.

**Wrong**

```pascal
function Discount(ATotal: Integer): Integer;
begin
  Result := ATotal div 2;
end;
```

**Right**

```pascal
unit Ex_missing_doc;

interface

/// <summary>Half of the total, rounded down.</summary>
/// <param name="ATotal">The total in cents.</param>
/// <returns>The discount in cents.</returns>
function Discount(ATotal: Integer): Integer;

implementation

function Discount(ATotal: Integer): Integer;
begin
  Result := ATotal div 2;
end;

end.
```

## param-name-mismatch

Implementation parameter named differently from the declaration it implements; Help Insight and \<param> doc comments show the declared name

The declaration and the body give the parameter different names. Help texts show one, the code uses the other.

Default: ON, hint.

**Wrong**

```pascal
type
  TRoom = class
  public
    function Area(AWidth, AHeight: Integer): Integer;
  end;

function TRoom.Area(ALength, AHeight: Integer): Integer;
begin
  Result := ALength * AHeight;
end;
```

**Right**

```pascal
type
  TRoom = class
  public
    function Area(AWidth, AHeight: Integer): Integer;
  end;

function TRoom.Area(AWidth, AHeight: Integer): Integer;
begin
  Result := AWidth * AHeight;
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
