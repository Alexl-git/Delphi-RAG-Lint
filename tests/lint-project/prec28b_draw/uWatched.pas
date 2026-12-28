unit uWatched;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.SysUtils, uWatchedMem;

type
  TWatchedPair = record
    First, Second: TObject;
  end;

procedure WaitFor(var AValue: Integer; AWanted: Integer);
procedure Print(var AValue: Integer);
procedure Release(var ARec: TWatchedPair);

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

{ 2.11, silent: FreeAndNil is declared const [ref] and still sets the fields }
procedure Release(var ARec: TWatchedPair);
begin
  FreeAndNil(ARec.First);
  FreeAndNil(ARec.Second);
end;

end.
