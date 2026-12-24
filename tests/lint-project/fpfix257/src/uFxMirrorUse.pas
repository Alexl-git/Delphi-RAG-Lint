unit uFxMirrorUse;

{ identifier-case-mismatch: P.Row against the C mirror field row is no finding; M.RowID against the mixed-case record field rowId and T.Count against the class field count are (positive controls). }

interface

uses
  uFxBase, uFxMirrorBase;

procedure FxMirrorTests(var P: TCPoint; var M: TFxMixedRec; T: TFxPlainThing);

implementation

procedure FxMirrorTests(var P: TCPoint; var M: TFxMixedRec; T: TFxPlainThing);
begin
  FxTakeInt(P.Row);  // CONTROL-CASE-MIRROR
  FxTakeInt(M.RowID);  // TRIGGER-CASE-MIXED
  FxTakeInt(T.Count);  // TRIGGER-CASE-CLASS
end;

end.
