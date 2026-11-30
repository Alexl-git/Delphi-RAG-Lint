unit V161FpOrm3bBareExceptCond;

interface

procedure P(IgnoreErrors: Boolean);

implementation

procedure P(IgnoreErrors: Boolean);
begin
  try
    WriteLn('a');
  except
    if not IgnoreErrors then raise;
  end;
  try
    WriteLn('b');
  except
    WriteLn('log');
    if not IgnoreErrors then
      raise;
  end;
  try
    WriteLn('c');
  except
    if IgnoreErrors then WriteLn('ignored') else raise;
  end;
  try
    WriteLn('d');
  except
    if not IgnoreErrors then begin WriteLn('log'); raise; end;
  end;
  try
    WriteLn('e');
  except
    // if not IgnoreErrors then raise;
    WriteLn('swallowed');
  end;
  try
    WriteLn('f');
  except
    WriteLn('swallowed');
  end;
end;

end.