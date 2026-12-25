unit DLT.V260regexgrp26.Groups;

/// <summary>REGEXGRP26: Delphi's TMatch.Groups holds only the groups up to the last one that took part, so
/// Groups[n] of a group that may not take part (an optional group, or the last branch of an alternation) raises
/// ERegularExpressionError on some inputs. FIXREGEX25 / 25B fixed the sites found by chance; this fixture is the
/// audit as a guard: a scanner reads every `Var.Groups[n]` whose pattern is a literal in the statement that
/// assigned Var, and reports a read of such a group with no `Groups.Count` test and no Success / Length test of
/// another group within the 8 lines above. The planted fixtures prove it finds the shape (positive control) and
/// stays quiet on the guarded and mandatory shapes (negative control); the tree test then holds src and tests
/// at zero.</summary>
/// <remarks>Known limit: a pattern held in a constant or built by a call is not read (the audit table in
/// GROUPS-AUDIT.tsv covers those by hand). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The scanner's two positive controls, its three quiet shapes, and the tree guard.</summary>
  [TestFixture]
  [Category('v260regexgrp26')]
  TDLRegexGrp26Test = class
  public
    /// <summary>A group made optional by `(...)?` and read with no guard is reported (positive control).</summary>
    [Test]
    procedure PlantedOptionalGroupIsFound;
    /// <summary>A group in the last branch of an alternation, read with no guard, is reported (positive control).</summary>
    [Test]
    procedure PlantedLastBranchGroupIsFound;
    /// <summary>Count-guarded, other-group-Success-guarded, mandatory and first-branch reads are not reported (negative control).</summary>
    [Test]
    procedure GuardedAndMandatoryReadsAreQuiet;
    /// <summary>No source or test unit of the repository reads an unguarded may-not-participate group.</summary>
    [Test]
    procedure SourceTreeHasNoUnguardedRead;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  DLT.Paths;

type
  /// <summary>What the scanner knows about one capturing group of a pattern.</summary>
  TGrp = record
    /// <summary>Optional through a quantifier on the group or one of its parents.</summary>
    OptQ: Boolean;
    /// <summary>Optional through a quantifier or an alternation.</summary>
    OptAny: Boolean;
    /// <summary>Sits in the last branch of an alternation.</summary>
    AltLast: Boolean;
    /// <summary>Number of the last group inside that alternation.</summary>
    AltEnd: Integer;
  end;

  /// <summary>One open parenthesis while the pattern is walked.</summary>
  TFrame = record
    Cap: Boolean;
    Mark: Integer;
    LastBar: Integer;
    HasAlt: Boolean;
  end;

const
  GUARD_WINDOW = 8;
  LOOKBACK = 40;
  STMT_LINES = 6;
  CRLF = #13#10;

/// <summary>Capturing groups of a regex pattern, in order, with their optionality.</summary>
function ParseGroups(const pPat: string): TArray<TGrp>;
var
  Frames: TArray<TFrame>;
  Depth: Integer;
  N: Integer;
  I: Integer;
  InClass: Boolean;
  Rest: string;

  procedure Open(pCap: Boolean);  // dl:ok boolean-flag-parameter@ebc4 -- REVIEWED 2026-12-24 SELFLZ26: a fact of the one caller (kill instead of close, group captures, group is quantified), not a mode of the code
  begin
    Inc(Depth);
    Frames[Depth].Cap:= pCap;
    Frames[Depth].Mark:= N;
    Frames[Depth].LastBar:= N;
    Frames[Depth].HasAlt:= False;
    if pCap then
    begin
      Inc(N);
      Result[N - 1]:= Default(TGrp);
    end;
  end;

  procedure Close(pQuant: Boolean);  // dl:ok boolean-flag-parameter@cd6d -- REVIEWED 2026-12-24 SELFLZ26: a fact of the one caller (kill instead of close, group captures, group is quantified), not a mode of the code
  begin
    var Fr: TFrame:= Frames[Depth];
    Dec(Depth);
    for var J: Integer:= Fr.Mark + 1 to N do
    begin
      if Fr.HasAlt and (J > Fr.Mark + Ord(Fr.Cap)) then
      begin
        Result[J - 1].OptAny:= True;
        if J > Fr.LastBar then
        begin
          Result[J - 1].AltLast:= True;
          Result[J - 1].AltEnd:= N;
        end;
      end;
      if pQuant then
      begin
        Result[J - 1].OptQ:= True;
        Result[J - 1].OptAny:= True;
      end;
    end;
  end;

