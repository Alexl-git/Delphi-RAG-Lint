unit uUse;

interface

type
  TFoo = class
  public
    procedure Bar;
  end;

  TOther = class
  public
    procedure Ping;
  end;

  TOwner = class
  public
    F: TOther;
    procedure Work(F: TFoo);
  end;

var
  G: TOther;

procedure Outer(A: TFoo);
procedure Late;
procedure Siblings;
procedure InlineOuter;

implementation

procedure TFoo.Bar; begin end;
procedure TOther.Ping; begin end;

procedure TOwner.Work(F: TFoo);

  procedure Nested;
  begin
    F.Bar; // R5
  end;

begin
  Nested;
end;

procedure Outer(A: TFoo);
var
  L: TFoo;

  procedure Near;
  begin
    A.Bar; // R1
    L.Bar; // R2
  end;

  procedure Mid;

    procedure Deep;
    begin
      A.Bar; // R3
    end;

  begin
    Deep;
  end;

  procedure Shadows;
  var
    A: TOther;
  begin
    A.Ping; // R4
  end;

begin
  A.Bar; // C1
  Near;
  Mid;
  Shadows;
end;

procedure Late;

  procedure Early;
  begin
    G.Ping; // R6
    G.Bar; // N3
  end;

var
  G: TFoo;
begin
  G := nil;
  Early;
end;

procedure Siblings;

  procedure One;
  var
    Z: TFoo;
  begin
    Z := nil;
  end;

  procedure Two;
  begin
    Z.Bar; // N2
  end;

begin
  One;
  Two;
end;

procedure InlineOuter;

  procedure Before;
  begin
    K.Bar; // N1
  end;

begin
  var K: TFoo := nil;
  Before;
end;

end.
