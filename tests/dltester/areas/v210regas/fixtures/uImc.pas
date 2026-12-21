unit uImc;

interface

type
  IImcX = interface
    ['{2F1B6A1E-6D9C-4C3A-9A55-0B0C1D2E3F41}']
    procedure Refresh;
  end;

  IImcY = interface
    ['{2F1B6A1E-6D9C-4C3A-9A55-0B0C1D2E3F42}']
    procedure Refresh;
  end;

  IImcZ = interface
    ['{2F1B6A1E-6D9C-4C3A-9A55-0B0C1D2E3F43}']
    procedure Refresh;
  end;

  // Registered transient in TWO units (uContainerConfig, uDIContainerConfig).
  TImcX = class(TInterfacedObject, IImcX)
  public
    procedure Refresh;
  end;

  // Registered singleton TWICE in ONE unit (uContainerConfig): one fact, no unit named.
  TImcY = class(TInterfacedObject, IImcY)
  public
    procedure Refresh;
  end;

  // Registered once (uContainerConfig): the control, no unit named.
  TImcZ = class(TInterfacedObject, IImcZ)
  public
    procedure Refresh;
  end;

implementation

procedure TImcX.Refresh;
begin
end;

procedure TImcY.Refresh;
begin
end;

procedure TImcZ.Refresh;
begin
end;

end.