unit uX23eTypes;

interface

type
  TX23eRec = record
    Ac: Integer;
    procedure Bump;
  end;

  TX23eTbl = array[1..26] of TX23eRec;
  PX23eTbl = ^TX23eTbl;

  TX23eItem = class
  public
    procedure Touch;
  end;

  TX23eNode = class
  public
    Head: TX23eItem;
    function Find(const pKey: string): TX23eItem;
    function Pick(pA, pB: Integer): TX23eItem;
  end;

  TX23eStrHelper = record helper for string
    function Len: Integer;
  end;

  TX23eIntHelper = record helper for Integer
    function Twice: Integer;
  end;

  TX23eCharHelper = record helper for Char
    function IsX: Boolean;
  end;

var
  X23eTbl: ^TX23eTbl;
  X23ePTbl: PX23eTbl;

function X23eMake: TX23eNode;

implementation

procedure TX23eRec.Bump;
begin
end;

procedure TX23eItem.Touch;
begin
end;

function TX23eNode.Find(const pKey: string): TX23eItem;
begin
  Result:= Head;
end;

function TX23eNode.Pick(pA, pB: Integer): TX23eItem;
begin
  Result:= Head;
end;

function TX23eStrHelper.Len: Integer;
begin
  Result:= Length(Self);
end;

function TX23eIntHelper.Twice: Integer;
begin
  Result:= Self * 2;
end;

function TX23eCharHelper.IsX: Boolean;
begin
  Result:= Self = 'X';
end;

function X23eMake: TX23eNode;
begin
  Result:= nil;
end;

end.