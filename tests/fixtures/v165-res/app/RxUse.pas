unit RxUse;

interface

uses
  RxLib;

type
  TRxHost = class
  public
    Src: TRxSrc;
  end;

procedure Run(H: TRxHost; L: TRxList; O: TObject; P: Pointer);

implementation

procedure Run(H: TRxHost; L: TRxList; O: TObject; P: Pointer);
var
  S: string;
  N: Integer;
  Q: PRxRec;
  C: Char;
begin
  L.Clear;
  L[0].Run;
  H.Src.Lst[1].Run;
  S := L.Items[2].Name;
  H.Src.Arr[0].Run;
  H.Src.Bag[0].Run;
  S := H.Src.Bag['k'].Name;
  H.Src.Grid[0, 1].Clear;
  H.Src.Grid[0][1].Clear;
  S := H.Src.Grid[0][1].Name;
  S := H.Src.Grid[0][1][2].Name;
  H.Src.Nest[0, 1].Clear;
  H.Src.Nest[0][1].Clear;
  TRxList(O).Clear;
  S := TRxItem(O).Name;
  N := PRxRec(P).Count;
  N := PRxRec(P)^.Count;
  PRxRec(P).Item.Run;
  S := TRxList(O).Missing;
  TRxList(O)[0].Run;
  S := TRxList(O).Items[0].Name;
  S := TRxSrc(O).Lst[0].Name;
  S := TRxSrc(O).Grid[0, 1][2].Name;
  Q := P;
  N := Q^.Count;
  N := Q.Count;
  C := S[1];
  Writeln(S, N, C);
end;

end.