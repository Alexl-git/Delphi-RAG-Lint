unit Stranger;

interface

procedure Check(AJob: TObject);

implementation

procedure Check(AJob: TObject);
begin
  AJob.Free;
end;

end.
