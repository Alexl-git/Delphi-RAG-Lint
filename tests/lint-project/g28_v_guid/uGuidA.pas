unit uGuidA;
interface
type
  IPrinter = interface(IUnknown)
    ['{8A1B2C3D-1111-2222-3333-444455556666}']
    procedure Print;
  end;
  IStreamOne = interface(IUnknown)
    ['{8A1B2C3D-1111-2222-3333-444455557777}']
    procedure Read;
    procedure Write;
  end;
implementation
end.