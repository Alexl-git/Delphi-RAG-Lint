unit NestedTry;

{ Fixture v166 R4 (rule nested-try-depth): the 4th nested try reports; three levels and sequential tries do not. }

interface

procedure DeepFour;
procedure DeepFive;
procedure ThreeLevels;
procedure Sequential;

implementation

procedure DeepFour;
begin
  try
    try
      try
        try  // FIRE nested-try-depth
          Step;
        finally
          Clean1;
        end;
      except
        Handle;
      end;
    finally
      Clean2;
    end;
  finally
    Clean3;
  end;
end;

procedure DeepFive;
begin
  try
    try
      try
        try  // FIRE nested-try-depth
          try
            Step;
          finally
            Clean1;
          end;
        finally
          Clean2;
        end;
      finally
        Clean3;
      end;
    finally
      Clean4;
    end;
  finally
    Clean5;
  end;
end;

procedure ThreeLevels;
begin
  try
    try
      try
        Step;
      finally
        Clean1;
      end;
    except
      Handle;
    end;
  finally
    Clean2;
  end;
end;

procedure Sequential;
begin
  try
    Step1;
  finally
    Clean1;
  end;
  try
    Step2;
  finally
    Clean2;
  end;
  try
    Step3;
  finally
    Clean3;
  end;
  try
    Step4;
  finally
    Clean4;
  end;
end;

end.