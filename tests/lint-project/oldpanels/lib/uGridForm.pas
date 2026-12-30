unit uGridForm;

{ A constant of the name of a value of TPanel, beside another enumeration. Vcl.ExtCtrls does not use this unit. }

interface

type
  {$SCOPEDENUMS ON}
  TGridStretch = (bvNone, bvRaised);
  {$SCOPEDENUMS OFF}

const
  bvRaised = TGridStretch.bvRaised;

implementation

end.
