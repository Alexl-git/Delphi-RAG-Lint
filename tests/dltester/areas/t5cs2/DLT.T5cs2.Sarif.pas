unit DLT.T5cs2.Sarif;

/// <summary>Twin of tests\sarif\run_sarif_tests.ps1 : the runner compiles the console test program and runs it; this twin links the same engine units into DLTester1 and ports every Check of the program as one DUnitX test (35 tests, 1:1 with the runner's PASS/FAIL lines).</summary>
/// <remarks> The whole script runs ONCE in [SetupFixture]; each Check is recorded (TC4Rec) and one test case per check id asserts it. A duplicate check name gets the suffix ' #n' (n = occurrence). An exception that escapes a script step is counted and fails the extra test 'no exception escaped the script' (the runner prints EXCEPTION and exits 1). Scratch folders come from DLT.Temp. Category t5cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>tests\sarif\run_sarif_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs2')]
  TDLT5cs2SarifTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner's program.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure SarifCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Temp,
  System.JSON,
  DRagLint.Core.Model,
  DRagLint.Lint.Compliance,
  DRagLint.Output.Sarif;

var
  GRec: TC4Rec;
  GSeen: TArray<string>;
  GExc: Integer;
  GTmp: string;

/// <summary>The runner's Check: records the outcome under its name (duplicates get ' #n').</summary>
procedure Check(const AName: string; ACond: Boolean);
var
  Id: string;
  N, K: Integer;
begin
  N:= 1;
  for K:= 0 to High(GSeen) do
    if GSeen[K] = AName then Inc(N);
  SetLength(GSeen, Length(GSeen) + 1);
  GSeen[High(GSeen)]:= AName;
  Id:= AName;
  if N > 1 then Id:= AName + ' #' + IntToStr(N);
  GRec.Add(Id, ACond, 'FAIL  ' + AName);
end;





function MkFinding(const ARule, ASeverity, AFile: string; ALine, ACol: Integer; const AMsg: string): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId  := ARule;
  Result.Severity:= ASeverity;
  Result.FilePath:= AFile;
  Result.StartLine:= ALine;
  Result.StartCol:= ACol;
  Result.EndLine  := ALine;
  Result.EndCol  := ACol + 3;  // dl:ok magic-literal@2848 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  Result.Message := AMsg;
end;

procedure TestSarifShape;
var
  Findings: TArray<TLintFinding>;
  Root, Run, Driver, Res0: TJSONObject;
  Runs, Rules, Results: TJSONArray;
  Txt: string;
  V: TJSONValue;
begin
  Findings:= [
    MkFinding('used-before-assignment', 'warning', 'C:\proj\A.pas', 10, 3, 'x used before set'),  // dl:ok hardcoded-absolute-path@43a5 -- REVIEWED 2026-12-07 DTEST5C-LINT: path is a string literal fed to a pure function under test; the file system is never touched
    MkFinding('object-leak'           , 'info'   , 'C:\proj\A.pas', 20, 1, 'leak'),  // dl:ok hardcoded-absolute-path@d3f4 -- REVIEWED 2026-12-07 DTEST5C-LINT: path is a string literal fed to a pure function under test; the file system is never touched
    MkFinding('used-before-assignment', 'error'  , 'C:\proj\B.pas',  5, 7, 'y used before set')  // dl:ok hardcoded-absolute-path@865a -- REVIEWED 2026-12-07 DTEST5C-LINT: path is a string literal fed to a pure function under test; the file system is never touched
  ];
  Txt:= TSarifWriter.ToJson(Findings, '0.66.0-alpha');

  V:= TJSONObject.ParseJSONValue(Txt);
  Check('SARIF parses as JSON', V <> nil);
  if V = nil then Exit;
  try
    Root:= V as TJSONObject;
    Check('version is 2.1.0', Root.GetValue('version').Value = '2.1.0');
    Check('has $schema', Root.GetValue('$schema') <> nil);

    Runs:= Root.GetValue('runs') as TJSONArray;
    Check('one run', Runs.Count = 1);
    Run:= Runs.Items[0] as TJSONObject;

    Driver:= ((Run.GetValue('tool') as TJSONObject).GetValue('driver')) as TJSONObject;
    Check('driver name', Driver.GetValue('name').Value = 'drag-lint');
    Check('driver version', Driver.GetValue('version').Value = '0.66.0-alpha');

    Rules:= Driver.GetValue('rules') as TJSONArray;
    Check('rules deduped to 2 distinct ids', Rules.Count = 2);

    Results:= Run.GetValue('results') as TJSONArray;
    Check('three results', Results.Count = 3);  // dl:ok magic-literal@6811 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test

    Res0:= Results.Items[0] as TJSONObject;
    Check('result0 ruleId', Res0.GetValue('ruleId').Value = 'used-before-assignment');
    Check('result0 level warning->warning', Res0.GetValue('level').Value = 'warning');
    Check('result1 level info->note',
      (Results.Items[1] as TJSONObject).GetValue('level').Value = 'note');
    Check('result2 level error->error',
      (Results.Items[2] as TJSONObject).GetValue('level').Value = 'error');

    var Region0: TJSONObject :=
      (((Res0.GetValue('locations') as TJSONArray).Items[0] as TJSONObject)
        .GetValue('physicalLocation') as TJSONObject).GetValue('region') as TJSONObject;
    Check('result0 region.startLine = 10',
      (Region0.GetValue('startLine') as TJSONNumber).AsInt = 10);  // dl:ok magic-literal@b565 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  finally
    V.Free;
  end;
