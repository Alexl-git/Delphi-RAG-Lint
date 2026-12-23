unit DLT.T2i1.Schema;

/// <summary>schema-unknown-column, schema-type-mismatch and schema-required-not-set fire on exactly the "// FIRE rule" lines of tests\fixtures\v154\SCHEMA (and on the listed .dfm lines) once a field repository is restored from repo.txt; schema_rules.local_naming_match gates the local-name cases of schema-length-bound / schema-maxlen-drift; a DL_EXCEPTIONS row removes one finding; no repository, a repository without facts and a missing one stay silent (the missing one is named once); a database copy with --project and lint of one file find the same; a repository locked once is read again when the lock is gone.</summary>
/// <remarks>Twin of tests\autotest\run_v154_SCHEMA.ps1. The per-line "fires" checks of the runner are folded into one check per rule, so the runner's Check lines stand for 33 tests. The last two tests build V154SchemaFactsRetryTests.dpr with dcc64 and run it (a build or start failure is a FAIL, never a skip). The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v154_SCHEMA.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1SchemaTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FFix: string;
    FOffCfg: string;
    FOnCfg: string;
    function NewProject(const pName: string; const pBackup: string): string;
    function DbOf(const pName: string): string;
    function ProjOf(const pName: string): string;
    function GetFound(const pArgs: array of string): TArray<string>;
    function GetAll(const pRule, pDb: string; const pCfg: string = ''): TArray<string>;
    function DfmLine(const pObject: string; pSkip: Integer): string;
    function DfmWanted(const pRule: string): TArray<string>;
    procedure CompareRule(const pRule, pDb: string);
    procedure SectionDefaults(const pBase: string);
    procedure SectionLocalNames(const pBase: string);
    procedure SectionSilence(const pNoRepoDb, pNoFactsDb, pGoneDb: string);
    procedure SectionOtherWays(const pBase: string; const pBaseFound: TArray<string>);
    procedure SectionRetry(const pBase: string);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure I1SchemaCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T2i1.Common;

const
  Rules: array[0..2] of string = ('schema-unknown-column', 'schema-type-mismatch', 'schema-required-not-set');
  LocalRules: array[0..1] of string = ('schema-length-bound', 'schema-maxlen-drift');
  RuleUnknown = 'schema-unknown-column';
  RuleType = 'schema-type-mismatch';
  RuleRequired = 'schema-required-not-set';
  RepoName = 'schema.dlrepo';
  RetryPasses = 3;
  TailLen = 400;
  MinUnitFindings = 3;
  LeaveOut: array[0..1] of string = ('library-rules-not-run', 'shared-unit-checks-withheld');

function TDLT2i1SchemaTest.DbOf(const pName: string): string;
begin
  Result:= FFx.P(pName + '\_D-RAG\SchemaFixture.sqlite');
end;

function TDLT2i1SchemaTest.ProjOf(const pName: string): string;
begin
  Result:= FFx.P(pName + '\SchemaFixture.dproj');
end;

