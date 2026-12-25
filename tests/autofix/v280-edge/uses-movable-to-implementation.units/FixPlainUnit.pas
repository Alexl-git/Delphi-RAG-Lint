unit FixPlainUnit;

interface

uses
  Mov1,
  RunAfter1;

type
  TFixPlainUnitAlias = TAfter1;

procedure ShowFixPlainUnit;

implementation

procedure ShowFixPlainUnit;
begin
  Writeln('FixPlainUnit ', Val1);
end;

initialization
  Writeln('FixPlainUnit itself');

end.