end;

procedure TestZeroCoordinateClamp;
var
  Findings: TArray<TLintFinding>;
  F: TLintFinding;
  Root, Run, Res0, Region0: TJSONObject;
  Runs, Results: TJSONArray;
  Txt: string;
  V: TJSONValue;
begin
  F:= Default(TLintFinding);
  F.RuleId   := 'used-before-assignment';
  F.Severity := 'warning';
  F.FilePath := 'C:\proj\Z.pas';  // dl:ok hardcoded-absolute-path@54de -- REVIEWED 2026-12-07 DTEST5C-LINT: path is a string literal fed to a pure function under test; the file system is never touched
  F.StartLine:= 0;
  F.StartCol:= 0;
  F.EndLine  := 0;
  F.EndCol  := 0;
  F.Message  := 'zero-coord test';
  Findings:= [F];
  Txt:= TSarifWriter.ToJson(Findings, '0.66.0-alpha');

  V:= TJSONObject.ParseJSONValue(Txt);
  Check('clamp: SARIF parses', V <> nil);
  if V = nil then Exit;
  try
    Root:= V as TJSONObject;
    Runs:= Root.GetValue('runs') as TJSONArray;
    Run := Runs.Items[0] as TJSONObject;
    Results:= Run.GetValue('results') as TJSONArray;
    Res0:= Results.Items[0] as TJSONObject;
    Region0:= (((Res0.GetValue('locations') as TJSONArray).Items[0] as TJSONObject)
      .GetValue('physicalLocation') as TJSONObject).GetValue('region') as TJSONObject;
    Check('clamp: startLine 0 -> 1',
      (Region0.GetValue('startLine') as TJSONNumber).AsInt = 1);
    Check('clamp: startColumn 0 -> 1',
      (Region0.GetValue('startColumn') as TJSONNumber).AsInt = 1);
  finally
    V.Free;
  end;
end;

function MkLookup: TSarifMetaLookup;
begin
  Result:=
    function(const ARuleId: string; out AMeta: TSarifRuleMeta): Boolean
    begin
      AMeta:= Default(TSarifRuleMeta);
      Result:= True;
      if ARuleId = 'hardcoded-credential' then
      begin
        AMeta.Title:= 'Credential-named variable assigned a literal';
        AMeta.Category:= 'security';
        AMeta.Severity:= 'warning';
        AMeta.Labels.Cwe:= ['CWE-798'];
        AMeta.Labels.Cert:= ['MSC41-C'];
      end
      else if ARuleId = 'type-name-prefix' then
      begin
        AMeta.Title:= 'Type name must carry the configured prefix';
        AMeta.Category:= 'naming';
        AMeta.Severity:= 'info';
      end
      else Result:= False;
    end;
end;

