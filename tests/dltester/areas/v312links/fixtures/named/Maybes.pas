unit Maybes;

interface

type
  TMaybe<TAny> = record
    FValue: TAny;
    function GetValue: TAny;
    function OrDefault(const AValue: TAny): TAny;
    property Value: TAny read GetValue;
  end;
  TText = class
    function Add(const AValue: TObject): TText; overload;
    function Add(const AValue: Integer): TText; overload;
    function Add(const AValue: string): TText; overload;
  end;
  TColumn = class
  private
    FLen: TMaybe<Integer>;
  public
    property Len: TMaybe<Integer> read FLen;
  end;

procedure Run(AText: TText; const AMaybe: TMaybe<Integer>; AColumn: TColumn);

implementation

function TMaybe<TAny>.GetValue: TAny;
begin
  Result:= FValue;
end;

function TMaybe<TAny>.OrDefault(const AValue: TAny): TAny;
begin
  Result:= AValue;
end;

function TText.Add(const AValue: TObject): TText;
begin
  Result:= Self;
end;

function TText.Add(const AValue: Integer): TText;
begin
  Result:= Self;
end;

function TText.Add(const AValue: string): TText;
begin
  Result:= Self;
end;

procedure Run(AText: TText; const AMaybe: TMaybe<Integer>; AColumn: TColumn);
begin
  AText.Add(AMaybe.Value);
  AText.Add(AMaybe.OrDefault(0));
  AText.Add(AColumn.Len.Value);
  AText.Add(AColumn.Len.OrDefault(0));
end;

end.