begin
  SetLength(Result, Length(pPat) + 1);
  SetLength(Frames, Length(pPat) + 2);
  Depth:= -1;
  N:= 0;
  InClass:= False;
  Open(False);
  var NamedGroup: TRegEx:= TRegEx.Create('^\(\?(P?<[A-Za-z_]|'')');
  I:= 1;
  while I <= Length(pPat) do
  begin
    var C: Char:= pPat[I];
    if C = '\' then
      Inc(I)
    else if InClass then
      InClass:= C <> ']'
    else if C = '[' then
      InClass:= True
    else if C = '|' then
    begin
      Frames[Depth].HasAlt:= True;
      Frames[Depth].LastBar:= N;
    end
    else if C = '(' then
    begin
      Rest:= Copy(pPat, I, 4);
      if not Rest.StartsWith('(?') then
        Open(True)
      else if NamedGroup.IsMatch(Rest) then
        Open(True)
      else
        Open(False);
    end
    else if (C = ')') and (Depth > 0) then
    begin
      var Q: Char:= if I < Length(pPat) then pPat[I + 1] else #0;
      Close((Q = '?') or (Q = '*') or ((Q = '{') and (Copy(pPat, I + 1, 2) = '{0')));
    end;
    Inc(I);
  end;
  Close(False);
  SetLength(Result, N);
end;

/// <summary>True when Groups[pK] can be missing from a successful match's collection.</summary>
function MayNotParticipate(const pGs: TArray<TGrp>; pK: Integer): Boolean;
begin
  Result:= False;
  if (pK < 1) or (pK > Length(pGs)) then Exit;
  var G: TGrp:= pGs[pK - 1];
  var After: Integer:= 0;
  if G.OptQ then After:= pK
  else if G.AltLast then After:= G.AltEnd
  else Exit;
  for var J: Integer:= After + 1 to Length(pGs) do
    if not pGs[J - 1].OptAny then Exit;
  Result:= True;
end;

