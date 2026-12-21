unit uLibComp;

{ The LIBRARY half (2.2 LSPS6): stand-ins for RTL/VCL classes, indexed into a small library DB. The project half
  (..\proj\Mix.pas) declares TWidget from a unit nobody indexed, so only a DelphiLSP fact can say it is a TComponent. }

interface

type
  TComponent = class
  end;

  TLibControl = class(TComponent)
  end;

  TLibPlain = class
  end;

implementation

end.
