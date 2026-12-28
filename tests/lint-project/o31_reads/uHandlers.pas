unit uHandlers;

interface

procedure Tell(AText: string);

implementation

procedure SendError(const AText: string);
begin
  WriteLn(AText);
end;

procedure PumpDlg(const AText: string);
begin
  WriteLn(AText);
end;

procedure ClearError;
begin
  WriteLn('');
end;

procedure Tell(AText: string);
var
  Tries: Integer;
begin
  try
    WriteLn(AText);
  except // OK try-except-swallowed
    SendError('cannot write');
  end;
  try
    WriteLn(AText);
  except // OK try-except-swallowed
    PumpDlg('wrong format');
  end;
  try
    WriteLn(AText);
  except // HIT try-except-swallowed
    ClearError;
  end;
  Tries := 0;
  try
    WriteLn(AText);
  except // HIT try-except-swallowed
    Inc(Tries);
  end;
end;

end.