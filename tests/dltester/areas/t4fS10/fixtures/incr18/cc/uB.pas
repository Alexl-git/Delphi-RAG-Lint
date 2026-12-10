unit uB;

{$I cc18opt.inc}

interface

uses
  uBase
  {$IFDEF OPT_ON}, uOpt{$ENDIF}
  ;

function ValueB: Integer;

implementation

function ValueB: Integer;
begin
  Result := BaseValue + 1;
end;

end.