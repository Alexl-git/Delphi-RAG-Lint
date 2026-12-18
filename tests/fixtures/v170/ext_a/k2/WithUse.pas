unit WithUse;

interface

uses
  AdUnit;

var
  GUsed: LongWord;
  GUsedPtr: PInt64;

procedure RunUsed;

implementation

procedure RunUsed;
begin
  GUsed := 1;
  GUsedPtr := nil;
end;

end.
