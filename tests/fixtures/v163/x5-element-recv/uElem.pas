unit uElem;

interface

type
  TFoo = class(TObject)
  public
    X: Integer;
  end;

  TFooArr = array of TFoo;

  TBox = class(TObject)
  private
    function GetItem(I: Integer): TFoo;
  public
    property Items[I: Integer]: TFoo read GetItem; default;
  end;

  TGList<T> = class(TObject)
  private
    function GetItem(I: Integer): T;
  public
    property Items[I: Integer]: T read GetItem; default;
  end;

procedure UseElems(A: TFooArr; B: TBox; L: TGList<TFoo>; S: array of TFoo; V: Variant; i: Integer);

implementation

function TBox.GetItem(I: Integer): TFoo;
begin
  Result := nil;
end;

function TGList<T>.GetItem(I: Integer): T;
begin
  Result := Default(T);
end;

procedure UseElems(A: TFooArr; B: TBox; L: TGList<TFoo>; S: array of TFoo; V: Variant; i: Integer);
var
  F: TFoo;
  n: Integer;
begin
  n := A[i].X;
  n := B[i].X;
  n := L[i].X;
  n := S[i].X;
  n := B.Items[i].X;
  n := V[i].X;
  F := A[i];
  n := F.X;
end;

end.
