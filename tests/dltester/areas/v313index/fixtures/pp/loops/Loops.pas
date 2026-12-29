unit Loops;

interface

type
  TStep = record
    function GetCurrent: Integer;
    function MoveNext: Boolean;
    property Current: Integer read GetCurrent;
  end;
  TBag = class
    function GetEnumerator: TStep;
  end;

procedure Walk(ABag: TBag; const AText: string);

implementation

function TStep.GetCurrent: Integer;
begin
  Result := 1;
end;

function TStep.MoveNext: Boolean;
begin
  Result := False;
end;

function TBag.GetEnumerator: TStep;
begin
end;

procedure Walk(ABag: TBag; const AText: string);
begin
  for var A in [1, 2] do Inc(Total, A);
  for var B in 'text' do Inc(Total, Ord(B));
  for var C in ([1, 3]) do Inc(Total, C);
  for var D in ABag do Inc(Total, D);
  for var E in AText do Inc(Total, Ord(E));
end;

end.
