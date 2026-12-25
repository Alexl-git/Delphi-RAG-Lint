unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(const S: string);
var
  text: string;
  total: Integer;
begin
  text:= S + 'total';
  total:= Length(text);
  Writeln(text, ' ', total);
end;

procedure Run;
begin
  One('');
  One('text');
end;

end.
