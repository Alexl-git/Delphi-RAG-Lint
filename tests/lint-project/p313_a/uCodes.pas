unit uCodes;

{ unused-global: a pointer type beside its record, and one of a family of constants whose neighbours are used, are kept on purpose. }

interface

function Answer(ACode: Integer): string;

implementation

type
  TSlot = record
    Size: Integer;
  end;
  PSlot = ^TSlot; // OK unused-global
  PForeign = ^Cardinal; // HIT unused-global
  TLoose = array[0..3] of Byte; // HIT unused-global

const
  FL_NONE = 0;
  FL_PART = 1; // OK unused-global
  FL_FULL = 2;
  FL_LAST = 4;

  fcList = 'LIST';
  fcSite = 'SITE'; // OK unused-global
  fcSize = 'SIZE';
  fcStat = 'STAT';

  OLD_LIMIT = 40; // HIT unused-global
  OLD_COUNT = 41; // HIT unused-global

  SNoFile = 'no file'; // HIT unused-global
  SBadCode = 'bad code';
  SGoodCode = 'good code';
  SLastCode = 'last code';

function Answer(ACode: Integer): string;
var
  Slot: TSlot;
begin
  Slot.Size:= ACode;
  case Slot.Size of
    FL_NONE: Result:= fcList;
    FL_FULL: Result:= fcSize;
    FL_LAST: Result:= fcStat + SBadCode;
  else
    Result:= SGoodCode + SLastCode;
  end;
end;

end.