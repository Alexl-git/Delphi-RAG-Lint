unit uOrder;

interface

type
  TOrder = class
  private
    FNext: Integer;
    FCache: string;
    function GetFolder: string;
  public
    function Take: Integer;
    function SameFolder: Boolean;
    function InOrder: Boolean;
    property Folder: string read GetFolder;
  end;

implementation

function TOrder.GetFolder: string;
begin
  FCache := FCache + 'x';
  Result := FCache;
end;

function TOrder.Take: Integer;
begin
  Inc(FNext);
  Result := FNext;
end;

function TOrder.SameFolder: Boolean;
begin
  Result := Folder <= Folder;
end;

function TOrder.InOrder: Boolean;
begin
  Result := Take <= Take; // HIT
end;

end.
