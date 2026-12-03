unit uProp;

interface

type
  TRec = record
    Sub: Integer;
  end;

  TBase = class
  private
    FRec: TRec;
    FField: Integer;
    FItems: array[0..3] of Integer;
    function GetVal: Integer;
    procedure SetVal(const AV: Integer);
    function GetItem(I: Integer): Integer;
    function GetItem2(I, J: Integer): Integer;
    procedure SetOther(const AV: Integer);
  protected
    property Val: Integer read GetVal write SetVal;
    property Fld: Integer read FField write FField;
    property Items[I: Integer]: Integer read GetItem;
    property Part: Integer read FField;
    property Plain: Integer read GetVal;
  public
    property Dot: Integer read FRec.Sub write FRec.Sub;
  end;

  TMid = class(TBase)
  public
    property Val;
    property Fld default 3;
    property Items;
    property Part write SetOther;
  end;

  TLeaf = class(TMid)
  public
    property Val;
    property Plain: Integer read FField;
  end;

  TNoAnc = class(TNotIndexedAnywhere)
  public
    property Lost;
  end;

implementation

function TBase.GetVal: Integer; begin Result:= 0; end;
procedure TBase.SetVal(const AV: Integer); begin end;
function TBase.GetItem(I: Integer): Integer; begin Result:= 0; end;
function TBase.GetItem2(I, J: Integer): Integer; begin Result:= 0; end;
procedure TBase.SetOther(const AV: Integer); begin end;

end.
