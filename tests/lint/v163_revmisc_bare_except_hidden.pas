unit V163RevMiscBareExceptHidden;

interface

procedure P(IgnoreErrors: Boolean);

implementation

procedure P(IgnoreErrors: Boolean);
begin
  try
    WriteLn('a');
  except
    WriteLn('swallowed');
    { if not IgnoreErrors then raise; }
    WriteLn('still swallowed');
  end;
  try
    WriteLn('b');
  except
    WriteLn('swallowed');
    (* if not IgnoreErrors then raise; *)
    WriteLn('still swallowed');
  end;
  try
    WriteLn('c');
  except
    WriteLn('if bad then raise;');
  end;
  try
    WriteLn('d');
  except
    if not IgnoreErrors then begin { raise; } WriteLn('log'); end;
  end;
  try
    WriteLn('e');
  except
    if IgnoreErrors {skip} and (Length('x') > 0) then WriteLn('ignored') else raise;
  end;
  try
    WriteLn('f');
  except
    if not IgnoreErrors then
    begin
      WriteLn('log'); // keep going
      raise;
    end;
  end;
end;

end.
