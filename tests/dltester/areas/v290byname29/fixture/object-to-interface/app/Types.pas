unit Types;

interface

type
  IJob = interface
    ['{D2A4B6C8-1E3F-4A5B-8C7D-9E0F1A2B3C01}']
    procedure Execute;
  end;

  TJob = class(TInterfacedObject, IJob)
  public
    procedure Execute;
  end;

implementation

procedure TJob.Execute;
begin
  Writeln('done');
end;

end.
