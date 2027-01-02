unit DHelp;

interface

uses
  ZBase;

type
  TZRecHelper = record helper for TZRec
    function Doubled: Integer;
  end;

implementation

function TZRecHelper.Doubled: Integer;
begin
  Result:= Self.Value * 2;
end;

end.
