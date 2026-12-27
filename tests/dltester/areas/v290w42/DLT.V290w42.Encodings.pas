unit DLT.V290w42.Encodings;

/// <summary>2.9 W42: a fix writes the right text whatever the encoding of the file is. The columns of a finding count characters,
/// the parser counts UTF-8 bytes, a fixer reads lines: all three must agree when umlauts, Cyrillic or characters outside the BMP
/// stand before the edited place.</summary>
/// <remarks>RED on the published 2.8.0: Golden_* (UTF-8, unused-local also ANSI), Twin_* and the nets. The twins are the fixtures of
/// tests\autofix with a word before the code of each row (mode 1: a comment; mode 2: a comment after the first keyword and the
/// head of each string). The word is 7-bit in the twin and not in the others; the written files must differ in the word alone.
/// Category v290w42.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Fixes on files with characters outside ASCII, compared byte for byte.</summary>
  [TestFixture]
  [Category('v290w42')]
  TDLTV290EncodingsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixtures in each encoding, applies the fixes and records the comparisons.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure EncodingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.Core.Encoding,
  DRagLint.Refactor.TextEdit,
  DRagLint.Lint.Autofix,
  DLT.Paths;

type
  TStored = (stUtf8, stUtf8Bom, stAnsi);

const
  STORED_NAMES: array[TStored] of string = ('utf8', 'utf8bom', 'ansi');
  WORD_HERE = '77777';                                                     { the 7-bit word of the twin }
  WIDE_WORD = #$00E4#$0416#$4E2D#$D83D#$DE00;                              { 2, 2, 3 and 4 bytes; the last one two characters }
  ANSI_WORD = #$00E4#$00F6#$00FC#$00DF#$00E9;                              { the ANSI cases need a Western code page }
  UNIT_FILE = 'U1.pas';
  CRLF = #13#10;
  FIXTURES = 'tests\autofix\fixtures';
  TWIN_FILES = 'basic.pas';
  { two fixes on one row: the twin loses the row (a dead store), the others keep the store and lose the marker behind it }
  TWO_FIXES = '  X := {' + WORD_HERE + '} 1;';
  GOLDEN_RULES: array[0..5] of string = ('uppercase-compare', 'unused-local', 'begin-end-pair-not-in-finally', 'off-by-one-count',
    'redundant-assigned-free', 'reserved-word-casing');
  GOLDEN_UNIT = 'unit U1;'#10#10'interface'#10#10'uses'#10'  System.Classes, System.SysUtils, System.SyncObjs;'#10#10 +
    'procedure Run(const S: string; AList: TStringList);'#10#10'implementation'#10#10 +
    'procedure Run(const S: string; AList: TStringList);'#10'var'#10'  Lock: TCriticalSection;'#10'  {W} D1, D2: string;'#10'  I: Integer;'#10 +
    'begin'#10'  D1:= S;'#10'  {W} Writeln(UpperCase(D1) = ''CAFE'', LowerCase(S) <> ''cafe'');'#10 +
    '  Lock:= TCriticalSection.Create;'#10'  Lock.Enter;'#10'  Writeln(''a'');'#10'  Writeln(''W'');'#10'  Lock.Leave;'#10'  Lock.Free;'#10 +
    '  {W} for I:= 0 to AList.Count do Writeln(''W'', AList[I]);'#10'  {W} if Assigned(AList) then AList.Free;'#10'  {W} If S = '''' Then Exit;'#10'end;'#10#10'end.'#10;
  { what each rule makes of its row, and of nothing else }
  GOLDEN_OLD: array[0..5] of string = ('UpperCase(D1) = ''CAFE'', LowerCase(S) <> ''cafe''', '{W} D1, D2: string;',
    '  Writeln(''a'');'#10'  Writeln(''W'');'#10'  Lock.Leave;', 'AList.Count do', 'if Assigned(AList) then AList.Free;', 'If S = '''' Then');
  GOLDEN_NEW: array[0..5] of string = ('SameText(D1, ''CAFE''), not SameText(S, ''cafe'')', '{W} D1: string;',
    '  try'#10'    Writeln(''a'');'#10'    Writeln(''W'');'#10'  finally'#10'    Lock.Leave;'#10'  end;', 'AList.Count - 1 do', 'AList.Free;', 'if S = '''' then');
  NETS: array[0..27] of string = ('Net_Seen', 'Net_SeenHolds', 'Net_ForeignRun', 'Net_ForeignMoved', 'Net_OwnWords', 'Net_StrayByte',
    'Net_StrayByteLint', 'Count_PerFinding', 'Guard_ByteColumns',
    'Whole_MoveMember', 'Net_OtherName', 'Net_NameHolds', 'Mixed_LfFirst', 'Mixed_CrLfFirst',
    'Unfit_MoveMember', 'Unfit_AddParameter', 'Unfit_Rename', 'Doc_apply_control', 'Doc_apply_twins', 'Doc_apply_utf16', 'Doc_apply_stray',
    'Doc_strip_control', 'Doc_strip_twins', 'Doc_strip_utf16', 'Doc_strip_stray', 'Font_Utf16', 'Font_Utf16Form', 'New_ExceptionsUnit');

function WordOf(pStored: TStored): string;
begin
  Result:= if pStored = stAnsi then ANSI_WORD else WIDE_WORD;
end;

function BytesOf(const pText: string; pStored: TStored): TBytes;
begin
  case pStored of
    stUtf8   : Result:= TEncoding.UTF8.GetBytes(pText);
    stUtf8Bom: Result:= TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(pText);
  else
    Result:= TEncoding.ANSI.GetBytes(pText);
  end;
end;

{ Two byte strings, the same or not. }
function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and CompareMem(Pointer(pA), Pointer(pB), Length(pA));
end;

{ pText with WORD_HERE before the code of its rows; rows of comments, directives and the unit's head stay. }
function WithWord(const pText: string; pMode: Integer): string;
const
  KEYWORD = '(?i)(:=|\b(?:if|while|until|for|with|case|raise|and|or|then|do|begin)\b)';
begin
  var Rows: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  var InComment: Boolean:= False;
  var Impl: Boolean:= False;
  var Literal : TRegEx:= TRegEx.Create('''[^'']*''');
  var Comment : TRegEx:= TRegEx.Create('\{[^}]*\}|\(\*.*?\*\)|//.*');
  var Inner   : TRegEx:= TRegEx.Create('^\s{2,}\S');
  var Indent  : TRegEx:= TRegEx.Create('^(\s*)');
  var Quoted  : TRegEx:= TRegEx.Create('''([^''#][^'']*)''');
  var Keywords: TRegEx:= TRegEx.Create(KEYWORD);
  for var I: Integer:= 0 to High(Rows) do
  begin
    var Row: string:= Rows[I];
    var Bare: string:= Literal.Replace(Row, '');
    var Code: string:= Comment.Replace(Bare, '');
    if InComment then
    begin
      InComment:= not (Bare.Contains('}') or Bare.Contains('*)'));
      Continue;
    end;
    if StartsText('implementation', TrimLeft(Row)) then
    begin
      Impl:= True;
      Continue;
    end;
    if Code.Contains('{') or Code.Contains('(*') then
    begin
      InComment:= True;
      Continue;
    end;
    if (Trim(Code) = '') or Row.Contains('{$') then Continue;
    if pMode = 1 then
    begin
      if Impl or Inner.IsMatch(Row) then Rows[I]:= Indent.Replace(Row, '$1{' + WORD_HERE + '} ');
    end
    else
    begin
      Row:= Quoted.Replace(Row, '''' + WORD_HERE + '$1''');
      if Impl then Row:= Keywords.Replace(Row, '$1 {' + WORD_HERE + '}', 1);
      Rows[I]:= Row;
    end;
  end;
  Result:= string.Join(CRLF, Rows);
end;

{ Every fixture unit under pTo, with pWord in the place of WORD_HERE. }
procedure WriteTwin(const pTo, pWord: string; pMode: Integer; pStored: TStored);
begin
  var Root: string:= TDLPaths.Repo(FIXTURES);
  for var F: string in TDirectory.GetFiles(Root, TWIN_FILES, TSearchOption.soAllDirectories) do
  begin
    var Target: string:= TPath.Combine(pTo, F.Substring(Length(Root) + 1));
    TDirectory.CreateDirectory(ExtractFileDir(Target));
    TFile.WriteAllBytes(Target, BytesOf(WithWord(TFile.ReadAllText(F), pMode).Replace(WORD_HERE, pWord), pStored));
  end;
end;

procedure FixAll(const pFx: TC4Fx; const pDir: string);
begin
  var Db: string:= pDir + '.sqlite';
  pFx.Run(['index', pDir, '--db', Db, '--library-db', 'none']);
  pFx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--fix', '--apply', '--no-backup', '--no-compile-gate', '--quiet']);
end;

{ The rows of a written file that neither the twin nor the file before the fix has: text at a wrong place. A fixer may refuse a
  row with such characters, then the row is as before. }
function StrangeRows(const pGot, pTwin, pBefore: string): string;
begin
  Result:= '';
  var Known: TStringList:= TStringList.Create;
  try
    Known.CaseSensitive:= True;
    Known.Text:= pTwin + CRLF + pBefore;
    for var Row: string in pGot.Replace(#13#10, #10).Split([#10]) do
      if (Row <> '') and (Known.IndexOf(Row) < 0) then Result:= Result + Row + #10;
  finally
    Known.Free;
  end;
end;

{ One mode: the twin, then each encoding against it. The folder has one name in all, for a fixer may write it. }
procedure RunTwins(const pRec: TC4Rec; pMode: Integer);
const
  FIXED_AT_LEAST = 25;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w42e');
  try
    var Tag: string:= 'Twin_' + IntToStr(pMode) + '_';
    var Twin: string:= Fx.P('ascii\t');
    WriteTwin(Twin, WORD_HERE, pMode, stUtf8);
    FixAll(Fx, Twin);
    var Changed: Integer:= 0;
    for var F: string in TDirectory.GetFiles(Twin, TWIN_FILES, TSearchOption.soAllDirectories) do
      if TFile.ReadAllText(F) <> WithWord(TFile.ReadAllText(TPath.Combine(TDLPaths.Repo(FIXTURES), F.Substring(Length(Twin) + 1))), pMode) then Inc(Changed);
    pRec.Add(Tag + 'control', Changed > FIXED_AT_LEAST, Format('%d files changed', [Changed]));
    for var Stored: TStored in [stUtf8, stAnsi] do { the mark changes how a file is read, not how it is fixed: Golden_* has it }
    begin
      var Dir: string:= Fx.P(STORED_NAMES[Stored] + '\t');
      WriteTwin(Dir, WordOf(Stored), pMode, Stored);
      FixAll(Fx, Dir);
      var Wrong: string:= '';
      var Alike: Integer:= 0;
      for var F: string in TDirectory.GetFiles(Twin, TWIN_FILES, TSearchOption.soAllDirectories) do
      begin
        var Rel: string:= F.Substring(Length(Twin) + 1);
        var Before: string:= WithWord(TFile.ReadAllText(TPath.Combine(TDLPaths.Repo(FIXTURES), Rel)), pMode);
        var After : string:= TFile.ReadAllText(F);
        var Got   : TBytes:= TFile.ReadAllBytes(TPath.Combine(Dir, Rel));
        if SameBytes(Got, BytesOf(After.Replace(WORD_HERE, WordOf(Stored)), Stored)) then
        begin
          if After <> Before then Inc(Alike);
          Continue;
        end;
        var Text: string:= TSourceFile.DecodeText(Got);
        if not SameBytes(Got, BytesOf(Text, Stored)) then Wrong:= Wrong + Rel + ': the encoding changed'#10;
        var Rows: string:= StrangeRows(Text, After.Replace(WORD_HERE, WordOf(Stored)), (Before + CRLF + TWO_FIXES).Replace(WORD_HERE, WordOf(Stored)));
        if Rows <> '' then Wrong:= Wrong + Rel + #10 + Rows;
      end;
      pRec.Add(Tag + STORED_NAMES[Stored], (Wrong = '') and (Alike > FIXED_AT_LEAST), Format('%d files fixed as the twin'#10'%s', [Alike, Wrong]));
    end;
  finally
    Fx.Free;
  end;
end;

{ One rule, one unit, one written text known beforehand. }
procedure RunGolden(const pRec: TC4Rec; pStored: TStored);
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w42g');
  try
    for var I: Integer:= 0 to High(GOLDEN_RULES) do
    begin
      var Before: string:= GOLDEN_UNIT.Replace(#10, CRLF);
      var After: string:= Before.Replace(GOLDEN_OLD[I].Replace(#10, CRLF), GOLDEN_NEW[I].Replace(#10, CRLF));
      TFile.WriteAllBytes(Fx.P(UNIT_FILE), BytesOf(Before.Replace('{W}', '{' + WordOf(pStored) + '}').Replace('''W''', '''' + WordOf(pStored) + ''''), pStored));
      Fx.Run(['index', Fx.P(''), '--db', Fx.P('p.sqlite'), '--library-db', 'none']);
      var Log: string:= Fx.Run(['lint', '--in', Fx.P(UNIT_FILE), '--db', Fx.P('p.sqlite'), '--library-db', 'none', '--fix', '--fix-rule', GOLDEN_RULES[I],
        '--enable', GOLDEN_RULES[I], '--apply', '--no-backup', '--no-compile-gate']).Out;
      var Want: TBytes:= BytesOf(After.Replace('{W}', '{' + WordOf(pStored) + '}').Replace('''W''', '''' + WordOf(pStored) + ''''), pStored);
      pRec.Add('Golden_' + STORED_NAMES[pStored] + '_' + GOLDEN_RULES[I], (After <> Before) and SameBytes(TFile.ReadAllBytes(Fx.P(UNIT_FILE)), Want),
        TSourceFile.DecodeText(TFile.ReadAllBytes(Fx.P(UNIT_FILE))) + #10 + Log);
    end;
  finally
    Fx.Free;
  end;
end;

{ An in-line replace of the first pLen characters of line 2, noted as planned on pSeen. }
function EditOf(const pPath, pSeen, pText: string; pLen: Integer): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= pPath;
  Result.Kind    := tekReplaceInLine;
  Result.Line    := 2;
  Result.Col     := 1;
  Result.EndCol  := pLen + 1;
  Result.Text    := pText;
  var Seen: TStringList:= TStringList.Create;
  try
    Seen.Text:= pSeen;
    Result.MarkSeen(Seen);
  finally
    Seen.Free;
  end;
end;

{ The nets of the writer, with no fixer at all: they must hold whatever a fixer does. }
procedure RunNets(const pRec: TC4Rec);
const
  BAD_BYTE = $E4;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w42n');
  try
    var Path: string:= Fx.P('n.pas');
    var Foreign: string:= #$00E4#$0416;
    var Text: string:= 'one'#13#10 + Foreign + ' two'#13#10'three'#13#10;
    var Wrong: string:= TEncoding.ANSI.GetString(TEncoding.UTF8.GetBytes(Text));
    var Skipped: Integer;
    TFile.WriteAllBytes(Path, BytesOf(Text, stUtf8));
    TTextEditApplier.Apply([EditOf(Path, Wrong, 'x', 2)], False, Skipped);
    pRec.Add('Net_Seen', (Skipped = 1) and SameBytes(TFile.ReadAllBytes(Path), BytesOf(Text, stUtf8)), 'an edit planned on a wrong reading');
    TTextEditApplier.Apply([EditOf(Path, Text, TEncoding.ANSI.GetString(TEncoding.UTF8.GetBytes(Foreign)), 2)], False, Skipped);
    pRec.Add('Net_ForeignRun', (Skipped = 1) and SameBytes(TFile.ReadAllBytes(Path), BytesOf(Text, stUtf8)), 'text encoded twice');
    var Own: TTextEdit:= EditOf(Path, Text, #$00FC, 2);
    Own.OwnWords:= 'x'#$00FC;
    pRec.Add('Net_OwnWords', TTextEditApplier.ApplyToText(Path, Text, [Own]) = 'one'#13#10#$00FC' two'#13#10'three'#13#10, 'the text of a user''s rule');
    pRec.Add('Net_ForeignMoved', TTextEditApplier.ApplyToText(Path, Text, [EditOf(Path, Text, '(' + Foreign + ')', 2)]) =
      'one'#13#10'(' + Foreign + ') two'#13#10'three'#13#10, 'text of the file, moved');
    TTextEditApplier.Apply([EditOf(Path, Text, 'x', 2)], False, Skipped);
    pRec.Add('Net_SeenHolds', (Skipped = 0) and SameBytes(TFile.ReadAllBytes(Path), BytesOf('one'#13#10'x two'#13#10'three'#13#10, stUtf8)), 'the positive control');

    { the fault of unused-local up to 2.8.0: the finding says D2, the edit takes D1 }
    var Rows: TStringList:= TStringList.Create;
    try
      Rows.Text:= 'var'#13#10'  D1, D2: string; // D2'#13#10;
      var Named: TTextEdit:= Default(TTextEdit);
      Named.Kind  := tekReplaceInLine;
      Named.Line  := 2;
      Named.Col   := 3;
      Named.EndCol:= 9;
      Named.Text  := 'D2';
      pRec.Add('Net_OtherName', not TakesOneOf(['D2'], Named, Rows), 'the edit removes D1');
      pRec.Add('Net_NameHolds', TakesOneOf(['D1'], Named, Rows), 'the positive control');
    finally
      Rows.Free;
    end;

    { a byte that is not valid UTF-8 behind a UTF-8 mark: read as U+FFFD, it would be written as that }
    var Stray: TBytes:= BytesOf('one'#13#10'two', stUtf8Bom) + TBytes.Create(BAD_BYTE) + TEncoding.ANSI.GetBytes(#13#10'three'#13#10);
    TFile.WriteAllBytes(Path, Stray);
    TTextEditApplier.Apply([EditOf(Path, 'one'#13#10'two'#$FFFD, 'x', 1)], False, Skipped);
    pRec.Add('Net_StrayByte', (Skipped = 1) and SameBytes(TFile.ReadAllBytes(Path), Stray), '');

    var Broken: TBytes:= BytesOf(GOLDEN_UNIT.Replace(#10, CRLF).Replace('end.', '// '), stUtf8Bom) + TBytes.Create(BAD_BYTE) + TEncoding.ANSI.GetBytes(#13#10'end.'#13#10);
    TFile.WriteAllBytes(Fx.P(UNIT_FILE), Broken);
    Fx.Run(['index', Fx.P(''), '--db', Fx.P('p.sqlite'), '--library-db', 'none']);
    var Said: TC4Res:= Fx.Run(['lint', '--in', Fx.P(UNIT_FILE), '--db', Fx.P('p.sqlite'), '--library-db', 'none', '--fix', '--fix-rule', 'uppercase-compare',
      '--apply', '--no-backup', '--no-compile-gate']);
    pRec.Add('Net_StrayByteLint', SameBytes(TFile.ReadAllBytes(Fx.P(UNIT_FILE)), Broken) and Said.Out.Contains('declined'), Said.Out);

    { three findings on one row, one of them only possible: two certain, one possible }
    TFile.WriteAllText(Fx.P(UNIT_FILE), GOLDEN_UNIT.Replace(' <> ''cafe''', ' <> ''cafe'', AnsiUpperCase(S) = ''CAFE''').Replace(#10, CRLF));
    Fx.Run(['index', Fx.P(''), '--db', Fx.P('p.sqlite'), '--library-db', 'none']);
    Said:= Fx.Run(['lint', '--in', Fx.P(UNIT_FILE), '--db', Fx.P('p.sqlite'), '--library-db', 'none', '--rule', 'uppercase-compare', '--fix',
      '--apply', '--no-backup', '--no-compile-gate']);
    pRec.Add('Count_PerFinding', Said.Out.Contains('fix: 2 certain (applied), 1 possible'), Said.Out);
  finally
    Fx.Free;
  end;
end;

{ pText with LF and CRLF in turn. }
function MixedEnds(const pText: string; pCrLfFirst: Boolean): string;
begin
  Result:= '';
  var Turn: Boolean:= pCrLfFirst;
  for var C: Char in pText do
    if C = #10 then
    begin
      Result:= Result + (if Turn then CRLF else #10);
      Turn:= not Turn;
    end
    else Result:= Result + C;
end;

{ Refactorings over several files: one file that cannot be written keeps the others; lines are counted whatever ends them. }
function RefusedFor(const pSaid: TC4Res; const pFile: string; const pBefore: TBytes): Boolean;
begin
  Result:= (pSaid.Code <> 0) and pSaid.Out.Contains(ExtractFileName(pFile)) and pSaid.Out.Contains('U+0416 (line ')
    and SameBytes(TFile.ReadAllBytes(pFile), pBefore);
end;

procedure RunRefactorings(const pRec: TC4Rec);
const
  SOURCE_UNIT = 'unit U1;'#10#10'interface'#10#10'type'#10'  TShape = class'#10'  public'#10'    function Label2: string;'#10'  end;'#10#10 +
    'function Twice(N: Integer): Integer; // W'#10#10'implementation'#10#10'function TShape.Label2: string;'#10'begin'#10'  Result:= ''x'';'#10'end;'#10#10 +
    'function Twice(N: Integer): Integer; // W'#10'begin'#10'  Result:= N * 2;'#10'end;'#10#10'end.'#10;
  TARGET_UNIT = 'unit U2;'#10#10'interface'#10#10'implementation'#10#10'end.'#10;
  PROG = 'program P;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10'  U1 in ''U1.pas'','#10'  U2 in ''U2.pas'';'#10#10'begin'#10'end.'#10;
  WANT = 'uses'#10'  U1 in ''U1.pas'','#10'  Base1 in ''Base1.pas'','#10'  U2 in ''U2.pas'';';
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w42r');
  try
    var Source: TBytes:= BytesOf(SOURCE_UNIT.Replace('// W', '// ' + WIDE_WORD).Replace(#10, CRLF), stUtf8);
    TFile.WriteAllBytes(Fx.P(UNIT_FILE), Source);
    TFile.WriteAllText(Fx.P('U2.pas'), TARGET_UNIT.Replace(#10, CRLF));
    Fx.Run(['index', Fx.P(''), '--db', Fx.P('p.sqlite'), '--library-db', 'none']);
    var Said: TC4Res:= Fx.Run(['move-member', '--name', 'U1.Twice', '--to-unit', 'U2', '--db', Fx.P('p.sqlite'), '--library-db', 'none', '--apply',
      '--no-compile-gate']);
    pRec.Add('Whole_MoveMember', (Said.Code <> 0) and Said.Out.Contains('REFUSED (not-written)') and SameBytes(TFile.ReadAllBytes(Fx.P(UNIT_FILE)), Source),
      Said.Out);
    { a refusal names the file, the character and its line; the file and its encoding stay }
    pRec.Add('Unfit_MoveMember', Said.Out.Contains('U2.pas') and Said.Out.Contains('U+0416 (line '), Said.Out);
    Source:= BytesOf(SOURCE_UNIT.Replace('// W', '// ' + ANSI_WORD).Replace('N * 2', 'N * 2 + Twice(0)').Replace(#10, CRLF), stAnsi);
    TFile.WriteAllBytes(Fx.P(UNIT_FILE), Source);
    TFile.WriteAllText(Fx.P('P.dpr'), PROG.Replace(#10, CRLF));
    Fx.Run(['index', '--project', Fx.P('P.dpr'), '--db', Fx.P('r.sqlite'), '--library-db', 'none']);
    Said:= Fx.Run(['change-signature', '--name', 'U1.Twice', '--add', 'pText: string=''' + #$0416 + '''', '--db', Fx.P('r.sqlite'), '--library-db', 'none',
      '--apply', '--no-compile-gate']);
    pRec.Add('Unfit_AddParameter', RefusedFor(Said, Fx.P(UNIT_FILE), Source), Said.Out);
    TDirectory.CreateDirectory(Fx.P('lib'));
    TFile.WriteAllText(Fx.P('lib\LibU.pas'), 'unit LibU;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    Fx.Run(['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite'), '--library-db', 'none']); { rename asks for a library }
    Said:= Fx.Run(['rename', '--qname', 'U1.Twice', '--to', 'Twice' + #$0416, '--db', Fx.P('r.sqlite'), '--library-db', Fx.P('lib.sqlite'), '--apply',
      '--project', Fx.P('P.dpr')]);
    pRec.Add('Unfit_Rename', RefusedFor(Said, Fx.P(UNIT_FILE), Source), Said.Out);
    for var CrLfFirst: Boolean in TArray<Boolean>.Create(False, True) do
    begin
      if TFile.Exists(Fx.P('Base1.pas')) then TFile.Delete(Fx.P('Base1.pas'));
      TFile.WriteAllText(Fx.P(UNIT_FILE), MixedEnds(SOURCE_UNIT, CrLfFirst));
      TFile.WriteAllText(Fx.P('P.dpr'), MixedEnds(PROG, CrLfFirst));
      Fx.Run(['index', '--project', Fx.P('P.dpr'), '--db', Fx.P('q.sqlite'), '--library-db', 'none']);
      Said:= Fx.Run(['extract-superclass', '--class', 'U1.TShape', '--name', 'TShapeBase', '--members', 'Label2', '--base-unit', 'Base1', '--project',
        Fx.P('P.dpr'), '--db', Fx.P('q.sqlite'), '--library-db', 'none', '--apply', '--no-compile-gate', '--no-backup']);
      var Got: string:= TFile.ReadAllText(Fx.P('P.dpr'));
      pRec.Add(if CrLfFirst then 'Mixed_CrLfFirst' else 'Mixed_LfFirst', Got.Replace(CRLF, #10).Contains(WANT), Got + #10 + Said.Out);
    end;
  finally
    Fx.Free;
  end;
end;

{ `document` puts the words of an existing comment into the new one, and strips its own blocks: in every encoding the file must
  become what the 7-bit twin becomes. A file with a byte that is not valid is named and stays. }
procedure RunDocs(const pRec: TC4Rec);
const
  DOC_UNIT = 'unit U1;'#10#10'interface'#10#10'/// <summary>Runs 77777 it.</summary>'#10'/// <param name="N">The 77777 number.</param>'#10'/// <remarks>'#10 +
    '/// Note 77777 here.'#10'/// <!-- drag-lint:auto BEGIN -->'#10'/// <para>Used by: X</para>'#10'/// <!-- drag-lint:auto END -->'#10'/// </remarks>'#10 +
    'procedure Go(N: Integer; M: string);'#10#10'implementation'#10#10'uses'#10'  System.SysUtils;'#10#10'// 77777 plain'#10'procedure Go(N: Integer; M: string);'#10 +
    'begin'#10'  if N = 0 then raise Exception.Create(''x 77777'');'#10'  Writeln(M);'#10'end;'#10#10'end.'#10;
  FONT_UNIT = 'unit U1;'#10#10'interface'#10#10'uses'#10'  Vcl.StdCtrls;'#10#10'procedure Go(L: TLabel);'#10#10'implementation'#10#10'procedure Go(L: TLabel);'#10 +
    'begin'#10'  L.Font.Name:= ''Tahoma''; // 77777'#10'end;'#10#10'end.'#10;
  BAD_BYTE = $E4;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w42d');
  try
    var Said: TC4Res;
    var After: TFunc<TBytes, string, TBytes>:= function(pBytes: TBytes; pFlag: string): TBytes
      begin
        TFile.WriteAllBytes(Fx.P(UNIT_FILE), pBytes);
        if TFile.Exists(Fx.P('d.sqlite')) then TFile.Delete(Fx.P('d.sqlite'));  // dl:ok stat-gated-destructive@4953 -- REVIEWED 2026-12-27 W42: the scratch index of this fixture; a kept one only makes the run slower
        Fx.Run(['index', Fx.P(''), '--db', Fx.P('d.sqlite'), '--library-db', 'none']);
        Said:= Fx.Run(['document', '--unit', Fx.P(UNIT_FILE), '--db', Fx.P('d.sqlite'), '--library-db', 'none', '--apply', '--no-backup', pFlag]);
        Result:= TFile.ReadAllBytes(Fx.P(UNIT_FILE));
      end;
    for var Flag: string in TArray<string>.Create('--include-accessors', '--strip') do
    begin
      var Id: string:= if Flag = '--strip' then 'Doc_strip_' else 'Doc_apply_';
      var Plain: string:= DOC_UNIT.Replace(#10, CRLF);
      var Twin: string:= TEncoding.ANSI.GetString(After(TEncoding.ANSI.GetBytes(Plain), Flag));
      pRec.Add(Id + 'control', Twin <> Plain, Said.Out);
      var Wrong: string:= '';
      for var Stored: TStored:= Low(TStored) to High(TStored) do
        if not SameBytes(After(BytesOf(Plain.Replace(WORD_HERE, WordOf(Stored)), Stored), Flag), BytesOf(Twin.Replace(WORD_HERE, WordOf(Stored)), Stored)) then
          Wrong:= Wrong + STORED_NAMES[Stored] + ' ';
      pRec.Add(Id + 'twins', Wrong = '', Wrong);
      var Mark: TBytes:= TEncoding.Unicode.GetPreamble;
      pRec.Add(Id + 'utf16', SameBytes(After(Mark + TEncoding.Unicode.GetBytes(Plain.Replace(WORD_HERE, WIDE_WORD)), Flag),
        Mark + TEncoding.Unicode.GetBytes(Twin.Replace(WORD_HERE, WIDE_WORD))), Said.Out);
      var Stray: TBytes:= BytesOf(Plain, stUtf8Bom) + TBytes.Create(Ord('/'), Ord('/'), BAD_BYTE);
      pRec.Add(Id + 'stray', SameBytes(After(Stray, Flag), Stray) and Said.Out.Contains(UNIT_FILE + ': ') and
        Said.Out.Contains('cannot be written back'), Said.Out);
    end;
    var Unicode_: TBytes:= TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(FONT_UNIT.Replace(#10, CRLF).Replace(WORD_HERE, WIDE_WORD));
    TFile.WriteAllBytes(Fx.P(UNIT_FILE), Unicode_);
    TFile.WriteAllText(Fx.P('P.dpr'), 'program P;'#13#10'uses'#13#10'  U1 in ''U1.pas'';'#13#10'begin'#13#10'end.'#13#10);
    Said:= Fx.Run(['font-replace', '--from', 'Tahoma', '--to', 'Segoe UI', '--project', Fx.P('P.dpr'), '--apply']);
    pRec.Add('Font_Utf16', TEncoding.Unicode.GetString(TFile.ReadAllBytes(Fx.P(UNIT_FILE))) =
      TEncoding.Unicode.GetString(Unicode_).Replace('Tahoma', 'Segoe UI'), Said.Out);
    { a form the verb cannot read stops the change of the unit beside it }
    TFile.WriteAllBytes(Fx.P(UNIT_FILE), Unicode_);
    TFile.WriteAllText(Fx.P('U1.dfm'), 'object F: TF'#13#10'  Font.Name = ''Tahoma'''#13#10'end'#13#10, TEncoding.Unicode);
    Said:= Fx.Run(['font-replace', '--from', 'Tahoma', '--to', 'Segoe UI', '--project', Fx.P('P.dpr'), '--apply']);
    pRec.Add('Font_Utf16Form', (Said.Code <> 0) and Said.Out.Contains('UTF-16') and SameBytes(TFile.ReadAllBytes(Fx.P(UNIT_FILE)), Unicode_), Said.Out);
    { a new unit has no encoding to keep: UTF-8 with a mark when its text needs it }
    TDirectory.CreateDirectory(Fx.P('x'));
    TFile.WriteAllBytes(Fx.P('x\' + UNIT_FILE), BytesOf(DOC_UNIT.Replace('(''x ', '(''Failure ').Replace(#10, CRLF).Replace(WORD_HERE, WIDE_WORD), stUtf8));
    TFile.WriteAllText(Fx.P('x\drag-lint-lint.json'), '{"exceptions":{}}');
    Fx.Run(['index', Fx.P('x'), '--db', Fx.P('x.sqlite'), '--library-db', 'none']);
    Said:= Fx.Run(['exceptions-sync', '--db', Fx.P('x.sqlite'), '--config', Fx.P('x\drag-lint-lint.json'), '--apply']);
    var NewUnit: string:= Fx.P('x\uExceptionDefinitions.pas');
    pRec.Add('New_ExceptionsUnit', TFile.Exists(NewUnit) and TFile.ReadAllText(NewUnit).Contains(WIDE_WORD), Said.Out);
  finally
    Fx.Free;
  end;
end;

{ The parser's columns count bytes. A unit that builds edits turns each into a character column (TAstParseCache.CharCol) before
  it meets a finding or a line; the uses that may stay are counted here: byte column against byte column, or a row proved 7-bit. }
procedure RunColumnGuard(const pRec: TC4Rec);
const
  RAW_COLUMN = '(?i)point\.column\b|\b[PQ]\.column\b';
  MAY_STAY: array[0..8] of string = ('DRagLint.Diagnostics.AstChecks.pas=2', 'DRagLint.Diagnostics.OwnershipChecks.pas=1',
    'DRagLint.Diagnostics.ParityExtChecks.pas=3', 'DRagLint.Fix.V151.Legacy.pas=2', 'DRagLint.Fix.V167.RCF1.pas=2',
    'DRagLint.Refactor.ExtractMethod.pas=2', 'DRagLint.Refactor.Rename.pas=2', 'DRagLint.FieldRepo.DfmReadCalc.pas=1', 'DRagLint.Refactor.RenameProof.pas=5');
begin
  var Wrong: string:= '';
  var Units: Integer:= 0;
  var Builder: TRegEx:= TRegEx.Create('\b(TTextEdit|TRenameEdit)\b');
  var Column: TRegEx:= TRegEx.Create(RAW_COLUMN);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('src'), '*.pas', TSearchOption.soAllDirectories) do
  begin
    var Text: string:= TFile.ReadAllText(F);
    if not Builder.IsMatch(Text) then Continue;
    Inc(Units);
    var Raw: Integer:= 0;
    for var Row: string in Text.Split([#10]) do
      if not TrimLeft(Row).StartsWith('///') then Inc(Raw, Column.Matches(Row).Count);
    if (Raw > 0) and not MatchText(ExtractFileName(F) + '=' + IntToStr(Raw), MAY_STAY) then Wrong:= Wrong + Format('%s: %d'#10, [F, Raw]);
  end;
  pRec.Add('Guard_ByteColumns', (Wrong = '') and (Units > 40), Format('%d units'#10'%s', [Units, Wrong]));
end;

{ One part; what it raises is said and leaves the other parts their checks. }
procedure Stage(const pName: string; const pRun: TProc);
begin
  try
    pRun;
  except
    on E: Exception do Writeln('v290w42 ', pName, ' raised ', E.ClassName, ': ', E.Message);
  end;
end;

procedure TDLTV290EncodingsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Rec: TC4Rec:= FRec;
  Stage('nets', procedure begin RunNets(Rec); end);
  Stage('refactorings', procedure begin RunRefactorings(Rec); end);
  Stage('docs', procedure begin RunDocs(Rec); end);
  Stage('columns', procedure begin RunColumnGuard(Rec); end);
  Stage('golden utf8', procedure begin RunGolden(Rec, stUtf8); end);
  Stage('golden utf8bom', procedure begin RunGolden(Rec, stUtf8Bom); end);
  Stage('golden ansi', procedure begin RunGolden(Rec, stAnsi); end);
  Stage('twins 1', procedure begin RunTwins(Rec, 1); end);
  Stage('twins 2', procedure begin RunTwins(Rec, 2); end);
end;

procedure TDLTV290EncodingsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV290EncodingsTest.EncodingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure RegisterIds;
begin
  var All: TArray<string>:= [];
  for var Name: string in NETS do All:= All + [Name];
  for var Mode: string in TArray<string>.Create('1', '2') do All:= All + ['Twin_' + Mode + '_control'];
  for var Stored: TStored:= Low(TStored) to High(TStored) do
  begin
    for var Rule: string in GOLDEN_RULES do All:= All + ['Golden_' + STORED_NAMES[Stored] + '_' + Rule];
    if Stored <> stUtf8Bom then
      for var Mode: string in TArray<string>.Create('1', '2') do All:= All + ['Twin_' + Mode + '_' + STORED_NAMES[Stored]];
  end;
  TC4Registry.Add('EncodingCheck', All);
end;

initialization
  RegisterIds;
  TDUnitX.RegisterTestFixture(TDLTV290EncodingsTest);

end.
