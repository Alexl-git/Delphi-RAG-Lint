unit DLT.T4e2.V165R3bRepoext2;

// positive-control: repo-key-field-drift
// positive-control: repo-generator-drift
// positive-control: repo-enum-drift
// positive-control: repo-displayformat-drift
// positive-control: repo-visible-drift
// positive-control: repo-field-unused
// positive-control: repo-constraint-without-message

/// <summary>Twin of run_v165_R3b_repoext2.ps1 : V165RepoExt2Tests.exe over an indexed copy of tests\fixtures\repo-ext2\form1 and a repository built by V164RepoFactsTests.exe; the 14 trigger findings, the DL_EXCEPTIONS positive control, --rule narrowing for 7 rules and the no-repository silence; 14 checks -> 14 tests.</summary>
/// <remarks>Port of run_v165_R3b_repoext2.ps1 (PS24-06): the two test exes are built through the dcc gate (DLT.T4e.Dcc) where the runner only demanded them, every check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_R3b_repoext2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLPs2406V165R3bTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure Ps2406V165R3bCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e2.Common;

const
  CHECKS: array[0..13] of string = (
    'the engine exists', 'the ext2 test exe builds (gated dcc)', 'the facts test exe builds (gated dcc)',
    'T0 fixture indexed', 'T1 exactly the 14 triggers (every CONTROL silent)',
    'P1 without DL_EXCEPTIONS qryExc and UQ_ORD3 fire',
    'P2 --rule repo-key-field-drift narrows', 'P2 --rule repo-generator-drift narrows', 'P2 --rule repo-enum-drift narrows',
    'P2 --rule repo-displayformat-drift narrows', 'P2 --rule repo-visible-drift narrows', 'P2 --rule repo-field-unused narrows',
    'P2 --rule repo-constraint-without-message narrows', 'P4 no repository configured: silent');
  RULES: array[0..6] of string = ('repo-key-field-drift', 'repo-generator-drift', 'repo-enum-drift', 'repo-displayformat-drift',
    'repo-visible-drift', 'repo-field-unused', 'repo-constraint-without-message');
  UPD_TABLE = 'UpdateOptions.UpdateTableName';

type
  TCase = record
    Dir: string;
    Db: string;
    Rc: Integer;
    Summary: string;
  end;

function NewCase(const pWork, pName: string; pWithRepo: Boolean; const pDropSpec, pFacts: string): TCase;
begin
  var Src: string:= TPath.Combine(pWork, pName + '-src');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\repo-ext2\form1'), Src);
  if pDropSpec <> '' then
  begin
    var Kept: TStringList:= TStringList.Create;
    try
      for var L: string in TFile.ReadAllLines(TPath.Combine(Src, 'repo.spec')) do
        if not TT4e2.Rx(L, pDropSpec) then
          Kept.Add(L);
      TFile.WriteAllLines(TPath.Combine(Src, 'repo.spec'), Kept.ToStringArray);
    finally
      Kept.Free;
    end;
  end;
  Result.Dir:= TPath.Combine(pWork, pName);
  TDirectory.Copy(Src, Result.Dir);
  Result.Db:= TPath.Combine(pWork, pName + '.sqlite');
  var I: TDLProcResult:= TT4e2.Eng(['index', Result.Dir, '--db', Result.Db], pWork);
  Result.Rc:= I.ExitCode;
  Result.Summary:= TT4e2.LastLine(I.StdOut, '^Done\. Files:');
  if pWithRepo then
  begin
    var Cfg: string:= TPath.Combine(Result.Dir, '_D-RAG');
    TDirectory.CreateDirectory(Cfg);
    TFile.WriteAllText(TPath.Combine(Cfg, 'drag-lint-project.json'), '{ "fieldRepository": "repo.dlrepo" }', TEncoding.ASCII);
    TT4e2.RunExe(pFacts, ['build-repo', TPath.Combine(Result.Dir, 'repo.dlrepo'), TPath.Combine(Result.Dir, 'repo.spec')], pWork);
  end;
