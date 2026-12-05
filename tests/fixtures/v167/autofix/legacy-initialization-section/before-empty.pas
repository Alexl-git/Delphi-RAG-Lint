unit RcfUnit;

{ legacy-initialization-section autofix: an EMPTY legacy block -> the begin line goes, end. stays }

interface

procedure RunAll;

implementation

procedure RunAll;
begin
  Writeln('run');
end;

begin
end.