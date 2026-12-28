unit uOther;

interface

uses
  uGoneUnit, // OK used-unit-not-resolvable
  uMissingToo; // HIT used-unit-not-resolvable

implementation

end.