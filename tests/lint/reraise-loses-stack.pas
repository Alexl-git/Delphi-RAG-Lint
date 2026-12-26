unit ReraiseLosesStack;

interface

uses System.SysUtils;

implementation

procedure P;
begin
  try
    WriteLn('x');
  except
    on E: Exception do
      raise E;
  end;
end;

procedure Q;
begin
  try
    WriteLn('x');
  except
    on E: Exception do
    begin
      WriteLn(E.Message);
      raise E;
    end;
    on F: EAbort do
    begin
      WriteLn(F.Message);
      raise;
    end;
  end;
end;

end.
