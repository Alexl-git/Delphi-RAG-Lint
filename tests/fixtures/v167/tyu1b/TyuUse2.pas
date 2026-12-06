unit TyuUse2;

{ TYU1B fixture: a unit that uses LibCore only -- neither the project's TShadowed nor the copy's
  TCopyThing is visible here. Markers // V1..V2. }

interface

uses
  LibCore;

type
  THolder2 = class
    G: TShadowed;   // V1
    H: TCopyThing;  // V2
  end;

implementation

end.
