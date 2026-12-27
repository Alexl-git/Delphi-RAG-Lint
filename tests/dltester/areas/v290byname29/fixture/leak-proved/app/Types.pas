unit Types;

interface

type
  TJob = class
    procedure Run;
  end;

implementation

procedure TJob.Run;
begin
  Writeln('run');
end;

end.
