unit Typed;

// Fixture of the 2.2 typed rules (lane LSPS4). A brace-F marker comment (type, kind, anchor, optionally the word stale) is a DelphiLSP
// fact the test writes into the typefacts sidecar at the first whole-word anchor of its line; stale = written with a wrong file hash.
// A line ending with the word FIRE and a rule id must report that rule; every other line must stay silent. TExtHolder is declared
// nowhere: the index cannot type anything read through it, which is the whole point.

interface

type
  TBase = class
  public
    Name: string;
  end;

  TSub = class(TBase)
  public
    Extra: Integer;
  end;

  TWidget = class
  public
    Width: Integer;
  end;

  TPlain = class
  public
    Depth: Integer;
  end;

  TOwner = class
  private
    FHolder: TExtHolder;
  public
    Width: Integer;
    procedure WithPositive;
    procedure WithNoSurface;
    procedure WithNoFact;
    procedure WithStale;
    procedure CastPositive(pHolder: TExtHolder);
    procedure CastUpcast(pHolder: TExtHolder);
    procedure CastGuarded(pHolder: TExtHolder);
    procedure CastNoFact(pHolder: TExtHolder);
    procedure CastStale(pHolder: TExtHolder);
    procedure NarrowPositive(pHolder: TExtHolder);
    procedure NarrowSame(pHolder: TExtHolder);
    procedure NarrowFunction(pHolder: TExtHolder);
    procedure NarrowNoFact(pHolder: TExtHolder);
    procedure NarrowStale(pHolder: TExtHolder);
  end;

implementation

procedure TOwner.WithPositive;
begin
  with FHolder.Item do {F TWidget var Item}
    Width:= 1; // FIRE with-hides-outer-symbol
end;

procedure TOwner.WithNoSurface;
begin
  with FHolder.Item do {F TPlain var Item}
    Width:= 2;
end;

procedure TOwner.WithNoFact;
begin
  with FHolder.Item do
    Width:= 3;
end;

procedure TOwner.WithStale;
begin
  with FHolder.Item do {F TWidget var Item stale}
    Width:= 4;
end;

procedure TOwner.CastPositive(pHolder: TExtHolder);
begin
  TSub(pHolder.Item).Extra:= 1; {F TBase property Item} // FIRE unsafe-typecast-without-is
end;

procedure TOwner.CastUpcast(pHolder: TExtHolder);
begin
  TBase(pHolder.Item).Name:= 'x'; {F TSub property Item}
end;

procedure TOwner.CastGuarded(pHolder: TExtHolder);
begin
  if pHolder.Other is TSub then
    TSub(pHolder.Other).Extra:= 2; {F TBase property Other}
end;

procedure TOwner.CastNoFact(pHolder: TExtHolder);
begin
  TSub(pHolder.Item).Extra:= 3;
end;

procedure TOwner.CastStale(pHolder: TExtHolder);
begin
  TSub(pHolder.Item).Extra:= 4; {F TBase property Item stale}
end;

procedure TOwner.NarrowPositive(pHolder: TExtHolder);
var
  LSmall: Integer;
begin
  LSmall:= pHolder.Big; {F Int64 property Big} // FIRE assignment-narrows
  Extra(LSmall);
end;

procedure TOwner.NarrowSame(pHolder: TExtHolder);
var
  LBig: Int64;
begin
  LBig:= pHolder.Big; {F Int64 property Big}
  Extra(LBig);
end;

procedure TOwner.NarrowFunction(pHolder: TExtHolder);
var
  LSmall: Integer;
begin
  LSmall:= pHolder.Big; {F Int64 function Big}
  Extra(LSmall);
end;

procedure TOwner.NarrowNoFact(pHolder: TExtHolder);
var
  LSmall: Integer;
begin
  LSmall:= pHolder.Big;
  Extra(LSmall);
end;

procedure TOwner.NarrowStale(pHolder: TExtHolder);
var
  LSmall: Integer;
begin
  LSmall:= pHolder.Big; {F Int64 property Big stale}
  Extra(LSmall);
end;

end.