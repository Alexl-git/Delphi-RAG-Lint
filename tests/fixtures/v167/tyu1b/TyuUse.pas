unit TyuUse;

{ TYU1B fixture: the sites. Markers // U1..U8 name the line the runner checks. }

interface

uses
  LibCore, LibCopy, LibCopy2, TyuScoped, TyuLoose, TyuOwn;

type
  THolder = class
    A: TBase;              // U1
    B: TPlain;             // U2
    C: TComparer;          // U3
    D: TLoose;             // U4
    E: TShadowed;          // U5
    F: TCopyThing;         // U6
    G: TCopyGen<Integer>;  // U7
    H: TDup;               // U8
  end;

implementation

end.
