unit NoUse;

interface

var
  GWord: LongWord;
  GPtr: PInt64;
  GGuid: TGUID;
  GWhen: TDateTime;
  GOwn: TOwnThing;

procedure Run;

implementation

procedure Run;
begin
  GWord := 1;
  GPtr := nil;
  GGuid.D1 := 2;
  GWhen := 3;
  GOwn.Data := 4;
end;

end.