function RuleOf(ADriver: TJSONObject; const AId: string): TJSONObject;
var
  V: TJSONValue;
begin
  Result:= nil;
  for V in (ADriver.GetValue('rules') as TJSONArray) do
    if (V as TJSONObject).GetValue('id').Value = AId then Exit(V as TJSONObject);
end;

function HasTag(ATags: TJSONArray; const ATag: string): Boolean;
var
  T: TJSONValue;
begin
  Result:= False;
  for T in ATags do if T.Value = ATag then Exit(True);
end;

procedure TestTaxonomies;
var
  Findings: TArray<TLintFinding>;
  V: TJSONValue;
  Run, Driver, Hc, Tp, Rel, Tgt, Comp, Tax0: TJSONObject;
  Tags, Taxa, Rels, Taxs: TJSONArray;
  Txt: string;
begin
  Findings:= [
    MkFinding('hardcoded-credential', 'warning', 'C:\proj\A.pas', 5, 3, 'pw literal'),  // dl:ok hardcoded-absolute-path@9aa1 -- REVIEWED 2026-12-07 DTEST5C-LINT: path is a string literal fed to a pure function under test; the file system is never touched
    MkFinding('type-name-prefix'    , 'info'   , 'C:\proj\A.pas', 9, 1, 'prefix')  // dl:ok hardcoded-absolute-path@b657 -- REVIEWED 2026-12-07 DTEST5C-LINT: path is a string literal fed to a pure function under test; the file system is never touched
  ];
  Txt:= TSarifWriter.ToJson(Findings, '1.0', MkLookup());
  V:= TJSONObject.ParseJSONValue(Txt);
  Check('taxonomies: SARIF parses', V <> nil);
  if V = nil then Exit;
  try
    Run:= ((V as TJSONObject).GetValue('runs') as TJSONArray).Items[0] as TJSONObject;
    Driver:= (Run.GetValue('tool') as TJSONObject).GetValue('driver') as TJSONObject;
    Check('taxonomies: run.taxonomies is an array', Run.GetValue('taxonomies') is TJSONArray);
    Taxs:= Run.GetValue('taxonomies') as TJSONArray;
    Tax0:= Taxs.Items[0] as TJSONObject;
    Check('taxonomies: first is CWE by MITRE',
      (Tax0.GetValue('name').Value = 'CWE') and (Tax0.GetValue('organization').Value = 'MITRE'));
    Taxa:= Tax0.GetValue('taxa') as TJSONArray;
    Check('taxonomies: CWE taxa holds id 798',
      (Taxa.Count = 1) and ((Taxa.Items[0] as TJSONObject).GetValue('id').Value = '798'));
    Check('taxonomies: CERT present, MISRA absent (no MISRA id in the run)',
      (Taxs.Count = 2) and ((Taxs.Items[1] as TJSONObject).GetValue('name').Value = 'CERT'));

    Hc:= RuleOf(Driver, 'hardcoded-credential');
    Check('rule: name = id', Hc.GetValue('name').Value = 'hardcoded-credential');
    Check('rule: shortDescription.text = catalog title',
      ((Hc.GetValue('shortDescription') as TJSONObject).GetValue('text').Value) = 'Credential-named variable assigned a literal');
    Check('rule: defaultConfiguration.level = warning',
      ((Hc.GetValue('defaultConfiguration') as TJSONObject).GetValue('level').Value) = 'warning');
    Check('rule: security-severity 5.0 for a warning',
      ((Hc.GetValue('properties') as TJSONObject).GetValue('security-severity').Value) = '5.0');
    Tags:= (Hc.GetValue('properties') as TJSONObject).GetValue('tags') as TJSONArray;
    Check('tags: contain external/cwe/cwe-798', HasTag(Tags, 'external/cwe/cwe-798'));
    Check('tags: security category adds "security"', HasTag(Tags, 'security'));
    Check('tags: contain external/cert/MSC41-C', HasTag(Tags, 'external/cert/MSC41-C'));

    Rels:= Hc.GetValue('relationships') as TJSONArray;
    Check('relationships: CWE + CERT entries', (Rels <> nil) and (Rels.Count = 2));
    Rel:= Rels.Items[0] as TJSONObject;
    Tgt:= Rel.GetValue('target') as TJSONObject;
    Comp:= Tgt.GetValue('toolComponent') as TJSONObject;
    Check('relationship: target id is "798"', Tgt.GetValue('id').Value = '798');
    Check('relationship: toolComponent CWE index 0',
      (Comp.GetValue('name').Value = 'CWE') and ((Comp.GetValue('index') as TJSONNumber).AsInt = 0));
    Check('relationship: kinds = [relevant]',
      ((Rel.GetValue('kinds') as TJSONArray).Count = 1) and ((Rel.GetValue('kinds') as TJSONArray).Items[0].Value = 'relevant'));

    Tp:= RuleOf(Driver, 'type-name-prefix');
    Check('untagged rule: no relationships key', Tp.GetValue('relationships') = nil);
    Check('untagged rule: no security-severity',
      (Tp.GetValue('properties') as TJSONObject).GetValue('security-severity') = nil);
  finally
    V.Free;
  end;
