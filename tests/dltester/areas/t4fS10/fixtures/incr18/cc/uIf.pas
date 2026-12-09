unit uIf;

interface

uses
  uConsts;

function ValueIf: Integer;

implementation

{$IF CC_LEVEL > 1}
uses
  uIfX;
{$IFEND}

function ValueIf: Integer;
begin
  Result := CC_LEVEL;
end;

end.