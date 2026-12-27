unit uOrder;

interface

type
  TFeed = class
  private
    FPos  : Integer;
    FData : array[0..9] of Integer;
    FCache: string;
    function GetNext: Integer;
    function GetFolder: string;
  public
    property Next: Integer read GetNext;
    property Folder: string read GetFolder;
    function Word16: Integer;
    function Both: string;
  end;

implementation

function TFeed.GetNext: Integer;
begin
  Result:= FData[FPos];
  Inc(FPos);
end;

function TFeed.GetFolder: string;
begin
  if FCache = '' then FCache:= 'c:\';
  Result:= FCache;
end;

function TFeed.Word16: Integer;
begin
  Result:= Next * 256 - Next; // HIT evaluation-order-dependence
end;

function TFeed.Both: string;
begin
  Result:= Folder + 'a' + Folder; // OK evaluation-order-dependence
end;

end.
