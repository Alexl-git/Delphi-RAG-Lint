unit uX23Types;

interface

type
  TX23Item = class
  public
    Code: Integer;
    procedure Touch;
    function Name: string;
  end;

  TX23Rec = record
    Val: Integer;
    procedure Bump;
  end;

  TX23Items = array of TX23Item;
  TX23Recs = array[0..3] of TX23Rec;

  TX23List = class
  private
    function GetItem(I: Integer): TX23Item;
  public
    property Items[I: Integer]: TX23Item read GetItem; default;
  end;

  TX23Holder = class
  public
    Recs: TX23Recs;
    Arr: TX23Items;
    procedure Clear;
  end;

  TX23IntHelper = record helper for Integer
    function Twice: Integer;
  end;

  TX23Int64Helper = record helper for Int64
    function Halve: Int64;
  end;

  TX23CharHelper = record helper for Char
    function IsX: Boolean;
  end;

  TX23StrHelper = record helper for string
    function Len: Integer;
  end;

procedure X23Free;

implementation

procedure TX23Item.Touch;
begin
end;

function TX23Item.Name: string;
begin
  Result:= '';
end;

procedure TX23Rec.Bump;
begin
  Inc(Val);
end;

function TX23List.GetItem(I: Integer): TX23Item;
begin
  Result:= nil;
end;

function TX23IntHelper.Twice: Integer;
begin
  Result:= Self * 2;
end;

function TX23Int64Helper.Halve: Int64;
begin
  Result:= Self div 2;
end;

function TX23CharHelper.IsX: Boolean;
begin
  Result:= Self = 'X';
end;

function TX23StrHelper.Len: Integer;
begin
  Result:= Length(Self);
end;

procedure TX23Holder.Clear;
begin
end;

procedure X23Free;
begin
end;

end.