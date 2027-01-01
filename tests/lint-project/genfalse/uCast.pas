unit uCast;

{ FALSE318B: unsafe-typecast-without-is. TRow comes from a unit no index holds: what it descends from is not known. }

interface

uses
  uNotHere;

type
  TNamed = class
    Name: string;
  end;

  TRow = class(TBaseOfNoIndex) // HIT speculative-generality
    Id: Integer;
  end;

  TRowOfOrder = class(TRow)
    Order: Integer;
  end;

  TPlain = class
    Id: Integer;
  end;

  TPlainMore = class(TPlain)
    More: Integer;
  end;

  TPlainLast = class(TPlain)
    Last: Integer;
  end;

  TPlainClass = class of TPlain;

  TPlainValue = reference to function(APlain: TPlain): Integer;

procedure Unknown(ARow: TRow);
procedure Narrowing(ARow: TRow);
procedure Unrelated(APlain: TPlain);
procedure Same(APlain, AOther: TPlain);
procedure Inherits(APlain: TPlain);
procedure Unguarded(APlain: TPlain);
procedure Conditional(APlain: TPlain);
procedure Search;

implementation

var
  GText : string;
  GCount: Integer;
  GPlain: TPlain;

procedure Unknown(ARow: TRow);
begin
  GText:= TNamed(ARow).Name;
end;

procedure Narrowing(ARow: TRow);
begin
  GCount:= TRowOfOrder(ARow).Order; // HIT unsafe-typecast-without-is
end;

procedure Unrelated(APlain: TPlain);
begin
  GText:= TNamed(APlain).Name; // HIT unsafe-typecast-without-is
end;

procedure Same(APlain, AOther: TPlain);
begin
  if APlain.ClassType = TPlainMore then
    GCount:= TPlainMore(APlain).More + TPlainMore(AOther).More; // HIT unsafe-typecast-without-is
  if AOther.ClassType = TPlain then GCount:= 0;
end;

procedure Inherits(APlain: TPlain);
begin
  if APlain.InheritsFrom(TPlainMore) then GCount:= TPlainMore(APlain).More;
end;

procedure Unguarded(APlain: TPlain);
begin
  GCount:= TPlainMore(APlain).More; // HIT unsafe-typecast-without-is
end;

{ the unit and the class of the guard stand between directives, as those of the cast do }
procedure Conditional(APlain: TPlain);
begin
  if APlain is {$IFDEF OLD_NAMES}uOldCast{$ELSE}uCast{$ENDIF}.{$IFDEF OLD_NAMES}TNamed{$ELSE}TPlainMore{$ENDIF} then
    GCount:= {$IFDEF OLD_NAMES}uOldCast{$ELSE}uCast{$ENDIF}.{$IFDEF OLD_NAMES}TNamed{$ELSE}TPlainMore{$ENDIF}(APlain).More
  else
    GCount:= {$IFDEF OLD_NAMES}uOldCast{$ELSE}uCast{$ENDIF}.{$IFDEF OLD_NAMES}TNamed{$ELSE}TPlainLast{$ENDIF}(APlain).Last; // HIT unsafe-typecast-without-is
end;

function FirstOf(AClass: TPlainClass; AWanted: Integer; const AValue: TPlainValue): TPlain;
begin
  Result:= nil;
  if (GPlain is AClass) and (AValue(GPlain) = AWanted) then Result:= GPlain;
end;

{ the class goes into the same call as the function that casts to it }
procedure Search;
begin
  GPlain:= FirstOf(TPlainMore, 1,
    function(APlain: TPlain): Integer
    begin
      Result:= TPlainMore(APlain).More;
    end);
  GPlain:= FirstOf(TPlainMore, 1,
    function(APlain: TPlain): Integer
    begin
      Result:= TPlainLast(APlain).Last; // HIT unsafe-typecast-without-is
    end);
  GPlain:= FirstOf(TPlainMore, 1,
    function(APlain: TPlain): Integer
    begin
      Result:= TPlainMore(GPlain).More; // HIT unsafe-typecast-without-is
    end);
end;

end.
