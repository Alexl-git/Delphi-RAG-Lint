unit uEl;
// lane fixture: every shape line ends in `//@ <group> <want>`: the type that owns X, ?Name = by written name only, - = untyped; DLT.V171renelem.Shapes reads them
interface
uses System.Generics.Collections, uAmbA, uAmbB;
type
  TOther = class
  public
    X: Integer;
    procedure Go;
  end;
  TRec = record
    X: Integer;
    procedure Go;
  end;
  PRec = ^TRec;
  TRecArr = array of TRec;
  TRecStat = array[0..3] of TRec;
  TGrid = array of array of TRec;
  TGrid2 = array[0..3, 0..3] of TRec;
  TBox = class
  private
    function GetItem(I: Integer): TRec;
    function GetCell(I, J: Integer): TRec;
    function GetNam(const S: string): TRec;
  public
    Arr: TRecArr;
    Shade: TRecArr;
    Kids: TArray<TBox>;
    property Items[I: Integer]: TRec read GetItem; default;
    property Cells[I, J: Integer]: TRec read GetCell;
    property Nam[const S: string]: TRec read GetNam;
    property Whole: TRecArr read Arr;
  end;
  TSubBox = class(TBox)
  end;
  IBox = interface
    function GetItem(I: Integer): TRec;
    property Items[I: Integer]: TRec read GetItem; default;
  end;
  TRecList = class(TList<TRec>)
  end;
  TGen<T> = class
  private
    function GetItem(I: Integer): T;
  public
    Data: TArray<T>;
    property Items[I: Integer]: T read GetItem; default;
  end;
  TUser = class(TBox)
  private
    FBox: TBox;
    FArr: array of TRec;
    FList: TList<TRec>;
    FMiss: array of TMissing;
  public
    procedure Run(const AOpen: array of TRec);
  end;
function MakeArr: TRecArr;
function MakeDup: TRecArr; overload;
function MakeDup(I: Integer): TArray<TOther>; overload;
function MakeBox: TBox;
function MakeTA: TArray<TRec>;
var GArr: array[0..9] of TRec;
  GRec: TRec;
  GCube: array[0..1, 0..1, 0..1] of TRec;
const CArr: array[0..1] of TRec = ((X: 1), (X: 2));
implementation
procedure TOther.Go;
begin
end;
procedure TRec.Go;
begin
end;
function TBox.GetItem(I: Integer): TRec;
begin
end;
function TBox.GetCell(I, J: Integer): TRec;
begin
end;
function TBox.GetNam(const S: string): TRec;
begin
end;
function TGen<T>.GetItem(I: Integer): T;
begin
end;
function MakeArr: TRecArr;
begin
end;
function MakeDup: TRecArr;
begin
end;
function MakeDup(I: Integer): TArray<TOther>;
begin
end;
function MakeTA: TArray<TRec>;
begin
end;
function MakeBox: TBox;
begin
end;
procedure TUser.Run(const AOpen: array of TRec);
const CLoc: array[0..1] of TRec = ((X: 1), (X: 2));
var
  PB: array of TBox;
  Shade: array of TOther;
  MO: array[0..1, 0..1] of TOther;
  Miss: array[0..1, 0..1] of TMissing;
  Amb: array[0..1, 0..1] of TAmb;
  V: Integer;
  ADyn: TRecArr;
  AStat: TRecStat;
  AInl: array[0..2] of TRec;
  AG: TGrid;
  AG2: TGrid2;
  AT: TArray<TRec>;
  ATT: TArray<TArray<TRec>>;
  AP: array of PRec;
  P: PRec;
  PA: ^TRecArr;
  B: TBox;
  SB: TSubBox;
  IB: IBox;
  L: TList<TRec>;
  OL: TObjectList<TBox>;
  RL: TRecList;
  D: TDictionary<string, TRec>;
  DL: TDictionary<string, TList<TRec>>;
  G: TGen<TRec>;
  O: TObject;
