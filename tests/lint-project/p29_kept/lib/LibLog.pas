unit LibLog;

interface

type
  TLog = class
  public type
    TFile = record
      Name: string;
    end;
  public
    procedure Open;
  end;

implementation

procedure TLog.Open;
begin
  Free;
end;

end.
