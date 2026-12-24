unit uBareReraise;

{ Fixture of bare-reraise-outside-handler. A line marked HIT must carry the rule; every other line must not. }

interface

uses
  System.SysUtils;

procedure Plain;
procedure InFinally;
procedure InTryBody;
procedure InBeginEnd;
procedure NestedProc;
procedure NestedAnon;
procedure InHandlerList;
procedure InOnHandler;
procedure InOnElse;
procedure InNestedIf;
procedure InFinallyInsideHandler;
procedure RaiseWithObject;
procedure RaiseNew;

implementation

procedure Work; begin end;

procedure Plain;
begin
  raise; // HIT
end;

procedure InFinally;
begin
  try
    Work;
  finally
    raise; // HIT
  end;
end;

procedure InTryBody;
begin
  try
    raise; // HIT
  except
    on E: Exception do Work;
  end;
end;

procedure InBeginEnd;
begin
  begin
    Work;
    raise; // HIT
  end;
end;

procedure NestedProc;
  procedure Inner;
  begin
    raise; // HIT
  end;
begin
  try
    Work;
  except
    Inner;
  end;
end;

procedure NestedAnon;
var
  LProc: TProc;
begin
  try
    Work;
  except
    LProc:= procedure
      begin
        raise; // HIT
      end;
    LProc;
  end;
end;

procedure InHandlerList;
begin
  try
    Work;
  except
    Work;
    raise;
  end;
end;

procedure InOnHandler;
begin
  try
    Work;
  except
    on E: EAbort do raise;
    on E: Exception do
    begin
      Work;
      raise;
    end;
  end;
end;

procedure InOnElse;
begin
  try
    Work;
  except
    on E: EAbort do Work;
    else raise;
  end;
end;

procedure InNestedIf;
begin
  try
    Work;
  except
    if Random(2) = 0 then
      begin
        for var I: Integer:= 0 to 1 do
          if I = 1 then raise;
      end;
  end;
end;

procedure InFinallyInsideHandler;
begin
  try
    Work;
  except
    try
      Work;
    finally
      Work;
      raise;
    end;
  end;
end;

procedure RaiseWithObject;
begin
  raise Exception.Create('x');
end;

procedure RaiseNew;
begin
  try
    Work;
  except
    on E: Exception do raise Exception.Create(E.Message);
  end;
end;

end.
