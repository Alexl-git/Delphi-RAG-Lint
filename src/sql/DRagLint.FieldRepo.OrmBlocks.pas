unit DRagLint.FieldRepo.OrmBlocks;

{ 2.11 ORM311: generated code with begin .. end around every single statement behind then, else and do. The emitters of
  DRagLint.FieldRepo.OrmGen write the short form of 2.10 and older; one pass over the finished text brackets it, so no emitter
  can forget it, and the short form stays at hand to recognise what an older version wrote. }

interface

/// <summary>Brackets every single statement behind then, else and do with begin .. end.</summary>
/// <param name="pText">Generated code: a whole unit or the body of a region (declarations, routines or statements).</param>
/// <returns>pText with the added lines; pText itself when nothing is missing. An else followed by if stays one line.</returns>
/// <remarks>A conditional expression (X:= if A then B else C) is no statement and stays. The words are read from the code only, not from
/// comments, strings or directives. The function is idempotent.</remarks>
function OrmWithBlocks(const pText: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DRagLint.FieldRepo.OrmUses;

type
  TWord = record
    Text: string;
    { 1-based position of the first character, and of the one behind the last }
    First: Integer;
    Last: Integer;
  end;

  { replaces Removed characters at Position by Text; edits at one position apply in the order they were made }
  TEdit = record
    Position: Integer;
    Removed: Integer;
    Text: string;
  end;

  { a statement parser over the words of the code; it knows as much of the grammar as the end of a statement needs }
  TBlockWriter = class
  strict private
    FText: string;
    FCode: string;
    FWords: TArray<TWord>;
    FAt: Integer;
    { the last statement took its semicolon with it }
    FClosed: Boolean;
    FEdits: TList<TEdit>;
    procedure AddEdit(pPosition, pRemoved: Integer; const pInsert: string);
    procedure AddOpening(const pIndent: string);
    procedure AddClosing(const pIndent: string);
    function IndentAt(pPosition: Integer): string;
    function StatementEnd: Integer;
    function LineEndBehind(pPosition: Integer): Integer;
    function IsWord(const pWords: array of string): Boolean;
    procedure SkipTo(const pWord: string);
    procedure SkipSemicolons;
    procedure Body(const pIndent: string);
    procedure IfStatement;
    procedure LoopStatement;
    procedure CaseStatement;
    procedure TryStatement;
    procedure Simple;
    procedure Statement;
    procedure List(const pEnds: array of string);
    function Rewritten: string;
  public
    constructor Create(const pText: string);
    destructor Destroy; override;
    function Run: string;
  end;

constructor TBlockWriter.Create(const pText: string);
var
  Item: TWord;
begin
  inherited Create;
  FText:= pText;
  FCode:= CodeOnly(pText);
  FEdits:= TList<TEdit>.Create;
  { a word behind a point or an ampersand is a name }
  var Found: TMatchCollection:= TRegEx.Matches(FCode, '(?<![\w.&])[A-Za-z_]\w*|[;:()\[\]]');
  SetLength(FWords, Found.Count);
  for var I: Integer:= 0 to High(FWords) do
  begin
    Item.Text:= Found[I].Value.ToLower;
    Item.First:= Found[I].Index;
    Item.Last:= Found[I].Index + Found[I].Length;
    FWords[I]:= Item;
  end;
end;

destructor TBlockWriter.Destroy;
begin
  FEdits.Free;
  inherited Destroy;
end;

procedure TBlockWriter.AddEdit(pPosition, pRemoved: Integer; const pInsert: string);
var
  Edit: TEdit;
begin
  Edit.Position:= pPosition;
  Edit.Removed:= pRemoved;
  Edit.Text:= pInsert;
  FEdits.Add(Edit);
end;

{ the current word starts the statement }
procedure TBlockWriter.AddOpening(const pIndent: string);
begin
  var Start: Integer:= FWords[FAt].First;
  var Behind: Integer:= FWords[FAt - 1].Last;
  if Copy(FText, Behind, Start - Behind).Contains(#10) then
  begin
    { a line of its own }
    while FText[Start - 1] <> #10 do
      Dec(Start);
    AddEdit(Start, 0, pIndent + 'begin' + sLineBreak);
    Exit;
  end;
  Behind:= Start;
  while CharInSet(FText[Behind - 1], [' ', #9]) do
    Dec(Behind);
  AddEdit(Behind, Start - Behind, sLineBreak + pIndent + 'begin' + sLineBreak + pIndent + '  ');
end;

procedure TBlockWriter.AddClosing(const pIndent: string);
begin
  if FClosed then
  begin
    AddEdit(LineEndBehind(FWords[FAt - 1].Last), 0, sLineBreak + pIndent + 'end;');
    Exit;
  end;
  var Stop: Integer:= StatementEnd;
  AddEdit(Stop, 0, ';');
  AddEdit(LineEndBehind(Stop), 0, sLineBreak + pIndent + 'end');
  { `then A else B` on one line }
  if IsWord(['else']) and not Copy(FText, Stop, FWords[FAt].First - Stop).Contains(#10) then
    AddEdit(Stop, FWords[FAt].First - Stop, sLineBreak + pIndent);
end;

{ the blanks in front of the line that holds pPosition }
function TBlockWriter.IndentAt(pPosition: Integer): string;
begin
  var Start: Integer:= pPosition;
  while (Start > 1) and (FText[Start - 1] <> #10) do
    Dec(Start);
  var Stop: Integer:= Start;
  while (Stop < pPosition) and CharInSet(FText[Stop], [' ', #9]) do
    Inc(Stop);
  Result:= Copy(FText, Start, Stop - Start);
end;

{ behind the last character of the statement that ends in front of the current word: a name, a number or a string can stand between
  the last word and it, and a comment that is no part of it }
function TBlockWriter.StatementEnd: Integer;
begin
  var Limit: Integer:= if FAt <= High(FWords) then FWords[FAt].First else Length(FText) + 1;
  var I: Integer:= FWords[FAt - 1].Last;
  Result:= I;
  while I < Limit do
  begin
    var Close: string:= '';
    if FText[I] = '{' then
      Close:= '}'
    else if Copy(FText, I, 2) = '//' then
      Close:= #10
    else if FText[I] = '''' then
      Close:= '''';
    if Close <> '' then
    begin
      I:= PosEx(Close, FText, I + 1);
      if I = 0 then
        Exit;
    end;
    if (Close = '''') or ((Close = '') and not CharInSet(FText[I], [' ', #9, #13, #10])) then
      Result:= I + 1;
    Inc(I);
  end;
end;

{ the end of the line of pPosition when only a comment follows there, else pPosition }
function TBlockWriter.LineEndBehind(pPosition: Integer): Integer;
begin
  Result:= pPosition;
  while (Result <= Length(FText)) and not CharInSet(FText[Result], [#13, #10]) do
  begin
    if not CharInSet(FCode[Result], [' ', #9]) then
      Exit(pPosition);
    Inc(Result);
  end;
end;

function TBlockWriter.IsWord(const pWords: array of string): Boolean;
begin
  Result:= (FAt <= High(FWords)) and MatchStr(FWords[FAt].Text, pWords);
end;

{ behind the next pWord that belongs to the current statement and not to a conditional expression in it }
procedure TBlockWriter.SkipTo(const pWord: string);
begin
  var Open: Integer:= 0;
  while FAt <= High(FWords) do
  begin
    Inc(FAt);
    if FWords[FAt - 1].Text = 'if' then
      Inc(Open)
    else if (Open > 0) and (FWords[FAt - 1].Text = 'then') then
      Dec(Open)
    else if (Open = 0) and (FWords[FAt - 1].Text = pWord) then
      Exit;
  end;
end;

procedure TBlockWriter.SkipSemicolons;
begin
  while IsWord([';']) do
    Inc(FAt);
end;

{ the statement behind then, else or do, the word before the current one }
procedure TBlockWriter.Body(const pIndent: string);
begin
  FClosed:= False;
  if (FAt > High(FWords)) or IsWord([';', 'begin']) or ((FWords[FAt - 1].Text = 'else') and IsWord(['if'])) then
  begin
    Statement;
    Exit;
  end;
  AddOpening(pIndent);
  Statement;
  AddClosing(pIndent);
end;

procedure TBlockWriter.IfStatement;
begin
  var Indent: string:= IndentAt(FWords[FAt].First);
  Inc(FAt);
  SkipTo('then');
  Body(Indent);
  if FClosed or not IsWord(['else']) then
    Exit;
  Inc(FAt);
  Body(Indent);
end;

{ for, while, with, and the on of an except part }
procedure TBlockWriter.LoopStatement;
begin
  var Indent: string:= IndentAt(FWords[FAt].First);
  SkipTo('do');
  Body(Indent);
end;

procedure TBlockWriter.CaseStatement;
begin
  SkipTo('of');
  while (FAt <= High(FWords)) and not IsWord(['else', 'end']) do
  begin
    SkipTo(':');
    Statement;
    SkipSemicolons;
  end;
  if IsWord(['else']) then
  begin
    Inc(FAt);
    List(['end']);
  end;
  Inc(FAt);
  FClosed:= False;
end;

procedure TBlockWriter.TryStatement;
begin
  Inc(FAt);
  List(['except', 'finally']);
  Inc(FAt);
  while IsWord(['on']) do
  begin
    LoopStatement;
    SkipSemicolons;
  end;
  if IsWord(['else']) then
    Inc(FAt);
  List(['end']);
  Inc(FAt);
end;

{ an assignment, a call, a declaration: up to the word that ends it; an anonymous method in it is a block of its own }
procedure TBlockWriter.Simple;
begin
  var Depth: Integer:= 0;
  var Conditions: Integer:= 0;
  while FAt <= High(FWords) do
  begin
    if IsWord(['begin']) then
    begin
      Statement;
      if FClosed then
        Exit;
      Continue;
    end;
    if IsWord(['(', '[']) then
      Inc(Depth)
    else if IsWord([')', ']']) then
      Dec(Depth)
    else if IsWord(['if']) then
      Inc(Conditions)
    else if (Conditions > 0) and IsWord(['else']) then
      Dec(Conditions)
    else if (Depth <= 0) and IsWord([';', 'else', 'end', 'until', 'except', 'finally']) then
      Exit;
    Inc(FAt);
  end;
end;

procedure TBlockWriter.Statement;
begin
  FClosed:= False;
  if IsWord(['begin']) then
  begin
    Inc(FAt);
    List(['end']);
    Inc(FAt);
  end
  else if IsWord(['if']) then
    IfStatement
  else if IsWord(['for', 'while', 'with']) then
    LoopStatement
  else if IsWord(['repeat']) then
  begin
    Inc(FAt);
    List(['until']);
    Inc(FAt);
    Simple;
  end
  else if IsWord(['case']) then
    CaseStatement
  else if IsWord(['try']) then
    TryStatement
  else
    Simple;
  { a body has taken the semicolon already }
  if FClosed or not IsWord([';']) then
    Exit;
  Inc(FAt);
  FClosed:= True;
end;

procedure TBlockWriter.List(const pEnds: array of string);
begin
  while (FAt <= High(FWords)) and not IsWord(pEnds) do
  begin
    var Before: Integer:= FAt;
    Statement;
    { a word no statement starts with, for example the end of a class declaration }
    if FAt = Before then
      Inc(FAt);
  end;
  FClosed:= False;
end;

function TBlockWriter.Rewritten: string;
var
  SB: TStringBuilder;
  Order: TArray<Integer>;
begin
  { stable: the edits of one position in the order they were made }
  SetLength(Order, FEdits.Count);
  for var I: Integer:= 0 to High(Order) do
  begin
    var Slot: Integer:= I;
    while (Slot > 0) and (FEdits[Order[Slot - 1]].Position > FEdits[I].Position) do
    begin
      Order[Slot]:= Order[Slot - 1];
      Dec(Slot);
    end;
    Order[Slot]:= I;
  end;
  SB:= TStringBuilder.Create;
  try
    var Kept: Integer:= 1;
    for var Index: Integer in Order do
    begin
      var Edit: TEdit:= FEdits[Index];
      SB.Append(Copy(FText, Kept, Edit.Position - Kept)).Append(Edit.Text);
      Kept:= Edit.Position + Edit.Removed;
    end;
    Result:= SB.Append(Copy(FText, Kept, MaxInt)).ToString;
  finally
    SB.Free;
  end;
end;

function TBlockWriter.Run: string;
begin
  List([]);
  Result:= if FEdits.Count = 0 then FText else Rewritten;
end;

function OrmWithBlocks(const pText: string): string;
var
  Writer: TBlockWriter;
begin
  Writer:= TBlockWriter.Create(pText);
  try
    Result:= Writer.Run;
  finally
    Writer.Free;
  end;
end;

end.
