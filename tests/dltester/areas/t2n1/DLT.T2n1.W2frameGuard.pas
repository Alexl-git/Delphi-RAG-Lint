unit DLT.T2n1.W2frameGuard;

/// <summary>Twin of run_v156_w2frame_guard.ps1: the 1.56 tranche-2 scaffold (stub units in drag-lint.dpr and drag-lint.dproj, one dispatch line and one self-parsing entry per verb, the --changed-since and --place flag arms, the two lint-all calls, the chart question rows) holds in the SOURCE, and the same checks run on deliberately broken in-memory copies report every break (positive control).</summary>
/// <remarks>Same checks and expectations as the runner: the real tree, the unbroken copy and the 15 breaks. The runner copies files to a temp folder and edits them there; the twin keeps the texts in a dictionary and edits those (no files written). It reads SOURCE only. Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_w2frame_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1W2frameGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure O2W2frameCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths;

type
  /// <summary>The scaffold texts: repo-relative path (lower case) to file text.</summary>
  TW2Files = TDictionary<string, string>;

const
  CliRel = 'src\cli\DRagLint.CLI.pas';
  LintRunRel = 'src\cli\DRagLint.CLI.LintRun.pas'; // DoLintAll, since the 2.7 split of DRagLint.CLI
  CommonRel = 'src\cli\DRagLint.CLI.Common.pas';
  QuestionRel = 'src\charts\DRagLint.Charts.Question.pas';
  DprRel = 'src\cli\drag-lint.dpr';
  DprojRel = 'src\cli\drag-lint.dproj';
  CliNames: array[0..3] of string = ('Metrics', 'Sbom', 'HappensBefore', 'ChangedSince');
  VerbIds: array[0..2] of string = ('metrics', 'sbom', 'happens-before');
  VerbUnits: array[0..2] of string = ('Metrics', 'Sbom', 'HappensBefore');
  FlagIds: array[0..1] of string = ('--changed-since', '--place');
  FlagFields: array[0..1] of string = ('ChangedSince', 'Place');
  QuestionIds: array[0..11] of string = ('class-diagram', 'sequence', 'control-flow', 'sent-not-handled', 'dependency-matrix', 'main-sequence',
    'architecture-delta', 'risk', 'hotspots', 'change-coupling', 'container-map', 'field-journey');
  QuestionUnits: array[0..11] of string = ('ClassDiagram', 'Sequence', 'ControlFlow', 'SentNotHandled', 'DepMatrix', 'MainSequence',
    'ArchDelta', 'Risk', 'Hotspots', 'ChangeCoupling', 'ContainerMap', 'FieldJourney');

/// <summary>The unit files of the scaffold relative to src\ (as in the runner's $srcUnits).</summary>
function SrcUnits: TArray<string>;
begin
  Result:= nil;
  for var N: string in ['PlaceRows', 'Regions', 'Metrics', 'Vcs', 'HappensBefore.Verb'] do
    Result:= Result + ['query\DRagLint.Query.' + N + '.pas'];
  for var N: string in ['CycloneDx', 'MapFile'] do
    Result:= Result + ['report\DRagLint.Report.' + N + '.pas'];
  for var N: string in ['Lineage', 'DfmReadDerived'] do
    Result:= Result + ['sql\DRagLint.FieldRepo.' + N + '.pas'];
  Result:= Result + ['charts\DRagLint.Charts.Adapter.Grid.pas'];
  for var Q: string in QuestionUnits do
    Result:= Result + ['charts\DRagLint.Charts.Q.' + Q + '.pas'];
end;

