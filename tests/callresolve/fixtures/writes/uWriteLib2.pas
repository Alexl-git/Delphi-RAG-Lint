unit uWriteLib2;

{ Fixture of DLT.CR.WriteRefsBind: exports a SECOND GClash. A bare write to
  GClash in uWriteUse is a write to this one: the unit named last in the uses
  clause wins. }

interface

var
  GClash: Integer;

implementation

end.
