unit uLibTests;

interface

procedure RunLibTests;

implementation

uses
  uLib;

procedure RunLibTests;
begin
  if UsedOnlyByTests <> 2 then Halt(1);
end;

end.