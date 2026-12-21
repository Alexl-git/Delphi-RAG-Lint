unit NestedTry;

interface

procedure Probe;

implementation

procedure Foo;
begin
end;

procedure Probe;
begin
  try
    try // FIRE
      Foo;
    except
      Foo;
    end;
  except
    Foo;
  end;
  try
    Foo;
  except
    try // FIRE
      Foo;
    except
      Foo;
    end;
  end;
  try
    try
      Foo;
    finally
      Foo;
    end;
  except
    Foo;
  end;
  try
    try
      Foo;
    except
      Foo;
    end;
  finally
    Foo;
  end;
  try
    Foo;
  except
    Foo;
  end;
  try
    Foo;
  except
    Foo;
  end;
end;

end.