end;

/// <summary>Findings as 'rule|component|prop' (DFM findings) or 'rule|name' (repository findings), sorted ordinally.</summary>
function Found(const pCase: TCase; const pRules: string; const pExtra: array of string; const pWork: string): TArray<string>;
begin
  var Dfm: TArray<string>:= TFile.ReadAllLines(TPath.Combine(pCase.Dir, 'uExt2.dfm'));
  var A: TArray<string>:= ['lint', pCase.Db, '--project', TPath.Combine(pCase.Dir, 'RepoExt2.dproj')];
  for var E: string in pExtra do
    A:= A + [E];
  var O: TDLProcResult:= TT4e2.RunExe(pRules, A, pWork);
  var Res: TList<string>:= TList<string>.Create;
  try
    for var L: string in TT4e2.Lines(O.StdOut) do
      if L.StartsWith('error'#9) then
      begin
        Result:= ['ERROR: ' + L];
        Exit;
      end;
    for var L: string in TT4e2.Lines(O.StdOut) do
      if L.StartsWith('finding'#9) then
      begin
        var F: TArray<string>:= L.Split([#9]);
        var Line: Integer:= StrToInt(F[3]);
        if F[2].EndsWith('.dlrepo') then
        begin
          var Nm: string:= '';
          var M: TMatch;
          if (F[1] = 'repo-field-unused') and TRegEx.Match(F[6], '^(\S+) is in').Success then  // dl:ok regex-created-in-loop@da88 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
            Nm:= TRegEx.Match(F[6], '^(\S+) is in').Groups[1].Value  // dl:ok regex-created-in-loop@0fe2 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
          else
          begin
            M:= TRegEx.Match(F[6], 'constraint (\S+) of');  // dl:ok regex-created-in-loop@54ae -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
            if M.Success then
              Nm:= M.Groups[1].Value;
          end;
          Res.Add(F[1] + '|' + Nm);
        end
        else
        begin
          var Comp: string:= '';
          var Prop: string:= '';
          if TRegEx.IsMatch(Dfm[Line - 1], '^\s*object (\w+):') then  // dl:ok regex-created-in-loop@4149 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
            Comp:= TRegEx.Match(Dfm[Line - 1], '^\s*object (\w+):').Groups[1].Value  // dl:ok regex-created-in-loop@da61 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
          else
          begin
            if TRegEx.IsMatch(Dfm[Line - 1], '^\s*([\w.]+) =') then  // dl:ok regex-created-in-loop@eb27 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
              Prop:= TRegEx.Match(Dfm[Line - 1], '^\s*([\w.]+) =').Groups[1].Value;  // dl:ok regex-created-in-loop@35e2 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
            for var K: Integer:= Line - 1 downto 0 do
              if TRegEx.IsMatch(Dfm[K], '^\s*object (\w+):') then  // dl:ok regex-created-in-loop@e555 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
              begin
                Comp:= TRegEx.Match(Dfm[K], '^\s*object (\w+):').Groups[1].Value;  // dl:ok regex-created-in-loop@c087 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
                Break;
              end;
          end;
          Res.Add(F[1] + '|' + Comp + '|' + Prop);
        end;
      end;
    Res.Sort(TComparer<string>.Construct(
      function(const pL, pR: string): Integer
      begin
        Result:= CompareStr(pL, pR);
      end));
    Result:= Res.ToArray;
  finally
    Res.Free;
  end;
end;

function Join(const pItems: TArray<string>): string;
begin
  Result:= string.Join(';', pItems);
end;

function SameSet(const pGot, pWant: TArray<string>): Boolean;
begin
  var W: TList<string>:= TList<string>.Create;
  try
    W.AddRange(pWant);
    W.Sort(TComparer<string>.Construct(
      function(const pL, pR: string): Integer
      begin
        Result:= CompareStr(pL, pR);
      end));
    Result:= Join(pGot) = Join(W.ToArray);
  finally
    W.Free;
  end;
end;

function Expected: TArray<string>;
begin
  Result:= [
    'repo-key-field-drift|qryOrd|UpdateOptions.KeyFields',
    'repo-generator-drift|qryOrd|UpdateOptions.GeneratorName', 'repo-generator-drift|qryCode|UpdateOptions.GeneratorName',
    'repo-enum-drift|qryOrdFSTATE|',
    'repo-displayformat-drift|qryOrdFDISP|DisplayFormat', 'repo-displayformat-drift|qryOrdFEDIT|EditFormat',
    'repo-displayformat-drift|colFmt|Properties.DisplayFormat',
    'repo-visible-drift|qryOrdFVIS1|', 'repo-visible-drift|qryOrdFVIS2|Visible', 'repo-visible-drift|colVisC|',
    'repo-field-unused|qryOrd|' + UPD_TABLE,
    'repo-constraint-without-message|qryOrd|' + UPD_TABLE, 'repo-constraint-without-message|qryOrd|' + UPD_TABLE,
    'repo-constraint-without-message|qryOrd|' + UPD_TABLE];
end;

procedure Run(pSeq: TT4e2Seq; const pWork: string);
begin
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'no engine', True) then
    Exit;
  var RulesExe: string:= TDLPaths.Repo('tests\V165RepoExt2Tests.exe');
  var Facts: string:= TDLPaths.Repo('tests\V164RepoFactsTests.exe');
  if not TT4e2.Build(pSeq, 'build\_build_v165_repoext2_tests_local.bat', [], '\[dcc\w*\] Error|: error |Fatal: ', RulesExe) then
    Exit;
  if not TT4e2.Build(pSeq, 'build\_build_v164_repofacts_tests_local.bat', [], '\[dcc\w*\] Error|: error |Fatal: ', Facts) then
    Exit;
  TT4e2.Env('PATH', TPath.GetDirectoryName(TDLPaths.EngineExe) + ';' + GetEnvironmentVariable('PATH'));
  var Want: TArray<string>:= Expected;
  var C: TCase:= NewCase(pWork, 't', True, '', Facts);
  pSeq.Add(C.Rc = 0, C.Summary);
  var All: TArray<string>:= Found(C, RulesExe, [], pWork);
  pSeq.Add(SameSet(All, Want), 'got [' + string.Join(' ; ', All) + ']');
  var CE: TCase:= NewCase(pWork, 'p1', True, 'DL_EXCEPTIONS', Facts);
  var PE: TArray<string>:= Found(CE, RulesExe, [], pWork);
  pSeq.Add(SameSet(PE, Want + ['repo-key-field-drift|qryExc|UpdateOptions.KeyFields',
    'repo-constraint-without-message|qryOrd|' + UPD_TABLE]), 'got [' + string.Join(' ; ', PE) + ']');
  for var R: string in RULES do
  begin
    var PN: TArray<string>:= Found(C, RulesExe, ['--rule', R], pWork);
    var Sub: TArray<string>:= [];
    for var W: string in Want do
      if W.StartsWith(R + '|') then
        Sub:= Sub + [W];
    pSeq.Add(SameSet(PN, Sub), 'got [' + string.Join(' ; ', PN) + ']');
  end;
  var CN: TCase:= NewCase(pWork, 'p4', False, '', Facts);
  var PNR: TArray<string>:= Found(CN, RulesExe, [], pWork);
  pSeq.Add(Length(PNR) = 0, 'got [' + string.Join(' ; ', PNR) + ']');
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('ps2406r3b');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLPs2406V165R3bTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLPs2406V165R3bTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2406V165R3bTest.Ps2406V165R3bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('Ps2406V165R3bCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLPs2406V165R3bTest);

end.
