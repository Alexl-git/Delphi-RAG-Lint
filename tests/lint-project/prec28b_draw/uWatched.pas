unit uWatched;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.SysUtils;

procedure WaitFor(var AValue: Integer; AWanted: Integer);
procedure Print(var AValue: Integer);

implementation

{ silent: another thread changes the variable }
procedure WaitFor(var AValue: Integer; AWanted: Integer);
begin
  while AValue <> AWanted do Sleep(1);
end;

procedure Print(var AValue: Integer);  // HIT
begin
  Writeln(AValue);
end;

end.