/// One copy of the fixture project per scenario; pHasBackup False = no repository configured.
function TDLT2i1SchemaTest.NewProject(const pName: string; const pBackup: string): string;
begin
  FFx.CopyFixture('tests\fixtures\v154\SCHEMA', pName);
  TDirectory.CreateDirectory(FFx.P(pName + '\_D-RAG'));
  if pBackup <> '' then
  begin
    FFx.Put(pName + '\_D-RAG\drag-lint-project.json', '{ "fieldRepository": "' + RepoName + '" }');
    FFx.Put(pName + '.txt', pBackup);
    TT2i.Eng(FFx, ['repo', 'restore', '--in', FFx.P(pName + '.txt'), '--repo', FFx.P(pName + '\' + RepoName)]);
  end;
  TT2i.Eng(FFx, ['index', '--project', ProjOf(pName), '--db', DbOf(pName)]);
  Result:= pName;
end;

function TDLT2i1SchemaTest.GetFound(const pArgs: array of string): TArray<string>;
begin
  Result:= nil;
  for var F: string in TT2i.Found(FFx, pArgs) do
  begin
    var Skip: Boolean:= False;
    for var L: string in LeaveOut do
      Skip:= Skip or F.EndsWith(' ' + L);
    if not Skip then
      Result:= Result + [F];
  end;
end;

function TDLT2i1SchemaTest.GetAll(const pRule, pDb: string; const pCfg: string): TArray<string>;
begin
  Result:= GetFound(['lint-all', '--db', pDb, '--config', (if pCfg = '' then FOffCfg else pCfg), '--rule', pRule]);
end;

/// The .dfm line that starts the object pObject, plus pSkip lines; '' when there is none.
function TDLT2i1SchemaTest.DfmLine(const pObject: string; pSkip: Integer): string;
begin
  Result:= '';
  var Rx: TRegEx:= TRegEx.Create('object ' + TRegEx.Escape(pObject) + '\b', [roIgnoreCase]);
  var Lines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FFix, 'DataMod.dfm'));
  for var N: Integer:= 0 to High(Lines) do
    if Rx.IsMatch(Lines[N]) then
      Exit('DataMod.dfm:' + IntToStr(N + 1 + pSkip));
end;

function TDLT2i1SchemaTest.DfmWanted(const pRule: string): TArray<string>;
begin
  if pRule = RuleUnknown then
    Result:= [DfmLine('qryOrdersGONE', 1), DfmLine('tblOrdersLOST', 1), DfmLine('qryBad', 1)]
  else if pRule = RuleType then
    Result:= [DfmLine('qryOrdersCREATED', 0), DfmLine('tblOrdersQTY', 0)]
  else
    Result:= [DfmLine('qryIns', 1)];
  for var N: Integer:= 0 to High(Result) do
    Result[N]:= Result[N] + ' ' + pRule;
end;

procedure TDLT2i1SchemaTest.CompareRule(const pRule, pDb: string);
begin
  var Pas: TArray<string>:= TT2i.Wanted(FFix, pRule);
  var Want: TArray<string>:= Pas + DfmWanted(pRule);
  var Got: TArray<string>:= GetAll(pRule, pDb);
  FRec.Add(pRule + ':controls', (Length(Pas) > 0) and (Length(Want) > Length(Pas)), pRule + ' has no firing controls in .pas and .dfm');
  var Missed: TArray<string>:= TT2i.Minus(Want, Got);
  FRec.Add(pRule + ':fires', Length(Missed) = 0, 'does not fire: ' + TT2i.Join(Missed));
  var Extra: TArray<string>:= TT2i.Minus(Got, Want);
  FRec.Add(pRule + ':silent', Length(Extra) = 0, pRule + ' fires elsewhere: ' + TT2i.Join(Extra));
end;

procedure TDLT2i1SchemaTest.SectionDefaults(const pBase: string);
begin
  var Db: string:= DbOf(pBase);
  var Full: TArray<string>:= GetFound(['lint-all', '--db', Db, '--config', FOffCfg]);
  FRec.Add('defaults:once', Length(TT2i.OfRule(Full, RuleUnknown)) = Length(GetAll(RuleUnknown, Db)), 'a run without --rule reports other schema-unknown-column findings than a narrowed one');
  FRec.Add('defaults:required-off', Length(TT2i.OfRule(Full, RuleRequired)) = 0, 'schema-required-not-set fires by default');
  var Text: string:= TT2i.Eng(FFx, ['lint-all', '--db', Db, '--config', FOffCfg, '--rule', RuleType]).Both;
  FRec.Add('defaults:message', C4Rx(Text, 'ORDERS\.NOTE is VARCHAR\(20\).*AsInteger'), Text);
  FRec.Add('defaults:once-named', C4Cnt(Text, 'schema facts 2026-11-24') = 1, 'the narrowed run does not name the repository once');
end;

procedure TDLT2i1SchemaTest.SectionLocalNames(const pBase: string);
begin
  var Db: string:= DbOf(pBase);
  for var Rule: string in LocalRules do
  begin
    var Off: TArray<string>:= TT2i.WithPrefix(GetAll(Rule, Db), 'LocalNames');
    FRec.Add(Rule + ':local-off', Length(Off) = 0, Rule + ' reports local names by default: ' + TT2i.Join(Off));
    var On: TArray<string>:= TT2i.WithPrefix(GetAll(Rule, Db, FOnCfg), 'LocalNames');
    var Want: TArray<string>:= TT2i.Wanted(FFix, Rule);
    FRec.Add(Rule + ':local-on', (Length(Want) > 0) and (TT2i.Join(TT2i.Sorted(On), ',') = TT2i.Join(TT2i.Sorted(Want), ',')),
      'got ' + TT2i.Join(On) + ' want ' + TT2i.Join(Want));
  end;
end;

procedure TDLT2i1SchemaTest.SectionSilence(const pNoRepoDb, pNoFactsDb, pGoneDb: string);
begin
  for var Rule: string in Rules do
  begin
    FRec.Add(Rule + ':silent-norepo', Length(GetAll(Rule, pNoRepoDb)) = 0, Rule + ' fires without a repository');
    FRec.Add(Rule + ':silent-nofacts', Length(GetAll(Rule, pNoFactsDb)) = 0, Rule + ' fires on a repository without schema facts');
  end;
  var O: string:= TT2i.Eng(FFx, ['lint-all', '--db', pGoneDb, '--config', FOffCfg, '--rule', RuleUnknown]).Both;
  FRec.Add('missing-named-once', C4Cnt(O, 'schema\.dlrepo not found') = 1, O);
end;

procedure TDLT2i1SchemaTest.SectionOtherWays(const pBase: string; const pBaseFound: TArray<string>);
begin
  var Db: string:= DbOf(pBase);
  var CopyDb: string:= FFx.P('copy.sqlite');
  if TFile.Exists(Db) then
    TFile.Copy(Db, CopyDb, True);
  var C: TArray<string>:= GetFound(['lint-all', '--db', CopyDb, '--project', ProjOf(pBase), '--config', FOffCfg, '--rule', RuleUnknown]);
  FRec.Add('copy-project', Length(C) = Length(pBaseFound), IntToStr(Length(C)) + ' vs ' + IntToStr(Length(pBaseFound)));
  var F: TArray<string>:= GetFound(['lint', FFx.P(pBase + '\DataMod.pas'), '--db', Db, '--config', FOffCfg, '--rule', RuleUnknown]);
  var W: TArray<string>:= TT2i.WithPrefix(pBaseFound, 'DataMod.');
  FRec.Add('lint-file', (Length(W) > MinUnitFindings) and (Length(F) = Length(W)), IntToStr(Length(F)) + ' vs ' + IntToStr(Length(W)));
  var U: TArray<string>:= GetFound(['lint', FFx.P(pBase + '\UnknownCols.pas'), '--db', Db, '--config', FOffCfg]);
  FRec.Add('lint-file-norule', Length(TT2i.OfRule(U, RuleUnknown)) = Length(TT2i.WithPrefix(pBaseFound, 'UnknownCols')), TT2i.Join(U));
end;

/// A repository locked once is read again when the lock is gone: dcc64 builds the retry test and the twin runs it.
procedure TDLT2i1SchemaTest.SectionRetry(const pBase: string);
begin
  var Dcu: string:= FFx.P('dcu');
  TDirectory.CreateDirectory(Dcu);
  // the unit search path is the CLI project's own (a hand-kept list went stale: DRagLint.V164.RepoFacts was missing in the runner)
  var Dirs: TArray<string>:= nil;
  var Cli: string:= TDLPaths.Repo('src\cli');
  var Rx: TMatch:= TRegEx.Match(TFile.ReadAllText(TPath.Combine(Cli, 'drag-lint.dproj')), '<DCC_UnitSearchPath>([^<]*)<');
  for var D: string in Rx.Groups[1].Value.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    if not D.StartsWith('$(') then
      Dirs:= Dirs + [TPath.GetFullPath(TPath.Combine(Cli, D))];
  var Units: string:= string.Join(';', Dirs);
  var Bat: string:= FFx.P('build.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"'#13#10'cd /d "' + TDLPaths.Repo('tests') + '"'#13#10 +
    'dcc64 -B "-NSSystem;System.Win;Winapi;Data;FireDAC" -U"' + Units + '" -E"' + FFx.Work + '" -N0"' + Dcu +
    '" V154SchemaFactsRetryTests.dpr'#13#10'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  var B: string:= TDLProcess.Run('cmd.exe', ['/c', Bat], FFx.Work).Both;
  var Built: Boolean:= B.Contains('BUILD_EXITCODE=0');
  FRec.Add('retry-build', Built, Copy(B, Length(B) - TailLen + 1, TailLen));
  var Passed: Boolean:= False;
  var Det: string:= 'not built';
  if Built then
  begin
    for var Dll: string in TDirectory.GetFiles(TDLPaths.Repo('third_party\dll-win64'), '*.dll') do
      TFile.Copy(Dll, TPath.Combine(FFx.Work, TPath.GetFileName(Dll)), True);
    var R: TDLProcResult:= TDLProcess.Run(FFx.P('V154SchemaFactsRetryTests.exe'), ['lint', '--project', ProjOf(pBase), '--repo', FFx.P(pBase + '\' + RepoName)], FFx.Work);
    Det:= R.Both;
    Passed:= (R.ExitCode = 0) and (C4Cnt(R.StdOut, '(?m)^\[PASS\]') = RetryPasses);
  end;
  FRec.Add('retry-run', Passed, Det);
end;

procedure TDLT2i1SchemaTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2isch');
  try
    FFix:= TDLPaths.Repo('tests\fixtures\v154\SCHEMA');
    FOffCfg:= FFx.P('off.json');
    FOnCfg:= FFx.P('on.json');
    FFx.Put('off.json', '{}');
    FFx.Put('on.json', '{"schema_rules":{"local_naming_match":true}}');
    var RepoText: string:= TFile.ReadAllText(TPath.Combine(FFix, 'repo.txt'), TEncoding.ASCII);
    var NoExc: string:= TRegEx.Replace(RepoText, '(?s)\[DL_EXCEPTIONS [^\r\n]*\r\nREASON=[^\r\n]*\r\n\r\n#end DL_EXCEPTIONS 1', '#end DL_EXCEPTIONS 0');
    var NoFacts: string:= TRegEx.Replace(NoExc, '(?s)\[DL_META schema_database\].*?(\[DL_META schema_version\])', '$1').Replace('#end DL_META 4', '#end DL_META 1');
    FRec.Add('variants', (NoExc <> RepoText) and (NoFacts <> NoExc), 'the repository variants do not differ');
    var Base: string:= NewProject('base', NoExc);
    FRec.Add('restored', TFile.Exists(FFx.P('base\' + RepoName)), 'the repository is not restored');
    for var Rule: string in Rules do
      CompareRule(Rule, DbOf(Base));
    SectionDefaults(Base);
    SectionLocalNames(Base);
    var BaseFound: TArray<string>:= GetAll(RuleUnknown, DbOf(Base));
    var Exc: string:= NewProject('exc', RepoText);
    var ExcFound: TArray<string>:= GetAll(RuleUnknown, DbOf(Exc));
    FRec.Add('exceptions', Length(BaseFound) - Length(ExcFound) = 1, IntToStr(Length(BaseFound)) + ' -> ' + IntToStr(Length(ExcFound)));
    var None: string:= NewProject('none', '');
    var NoF: string:= NewProject('nofacts', NoFacts);
    var Gone: string:= NewProject('gone', NoExc);
    FRec.Add('gone-removed', DeleteFile(FFx.P('gone\' + RepoName)), 'the repository of the gone scenario was not there to remove');
    SectionSilence(DbOf(None), DbOf(NoF), DbOf(Gone));
    SectionOtherWays(Base, BaseFound);
    SectionRetry(Base);
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLT2i1SchemaTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1SchemaTest.I1SchemaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function SchemaIds: TArray<string>;
begin
  Result:= ['variants', 'restored'];
  for var R: string in Rules do
    Result:= Result + [R + ':controls', R + ':fires', R + ':silent'];
  Result:= Result + ['defaults:once', 'defaults:required-off', 'defaults:message', 'defaults:once-named'];
  for var R: string in LocalRules do
    Result:= Result + [R + ':local-off', R + ':local-on'];
  Result:= Result + ['exceptions', 'gone-removed'];
  for var R: string in Rules do
    Result:= Result + [R + ':silent-norepo', R + ':silent-nofacts'];
  Result:= Result + ['missing-named-once', 'copy-project', 'lint-file', 'lint-file-norule', 'retry-build', 'retry-run'];
end;

initialization
  TC4Registry.Add('I1SchemaCheck', SchemaIds);
  TDUnitX.RegisterTestFixture(TDLT2i1SchemaTest);

end.
// positive-control: schema-unknown-column
// positive-control: schema-type-mismatch
// positive-control: schema-required-not-set