/// <summary>Every repo-relative path the checks read.</summary>
function AllRels: TArray<string>;
begin
  Result:= [DprRel, DprojRel, CliRel, LintRunRel, CommonRel, QuestionRel];
  for var N: string in CliNames do
    Result:= Result + ['src\cli\DRagLint.CLI.' + N + '.pas'];
  for var U: string in SrcUnits do
    Result:= Result + ['src\' + U];
end;

/// <summary>Loads the scaffold files that exist under the repository.</summary>
function LoadFiles: TW2Files;
begin
  Result:= TW2Files.Create;
  for var R: string in AllRels do
    if TFile.Exists(TDLPaths.Repo(R)) then
      Result.AddOrSetValue(R.ToLower, TFile.ReadAllText(TDLPaths.Repo(R)));
end;

/// <summary>Copy of a file set.</summary>
function CopyOf(pSrc: TW2Files): TW2Files;
begin
  Result:= TW2Files.Create(pSrc);
end;

/// <summary>Text of a file; '' when it is not in the set.</summary>
function Src(pFiles: TW2Files; const pRel: string): string;
begin
  if not pFiles.TryGetValue(pRel.ToLower, Result) then
    Result:= '';
end;

/// <summary>The runner's Get-W2FrameProblems over a file set.</summary>
function Problems(pFiles: TW2Files): TArray<string>;  // dl:ok cyclomatic-complexity@999f -- REVIEWED 2026-12-04 DTEST2n: one-script twin: straight-line list of the runner checks
begin
  Result:= nil;
  var Dpr: string:= Src(pFiles, DprRel);
  var Dproj: string:= Src(pFiles, DprojRel);
  // 1. units
  var Units: TArray<TPair<string, string>>:= nil;
  for var U: string in SrcUnits do
    Units:= Units + [TPair<string, string>.Create('src\' + U, '..\' + U)];
  for var N: string in CliNames do
    Units:= Units + [TPair<string, string>.Create('src\cli\DRagLint.CLI.' + N + '.pas', 'DRagLint.CLI.' + N + '.pas')];
  for var U: TPair<string, string> in Units do
  begin
    var Name: string:= TPath.GetFileNameWithoutExtension(U.Key);
    if not pFiles.ContainsKey(U.Key.ToLower) then
      Result:= Result + ['file:' + Name]
    else if not TRegEx.IsMatch(Src(pFiles, U.Key), '^unit\s+' + TRegEx.Escape(Name) + '\s*;', [roMultiLine, roIgnoreCase]) then
      Result:= Result + ['unit-name:' + Name];
    if not Dpr.Contains(Name + ' in ''' + U.Value + '''') then
      Result:= Result + ['dpr:' + Name];
    if not Dproj.Contains('Include="' + U.Value + '"') then
      Result:= Result + ['dproj:' + Name];
  end;
  // 2. verbs
  var Cli: string:= Src(pFiles, CliRel);
  var SelfParsing: TMatch:= TRegEx.Match(Cli, 'var SelfParsing:= MatchStr\(Result\.Command, \[(.*?)\]\);', [roSingleLine]);
  if not SelfParsing.Success then
    Result:= Result + ['cli-selfparsing-list'];
  for var I: Integer:= 0 to High(VerbIds) do
  begin
    var Fn: string:= 'Run' + VerbUnits[I] + 'Verb';
    var Hits: Integer:= TRegEx.Matches(Cli, '^[^\r\n]*Args\.Command = ''' + TRegEx.Escape(VerbIds[I]) + '''[^\r\n]*Result:= ' + Fn + '\b', [roMultiLine]).Count;
    if Hits <> 1 then
      Result:= Result + ['cli-dispatch:' + VerbIds[I] + ' x' + IntToStr(Hits)];
    if SelfParsing.Success and not SelfParsing.Groups[1].Value.Contains('''' + VerbIds[I] + '''') then
      Result:= Result + ['cli-selfparsing:' + VerbIds[I]];
    if not TRegEx.IsMatch(Cli, '^\s*,\s*DRagLint\.CLI\.' + VerbUnits[I] + '\b', [roMultiLine, roIgnoreCase]) then
      Result:= Result + ['cli-uses:' + VerbUnits[I]];
    var UnitRel: string:= 'src\cli\DRagLint.CLI.' + VerbUnits[I] + '.pas';
    if pFiles.ContainsKey(UnitRel.ToLower) and not TRegEx.IsMatch(Src(pFiles, UnitRel), '^function\s+' + Fn + '\s*:\s*Integer\s*;', [roMultiLine, roIgnoreCase]) then
      Result:= Result + ['verb-function:' + Fn];
  end;
  // 3. flags
  var Common: string:= Src(pFiles, CommonRel);
  for var I: Integer:= 0 to High(FlagIds) do
  begin
    if not TRegEx.IsMatch(Cli, '\(A = ''' + TRegEx.Escape(FlagIds[I]) + '''\) and \(i < ParamCount\) then\s+begin\s+Inc\(i\);\s+Result\.' + FlagFields[I] + '\s*:=\s*ParamStr\(i\);', [roIgnoreCase]) then
      Result:= Result + ['cli-flag-arm:' + FlagIds[I]];
    if not TRegEx.IsMatch(Common, '^\s+' + FlagFields[I] + '\s*:\s*string\s*;', [roMultiLine, roIgnoreCase]) then
      Result:= Result + ['targs-field:' + FlagFields[I]];
  end;
  // 4. lint-all --changed-since
  if not TRegEx.IsMatch(Src(pFiles, LintRunRel), '^\s*,\s*DRagLint\.CLI\.ChangedSince\b', [roMultiLine, roIgnoreCase]) then
    Result:= Result + ['cli-uses:ChangedSince'];
  var LintAll: TMatch:= TRegEx.Match(Src(pFiles, LintRunRel), '^function DoLintAll\(const AArgs: TArgs\): Integer;\s+(?:var|const|type|begin)\b.*?^end; // function', [roMultiLine, roSingleLine]);
  if not LintAll.Success then
    Result:= Result + ['cli-dolintall-span']
  else
  begin
    if not LintAll.Value.Contains('if not CheckChangedSince(SinceRequest, SinceRefusal) then') then
      Result:= Result + ['lintall-call:CheckChangedSince'];
    if not LintAll.Value.Contains('if not KeepFindingsChangedSince(SinceRequest, Findings, SinceMessage) then') then
      Result:= Result + ['lintall-call:KeepFindingsChangedSince'];
  end;
  var SinceRel: string:= 'src\cli\DRagLint.CLI.ChangedSince.pas';
  if pFiles.ContainsKey(SinceRel.ToLower) then
  begin
    var St: string:= Src(pFiles, SinceRel);
    if not TRegEx.IsMatch(St, '^function CheckChangedSince\(const pRequest: TChangedSinceRequest; out pRefusal: string\): Boolean;', [roMultiLine, roIgnoreCase]) then
      Result:= Result + ['since-function:CheckChangedSince'];
    if not TRegEx.IsMatch(St, '^function KeepFindingsChangedSince\(const pRequest: TChangedSinceRequest; var pFindings: TArray<TLintFinding>;\s+out pMessage: string\): Boolean;', [roMultiLine, roSingleLine, roIgnoreCase]) then
      Result:= Result + ['since-function:KeepFindingsChangedSince'];
  end;
  // 5. chart questions
  var Question: string:= Src(pFiles, QuestionRel);
  var Table: TMatch:= TRegEx.Match(Question, 'V156_QUESTIONS: array\[0\.\.(\d+)\] of array\[V156_ID\.\.V156_RIGHT\] of string = \((.*?)\)\);', [roSingleLine]);
  if not Table.Success then
    Result:= Result + ['question-table'];
  for var I: Integer:= 0 to High(QuestionIds) do
  begin
    if Table.Success and not TRegEx.IsMatch(Table.Groups[2].Value, '\(''' + TRegEx.Escape(QuestionIds[I]) + ''', ''[^'']+\.\.\.'', ''[^'']+'', ''[^'']+''', [roIgnoreCase]) then
      Result:= Result + ['question-row:' + QuestionIds[I]];
    var QRel: string:= 'src\charts\DRagLint.Charts.Q.' + QuestionUnits[I] + '.pas';
    if pFiles.ContainsKey(QRel.ToLower) and not Src(pFiles, QRel).Contains('''' + QuestionIds[I] + '''') then
      Result:= Result + ['question-unit-id:' + QuestionIds[I]];
  end;
  for var Fn: string in ['QuestionPhrase', 'QuestionIds', 'QuestionVocab'] do
  begin
    var Body: TMatch:= TRegEx.Match(Question, '^function ' + Fn + '\b[^\r\n]*\r?\nbegin.*?^end;', [roMultiLine, roSingleLine, roIgnoreCase]);
    if not (Body.Success and Body.Value.Contains('LiveV156Row(')) then
      Result:= Result + ['question-reader:' + Fn];
  end;
end;

/// <summary>True when a list holds a text exactly (PowerShell -contains is case-insensitive).</summary>
function HasProblem(const pList: TArray<string>; const pText: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pText) then
      Exit(True);
end;

/// <summary>Drops the lines of a file text that match a pattern (case-insensitive); lines are rejoined with CRLF.</summary>
function DropLines(const pText, pPattern: string): string;
begin
  var Kept: TStringList:= TStringList.Create;
  try
    for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
      if not TRegEx.IsMatch(L, pPattern, [roIgnoreCase]) then
        Kept.Add(L);
    Kept.LineBreak:= #13#10;
    Result:= Kept.Text.TrimRight([#13, #10]);
  finally
    Kept.Free;
  end;
end;

/// <summary>One break: a name, the edit applied to a copy and the problem it must produce.</summary>
type
  TBreak = record
    Name, Rel, Kind, A, B, Expect: string;
  end;

/// <summary>Records one break: copy, edit (text replace, line drop, rename or delete), problems, expected one present.</summary>
procedure RunBreak(pRec: TC4Rec; pReal: TW2Files; const pBreak: TBreak);
begin
  var Copy: TW2Files:= CopyOf(pReal);
  try
    var Id: string:= 'control: ''' + pBreak.Name + ''' makes the guard FAIL with ' + pBreak.Expect;
    if pBreak.Kind = 'delete' then
      Copy.Remove(pBreak.Rel.ToLower)
    else
    begin
      var Old: string:= Src(Copy, pBreak.Rel);
      var Edited: string;
      if pBreak.Kind = 'drop' then
        Edited:= DropLines(Old, pBreak.A)
      else if pBreak.Kind = 'regex' then
        Edited:= TRegEx.Replace(Old, pBreak.A, pBreak.B, [roMultiLine, roIgnoreCase])
      else
        Edited:= Old.Replace(pBreak.A, pBreak.B);
      if Edited = Old then
      begin
        pRec.Add(Id, False, 'positive control: the edit of ' + pBreak.Rel + ' changed nothing');
        Exit;
      end;
      Copy.AddOrSetValue(pBreak.Rel.ToLower, Edited);
    end;
    var Pr: TArray<string>:= Problems(Copy);
    pRec.Add(Id, HasProblem(Pr, pBreak.Expect), string.Join(', ', Pr));
  finally
    Copy.Free;
  end;
end;

/// <summary>Builds a break record.</summary>
function Brk(const pName, pRel, pKind, pA, pB, pExpect: string): TBreak;
begin
  Result.Name:= pName;
  Result.Rel:= pRel;
  Result.Kind:= pKind;
  Result.A:= pA;
  Result.B:= pB;
  Result.Expect:= pExpect;
end;

/// <summary>The 15 breaks of the runner, in its order.</summary>
function Breaks: TArray<TBreak>;
begin
  Result:= [
    Brk('one dproj entry removed', DprojRel, 'drop', 'DRagLint\.Query\.Vcs\.pas', '', 'dproj:DRagLint.Query.Vcs'),
    Brk('one dpr entry removed', DprRel, 'drop', 'DRagLint\.CLI\.Sbom\b', '', 'dpr:DRagLint.CLI.Sbom'),
    Brk('one stub file deleted', 'src\sql\DRagLint.FieldRepo.Lineage.pas', 'delete', '', '', 'file:DRagLint.FieldRepo.Lineage'),
    Brk('one stub renamed inside', 'src\charts\DRagLint.Charts.Q.Sequence.pas', 'regex', '^unit\s+DRagLint\.Charts\.Q\.Sequence', 'unit DRagLint.Charts.Q.SequenceX', 'unit-name:DRagLint.Charts.Q.Sequence'),
    Brk('one verb dispatch line removed', CliRel, 'drop', 'Args\.Command = ''metrics''', '', 'cli-dispatch:metrics x0'),
    Brk('one verb out of the self-parsing list', CliRel, 'text', '''metrics'', ''sbom'', ''map-report''', '''metrics'', ''map-report''', 'cli-selfparsing:sbom'),
    Brk('one verb unit out of the uses clause', CliRel, 'drop', '^\s*,\s*DRagLint\.CLI\.HappensBefore\b', '', 'cli-uses:HappensBefore'),
    Brk('one verb function renamed', 'src\cli\DRagLint.CLI.Metrics.pas', 'text', 'function RunMetricsVerb: Integer;', 'function RunMetricsVerbX: Integer;', 'verb-function:RunMetricsVerb'),
    Brk('the --changed-since arm removed', CliRel, 'text', '(A = ''--changed-since'')', '(A = ''--changed-sinceX'')', 'cli-flag-arm:--changed-since'),
    Brk('the --place arm fills nothing', CliRel, 'text', 'Result.Place:= ParamStr(i);', '', 'cli-flag-arm:--place'),
    Brk('one TArgs field removed', CommonRel, 'drop', '^\s+ChangedSince\s*:\s*string', '', 'targs-field:ChangedSince'),
    Brk('the lint-all pre-check call removed', LintRunRel, 'text', 'if not CheckChangedSince(SinceRequest, SinceRefusal) then', 'if False then', 'lintall-call:CheckChangedSince'),
    Brk('the lint-all filter call removed', LintRunRel, 'text', 'if not KeepFindingsChangedSince(SinceRequest, Findings, SinceMessage) then', 'if False then', 'lintall-call:KeepFindingsChangedSince'),
    Brk('one chart question row removed', QuestionRel, 'drop', '^\s+\(''control-flow'',', '', 'question-row:control-flow'),
    Brk('QuestionIds no longer reads the rows', QuestionRel, 'text', 'if LiveV156Row(V156_QUESTIONS[K, V156_ID]) <> NO_ROW then', 'if False then', 'question-reader:QuestionIds')];
end;

procedure TDLT2n1W2frameGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Real: TW2Files:= LoadFiles;
  try
    var Pr: TArray<string>:= Problems(Real);
    FRec.Add('the tranche-2 scaffold holds', Length(Pr) = 0, string.Join(', ', Pr));
    var Copy: TW2Files:= CopyOf(Real);
    try
      var Pc: TArray<string>:= Problems(Copy);
      FRec.Add('control: the unbroken copy passes', Length(Pc) = 0, string.Join(', ', Pc));
    finally
      Copy.Free;
    end;
    for var B: TBreak in Breaks do
      RunBreak(FRec, Real, B);
  finally
    Real.Free;
  end;
end;

procedure TDLT2n1W2frameGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1W2frameGuardTest.O2W2frameCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids in runner order.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['the tranche-2 scaffold holds', 'control: the unbroken copy passes'];
  for var B: TBreak in Breaks do
    Result:= Result + ['control: ''' + B.Name + ''' makes the guard FAIL with ' + B.Expect];
end;

initialization
  TC4Registry.Add('O2W2frameCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT2n1W2frameGuardTest);

end.
