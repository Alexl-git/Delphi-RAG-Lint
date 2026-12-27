unit DLT.V300writers.Random;

/// <summary>2.10 R5: units made from a number. The same number gives the same unit, words, encoding, line ends and command, so a red run
/// is repeated with its number alone.</summary>

interface

uses
  DLT.V290encproof.Core,
  DLT.V300writers.Judge;

/// <summary>One random job.</summary>
/// <param name="pSeed">The number.</param>
/// <returns>The job; its name holds the number.</returns>
function RandomJob(pSeed: Integer): TWriterJob;

/// <summary>One random job on a form: a named case, with controls made from the number before and behind the ones the command changes.</summary>
/// <param name="pSeed">The number.</param>
/// <param name="pCases">All named cases; the ones of FORM_CASES are taken from here.</param>
/// <returns>The job; its name holds the number.</returns>
/// <exception cref="EArgumentException">pCases has no case of that name.</exception>
function RandomFormJob(pSeed: Integer; const pCases: TArray<TEncCase>): TWriterJob;

implementation

uses
  System.SysUtils,
  System.Hash,
  System.StrUtils,
  System.Generics.Collections,
  DLT.V300writers.Watch;

type
  { a small generator of its own: Random and RandSeed belong to the whole process }
  TDice = record
    Seed, Count: Integer;
    function Below(pLimit: Integer): Integer;
    function Chance(pPercent: Integer): Boolean;
  end;

