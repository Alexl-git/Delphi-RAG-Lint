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

procedure BelowIf(X: Integer);
begin
  try
    WriteLn('x');
  except
    on E: Exception do
      if X > 1 then raise E;
    on F: EAbort do
    begin
      if X > 2 then
        raise F
      else if X > 1 then
      begin
        WriteLn(F.Message);
        raise F;
      end
      else
        raise;
    end;
  end;
end;

end.