begin
  V:= AOpen[0].X; //@ control uEl.TRec
  V:= ADyn[0].X; //@ control uEl.TRec
  V:= AStat[0].X; //@ control uEl.TRec
  V:= AInl[0].X; //@ control uEl.TRec
  V:= AG[0][1].X; //@ control uEl.TRec
  V:= AT[0].X; //@ control uEl.TRec
  V:= ATT[0][1].X; //@ control uEl.TRec
  V:= PA^[0].X; //@ control uEl.TRec
  V:= B[0].X; //@ control uEl.TRec
  V:= B.Cells[0, 1].X; //@ control uEl.TRec
  V:= B.Nam['a'].X; //@ control uEl.TRec
  V:= B.Kids[0].Arr[1].X; //@ control uEl.TRec
  V:= B.Kids[0][1].X; //@ control uEl.TRec
  V:= SB[0].X; //@ control uEl.TRec
  V:= IB[0].X; //@ control uEl.TRec
  V:= L[0].X; //@ control uEl.TRec
  V:= OL[0].Arr[0].X; //@ control uEl.TRec
  V:= RL.Items[0].X; //@ control uEl.TRec
  V:= D['a'].X; //@ control uEl.TRec
  V:= G[0].X; //@ control uEl.TRec
  V:= FArr[0].X; //@ control uEl.TRec
  V:= GArr[0].X; //@ control uEl.TRec
  V:= MakeArr()[0].X; //@ control uEl.TRec
  V:= TBox(O)[0].X; //@ control uEl.TRec
  V:= MO[0][1].X; //@ dims uEl.TOther
  V:= Self.FArr[0].X; //@ qualified uEl.TRec
  V:= Self.FBox[0].X; //@ qualified uEl.TRec
  V:= Self[0].X; //@ qualified uEl.TRec
  V:= Self.Arr[0].X; //@ qualified uEl.TRec
  V:= uEl.GArr[0].X; //@ qualified uEl.TRec
  V:= uEl.GCube[0, 1, 0].X; //@ qualified uEl.TRec
  V:= uEl.CArr[0].X; //@ qualified uEl.TRec
  V:= AG[0, 1].X; //@ dims uEl.TRec
  V:= AG2[0, 1].X; //@ dims uEl.TRec
  V:= AG2[0][1].X; //@ dims uEl.TRec
  V:= GCube[0, 1, 0].X; //@ dims uEl.TRec
  V:= GCube[0][1, 0].X; //@ dims uEl.TRec
  V:= MO[0, 1].X; //@ dims uEl.TOther
  V:= P[0].X; //@ pointer uEl.TRec
  V:= PA[0].X; //@ pointer uEl.TRec
  V:= MakeArr[0].X; //@ result uEl.TRec
  V:= MakeBox[0].X; //@ result uEl.TRec
  V:= MakeTA[0].X; //@ result uEl.TRec
  V:= MakeTA()[0].X; //@ result uEl.TRec
  V:= MakeBox().Arr[0].X; //@ result uEl.TRec
  V:= TBox(O).Arr[0].X; //@ cast uEl.TRec
  V:= (O as TBox)[0].X; //@ cast uEl.TRec
  V:= (O as TBox).Arr[0].X; //@ cast uEl.TRec
  V:= (O as TList<TRec>)[0].X; //@ cast uEl.TRec
  V:= (B)[0].X; //@ cast uEl.TRec
  V:= (B.Arr)[0].X; //@ cast uEl.TRec
  with B do V:= Arr[0].X; //@ with uEl.TRec
  with B do V:= Items[0].X; //@ with uEl.TRec
  with B do V:= Shade[0].X; //@ with uEl.TRec
  V:= CLoc[0].X; //@ const uEl.TRec
  V:= G.Data[0].X; //@ generic uEl.TRec
  V:= G.Items[0].X; //@ generic uEl.TRec
  V:= MO[0].X; //@ empty -
  V:= GCube[0, 1].X; //@ empty -
  V:= PB[0, 1].X; //@ empty -
  V:= Miss[0, 1].X; //@ byname ?TMissing
  V:= Self.FMiss[0].X; //@ byname ?TMissing
  V:= FMiss[0].X; //@ control ?TMissing
  V:= Amb[0, 1].X; //@ dims uAmbB.TAmb
  V:= MakeDup[0].X; //@ empty -
  V:= (O as TMissing)[0].X; //@ empty -
  V:= uGone.GArr[0].X; //@ empty -
end;
end.
