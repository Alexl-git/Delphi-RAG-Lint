unit uUsesTwins;

interface

uses
  uTwins;

type
  TCrate<T> = class
  private
    FCount: Integer;
  public
    constructor Create;
    procedure Tell;
  end;

procedure OwnClass;
procedure OwnGeneric;
procedure GenericOfAnotherUnit;

implementation

uses
  Unknown.Stubs;

constructor TCrate<T>.Create;
begin
  FCount := 1;
end;

procedure TCrate<T>.Tell;
begin
  Inc(FCount);
end;

procedure OwnClass;
var
  Loner: TLoner;
begin
  Loner := TLoner.Create; // HIT
  Loner.Tell;
end;

procedure OwnGeneric;
var
  Crate: TCrate<Integer>;
begin
  Crate := TCrate<Integer>.Create; // HIT
  Crate.Tell;
end;

{ TStub<T> comes from Unknown.Stubs, which the index does not know: it may be a record. The class of uTwins has no parameter. }
procedure GenericOfAnotherUnit;
var
  Stub: TStub<TObject>;
begin
  Stub := TStub<TObject>.Create; // MAYBE
  Stub.Tell;
end;

end.
