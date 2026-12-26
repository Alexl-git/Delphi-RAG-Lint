unit DRagLint.Index.AnonScopes;

/// <summary>Where the anonymous methods of a source file begin and end. A name declared inside one (its
/// parameters, its const and var sections, inline variables) ends with it; the index hangs such names under the
/// routine around the anonymous method, so the resolver needs the extent.</summary>
/// <remarks>Read from the text, one pass over a file. Branches of a conditional directive are each read from the
/// state at the IF, so a begin that stands in both branches counts once. What cannot be read to its end (an
/// unbalanced block) gives no extent: the resolver then answers as if the anonymous method were not there.</remarks>

interface

uses
  System.Classes;

type
  /// <summary>One anonymous method: from its keyword to its last end, both inclusive, 1-based characters.</summary>
  TAnonScope = record
    StartLine: Integer;
    StartCol : Integer;
    EndLine  : Integer;
    EndCol   : Integer;
    /// <summary>True when the position lies inside.</summary>
    /// <param name="ALine">1-based line.</param>
    /// <param name="ACol">1-based column.</param>
    /// <returns>True from the keyword to the last character of the end.</returns>
    function Holds(ALine, ACol: Integer): Boolean;
  end;

/// <summary>The anonymous methods of a file.</summary>
/// <param name="ALines">The file's lines; nil gives an empty answer.</param>
/// <returns>Every anonymous method read to its end, an inner one before the one around it.</returns>
function AnonScopesOf(ALines: TStrings): TArray<TAnonScope>;

/// <summary>Whether a declaration ended with an anonymous method before (or begins after) a position.</summary>
/// <param name="AScopes">The file's anonymous methods.</param>
/// <param name="ADeclLine">Line of the declared name.</param>
/// <param name="ADeclCol">Column of the declared name.</param>
/// <param name="ALine">Line of the position.</param>
/// <param name="ACol">Column of the position.</param>
/// <returns>True when an anonymous method holds the declaration and not the position.</returns>
function DeclEndedWithAnon(const AScopes: TArray<TAnonScope>; ADeclLine, ADeclCol, ALine, ACol: Integer): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections;

type
  { bkAnon / bkNamed: a routine header, its body open or not; bkBlock: anything else an `end` closes. }
  TBlockKind = (bkAnon, bkNamed, bkBlock, bkRecord);

  TBlock = record
    Kind  : TBlockKind;
    Opened: Boolean   ;
    Line  : Integer   ;
    Col   : Integer   ;
  end;

  TBranch = record
    AtIf: TArray<TBlock>;
  end;

  TAnonReader = record
  strict private
    FBlocks  : TArray<TBlock>;
    FBranches: TArray<TBranch>;
    FFound   : TArray<TAnonScope>;
    FPrev    : string; // the token before, lower case
    procedure Push(AKind: TBlockKind; ALine, ACol: Integer);
    procedure CloseBlock(ALine, AEndCol: Integer);
    function HeaderPending: Boolean;
    procedure RoutineWord(ALine, ACol: Integer);
  public
    procedure Directive(const AText: string);
    procedure Token(const AWord: string; ALine, ACol, AEndCol: Integer);
    property Found: TArray<TAnonScope> read FFound;
  end;

function IsNameChar(AChar: Char): Boolean;
begin
  Result:= CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']) or (AChar > #127);
end;

function TAnonScope.Holds(ALine, ACol: Integer): Boolean;
begin
  var FromStart: Boolean:= (ALine > StartLine) or ((ALine = StartLine) and (ACol >= StartCol));
  Result:= FromStart and ((ALine < EndLine) or ((ALine = EndLine) and (ACol <= EndCol)));
end;

procedure TAnonReader.Push(AKind: TBlockKind; ALine, ACol: Integer);
begin
  var Block: TBlock;
  Block.Kind  := AKind;
  Block.Opened:= AKind in [bkBlock, bkRecord];
  Block.Line  := ALine;
  Block.Col   := ACol;
  FBlocks:= FBlocks + [Block];
end;

procedure TAnonReader.CloseBlock(ALine, AEndCol: Integer);
begin
  var Top: TBlock:= FBlocks[High(FBlocks)];
  SetLength(FBlocks, High(FBlocks));
  if Top.Kind <> bkAnon then Exit;
  var Scope: TAnonScope;
  Scope.StartLine:= Top.Line;
  Scope.StartCol := Top.Col;
  Scope.EndLine  := ALine;
  Scope.EndCol   := AEndCol;
  FFound:= FFound + [Scope];
end;

function TAnonReader.HeaderPending: Boolean;
begin
  Result:= (FBlocks <> nil) and not FBlocks[High(FBlocks)].Opened;
end;

