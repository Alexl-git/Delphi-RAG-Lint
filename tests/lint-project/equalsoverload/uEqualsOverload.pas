unit uEqualsOverload;

{ Fixture of equals-overload-not-override. A line marked HIT must carry the rule; every other line must not. }

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  THit = class
    function Equals(const AOther: THit): Boolean; // HIT
  end;

  TOverloadHit = class
  public
    function Equals(AOther: THit): Boolean; overload; // HIT
  end;

  TCovariantHit = class
  public
    function Equals(const AOther: TCovariantHit): Boolean; // HIT
  end;

  TReintroduced = class
  public
    function Equals(const AOther: TReintroduced): Boolean; reintroduce;
  end;

  TGood = class
  public
    function Equals(Obj: TObject): Boolean; override;
    function GetHashCode: Integer; override;
  end;

  TGoodBoth = class
  public
    function Equals(Obj: TObject): Boolean; overload; override;
    function Equals(const AOther: TGoodBoth): Boolean; overload;
    function GetHashCode: Integer; override;
  end;

  TUntypedObject = class
  public
    function Equals(Obj: TObject): Boolean; reintroduce;
  end;

  TEquatable = class(TInterfacedObject, IEquatable<TEquatable>)
  public
    function Equals(const AOther: TEquatable): Boolean; reintroduce;
  end;

  TStaticCompare = class
  public
    class function Equals(const A, B: THit): Boolean; reintroduce;
  end;

  TOtherName = class
  public
    function SameAs(const AOther: TOtherName): Boolean;
  end;

  IThing = interface
    function Equals(const AOther: IThing): Boolean;
  end;

  TImplThing = class(TInterfacedObject, IThing)
  public
    function Equals(const AOther: IThing): Boolean; reintroduce;
  end;

  TRec = record
    function Equals(const AOther: TRec): Boolean;
  end;

implementation

function THit.Equals(const AOther: THit): Boolean;
begin
  Result:= AOther <> nil;
end;

function TOverloadHit.Equals(AOther: THit): Boolean;
begin
  Result:= AOther <> nil;
end;

function TCovariantHit.Equals(const AOther: TCovariantHit): Boolean;
begin
  Result:= AOther <> nil;
end;

function TReintroduced.Equals(const AOther: TReintroduced): Boolean;
begin
  Result:= AOther <> nil;
end;

function TGood.Equals(Obj: TObject): Boolean;
begin
  Result:= Obj is TGood;
end;

function TGood.GetHashCode: Integer;
begin
  Result:= 1;
end;

function TGoodBoth.Equals(Obj: TObject): Boolean;
begin
  Result:= Obj is TGoodBoth;
end;

function TGoodBoth.Equals(const AOther: TGoodBoth): Boolean;
begin
  Result:= AOther <> nil;
end;

function TGoodBoth.GetHashCode: Integer;
begin
  Result:= 1;
end;

function TUntypedObject.Equals(Obj: TObject): Boolean;
begin
  Result:= Obj <> nil;
end;

function TEquatable.Equals(const AOther: TEquatable): Boolean;
begin
  Result:= AOther <> nil;
end;

class function TStaticCompare.Equals(const A, B: THit): Boolean;
begin
  Result:= A = B;
end;

function TOtherName.SameAs(const AOther: TOtherName): Boolean;
begin
  Result:= AOther <> nil;
end;

function TImplThing.Equals(const AOther: IThing): Boolean;
begin
  Result:= AOther <> nil;
end;

function TRec.Equals(const AOther: TRec): Boolean;
begin
  Result:= True;
end;

end.
