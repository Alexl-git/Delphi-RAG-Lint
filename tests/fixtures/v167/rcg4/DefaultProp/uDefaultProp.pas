unit uDefaultProp;

{ G4.2 fixture: a default array property named explicitly (X.Items[I]) reports; X[I], a non-default indexed property
  (TCollection.Items), a bare Items[I] inside the class and a with-block stay silent. }

interface

uses
  System.Classes, System.Generics.Collections;

type
  TBag = class
  private
    FData: TList<Integer>;
    function GetItem(AIndex: Integer): Integer;
    function GetSlot(AIndex: Integer): Integer;
  public
    property Item[AIndex: Integer]: Integer read GetItem; default;
    property Slot[AIndex: Integer]: Integer read GetSlot;
  end;

  TMyList = class(TList<Integer>)
  public
    function FirstOne: Integer;
    function SecondOne: Integer;
  end;

procedure Demo(L: TList<Integer>; SL: TStringList; Coll: TCollection; B: TBag; P: TObject);

implementation

function TBag.GetItem(AIndex: Integer): Integer;
begin
  Result := FData[AIndex];
end;

function TBag.GetSlot(AIndex: Integer): Integer;
begin
  Result := FData.Count + AIndex;
end;

function TMyList.FirstOne: Integer;
begin
  Result := Items[0];
end;

function TMyList.SecondOne: Integer;
begin
  Result := Self.Items[1];
end;

procedure Demo(L: TList<Integer>; SL: TStringList; Coll: TCollection; B: TBag; P: TObject);
var
  X: Integer;
  S: string;
  C: TCollectionItem;
begin
  X := L.Items[0]; // FIRE
  S := SL.Strings[0]; // FIRE
  X := X + B.Item[1]; // FIRE
  X := X + L.Items [2]; // FIRE
  X := X + L[0];
  S := S + SL[0];
  C := Coll.Items[0];
  X := X + B.Slot[0];
  X := X + B[2];
  X := X + L.Count;
  X := X + TList<Integer>(P).Items[0];
  with L do
    X := X + Items[0];
  if (X > 0) and (S <> '') and (C <> nil) then
    Writeln(X);
end;

end.