procedure TAnonReader.RoutineWord(ALine, ACol: Integer);
begin
  { No statement begins with `procedure`: after one of these an anonymous method starts. }
  if MatchStr(FPrev, [':=', '(', ',', '[', 'then', 'else']) then Push(bkAnon, ALine, ACol)
  else if (FBlocks = nil) or MatchStr(FPrev, ['to', 'of', ':', '=']) then Exit { a routine of the unit, or a routine type }
  else if HeaderPending then Push(bkNamed, ALine, ACol)
  else if FBlocks[High(FBlocks)].Kind <> bkRecord then FBlocks:= nil; { a routine inside a body: the count was lost }
end;

procedure TAnonReader.Directive(const AText: string);
begin
  var Word: string:= LowerCase(AText);
  if StartsStr('if', Word) then
  begin
    var Branch: TBranch;
    Branch.AtIf:= Copy(FBlocks);
    FBranches:= FBranches + [Branch];
  end
  else if FBranches = nil then Exit
  else if StartsStr('else', Word) then FBlocks:= Copy(FBranches[High(FBranches)].AtIf)
  else if StartsStr('endif', Word) or StartsStr('ifend', Word) then SetLength(FBranches, High(FBranches));
end;

procedure TAnonReader.Token(const AWord: string; ALine, ACol, AEndCol: Integer);
begin
  { `X.End`, `&end` and the labels of an asm block are names }
  if not MatchStr(FPrev, ['.', '&', '@']) then
  begin
    if (AWord = 'procedure') or (AWord = 'function') then RoutineWord(ALine, ACol)
    else if FBlocks <> nil then
    begin
      if ((AWord = 'begin') or (AWord = 'asm')) and HeaderPending then FBlocks[High(FBlocks)].Opened:= True
      else if AWord = 'record' then Push(bkRecord, ALine, ACol)
      else if (AWord = 'begin') or (AWord = 'asm') or (AWord = 'try')
        or ((AWord = 'case') and (FBlocks[High(FBlocks)].Kind <> bkRecord)) then Push(bkBlock, ALine, ACol)
      else if AWord = 'end' then
        if HeaderPending then FBlocks:= nil { an end where a body was due: not readable }
        else CloseBlock(ALine, AEndCol);
    end;
  end;
  FPrev:= AWord;
end;

function AnonScopesOf(ALines: TStrings): TArray<TAnonScope>;
const
  TEXT_BLOCK = ''''''''; // opens and closes a multi-line string
var
  Reader: TAnonReader;
  Text  : string     ;
  Pos   : Integer    ;

  { Past what is no code at Pos: blanks, comments, strings. A directive is handed to the reader. False on code. }
  function SkipNonCode(var AClose: string): Boolean;
  begin
    Result:= True;
    if AClose <> '' then
    begin
      var At: Integer:= PosEx(AClose, Text, Pos);
      if At = 0 then Pos:= Length(Text) + 1
      else
      begin
        Pos   := At + Length(AClose);
        AClose:= '';
      end;
    end
    else if CharInSet(Text[Pos], [' ', #9]) then Inc(Pos)
    else if (Text[Pos] = '{') or (Copy(Text, Pos, 2) = '(*') then
    begin
      AClose:= if Text[Pos] = '{' then '}' else '*)';
      Inc(Pos, if Text[Pos] = '{' then 1 else 2);
      if (Pos <= Length(Text)) and (Text[Pos] = '$') then Reader.Directive(Copy(Text, Pos + 1, MaxInt));
    end
    else if Copy(Text, Pos, 2) = '//' then Pos:= Length(Text) + 1
    else if (Copy(Text, Pos, Length(TEXT_BLOCK)) = TEXT_BLOCK) and (Trim(Copy(Text, Pos + Length(TEXT_BLOCK), MaxInt)) = '') then
    begin
      AClose:= TEXT_BLOCK;
      Pos   := Length(Text) + 1;
    end
    else if Text[Pos] = '''' then
    begin
      var At: Integer:= PosEx('''', Text, Pos + 1);
      Pos:= if At = 0 then Length(Text) + 1 else At + 1;
    end
    else Result:= False;
  end;

begin
  Result:= nil;
  if ALines = nil then Exit;
  Reader:= Default(TAnonReader);
  var Close: string:= '';
  for var I: Integer:= 0 to ALines.Count - 1 do
  begin
    Text:= ALines[I];
    Pos := 1;
    while Pos <= Length(Text) do
    begin
      if SkipNonCode(Close) then Continue;
      var From: Integer:= Pos;
      Inc(Pos);
      if IsNameChar(Text[From]) then
        while (Pos <= Length(Text)) and IsNameChar(Text[Pos]) do Inc(Pos)
      else if Copy(Text, From, 2) = ':=' then Inc(Pos);
      Reader.Token(LowerCase(Copy(Text, From, Pos - From)), I + 1, From, Pos - 1);
    end;
  end;
  Result:= Reader.Found;
end;

function DeclEndedWithAnon(const AScopes: TArray<TAnonScope>; ADeclLine, ADeclCol, ALine, ACol: Integer): Boolean;
begin
  Result:= False;
  for var Scope: TAnonScope in AScopes do
    if Scope.Holds(ADeclLine, ADeclCol) and not Scope.Holds(ALine, ACol) then Exit(True);
end;

end.