/// <summary>The string literals of the second argument of the Match / Matches call in pStmt, joined; '' when there is none.</summary>
function PatternArg(const pStmt: string): string;
begin
  Result:= '';
  var Call: TMatch:= TRegEx.Match(pStmt, 'Match(es)?\s*\(');
  if not Call.Success then Exit;
  var Arg: TStringBuilder:= TStringBuilder.Create;
  var Depth: Integer:= 1;
  var ArgNo: Integer:= 0;
  var InStr: Boolean:= False;
  var I: Integer:= Call.Index - 1 + Call.Length;
  while I < Length(pStmt) do
  begin
    var C: Char:= pStmt[I + 1];
    if InStr then
      InStr:= C <> ''''
    else if C = '''' then
      InStr:= True
    else if (C = '(') or (C = '[') then
      Inc(Depth)
    else if (C = ')') or (C = ']') then
    begin
      Dec(Depth);
      if Depth = 0 then Break;
    end
    else if (C = ',') and (Depth = 1) then
      Inc(ArgNo);
    if ArgNo = 1 then Arg.Append(C);
    Inc(I);
  end;
  var Lits: TStringBuilder:= TStringBuilder.Create;
  try
    for var Lit: TMatch in TRegEx.Matches(Arg.ToString, '''((?:[^'']|'''')*)''') do
      Lits.Append(Lit.Groups[1].Value.Replace('''''', ''''));
    Result:= Lits.ToString;
  finally
    Lits.Free;
    Arg.Free;
  end;
  if not Result.Contains('(') then Result:= '';
end;

/// <summary>The regex literal of the statement that assigned pVar (looked up to 40 lines above pAt), or ''.</summary>
function PatternFor(const pLines: TArray<string>; pAt: Integer; const pVar: string): string;
begin
  Result:= '';
  var Head: TRegEx:= TRegEx.Create('(^|[\s(])(var\s+)?' + TRegEx.Escape(pVar) + '\s*(:\s*TMatch\s*)?(:=|\s+in\s)');
  for var K: Integer:= pAt downto Max(0, pAt - LOOKBACK) do
    if Head.IsMatch(pLines[K]) then Exit(PatternArg(string.Join(' ', Copy(pLines, K, STMT_LINES))));
end;

/// <summary>True when the lines just above pAt (and pAt itself) test Groups.Count, or the Success / Length / Value of a group other than pK, or the read line is the fallback if V = '' then V:= Groups[n].Value.</summary>
function IsGuarded(const pLines: TArray<string>; pAt, pK: Integer): Boolean;
begin
  var From: Integer:= Max(0, pAt - GUARD_WINDOW);
  var Win: string:= string.Join(' ', Copy(pLines, From, pAt - From + 1));
  Result:= Win.Contains('.Groups.Count') or TRegEx.IsMatch(pLines[pAt], '\bif\s+\w+\s*=\s*''''\s*then\b');  { the fallback idiom: V:= Groups[1].Value; if V = '' then V:= Groups[2].Value }  // dl:ok index-possibly-out-of-range@6427 -- REVIEWED 2026-12-24 SELFLZ26: pAt is the number of the line the caller is reading
  if not Result then
    for var G: TMatch in TRegEx.Matches(Win, 'Groups\[(\d+)\]\.(Success|Length|Value\s*(=|<>))') do
      if StrToInt(G.Groups[1].Value) <> pK then Exit(True);
end;

/// <summary>Reads of a may-not-participate group with no guard in one source text.</summary>
/// <param name="pText">Source text, any line ending.</param>
/// <returns>One "line N: Var.Groups[k]" entry per finding.</returns>
function FindUnguarded(const pText: string): TArray<string>;
begin
  var Found: TList<string>:= TList<string>.Create;
  try
  var Lines: TArray<string>:= pText.Replace(#13, '').Split([#10]);
  var Read: TRegEx:= TRegEx.Create('([A-Za-z_]\w*)\.Groups\[(\d+)\]');
  for var I: Integer:= 0 to High(Lines) do
  begin
    var T: string:= Trim(Lines[I]);
    if T.StartsWith('//') or T.StartsWith('{') or T.StartsWith('(*') then Continue;
    for var R: TMatch in Read.Matches(T) do
    begin
      var K: Integer:= StrToInt(R.Groups[2].Value);
      var Pat: string:= PatternFor(Lines, I, R.Groups[1].Value);
      if (Pat <> '') and MayNotParticipate(ParseGroups(Pat), K) and not IsGuarded(Lines, I, K) then
        Found.Add(Format('line %d: %s.Groups[%d]', [I + 1, R.Groups[1].Value, K]));
    end;
  end;
  Result:= Found.ToArray;
  finally
    Found.Free;
  end;
end;

function FixtureText(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\regexgrp26\' + pName), TEncoding.ASCII);
end;

procedure TDLRegexGrp26Test.PlantedOptionalGroupIsFound;
begin
  var F: TArray<string>:= FindUnguarded(FixtureText('planted.txt'));
  Assert.IsTrue(MatchText('line 5: M.Groups[3]', F), 'the (=(\d+))? group read unguarded is reported: ' + string.Join('; ', F));
end;

procedure TDLRegexGrp26Test.PlantedLastBranchGroupIsFound;
begin
  var F: TArray<string>:= FindUnguarded(FixtureText('planted.txt'));
  Assert.IsTrue(MatchText('line 11: M.Groups[2]', F), 'the last-branch group read unguarded is reported: ' + string.Join('; ', F));
  Assert.IsTrue(Length(F) = 2, 'exactly the two planted reads: ' + string.Join('; ', F));
end;

procedure TDLRegexGrp26Test.GuardedAndMandatoryReadsAreQuiet;
begin
  var F: TArray<string>:= FindUnguarded(FixtureText('safe.txt'));
  Assert.IsTrue(Length(F) = 0, 'guarded and mandatory shapes stay quiet: ' + string.Join('; ', F));
end;

procedure TDLRegexGrp26Test.SourceTreeHasNoUnguardedRead;
begin
  var Bad: TList<string>:= TList<string>.Create;
  try
  for var Root: string in ['src', 'tests'] do
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo(Root), '*.pas', TSearchOption.soAllDirectories) do
    begin
      if F.Contains('\fixtures\') then Continue;
      for var Hit: string in FindUnguarded(TFile.ReadAllText(F, TEncoding.ANSI)) do
        Bad.Add(F.Substring(Length(TDLPaths.RepoRoot) + 1) + ' ' + Hit);
    end;
  Assert.IsTrue(Bad.Count = 0, 'unguarded may-not-participate group reads: ' + CRLF + string.Join(CRLF, Copy(Bad.ToArray, 0, 20)));
  finally
    Bad.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLRegexGrp26Test);

end.
