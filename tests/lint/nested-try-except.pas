unit NestedTryExcept;

interface

implementation

procedure Nested;
begin
  try
    try
      Writeln('a');
    except
      Writeln('inner');
    end;
  except
    Writeln('outer');
  end;
end;

procedure Flat;
begin
  try
    Writeln('a');
  except
    Writeln('outer');
  end;
end;

procedure TryFinallyInside;
begin
  try
    try
      Writeln('a');
    finally
      Writeln('cleanup');
    end;
  except
    Writeln('outer');
  end;
end;

end.
