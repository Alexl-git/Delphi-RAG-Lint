unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(const S: string; const A: AnsiString);
begin
  Writeln(Format('%s', [S]), '|', Format('%s', [A]), '|', Format('%s', ['%d']));
end;

procedure Run;
begin
  One('', '');
  One('%s', '100 %');
end;

end.
