unit Mid;
interface
uses Plain, Help;
type
  THold = class
    FField: TBox;
    function GetIt: TBox;
    property Prop: TBox read FField;
    property Got: TBox read GetIt;
    function GetIt2(I: Integer): TBox;
    property Idx[I: Integer]: TBox read GetIt2;
  end;
function Func: TBox;
var GBox: TBox; GArr: array[0..1] of TBox; GDyn: array of TBox; GRec: record B: TBox end; GPtr: ^TBox;
implementation
function THold.GetIt: TBox; begin end;
function THold.GetIt2(I: Integer): TBox; begin end;
function Func: TBox; begin end;
end.
