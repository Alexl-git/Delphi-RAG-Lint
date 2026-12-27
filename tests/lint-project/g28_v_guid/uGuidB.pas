unit uGuidB;
interface
type
  IScanner = interface(IUnknown) // HIT duplicate-interface-guid
    ['{8A1B2C3D-1111-2222-3333-444455556666}']
    procedure Scan;
  end;
  IStreamOther = interface(IUnknown) // OK duplicate-interface-guid
    ['{8A1B2C3D-1111-2222-3333-444455557777}']
    procedure Read;
    procedure Write;
  end;
implementation
end.