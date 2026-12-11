unit AnsiConv;

{ v169 RC-H-1 fixture of implicit-ansi-string-conversion (#27). Needs an index: the rule reads declared types only.
  FIRE lines must report, NEAR-MISS lines must stay silent. }

interface

type
  TAnsiHolder = class
  private
    FAnsi: AnsiString;
    FText: string;
  public
    procedure Store(const AText: string);
    procedure Keep(const AText: AnsiString);
    procedure Run;
  end;

  TOtherHolder = class
  public
    procedure Take(const A: AnsiString);
  end;

procedure TakeAnsi(const A: RawByteString; B: Integer);
procedure TakeVar(var A: AnsiString);
procedure Twice(const A: AnsiString); overload;
procedure Twice(const A: string; B: Integer); overload;
function MakeAnsi(const S: string): AnsiString;

implementation

var
  GShort: ShortString;
  GWide: string;

procedure TakeAnsi(const A: RawByteString; B: Integer);
begin
end;

procedure TakeVar(var A: AnsiString);
begin
end;

procedure Twice(const A: AnsiString);
begin
end;

procedure Twice(const A: string; B: Integer);
begin
end;

function MakeAnsi(const S: string): AnsiString;
begin
  Result := S; // FIRE implicit-ansi-string-conversion
end;

procedure TOtherHolder.Take(const A: AnsiString);
begin
end;

procedure TAnsiHolder.Store(const AText: string);
var
  LLocal: AnsiString;
  LUni: UnicodeString;
begin
  FAnsi := AText; // FIRE implicit-ansi-string-conversion
  LLocal := FText; // FIRE implicit-ansi-string-conversion
  GShort := LUni; // FIRE implicit-ansi-string-conversion
  TakeAnsi(AText, 1); // FIRE implicit-ansi-string-conversion
  FAnsi := AnsiString(AText); // NEAR-MISS explicit cast is unicode-to-ansi-cast
  FAnsi := UTF8Encode(AText); // NEAR-MISS explicit conversion
  FText := AText; // NEAR-MISS string to string
  FAnsi := LLocal; // NEAR-MISS ansi to ansi
  FAnsi := 'literal'; // NEAR-MISS a constant
  FText := FAnsi; // NEAR-MISS ansi to string widens, no loss
  TakeVar(LLocal); // NEAR-MISS var parameter
  TakeAnsi(LLocal, 2); // NEAR-MISS ansi argument
  Twice(AText); // NEAR-MISS overloaded target: no pick
  FAnsi := AText + '!'; // NEAR-MISS an expression, not a bare identifier
  with Self do
    FAnsi := AText; // NEAR-MISS inside with
end;

procedure TAnsiHolder.Keep(const AText: AnsiString);
var
  FAnsi: string;
begin
  FAnsi := GWide; // NEAR-MISS a local string hides the AnsiString field
end;

procedure TAnsiHolder.Run;
begin
  var LInline: AnsiString := FText; // FIRE implicit-ansi-string-conversion
end;

end.
