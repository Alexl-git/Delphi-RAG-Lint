unit DiSwallow;

{ B7 di-registration-error-swallowed. }

interface

procedure RegisterAll;

implementation

procedure SafeRegister(const AProc: TProc);
begin
  try  // FIRE di-registration-error-swallowed
    AProc();
  except
    on E: Exception do; // swallow duplicate registration errors
  end;
end;

procedure NotSafe(const AProc: TProc);
begin
  AProc();
end;

procedure LoggedRegister(const AProc: TProc);
begin
  try
    AProc();
  except
    on E: Exception do Log(E.Message);
  end;
end;

procedure RegisterAll;
begin
  try
    GlobalContainer.RegisterType<TA>.Implements<IA>.AsSingleton;  // FIRE di-registration-error-swallowed
  except
    on E: Exception do ;
  end;
  try
    GlobalContainer.RegisterType<TB>.Implements<IB>;  // FIRE di-registration-error-swallowed
  except
  end;
  try
    GlobalContainer.RegisterInstance<IC>(TheC);  // FIRE di-registration-error-swallowed
  except
    on E: Exception do begin end;
  end;
  SafeRegister(procedure
    begin
      GlobalContainer.RegisterType<TD>.Implements<ID>.AsSingleton;
    end);
  SafeRegister(procedure
    begin
      GlobalContainer.RegisterType<TD2>.Implements<ID2>.AsSingleton;
    end);
  SafeRegister(procedure
    begin
      GlobalContainer.RegisterType<TD3>.Implements<ID3>.AsSingleton;
    end);
  GlobalContainer.RegisterType<TE>.Implements<IE>.AsSingleton;
  try
    GlobalContainer.RegisterType<TF>.Implements<IF>;
  except
    on E: Exception do raise;
  end;
  try
    GlobalContainer.RegisterType<TG>.Implements<IG>;
  except
    on E: Exception do Log(E.Message);
  end;
  try
    DoSomething;
  except
    on E: Exception do ;
  end;
  GlobalContainer.RegisterType<TH>.Implements<IH>;
  try
    Prepare;
  finally
    GlobalContainer.RegisterType<TI>.Implements<II>;
  end;
  NotSafe(procedure
    begin
      GlobalContainer.RegisterType<TJ>.Implements<IJ>;
    end);
  LoggedRegister(procedure
    begin
      GlobalContainer.RegisterType<TK>.Implements<IK>;
    end);
end;

end.
