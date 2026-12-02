unit RxLib;

interface

type
  TRxItem = class
  public
    Name: string;
    procedure Run;
  end;

  TRxList = class
  private
    function GetItem(Index: Integer): TRxItem;
  public
    procedure Clear;
    property Items[Index: Integer]: TRxItem read GetItem; default;
  end;

  TRxOther = class
  public
    Tag: Integer;
    procedure Run;
  end;

  TRxBag = class
  private
    function GetByName(const AName: string): TRxOther;
    function GetByIndex(Index: Integer): TRxItem;
  public
    property Items[const AName: string]: TRxOther read GetByName; default;
    property Items[Index: Integer]: TRxItem read GetByIndex; default;
  end;

  TRxSrc = class
  public
    Grid: array [0 .. 1, 0 .. 2] of TRxList;
    Nest: array [0 .. 1] of array [0 .. 2] of TRxList;
    Lst: TRxList;
    Bag: TRxBag;
    Arr: TArray<TRxItem>;
  end;

  TRxRec = record
    Count: Integer;
    Item: TRxItem;
  end;
  PRxRec = ^TRxRec;

implementation

procedure TRxItem.Run;
begin
end;

function TRxList.GetItem(Index: Integer): TRxItem;
begin
  Result := nil;
end;

procedure TRxList.Clear;
begin
end;

procedure TRxOther.Run;
begin
end;

function TRxBag.GetByName(const AName: string): TRxOther;
begin
  Result := nil;
end;

function TRxBag.GetByIndex(Index: Integer): TRxItem;
begin
  Result := nil;
end;

end.