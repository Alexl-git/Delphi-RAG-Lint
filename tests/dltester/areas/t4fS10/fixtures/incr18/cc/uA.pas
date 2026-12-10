unit uA;

{$I cc18cfg.inc}

interface

uses
  uBase
  {$IFDEF WITH_EXTRA}, uExtra{$ENDIF}
  ;

function ValueA: Integer;

implementation

function ValueA: Integer;
begin
  Result := BaseValue;
end;

end.