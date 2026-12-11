unit uW27;
{ EXT169-RES-A close evidence W2-7: `A[i].X` binds through the element type (fixed 1.63 FOLD-RES F6). }
interface
type
  TItem = class
  public
    X: Integer;
  end;
  TRec = record
    X: Integer;
  end;
procedure Probe(const A: array of TItem);
implementation
procedure Probe(const A: array of TItem);
var
  R: array of TRec;
  C: TArray<TItem>;
  N: Integer;
begin
  N := A[0].X; { w27-open-array }
  N := R[0].X; { w27-dyn-record }
  N := C[0].X; { w27-tarray }
end;
end.