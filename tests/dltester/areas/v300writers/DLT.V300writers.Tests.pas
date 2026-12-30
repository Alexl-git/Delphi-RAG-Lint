unit DLT.V300writers.Tests;

/// <summary>2.10 R5: every command, fix and refactoring that writes source text has a proof, and the proofs hold.</summary>
/// <remarks>Category v300writers. The list of writers comes from the program: a new one without a row in
/// tests\dltester\parity\writer-proofs.tsv makes EveryWriterHasARow red. DLTESTER_WRITERS_FROM and DLTESTER_WRITERS_COUNT make a long
/// random run: that many units from that number on, compiled before and after.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The catalogue, the named cases and the random runs.</summary>
  [TestFixture]
  [Category('v300writers')]
  TDLV300WritersTest = class
  public
    /// <summary>Lets the rename engine write without a compile gate, as the other rename tests do.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Takes the switch back.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every writer the program names has a row.</summary>
    [Test] procedure EveryWriterHasARow;
    /// <summary>Every row names a writer the program still has, and every case a row names exists.</summary>
    [Test] procedure EveryRowIsTrue;
    /// <summary>Control: a new verb, a new form of a repo command and a new fix are seen.</summary>
    [Test] procedure Control_NewWriterIsSeen;
    /// <summary>Control: the comparison with the reported edits sees a changed line outside them, a lost line end and a missing edit.</summary>
    [Test] procedure Control_OutsideOfEditsIsSeen;
    /// <summary>The writers of the field repository. A case stays whole: it has to write in one of its forms.</summary>
    /// <param name="pPart">Number of the part, so that the battery can deal them.</param>
    [Test]
    [TestCase('1', '1')]
    [TestCase('2', '2')]
    [TestCase('3', '3')]
    [TestCase('4', '4')]
    procedure RepositoryWritersKeepTheText(pPart: Integer);
    /// <summary>The fixes DLT.V290encproof has no fixture for, in one form each.</summary>
    /// <param name="pPart">Number of the part.</param>
    [Test]
    [TestCase('1', '1')]
    [TestCase('2', '2')]
    [TestCase('3', '3')]
    [TestCase('4', '4')]
    procedure MoreFixesKeepTheText(pPart: Integer);
    /// <summary>Control: the parts together are the whole list, no job is in two of them, and a case stays whole.</summary>
    [Test] procedure Control_PartsAreTheWhole;
    /// <summary>The refactorings: only the reported edits, still compiles, a second run changes nothing.</summary>
    /// <param name="pPart">Number of the part.</param>
    [Test]
    [TestCase('1', '1')]
    [TestCase('2', '2')]
    [TestCase('3', '3')]
    [TestCase('4', '4')]
    procedure RefactoringsKeepTheRest(pPart: Integer);
    /// <summary>Random units, words, encodings, line ends and commands.</summary>
    /// <param name="pShard">Number of the shard.</param>
    [Test]
    [TestCase('1', '1')]
    [TestCase('2', '2')]
    [TestCase('3', '3')]
    procedure RandomUnits(pShard: Integer);
    /// <summary>Random forms: controls with texts of every kind around the ones a command changes.</summary>
    [Test] procedure RandomForms;
    /// <summary>The AI lines of a described chart, written into a comment block.</summary>
    [Test] procedure RemarksKeepTheText;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Math,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.V290encproof.Core,
  DLT.V290encproof.Cases,
  DLT.V300writers.Watch,
  DLT.V300writers.Cases,
  DLT.V300writers.Catalog,
  DLT.V300writers.Judge,
  DLT.V300writers.Random;

const
  UNGATED = 'DRAGLINT_RENAME_TEST_UNGATED';
  PROOFS = 'tests\dltester\parity\writer-proofs.tsv';
  RANDOM_FROM = 'DLTESTER_WRITERS_FROM';
  RANDOM_COUNT = 'DLTESTER_WRITERS_COUNT';
  SHARDS = 3;
  PARTS = 4;
  SHARD_SIZE = 24;
  { a second run writes again, by design; the reason stands beside each }
  AGAIN_BY_DESIGN: array[0..2] of string = (
    { it puts its block before the final end. each time, as the tool it was ported from; nobody has decided otherwise }
    'repo gen-param-array',
    { it takes lines by number: a second run takes other lines }
    'extract-method',
    { one stage a run: first the uses clause of the interface, then the implementation cycle that is left }
    'cycles --fix');

procedure TDLV300WritersTest.SetupFixture;
begin
  Winapi.Windows.SetEnvironmentVariable(UNGATED, '1');
