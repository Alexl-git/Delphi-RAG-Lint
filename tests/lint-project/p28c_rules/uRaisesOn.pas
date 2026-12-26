unit uRaisesOn;

interface

procedure Load(pStep: TProcedure);
procedure Drop(pStep: TProcedure);

implementation

procedure RaiseOuterError(pCode: Integer);
begin
  RunError(pCode);
end;

procedure Load(pStep: TProcedure);
begin
  try
    pStep();
  except
    RaiseOuterError(3);
  end;
end;

procedure Close(pStep: TProcedure);
var
  Open: Boolean;
begin
  Open := True;
  try
    pStep();
  except
    Open := False;
    raise;
  end;
  Writeln(Open);
end;

procedure Drop(pStep: TProcedure);
begin
  try
    pStep();
  except // HIT
    // RaiseOuterError was here
    Writeln(0);
  end;
end;

end.
