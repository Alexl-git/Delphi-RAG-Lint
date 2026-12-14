unit LibStr;

interface

type
  TStrArr = array of string;

  TStrHelper = record helper for string
  public
    function Trim: string;
    function StartsWith(const V: string): Boolean;
    function Split(const Sep: Char): TStrArr;
  end;

  TJObj = class
  public
    function AddPair(const N, V: string): TJObj;
  end;

implementation

function TStrHelper.Trim: string;
begin
  Result := Self;
end;

function TStrHelper.StartsWith(const V: string): Boolean;
begin
  Result := False;
end;

function TStrHelper.Split(const Sep: Char): TStrArr;
begin
  Result := nil;
end;

function TJObj.AddPair(const N, V: string): TJObj;
begin
  Result := Self;
end;

end.