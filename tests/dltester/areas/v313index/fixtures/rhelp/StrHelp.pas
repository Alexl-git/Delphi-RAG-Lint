unit StrHelp;

interface

type
  TWalk = record
    function MoveNext: Boolean;
    function GetCurrent: Integer;
    property Current: Integer read GetCurrent;
  end;

  TNames = array of string;
  TDays = set of Byte;

  TTextHelper = record helper for string
    function GetEnumerator: TWalk;
  end;

  TNamesHelper = record helper for TNames
    function GetEnumerator: TWalk;
  end;

  TDaysHelper = record helper for TDays
    function GetEnumerator: TWalk;
  end;

  TShelf = class
    function GetEnumerator: TWalk;
  end;

procedure Run(const AText: string; const ANames: TNames; const ADays: TDays; AShelf: TShelf);

implementation

function TWalk.MoveNext: Boolean;
begin
  Result := False;
end;

function TWalk.GetCurrent: Integer;
begin
  Result := 1;
end;

function TTextHelper.GetEnumerator: TWalk;
begin
end;

function TNamesHelper.GetEnumerator: TWalk;
begin
end;

function TDaysHelper.GetEnumerator: TWalk;
begin
end;

function TShelf.GetEnumerator: TWalk;
begin
end;

procedure Run(const AText: string; const ANames: TNames; const ADays: TDays; AShelf: TShelf);
begin
  for var C in AText do
    Writeln(C);
  for var N in ANames do
    Writeln(N);
  for var D in ADays do
    Writeln(D);
  for var B in AShelf do
    Writeln(B);
  AText.GetEnumerator;
end;

end.
