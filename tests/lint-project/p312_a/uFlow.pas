unit uFlow;

interface

type
  TKind = (kFirst, kSecond);

  TItem = class
  public
    Name: string;
    Size: Integer;
  end;

  TPair = record
    A, B: Integer;
  end;

procedure Show(AList, AItem: TItem);
procedure Forget(AItem: TItem);
procedure Count(var ATotal: Integer);
function PairOf(AKind: TKind; AValue: Integer): TPair;
function PairIn(AItem: TItem; AKind: TKind): TPair;
function Half(AKind: TKind): Integer;

implementation

{ the second target of a with is read like the first }
procedure Show(AList, AItem: TItem);
var
  Seen: TItem; // OK write-only-local
begin
  Seen:= AItem;
  with AList, Seen do
    Size:= 1; // HIT with-hides-outer-symbol
end;

procedure Forget(AItem: TItem);
var
  Seen: TItem; // HIT write-only-local
begin
  Seen:= AItem;
end;

{ a procedure has no result, the variable only has the name }
procedure Count(var ATotal: Integer); // OK function-result-not-set
var
  Result: Integer;
begin
  if ATotal > 0 then
  begin
    Result:= ATotal * 2;
    ATotal:= Result;
  end;
end;

function PairOf(AKind: TKind; AValue: Integer): TPair; // OK function-result-not-set
begin
  case AKind of
    kFirst:
      begin
        Result.A:= AValue;
        Result.B:= 0;
      end;
    kSecond:
      begin
        Result.A:= 0;
        Result.B:= AValue;
      end;
  end;
end;

function PairIn(AItem: TItem; AKind: TKind): TPair; // OK function-result-not-set
begin
  with AItem do
    case AKind of
      kFirst: Result.A:= Size;
      kSecond: Result.B:= Size;
    end;
end;

function Half(AKind: TKind): Integer; // HIT function-result-not-set
begin
  case AKind of
    kFirst: Result:= 1;
  end;
end;

end.