end;

procedure TestNoLookupUnchanged;
var
  V: TJSONValue;
  Run: TJSONObject;
begin
  V:= TJSONObject.ParseJSONValue(TSarifWriter.ToJson([MkFinding('x', 'info', 'C:\a.pas', 1, 1, 'm')], '1.0'));  // dl:ok hardcoded-absolute-path@725b -- REVIEWED 2026-12-07 DTEST5C-LINT: path is a string literal fed to a pure function under test; the file system is never touched
  try
    Run:= ((V as TJSONObject).GetValue('runs') as TJSONArray).Items[0] as TJSONObject;
    Check('no lookup: no taxonomies key (old output shape)', Run.GetValue('taxonomies') = nil);
  finally
    V.Free;
  end;
end;

procedure RunScript;
begin
  try
    TestSarifShape;
    TestZeroCoordinateClamp;
    TestTaxonomies;
    TestNoLookupUnchanged;
  except
    on E: Exception do
    begin
      Writeln('EXCEPTION ', E.ClassName, ': ', E.Message);
      Inc(GExc);
    end;
  end;
end;

procedure TDLT5cs2SarifTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GRec:= FRec;
  GSeen:= nil;
  GExc:= 0;
  GTmp:= TDLTemp.NewTestDir('TDLT5cs2SarifTest', 'script');
  RunScript;
  FRec.Add('no exception escaped the script', GExc = 0, 'exceptions: ' + IntToStr(GExc));
end;

procedure TDLT5cs2SarifTest.TearDownFixture;
begin
  GRec:= nil;
  FRec.Free;
end;

procedure TDLT5cs2SarifTest.SarifCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('SarifCheck', [
    'SARIF parses as JSON',
    'version is 2.1.0',
    'has $schema',
    'one run',
    'driver name',
    'driver version',
    'rules deduped to 2 distinct ids',
    'three results',
    'result0 ruleId',
    'result0 level warning->warning',
    'result1 level info->note',
    'result2 level error->error',
    'result0 region.startLine = 10',
    'clamp: SARIF parses',
    'clamp: startLine 0 -> 1',
    'clamp: startColumn 0 -> 1',
    'taxonomies: SARIF parses',
    'taxonomies: run.taxonomies is an array',
    'taxonomies: first is CWE by MITRE',
    'taxonomies: CWE taxa holds id 798',
    'taxonomies: CERT present, MISRA absent (no MISRA id in the run)',
    'rule: name = id',
    'rule: shortDescription.text = catalog title',
    'rule: defaultConfiguration.level = warning',
    'rule: security-severity 5.0 for a warning',
    'tags: contain external/cwe/cwe-798',
    'tags: security category adds "security"',
    'tags: contain external/cert/MSC41-C',
    'relationships: CWE + CERT entries',
    'relationship: target id is "798"',
    'relationship: toolComponent CWE index 0',
    'relationship: kinds = [relevant]',
    'untagged rule: no relationships key',
    'untagged rule: no security-severity',
    'no lookup: no taxonomies key (old output shape)',
    'no exception escaped the script'
  ]);
  TDUnitX.RegisterTestFixture(TDLT5cs2SarifTest);

end.