const
  { odds in a hundred }
  HALF   = 50;
  MOSTLY = 70;
  OFTEN  = 25;
  SELDOM = 8;
  TAB_WIDTH = 2;
  { smileys: low surrogates behind D83D }
  FIRST_FACE = $DE00;
  FACES      = $40;
  WORD_LEN = 5;
  LATIN: array[0..11] of Char = (#$00E4, #$00F6, #$00FC, #$00DF, #$00E9, #$00E8, #$00F1, #$00E5, #$00C4, #$00D8, 'a', 'Z');
  CYRILLIC: array[0..11] of Char = (#$0410, #$041D, #$0418, #$0420, #$042F, #$0430, #$0439, #$0440, #$0441, #$044F, #$0451, 'x');
  { each routine has places a fix or a refactoring changes; ^ = the word may stand here, ~ = line end, @ = number of the routine }
  ROUTINES: array[0..5] of string = (
    'function Work@(const pText: string; pCount: Integer): Integer;~var~  Dead@, Used@: Integer;~  Str@: string;~begin~  Used@:= pCount + $fF;~  Str@:= pText + ''^'';~  if Length(Str@) = 0 then Used@:= 0;~' +
      '  if (Used@ > 1) = True then Str@:= Str@ + ''a^'' + ''b'';~  Result:= Used@ + Length(Str@);~end;',
    'function Work@(const pText: string; pCount: Integer): Integer;~var~  Obj@: TObject;~begin~  Obj@:= TObject.Create;~  try~    if Obj@ <> nil then Writeln(''^'', pCount, '' ^ '', pText);;~  finally~    if Assigned(Obj@) then Obj@.Free;~  end;~' +
      '  Result:= (((pCount)));~end;',
    'function Work@(const pText: string; pCount: Integer): Integer;~begin~  Result:= 0;~  if UpperCase(pText) = UpperCase(''q^'') then begin Result:= 1; Exit; end;~  if not (pCount = 3) then Result:= pCount else Result:= pCount;~end;',
    '/// <summary>Does ^ things.</summary>~/// <remarks>By hand: ^</remarks>~function Work@(const pText: string; pCount: Integer): Integer;~var~  I@: Integer;~begin~  Result:= 0;~  for I@:= 0 to pCount - 1 do Result:= Result + I@ * Length(pText + ''^'');~end;',
    'function Work@(const pText: string; pCount: Integer): Integer;~type~  TLoc@ = record A, B: Integer; end;~var~  R@: TLoc@;~begin~  R@.A:= pCount;~  R@.B:= Length(''^'' + pText);~  with R@ do Result:= A + B;~end;',
    'function Work@(const pText: string; pCount: Integer): Integer;~begin~  Result:= pCount;~  if pText = ''^'' then~  begin~    Result:= Result + 1;~  end~  else~  begin~    Result:= Result + 2;~  end;~end;');
  DB = '|--db|{D}\p.sqlite';
  INDEX_STEP = 'index|{D}' + DB + '|--library-db|none';
  WRITE = '|--apply|--no-backup';
  RULES: array[0..11] of string = ('unused-local', 'mixed-case-hex', 'length-zero-compare', 'boolean-comparison-true', 'redundant-parentheses', 'nil-comparison',
    'superfluous-semicolon', 'uppercase-compare', 'redundant-assigned-free', 'multiple-statements-per-line', 'identical-then-else', 'trailing-whitespace');
  UNIT_FILE = 'RndU.pas';
  { properties of a control; ^ = the word may stand here, ~ = line end inside a property }
  FORM_LINES: array[0..8] of string = ('Caption = ''^ text''', 'Hint = ''a''#1078#8364''^''', 'Hint = #13#10''^''#13#10', 'Caption = ~  ''first half ^ '' +~  ''second half ^''',
    'Items.Strings = (~  ''^ one''~  ''two^''~  '''')', 'Picture.Data = {~  07544269746D6170~  0A54}', 'Text = ''it''''s ^''', 'Anchors = [akLeft, akTop]', 'Columns = <~  item~    Caption = ''^''~  end~  item~  end>');
  { the cases of the writers of forms; the text behind a = takes the place of the last step }
  FORM_CASES: array[0..8] of string = ('rename event handler', 'convert-apply', 'repo sync-events', 'repo write-dfm', 'repo gen-handlers', 'repo write-grid', 'repo copy-grid',
    'rename event handler=rename|--kind|symbol|--name|MainF.TMainForm.Button1|--to|PressBtn|--library-db|none|--apply|--no-backup|--db|{D}\p.sqlite',
    'rename event handler=rename|--kind|symbol|--name|MainF.TMainForm|--to|TOtherForm|--library-db|none|--apply|--no-backup|--db|{D}\p.sqlite');

function TDice.Below(pLimit: Integer): Integer;
begin
  Inc(Count);
  Result:= Integer(Cardinal(THashBobJenkins.GetHashValue(Count, SizeOf(Count), Seed)) mod Cardinal(pLimit));
end;

function TDice.Chance(pPercent: Integer): Boolean;
const
  WHOLE = 100;
begin
  Result:= Below(WHOLE) < pPercent;
end;

function WordFor(var pDice: TDice; pKind: TEncKind): string;
begin
  Result:= '';
  case pKind of
    ekBomStray: Exit; // its word holds the byte that is no UTF-8
    ekUtf8Astral, ekBomAstral, ekUtf16:
      begin
        Result:= #$D83D + Char(FIRST_FACE + pDice.Below(FACES));
        Result:= if pDice.Chance(HALF) then 'e' + Result else Result + #$4E2D;
      end;
  end;
  while Length(Result) < WORD_LEN do
    Result:= Result + (if pKind in [ekUtf8Latin, ekAnsi1252] then LATIN[pDice.Below(Length(LATIN))] else CYRILLIC[pDice.Below(Length(CYRILLIC))]);  // dl:ok concat-in-loop@456a -- five characters
end;

{ tabs, blanks at the end, comments with the word before and behind the code }
function Dressed(var pDice: TDice; const pLine: string): string;
begin
  Result:= pLine;
  if Result.Trim = '' then Exit;
  while Result.Contains('^') do
  begin
    var At: Integer:= Pos('^', Result);
    Delete(Result, At, 1);
    if pDice.Chance(MOSTLY) then Insert(ENC_WORD, Result, At);
  end;
  if Result.StartsWith('///') then Exit;
  var Indent: Integer:= Length(Result) - Length(Result.TrimLeft);
  var Code: string:= Result.TrimLeft;
  if pDice.Chance(OFTEN) then Code:= '{' + ENC_WORD + (if pDice.Chance(OFTEN) then #9 else ' ') + '} ' + Code;
  if pDice.Chance(OFTEN) then Code:= Code + (if pDice.Chance(HALF) then #9'// ' else ' // ') + ENC_WORD;
  if pDice.Chance(SELDOM) then Code:= Code + (if pDice.Chance(HALF) then #9 else '  ');
  Result:= (if pDice.Chance(OFTEN) then string.Create(#9, (Indent + 1) div TAB_WIDTH) else string.Create(' ', Indent)) + Code;
end;

function MakeUnit(var pDice: TDice; pRoutines: Integer): string;
begin
  var Body: string:= '';
  var Heads: string:= '';
  for var I: Integer:= 1 to pRoutines do
  begin
    var Text: string:= ROUTINES[pDice.Below(Length(ROUTINES))].Replace('@', IntToStr(I));
    Heads:= Heads + 'function Work' + IntToStr(I) + '(const pText: string; pCount: Integer): Integer;~';  // dl:ok concat-in-loop@bbee -- a few routines
    Body:= Body + Text + '~~';  // dl:ok concat-in-loop@a8cb -- a few routines
  end;
  var Lines: TArray<string>:= ('unit RndU;~~interface~~' + Heads + 'function Total(pStart: Integer): Integer;~~implementation~~uses~  System.SysUtils;~~' + Body +
    'function Total(pStart: Integer): Integer;~begin~  Result:= pStart + Work1(''^'', 2) + Work1(''z'', Work1(''^^'', 3));~end;~~end.').Split(['~']);
  for var N: Integer:= 1 to High(Lines) - 1 do Lines[N]:= Dressed(pDice, Lines[N]);
  Result:= string.Join(#13#10, Lines) + (if pDice.Chance(MOSTLY) then #13#10 else '');
end;

{ line and column, from 1, of a word in the text; the word of the proof is as long as the real one, so the place is the same in both }
function PlaceOf(const pText, pFind: string): string;
begin
  var At: Integer:= Pos(pFind, pText);
  var Above: string:= Copy(pText, 1, At - 1);
  var Line: Integer:= Length(Above.Split([#10]));
  Result:= Format('|--line|%d|--col|%d', [Line, At - Above.LastIndexOf(#10) - 1]);
end;

function RandomJob(pSeed: Integer): TWriterJob;
const
  LINE_MAX = 6;
  COMMANDS = 10;
begin
  var Dice: TDice:= Default(TDice);
  Dice.Seed:= pSeed;
  Result:= Default(TWriterJob);
  Result.Kind   := TEncKind(Dice.Below(Ord(High(TEncKind)) + 1));
  Result.Place  := epOther;
  Result.Eol    := TEncEol(Dice.Below(Ord(High(TEncEol)) + 1));
  Result.Word   := WordFor(Dice, Result.Kind);
  Result.MixSeed:= pSeed + 1;
  Result.Parts  := [wpPreview, wpAgain];
  var Text: string:= MakeUnit(Dice, 1 + Dice.Below(LINE_MAX));
  Result.Item.Files:= [TPair<string, string>.Create(UNIT_FILE, Text)];
  var FileArg: string:= '|{D}\' + UNIT_FILE;
  var Command: string;
  var Indexed: Boolean:= True;
  var Choice: Integer:= Dice.Below(COMMANDS);
  case Choice of
    0: Command:= 'rename|--kind|symbol|--name|RndU.Work1|--to|Renamed1|--library-db|none' + WRITE;
    1: Command:= 'rename|--kind|param|--in' + FileArg + PlaceOf(Text, 'pStart') + '|--to|pBegin' + WRITE;
    2: Command:= 'change-signature|--name|RndU.Work1|--add|pMore: Integer=0|--library-db|none|--no-compile-gate' + WRITE;
    3: Command:= 'safe-delete|--name|RndU.Total|--no-compile-gate' + WRITE;
    4: Command:= 'document|--unit' + FileArg + '|--stubs' + WRITE;
    5: Command:= 'create-overload|--name|RndU.Work1|--signature|pCount: Integer|--body-args|'''',pCount|--library-db|none|--no-compile-gate' + WRITE;
  else
    Indexed:= False;
    var Rule: string:= RULES[Dice.Below(Length(RULES))];
    Command:= if Dice.Chance(HALF) then 'lint|--file' + FileArg + '|--fix|--enable|' + string.Join(',', RULES) + WRITE
    else 'lint|--file' + FileArg + '|--fix|--fix-rule|' + Rule + '|--enable|' + Rule + WRITE;
  end;
  Result.Item.Name := Format('random %d: %s', [pSeed, Command.Replace('|', ' ')]);
  Result.Item.Steps:= [Command + (if Indexed then DB else '')];
  if Indexed then Result.Item.Steps:= [INDEX_STEP] + Result.Item.Steps;
end;

{ controls with random properties, each line indented as the form designer does }
function Controls(var pDice: TDice; const pPrefix: string): string;
const
  MOST = 3;
begin
  Result:= '';
  for var I: Integer:= 1 to 1 + pDice.Below(MOST) do
  begin
    Result:= Result + '  object ' + pPrefix + IntToStr(I) + ': TLabel'#13#10;
    for var K: Integer:= 0 to pDice.Below(MOST) do
    begin
      var Text: string:= FORM_LINES[pDice.Below(Length(FORM_LINES))];
      while Text.Contains('^') do
      begin
        var At: Integer:= Pos('^', Text);
        Delete(Text, At, 1);
        if pDice.Chance(MOSTLY) then Insert(ENC_WORD, Text, At);
      end;
      Result:= Result + '    ' + Text.Replace('~', #13#10'    ') + #13#10;  // dl:ok concat-in-loop@7a90 -- a few properties
    end;
    Result:= Result + '  end'#13#10;  // dl:ok concat-in-loop@0522 -- a few controls
  end;
end;

{ controls before the first and behind the last one of the form }
function DressedForm(var pDice: TDice; const pText: string): string;
begin
  Result:= pText;
  var First: Integer:= Pos(#13#10'  object ', Result);
  if First > 0 then Insert(Controls(pDice, 'RndTop'), Result, First + 2);
  var Last: Integer:= Result.TrimRight.LastIndexOf(#13#10);
  if Last > 0 then Insert(Controls(pDice, 'RndEnd'), Result, Last + 1 + 2);
end;

function RandomFormJob(pSeed: Integer; const pCases: TArray<TEncCase>): TWriterJob;
begin
  var Dice: TDice:= Default(TDice);
  Dice.Seed:= pSeed;
  Result:= Default(TWriterJob);
  Result.Kind   := TEncKind(Dice.Below(Ord(High(TEncKind)) + 1));
  Result.Place  := epOther;
  Result.Eol    := TEncEol(Dice.Below(Ord(High(TEncEol)) + 1));
  Result.Word   := WordFor(Dice, Result.Kind);
  Result.MixSeed:= pSeed + 1;
  Result.Parts  := [wpPreview, wpAgain];
  var Chosen: TArray<string>:= FORM_CASES[Dice.Below(Length(FORM_CASES))].Split(['='], 2);
  for var C: TEncCase in pCases do
    if C.Name = Chosen[0] then Result.Item:= C;
  if Result.Item.Name = '' then raise EArgumentException.Create('no case ' + Chosen[0]);
  Result.Item.Files:= Copy(Result.Item.Files);
  for var I: Integer:= 0 to High(Result.Item.Files) do
    if EndsText('.dfm', Result.Item.Files[I].Key) then Result.Item.Files[I].Value:= DressedForm(Dice, Result.Item.Files[I].Value);
  if Length(Chosen) > 1 then Result.Item.Steps:= Copy(Result.Item.Steps, 0, High(Result.Item.Steps)) + [Chosen[1]];
  Result.Item.Name:= Format('random form %d: %s', [pSeed, Result.Item.Steps[High(Result.Item.Steps)].Replace('|', ' ')]);
end;

end.
