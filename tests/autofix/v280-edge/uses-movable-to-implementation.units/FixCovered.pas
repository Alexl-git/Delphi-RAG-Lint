unit FixCovered;

interface

uses
  RunDeep2,
  Mov3,
  RunAfter4;

type
  TFixCoveredAlias = record A: TDeep2; B: TAfter4; end;

procedure ShowFixCovered;

implementation

procedure ShowFixCovered;
begin
  Writeln('FixCovered ', Val3);
end;

initialization
  Writeln('FixCovered itself');

end.
