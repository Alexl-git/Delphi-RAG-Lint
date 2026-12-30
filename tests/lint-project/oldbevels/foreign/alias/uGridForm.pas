unit uGridForm;

{ Constants for the values of a scoped enumeration, as a large control library has them. No form and no panel uses this unit. }

interface

type
  {$SCOPEDENUMS ON}
  TGridStretch = (bvNone, bvLowered, bvRaised, fsNone, fsGroove, fsRaised);
  {$SCOPEDENUMS OFF}

const
  bvNone = TGridStretch.bvNone;
  bvRaised = TGridStretch.bvRaised;
  fsNone = TGridStretch.fsNone;
  fsRaised = TGridStretch.fsRaised;

implementation

end.
