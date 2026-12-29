unit Loops;

interface

uses
  Shelf;

const
  UNIT_NAMES: array[0..1] of string = ('a', 'b');
  PLAIN_TEXT = 'abc';

type
  TKind = (kOne, kTwo);
  TKinds = set of TKind;
  TNames = TArray<string>;

  TWalker = record
  private
    FAt: Integer;
    function GetCurrent: string;
  public
    function MoveNext: Boolean;
    property Current: string read GetCurrent;
  end;

  TWalk = record
    function GetEnumerator: TWalker;
  end;

  THolder = class
  private
    FText: string;
    FKinds: TKinds;
    FWalk: TWalk;
    function GetNames: TNames;
  public
    property Text: string read FText;
    property Names: TNames read GetNames;
    property Kinds: TKinds read FKinds;
    property Walk: TWalk read FWalk;
  end;

function MakeNames(ACount: Integer): TArray<string>;
function MakeWalk: TWalk;
procedure Run(AHolder: THolder; ABook: TBook);

implementation

function TWalker.GetCurrent: string;
begin
  Result := '';
end;

function TWalker.MoveNext: Boolean;
begin
  Inc(FAt);
  Result := FAt < 2;
end;

function TWalk.GetEnumerator: TWalker;
begin
  Result.FAt := 0;
end;

function THolder.GetNames: TNames;
begin
  Result := nil;
end;

function MakeNames(ACount: Integer): TArray<string>;
begin
  SetLength(Result, ACount);
end;

function MakeWalk: TWalk;
begin
end;

procedure Run(AHolder: THolder; ABook: TBook);
const
  LOCAL_NAMES: array[0..1] of string = ('c', 'd');
var
  Grid: array of array of Integer;
begin
  for var A in LOCAL_NAMES do Writeln(A);
  for var B in UNIT_NAMES do Writeln(B);
  for var C in PLAIN_TEXT do Writeln(C);
  for var D in MakeNames(2) do Writeln(D);
  for var E in AHolder.Text do Writeln(E);
  for var F in AHolder.Names do Writeln(F);
  for var G in AHolder.Kinds do Writeln(Ord(G));
  for var H in Grid[0] do Writeln(H);
  var Made := MakeNames(3);
  for var I in Made do Writeln(I);
  for var J in ABook.Titles do Writeln(J);
  for var K in AHolder.Walk do Writeln(K);
  for var L in MakeWalk do Writeln(L);
  for var M in ABook.Pages do Writeln(M.Text);
end;

end.