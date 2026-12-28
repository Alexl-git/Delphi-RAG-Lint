unit uConsole;

{ writeln-in-gui-app, hardcoded-string: a branch that this build leaves out does nothing in it. }

interface

uses
  Vcl.Forms, System.SysUtils;

{$DEFINE TRACE_PAINT}

procedure Paint(ACount: Integer);

implementation

procedure Paint(ACount: Integer);
begin
  {$IFDEF VERBOSE_BACKEND}
  WriteLn('[Paint] ', ACount); // OK writeln-in-gui-app
  raise Exception.Create('Painted without a canvas'); // OK hardcoded-string
  {$ENDIF}
  {$IFDEF TRACE_PAINT}
  WriteLn('[Trace] ', ACount); // HIT writeln-in-gui-app
  {$ENDIF}
  if ACount < 0 then
    raise Exception.Create('The count is below zero'); // HIT hardcoded-string
end;

end.