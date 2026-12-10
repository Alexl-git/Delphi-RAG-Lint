unit uD;

{$I cc18on.inc}

interface

uses
  uBase
  {$IFDEF D_ON}, uDx{$ENDIF}
  ;

function ValueD: Integer;

implementation

function ValueD: Integer;
begin
  Result := BaseValue + 2;
end;

end.