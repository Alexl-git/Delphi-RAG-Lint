unit uFilesOwn;

interface

function Answer(const AName: string): Integer;

implementation

uses
  uOwn;

const
  fmOpenRead = 0;

{ a routine of this project that only has the name of the RTL one }
function Answer(const AName: string): Integer;
begin
  Result := FileOpen(AName, fmOpenRead);
end;

end.
