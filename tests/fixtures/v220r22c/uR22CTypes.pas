unit uR22CTypes;

{ Fixture for DLTester area v220r22c (2.2 rows X10 / X12 / X14 + the N44 inline-var row):
  receivers typed through a call chain. Types only; the sites are in uR22CUse. }

interface

type
  TR22Leaf = class
  public
    procedure Touch;
    function Name: string;
  end;

  TR22Mid = class
  private
    FLeaf: TR22Leaf;
  public
    function GetLeaf: TR22Leaf;
    function Step(pN: Integer): TR22Mid; overload;
    function Step(const pS: string): TR22Mid; overload;
    function Mixed(pN: Integer): TR22Leaf; overload;
    function Mixed(const pS: string): TR22Mid; overload;
    property Leaf: TR22Leaf read FLeaf;
  end;

  TR22BaseHolder = class
  private
    FMid: TR22Mid;
  public
    property Mid: TR22Mid read FMid;
  end;

  TR22Holder = class(TR22BaseHolder)
  public
    function MakeMid(pN: Integer): TR22Mid;
    function MidAt: TR22Mid;
  end;

  TR22Rec = record
    Mid: TR22Mid;
    Count: Integer;
  end;

  TR22Leaves = array of TR22Leaf;

  TR22StrHelper = record helper for string
    function Trimmed: string;
    function Upper: string;
    function Len: Integer;
    function Part(pFrom: Integer): string;
  end;

  TR22Mode = (rmOne, rmTwo);

  TR22ModeHelper = record helper for TR22Mode
    function Code: Integer;
  end;

  TR22IntHelper = record helper for Integer
    function Text: string;
  end;

function R22MakeHolder: TR22Holder;
function R22Text(pN: Integer): string;
function R22Leaves: TR22Leaves;

const
  R22_LIMIT = 10;

implementation

procedure TR22Leaf.Touch;
begin
end;

function TR22Leaf.Name: string;
begin
  Result:= ClassName;
end;

function TR22Mid.GetLeaf: TR22Leaf;
begin
  Result:= FLeaf;
end;

function TR22Mid.Step(pN: Integer): TR22Mid;
begin
  Result:= Self;
end;

function TR22Mid.Step(const pS: string): TR22Mid;
begin
  Result:= Self;
end;

function TR22Mid.Mixed(pN: Integer): TR22Leaf;
begin
  Result:= FLeaf;
end;

function TR22Mid.Mixed(const pS: string): TR22Mid;
begin
  Result:= Self;
end;

function TR22ModeHelper.Code: Integer;
begin
  Result:= Ord(Self);
end;

function TR22Holder.MakeMid(pN: Integer): TR22Mid;
begin
  Result:= Mid;
end;

function TR22Holder.MidAt: TR22Mid;
begin
  Result:= Mid;
end;

function TR22StrHelper.Trimmed: string;
begin
  Result:= Self;
end;

function TR22StrHelper.Upper: string;
begin
  Result:= Self;
end;

function TR22StrHelper.Len: Integer;
begin
  Result:= 0;
end;

function TR22StrHelper.Part(pFrom: Integer): string;
begin
  Result:= Self;
end;

function TR22IntHelper.Text: string;
begin
  Result:= '';
end;

function R22MakeHolder: TR22Holder;
begin
  Result:= nil;
end;

function R22Text(pN: Integer): string;
begin
  Result:= '';
end;

function R22Leaves: TR22Leaves;
begin
  Result:= nil;
end;

end.
