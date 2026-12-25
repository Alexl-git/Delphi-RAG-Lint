unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(Count: Integer; const Text: string);
begin
  Writeln('Count ', Count, Text);
end;

procedure Run;
begin
  One(0, '');
  One(MaxInt, 'Text');
end;

end.
