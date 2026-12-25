unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure Run;
begin
  Writeln(Format('plain', []), Format('', []), Format('100 %%', []), Format('it''s', []));
end;

end.
