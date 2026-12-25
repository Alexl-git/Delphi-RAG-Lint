unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(const Text: string);
var
  Total: Integer;
begin
  total:= LENGTH(TEXT);
  writeln(total, ' text ', text);
end;

procedure Run;
begin
  One('');
  One('Total');
end;

end.
