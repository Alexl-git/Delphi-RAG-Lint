unit Types;

interface

type
  TJob = class
    Count: Integer;
  end;

procedure Check(AJob: TJob);

implementation

procedure Check(AJob: TJob);
begin
  if AJob.Count > 0 then Writeln('more');
end;

end.