end;

procedure TDLV300WritersTest.TearDownFixture;
begin
  Winapi.Windows.SetEnvironmentVariable(UNGATED, nil);
end;

function Ask(const pArgs: array of string): string;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, TDLPaths.RepoRoot).StdOut;
end;

{ the answer to tools/list; the server needs an index, an empty one will do }
function McpTools: string;
begin
  var Work: string:= TDLWorkDir.New('writers-mcp');
  try
    var Asked: string:= TPath.Combine(Work, 'ask.jsonl');
    TFile.WriteAllText(Asked, '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'#13#10, TEncoding.ASCII);
    var Db: string:= TPath.Combine(Work, 'p.sqlite');
    TFile.WriteAllText(TPath.Combine(Work, 'E.pas'), 'unit E;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
    TDLProcess.Run(TDLPaths.EngineExe, ['index', Work, '--db', Db, '--library-db', 'none'], Work);
    Result:= TDLProcess.RunStdIn(TDLPaths.EngineExe, ['serve', '--db', Db], Asked, Work).StdOut;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

function WritersOfProgram: TArray<string>;
begin
  var Mcp: TArray<string>:= WritersOfMcp(McpTools);
  Assert.IsTrue(Length(Mcp) > 0, 'control: the MCP server names its writing tools');
  Result:= WritersOfHelp(Ask(['--help'])) + WritersOfRules(Ask(['rules', '--json'])) + Mcp;
end;

{ writers without a row, one a line }
function WithoutRow(const pWriters: TArray<string>): string;
begin
  Result:= '';
  var Rows: TDictionary<string, TProofRow>:= ReadProofs(TDLPaths.Repo(PROOFS));
  try
    for var W: string in pWriters do
      if not Rows.ContainsKey(W) then Result:= Result + #13#10 + W;
  finally
    Rows.Free;
  end;
end;

procedure TDLV300WritersTest.EveryWriterHasARow;
const
  { fewer means that the help or the rule list was not read, not that writers are gone }
  AT_LEAST = 200;
begin
  var Writers: TArray<string>:= WritersOfProgram;
  Assert.IsTrue(Length(Writers) >= AT_LEAST, 'control: the program names its writers, found ' + IntToStr(Length(Writers)));
  Assert.AreEqual('', WithoutRow(Writers), 'writers without a proof: write a case, then a row in ' + PROOFS);
end;

procedure TDLV300WritersTest.EveryRowIsTrue;
begin
  var Wrong: string:= '';
  var Writers: TArray<string>:= WritersOfProgram;
  var Names: TList<string>:= TList<string>.Create;
  var Rows: TDictionary<string, TProofRow>:= ReadProofs(TDLPaths.Repo(PROOFS));
  try
    for var C: TEncCase in EncVerbCases(TDLPaths.RepoRoot) + EncFixCases(TDLPaths.RepoRoot) + WriterCases(TDLPaths.RepoRoot) + MoreFixCases(TDLPaths.RepoRoot) + [RemarkCase] do Names.Add(C.Name);
    for var R: TProofRow in Rows.Values do
    begin
      if not MatchStr(R.Writer, Writers) then Wrong:= Wrong + #13#10 + R.Writer + ': the program has no such writer';
      if R.State = psCase then
        for var N: string in R.Detail.Split([';']) do
          if not Names.Contains(N.Trim) then Wrong:= Wrong + #13#10 + R.Writer + ': no case ' + N;
    end;
    Assert.AreEqual('', Wrong);
  finally
    Rows.Free;
    Names.Free;
  end;
end;

procedure TDLV300WritersTest.Control_NewWriterIsSeen;
begin
  var Help: string:= '  drag-lint brand-new --in <f.pas> [--apply]'#13#10'  drag-lint repo brand-new'#13#10'       more words: --no-backup'#13#10'  drag-lint reader --db <db>'#13#10;
  Assert.AreEqual(#13#10'verb:brand-new'#13#10'verb:repo brand-new', WithoutRow(WritersOfHelp(Help)), 'verbs');
  Assert.AreEqual(#13#10'fix:brand-new', WithoutRow(WritersOfRules('{"rules":[{"id":"brand-new","fixable":true},{"id":"no-fix","fixable":false}]}')), 'fixes');
  Assert.AreEqual(#13#10'mcp:brand_new', WithoutRow(WritersOfMcp('{"result":{"tools":[{"name":"brand_new","inputSchema":{"properties":{"dry_run":{}}}},{"name":"reader","inputSchema":{"properties":{"db":{}}}}]}}')), 'tools');
end;

procedure TDLV300WritersTest.Control_OutsideOfEditsIsSeen;
const
  OLD = 'a'#13#10'b'#13#10#9'c'#13#10'd'#13#10;

  function Judge(const pNow: string): Boolean;
  begin
    var Hunks: TStringList:= TStringList.Create;
    try
      Hunks.AddStrings(['@@ -1,3 +1,3 @@', ' a', '-b', '+B', ' '#9'c']);
      Result:= OutsideOfEdits(TEncoding.ASCII.GetBytes(OLD), TEncoding.ASCII.GetBytes(pNow), Hunks) = '';
    finally
      Hunks.Free;
    end;
  end;

begin
  Assert.IsTrue(Judge('a'#13#10'B'#13#10#9'c'#13#10'd'#13#10), 'only the reported edit');
  Assert.IsFalse(Judge('a'#13#10'B'#13#10' c'#13#10'd'#13#10), 'a tab became a blank');
  Assert.IsFalse(Judge('a'#13#10'B'#13#10#9'c'#13#10'd'#10), 'a line end outside the hunk');
  Assert.IsFalse(Judge('a'#13#10'B'#10#9'c'#13#10'd'#13#10), 'the line end of the new line');
  Assert.IsFalse(Judge(OLD), 'the edit is missing');
  Assert.IsFalse(Judge('a'#13#10'B'#13#10#9'c'#13#10'd'#13#10'e'), 'more at the end');
end;

function JobOf(const pCase: TEncCase; pKind: TEncKind; pEol: TEncEol; pParts: TWatchParts): TWriterJob;
begin
  Result:= Default(TWriterJob);
  Result.Item := pCase;
  Result.Kind := pKind;
  Result.Place:= epLiteral;
  Result.Eol  := pEol;
  Result.Parts:= pParts;
end;

{ '' or the faults; pProved = jobs that wrote }
function FaultsOf(const pJobs: TArray<TWriterJob>; const pFound: TArray<TWriterFinding>; out pProved: Integer): string;
begin
  Result:= '';
  pProved:= 0;
  for var I: Integer:= 0 to High(pJobs) do
  begin
    var F: TWriterFinding:= pFound[I];
    if F.Verdict in [evSame, evFewer] then Inc(pProved);
    if (F.Fault = '') and F.Repeats and not MatchStr(pJobs[I].Item.Name, AGAIN_BY_DESIGN) then F.Fault:= 'more runs of the same command change the file again: ' + F.Said;
    if F.Fault <> '' then Result:= Result + #13#10 + JobName(pJobs[I]) + ' -- ' + F.Fault;
  end;
end;

{ each case has to write in at least one of its forms }
function NeverWritten(const pJobs: TArray<TWriterJob>; const pFound: TArray<TWriterFinding>): string;
begin
  Result:= '';
  var AboutText: TRegEx:= TRegEx.Create('(?i)7-bit|ascii|encod|utf-?(8|16)|code page|byte');
  var Wrote: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    for var I: Integer:= 0 to High(pJobs) do
      { a refusal counts when it is about the text of the file: any other one would hide a case that does not work }
      if (pFound[I].Verdict in [evSame, evFewer, evWrong]) or ((pFound[I].Verdict = evRefused) and AboutText.IsMatch(pFound[I].Said)) then Wrote.AddOrSetValue(pJobs[I].Item.Name, '')
      else Wrote.TryAdd(pJobs[I].Item.Name, ENC_VERDICT_NAMES[pFound[I].Verdict] + ' ' + pFound[I].Said + pFound[I].Fault);
    for var P: TPair<string, string> in Wrote do
      if P.Value <> '' then Result:= Result + #13#10 + P.Key + ' -- ' + P.Value;
  finally
    Wrote.Free;
  end;
end;

{ The jobs of one part, dealt by the case: neighbours with the same name stay together. }
function PartOf(const pJobs: TArray<TWriterJob>; pPart: Integer): TArray<TWriterJob>;
begin
  Result:= nil;
  var Case_: Integer:= -1;
  for var I: Integer:= 0 to High(pJobs) do
  begin
    if (I = 0) or (pJobs[I].Item.Name <> pJobs[I - 1].Item.Name) then Inc(Case_);
    if Case_ mod PARTS = pPart - 1 then Result:= Result + [pJobs[I]];
  end;
end;

procedure TDLV300WritersTest.Control_PartsAreTheWhole;
const
  NAMES: array[0..9] of string = ('a', 'a', 'b', 'c', 'c', 'c', 'd', 'e', 'f', 'f');
begin
  var Jobs: TArray<TWriterJob>:= nil;
  for var N: string in NAMES do
  begin
    Jobs:= Jobs + [Default(TWriterJob)];
    Jobs[High(Jobs)].Item.Name:= N;
  end;
  var Said: string:= '';
  for var Part: Integer:= 1 to PARTS do
  begin
    for var Job: TWriterJob in PartOf(Jobs, Part) do Said:= Said + Job.Item.Name;  // dl:ok concat-in-loop@29ba -- TESTS312: ten short names
    Said:= Said + '/';
  end;
  Assert.AreEqual('aae/bff/ccc/d/', Said);
end;

function RepositoryJobs: TArray<TWriterJob>;
const
  FORMS: array[0..3] of TEncKind = (ekUtf8Cyrillic, ekBomAstral, ekAnsi1252, ekUtf16);
  EOLS: array[0..3] of TEncEol = (elMixed, elCrlf, elLf, elCrlf);
begin
  var Jobs: TArray<TWriterJob>:= nil;
  for var C: TEncCase in WriterCases(TDLPaths.RepoRoot) do
    for var F: Integer:= Low(FORMS) to High(FORMS) do
    begin
      Jobs:= Jobs + [JobOf(C, FORMS[F], EOLS[F], [wpAgain])];
      { a word inside a generated region is a hand edit, which these commands refuse: only the text around the regions gets it }
      if string.Join(#10, C.Steps).Contains('!seed') then Jobs[High(Jobs)].Place:= epOther;
      { the button grows with its text, so the word stays out of it; a form in UTF-16 is one the VCL cannot load }
      if C.Name.StartsWith('form-realign') then
      begin
        Jobs[High(Jobs)].Place:= epOther;
        if FORMS[F] = ekUtf16 then Jobs[High(Jobs)].Kind:= ekAnsi1251;
      end;
      if (C.Name.StartsWith('form-colours') or C.Name.StartsWith('form-remove-container')) and (FORMS[F] = ekUtf16) then Jobs[High(Jobs)].Kind:= ekAnsi1251;
      { YADF writes CRLF whatever the file had; the units of a recorded run were generated, with CRLF, by the step before }
      if MatchStr(C.Name, ['format', 'repo restore --run']) then Jobs[High(Jobs)].Eol:= elCrlf;
    end;
  Result:= Jobs;
end;

procedure TDLV300WritersTest.RepositoryWritersKeepTheText(pPart: Integer);
begin
  var Jobs: TArray<TWriterJob>:= PartOf(RepositoryJobs, pPart);
  var Found: TArray<TWriterFinding>:= JudgeJobs(Jobs);
  var Proved: Integer;
  Assert.AreEqual('', FaultsOf(Jobs, Found, Proved));
  Assert.AreEqual('', NeverWritten(Jobs, Found), 'cases that never wrote');
end;

function MoreFixJobs: TArray<TWriterJob>;
const
  { neighbours in the list get different forms }
  FORMS: array[0..2] of TEncKind = (ekUtf8Cyrillic, ekBomAstral, ekAnsi1252);
  EOLS: array[0..2] of TEncEol = (elCrlf, elLf, elMixed);
  { the edit is a whole comment block: its old lines keep their line ends }
  WHOLE_BLOCK: array[0..2] of string = ('fix:doc-drift', 'fix:missing-doc', 'fix:doc-engine-refresh');
begin
  var Jobs: TArray<TWriterJob>:= nil;
  for var C: TEncCase in MoreFixCases(TDLPaths.RepoRoot) do
  begin
    var Form: Integer:= Length(Jobs) mod Length(FORMS);
    var Job: TWriterJob:= JobOf(C, FORMS[Form], if MatchStr(C.Name, WHOLE_BLOCK) then elMixed else EOLS[Form], [wpPreview, wpAgain]);
    Job.Place:= epOther;
    Jobs:= Jobs + [Job];
  end;
  Result:= Jobs;
end;

procedure TDLV300WritersTest.MoreFixesKeepTheText(pPart: Integer);
begin
  var Jobs: TArray<TWriterJob>:= PartOf(MoreFixJobs, pPart);
  var Found: TArray<TWriterFinding>:= JudgeJobs(Jobs);
  var Proved: Integer;
  Assert.AreEqual('', FaultsOf(Jobs, Found, Proved));
  Assert.AreEqual('', NeverWritten(Jobs, Found), 'cases that never wrote');
end;

function RefactoringJobs: TArray<TWriterJob>;
begin
  var Jobs: TArray<TWriterJob>:= nil;
  for var C: TEncCase in EncVerbCases(TDLPaths.RepoRoot) do
    { 'rich: rename' and so on are the same commands with other texts; the twin of v290encproof judges those }
    if not C.Name.Contains(': ') then Jobs:= Jobs + [JobOf(C, if Odd(Length(Jobs)) then ekBomCyrillic else ekUtf8Astral, elCrlf, [wpPreview, wpCompile, wpAgain])];
  Result:= Jobs;
end;

procedure TDLV300WritersTest.RefactoringsKeepTheRest(pPart: Integer);
begin
  var Jobs: TArray<TWriterJob>:= PartOf(RefactoringJobs, pPart);
  var Found: TArray<TWriterFinding>:= JudgeJobs(Jobs);
  var Proved: Integer;
  Assert.AreEqual('', FaultsOf(Jobs, Found, Proved));
  var Compared: Integer:= 0;
  var Compiled: Integer:= 0;
  for var F: TWriterFinding in Found do
  begin
    Inc(Compared, F.Compared);
    Inc(Compiled, F.Compiled);
  end;
  Assert.IsTrue(Compared > 0, 'control: files were compared with the reported edits');
  Assert.IsTrue(Compiled > 0, 'control: units were compiled');
end;

procedure TDLV300WritersTest.RandomUnits(pShard: Integer);
begin
  var Long: Integer:= StrToIntDef(GetEnvironmentVariable(RANDOM_COUNT), 0);
  var Size: Integer:= if Long > 0 then Max(1, Long div SHARDS) else SHARD_SIZE;
  var First: Integer:= StrToIntDef(GetEnvironmentVariable(RANDOM_FROM), 1) + (pShard - 1) * Size;
  var Jobs: TArray<TWriterJob>:= nil;
  for var I: Integer:= First to First + Size - 1 do
  begin
    Jobs:= Jobs + [RandomJob(I)];
    if Long > 0 then Include(Jobs[High(Jobs)].Parts, wpCompile);
  end;
  var Found: TArray<TWriterFinding>:= JudgeJobs(Jobs);
  var Proved: Integer;
  Assert.AreEqual('', FaultsOf(Jobs, Found, Proved));
  Assert.IsTrue(Proved > 0, 'control: at least one of the runs wrote');
end;

procedure TDLV300WritersTest.RandomForms;
const
  { other numbers than the units have }
  FORM_BASE = 100000;
begin
  var Long: Integer:= StrToIntDef(GetEnvironmentVariable(RANDOM_COUNT), 0);
  var First: Integer:= FORM_BASE + StrToIntDef(GetEnvironmentVariable(RANDOM_FROM), 1);
  var Named: TArray<TEncCase>:= EncVerbCases(TDLPaths.RepoRoot) + WriterCases(TDLPaths.RepoRoot);
  var Jobs: TArray<TWriterJob>:= nil;
  for var I: Integer:= First to First + Max(SHARD_SIZE, Long) - 1 do Jobs:= Jobs + [RandomFormJob(I, Named)];
  var Found: TArray<TWriterFinding>:= JudgeJobs(Jobs);
  var Proved: Integer;
  Assert.AreEqual('', FaultsOf(Jobs, Found, Proved));
  Assert.IsTrue(Proved > 0, 'control: at least one of the runs wrote');
end;

procedure TDLV300WritersTest.RemarksKeepTheText;
const
  APPDATA = 'APPDATA';
  FORMS: array[0..5] of TEncKind = (ekUtf8Cyrillic, ekUtf8Astral, ekBomAstral, ekAnsi1251, ekAnsi1252, ekUtf16);
begin
  var Old: string:= GetEnvironmentVariable(APPDATA);
  var Own: string:= TDLWorkDir.New('writers-appdata');
  WriteAiSettings(Own);
  Winapi.Windows.SetEnvironmentVariable(APPDATA, PChar(Own));
  try
    var Jobs: TArray<TWriterJob>:= nil;
    for var K: TEncKind in FORMS do
      for var E: TEncEol:= Low(TEncEol) to High(TEncEol) do Jobs:= Jobs + [JobOf(RemarkCase, K, E, [wpAgain])];
    var Found: TArray<TWriterFinding>:= JudgeJobs(Jobs);
    var Proved: Integer;
    Assert.AreEqual('', FaultsOf(Jobs, Found, Proved));
    Assert.IsTrue(Proved > 0, 'control: the lines were written');
  finally
    Winapi.Windows.SetEnvironmentVariable(APPDATA, PChar(Old));
    TDLWorkDir.Drop(Own);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300WritersTest);

end.
