unit DLT.V315marks.Rule;

/// <summary>2.15 lane SCHEMA315: rule schema-sensitive-field-exposed on tests\fixtures\v315\sensitive.</summary>
/// <remarks>Every line that must report ends with "// FIRE", and the findings of a unit must be exactly those lines. Category
/// v315marks.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The rule through the engine.</summary>
  [TestFixture]
  [Category('v315marks')]
  TDLV315MarksRuleTest = class
  strict private
    FDir: string;
    procedure Repo(const pArgs: TArray<string>);
    function Lint(const pArgs: TArray<string>; const pUnit: string; out pTexts: string): string;
    function LintAll(const pMore: TArray<string>; const pUnit: string; out pTexts: string): string;
  public
    /// <summary>Builds the project with its repository and two marks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>R1: log, file, list and JSON; a mask, a length, a comparison and a field without a mark are silent.</summary>
    [Test]
    [TestCase('FieldByName', 'uExposed')]
    [TestCase('persistent field', 'uPatients')]
    procedure MarkedLinesOnly(const pUnit: string);
    /// <summary>R2: the message names the field, the kind and the place.</summary>
    [Test] procedure Messages;
    /// <summary>R3: the rule is off unless it is asked for.</summary>
    [Test] procedure OffByDefault;
    /// <summary>R4: without a mark, and in a schema 14 repository, nothing is reported.</summary>
    [Test] procedure SilentWithoutMarks;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine;

const
  AREA = 'v315rule';
  FIXTURE = 'tests\fixtures\v315\sensitive';
  MARK = '// FIRE';
  RULE = 'schema-sensitive-field-exposed';
  REPO_NAME = 'P.dlrepo';
  DB = '_D-RAG\P.sqlite';

procedure TDLV315MarksRuleTest.Repo(const pArgs: TArray<string>);
var
  VRun: TDLRunResult;
begin
  VRun := TDLEngine.Run(TArray<string>.Create('repo') + pArgs + ['--repo', TPath.Combine(FDir, REPO_NAME)], FDir);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
end;

function TDLV315MarksRuleTest.Lint(const pArgs: TArray<string>; const pUnit: string; out pTexts: string): string;
var
  VRun: TDLRunResult;
  VDoc, VItem: TJSONValue;
begin
  Result := '';
  pTexts := '';
  VRun := TDLEngine.Run(pArgs + ['--db', TPath.Combine(FDir, DB), '--json', '--library-db', 'none', '--config', TPath.Combine(FDir, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules')], FDir);
  VDoc := TJSONObject.ParseJSONValue(VRun.StdOut);
  try
    Assert.IsTrue(VDoc is TJSONArray, VRun.Both);
    for VItem in TJSONArray(VDoc) do
      if (VItem.GetValue<string>('rule') = RULE) and SameText(ExtractFileName(VItem.GetValue<string>('file_path')), pUnit + '.pas') then
      begin
        Result := Trim(Format('%s %.4d', [Result, VItem.GetValue<Integer>('start_line')]));
        pTexts := pTexts + VItem.GetValue<string>('message') + sLineBreak;
      end;
  finally
    VDoc.Free;
  end;
end;

function TDLV315MarksRuleTest.LintAll(const pMore: TArray<string>; const pUnit: string; out pTexts: string): string;
begin
  Result := Lint(TArray<string>.Create('lint-all', '--quiet') + pMore, pUnit, pTexts);
end;

procedure TDLV315MarksRuleTest.SetupFixture;
var
  VFile: string;
  VRun: TDLRunResult;
begin
  FDir := TDLWorkDir.New(AREA);
  for VFile in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do
    TFile.Copy(VFile, TPath.Combine(FDir, ExtractFileName(VFile)));
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, '_D-RAG\drag-lint-project.json'), '{"fieldRepository": "' + REPO_NAME + '"}', TEncoding.ASCII);
  Repo(['init']);
  Repo(['seed-fb', '--ddl', TPath.Combine(FDir, 'db.ddl'), '--apply']);
  Repo(['sensitive', '--set', 'PATIENT.FULL_NAME=personal', '--set', 'PATIENT.DIAGNOSIS=health']);
  VRun := TDLEngine.Run(['index', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', TPath.Combine(FDir, DB)], FDir);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FDir, DB)), VRun.Both);
end;

procedure TDLV315MarksRuleTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV315MarksRuleTest.MarkedLinesOnly(const pUnit: string);
var
  VLines: TArray<string>;
  VWant, VTexts: string;
  VI: Integer;
begin
  // positive-control: schema-sensitive-field-exposed
  VLines := TFile.ReadAllLines(TPath.Combine(FDir, pUnit + '.pas'));
  VWant := '';
  for VI := 0 to High(VLines) do
    if VLines[VI].EndsWith(MARK) then
      VWant := Trim(Format('%s %.4d', [VWant, VI + 1]));
  Assert.AreNotEqual('', VWant);
  Assert.AreEqual(VWant, LintAll(['--enable', RULE], pUnit, VTexts), 'lint-all: ' + VTexts);
  Assert.AreEqual(VWant, Lint(['lint', TPath.Combine(FDir, pUnit + '.pas'), '--rule', RULE], pUnit, VTexts), 'lint: ' + VTexts);
end;

procedure TDLV315MarksRuleTest.Messages;
var
  VTexts: string;
begin
  LintAll(['--enable', RULE], 'uExposed', VTexts);
  Assert.Contains(VTexts, 'PATIENT.FULL_NAME is marked as sensitive (personal) in the field repository, and its value goes into a log');
  Assert.Contains(VTexts, 'PATIENT.FULL_NAME is marked as sensitive (personal) in the field repository, and its value goes into a text file or the console');
  Assert.Contains(VTexts, 'PATIENT.DIAGNOSIS is marked as sensitive (health) in the field repository, and its value goes into a list on the screen');
  Assert.Contains(VTexts, 'PATIENT.DIAGNOSIS is marked as sensitive (health) in the field repository, and its value goes into JSON');
end;

procedure TDLV315MarksRuleTest.OffByDefault;
var
  VTexts: string;
begin
  Assert.AreEqual('', LintAll([], 'uExposed', VTexts));
end;

procedure TDLV315MarksRuleTest.SilentWithoutMarks;
var
  VFile, VKept, VTexts: string;
begin
  VFile := TPath.Combine(FDir, REPO_NAME);
  VKept := VFile + '.kept';
  TFile.Copy(VFile, VKept, True);
  try
    Repo(['sensitive', '--set', 'PATIENT.FULL_NAME=none', '--set', 'PATIENT.DIAGNOSIS=none']);
    Assert.AreEqual('', LintAll(['--enable', RULE], 'uExposed', VTexts), 'no mark');
    Repo(['migrate', '--undo', '--apply']);
    Assert.AreEqual('', LintAll(['--enable', RULE], 'uExposed', VTexts), 'schema 14');
  finally
    TFile.Copy(VKept, VFile, True);
  end;
  Assert.AreNotEqual('', LintAll(['--enable', RULE], 'uExposed', VTexts), 'control');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315MarksRuleTest);

end.
