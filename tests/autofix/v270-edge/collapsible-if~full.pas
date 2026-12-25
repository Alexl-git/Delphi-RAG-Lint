unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

{$B+}
procedure One(O: TObject);
begin
  if O <> nil then
    if O.ClassName = 'TObject' then Writeln('object');
end;

procedure Run;
begin
  One(nil);
end;

end.
