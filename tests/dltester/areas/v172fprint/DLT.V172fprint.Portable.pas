unit DLT.V172fprint.Portable;

/// <summary>Portable finding fingerprints (1.72): a baseline written in one checkout holds the findings of another checkout of the
/// same project, two findings never share a fingerprint, a version 1 baseline keeps working, and SARIF carries the fingerprint.</summary>
/// <remarks>The same small project is written into two folders of different depth and indexed in each. Two layouts: a repository
/// (a .git folder above the project) and a project folder under no version control. The version 1 recipe is spelled out HERE,
/// not taken from the engine, so a change of the engine's v1 reader turns the test red. Category v172fprint.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Two copies of one project, linted with each other's baseline.</summary>
  [TestFixture]
  [Category('v172fprint')]
  TDLV172PortableFingerprintTest = class
  strict private
    FDir: string;
    FOne: string;
    FTwo: string;
    function LintAll(const pProject: string; const pExtra: TArray<string>): string;
    function CountOf(const pProject: string; const pExtra: TArray<string>): Integer;
    function SarifPrints(const pProject: string; const pExtra: TArray<string>): TArray<string>;
    function MakeProject(const pRoot: string; pRepository: Boolean): string;
    procedure MakeBoth(pRepository: Boolean);
    function Version1File(const pProject: string): string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A baseline written in the first folder leaves no finding in the second; without it there are findings.</summary>
    /// <param name="pRepository">True: a .git folder above the project; False: no version control.</param>
    [Test]
    [TestCase('repository', 'True')]
    [TestCase('project folder', 'False')]
    procedure BaselineOfOneFolderHoldsTheOther(pRepository: Boolean);
    /// <summary>The SARIF fingerprints of the two folders are the same list, one per result.</summary>
    /// <param name="pRepository">As above.</param>
    [Test]
    [TestCase('repository', 'True')]
    [TestCase('project folder', 'False')]
    procedure SarifFingerprintsAgree(pRepository: Boolean);
    /// <summary>Equal rule and equal line text, twice in one unit and in two units of the same name: all fingerprints differ.</summary>
    [Test] procedure TwoFindingsNeverShareOne;
    /// <summary>The baseline is version 2, its root is relative, and a finding added in the second folder is still reported.</summary>
    [Test] procedure NewFindingIsStillReported;
    /// <summary>`lint FILE` without an index, under no version control, honours the baseline lint-all wrote.</summary>
    [Test] procedure LintFileWithoutIndexHonoursTheBaseline;
    /// <summary>The fingerprint of a finding in SARIF is the same with and without --baseline.</summary>
    [Test] procedure BaselineDoesNotRenumberSarif;
    /// <summary>A version 1 file still holds the findings of its own folder, and still none of another folder.</summary>
    [Test] procedure Version1BaselineStillWorks;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.Hash,
  System.Generics.Collections,
  DLT.WorkDir,
  DLT.Engine;

const
  PROJECT = 'App';
  UNIT_SAME = 'uSame';
  PARTIAL_KEY = 'dragLintFinding/v2';
  BASE = 'base.json';
  { the findings live in two units of ONE name in two folders, two per unit, with the same line text }
  EXPECTED_MIN = 4;
  ROUTINES_BEFORE = 2;
  ROUTINES_AFTER = 3;

function Db(const pProject: string): string;
begin
  Result:= TPath.Combine(pProject, '_D-RAG\' + PROJECT + '.sqlite');
end;

procedure PutUnit(const pDir: string; pRoutines: Integer);
begin
  TDirectory.CreateDirectory(pDir);
  var Text: string:= 'unit ' + UNIT_SAME + ';'#13#10'interface'#13#10'implementation'#13#10;
  for var Index: Integer:= 1 to pRoutines do
    Text:= Text + 'procedure P' + Index.ToString + ';'#13#10'begin'#13#10'  try'#13#10'    P' + Index.ToString +
      ';'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10;
  TFile.WriteAllText(TPath.Combine(pDir, UNIT_SAME + '.pas'), Text + 'end.'#13#10, TEncoding.ASCII);
end;

procedure TDLV172PortableFingerprintTest.Setup;
begin
  FDir:= TDLWorkDir.New('v172fprint');
end;

procedure TDLV172PortableFingerprintTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

{ Writes and indexes the project; returns its folder (pRoot\app). }
function TDLV172PortableFingerprintTest.MakeProject(const pRoot: string; pRepository: Boolean): string;
begin
  Result:= TPath.Combine(pRoot, 'app');
  TDirectory.CreateDirectory(TPath.Combine(Result, '_D-RAG'));
  if pRepository then
    TDirectory.CreateDirectory(TPath.Combine(pRoot, '.git'));
  TFile.WriteAllText(TPath.Combine(Result, PROJECT + '.dproj'),
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"></Project>'#13#10, TEncoding.ASCII);
  PutUnit(TPath.Combine(Result, 'src\a'), ROUTINES_BEFORE);
  PutUnit(TPath.Combine(Result, 'src\b'), ROUTINES_BEFORE);
  TDLEngine.Run(['index', TPath.Combine(Result, 'src'), '--db', Db(Result)], FDir);
  Assert.IsTrue(TFile.Exists(Db(Result)), 'setup: no index');
end;

procedure TDLV172PortableFingerprintTest.MakeBoth(pRepository: Boolean);
begin
  FOne:= MakeProject(TPath.Combine(FDir, 'one'), pRepository);
  FTwo:= MakeProject(TPath.Combine(FDir, 'deeper\down\two'), pRepository);
end;

function TDLV172PortableFingerprintTest.LintAll(const pProject: string; const pExtra: TArray<string>): string;
begin
  Result:= TDLEngine.Run(TArray<string>.Create('lint-all', '--db', Db(pProject), '--library-db', 'none', '--quiet') + pExtra, FDir).StdOut;
end;

function JsonCount(const pJson: string): Integer;
begin
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Root is TJSONArray, 'no JSON array: ' + pJson);
    Result:= TJSONArray(Root).Count;
  finally
    Root.Free;
  end;
end;

function TDLV172PortableFingerprintTest.CountOf(const pProject: string; const pExtra: TArray<string>): Integer;
begin
  Result:= JsonCount(LintAll(pProject, pExtra + ['--json']));
end;

{ The fingerprint of every SARIF result, sorted; '' for a result without one. }
function TDLV172PortableFingerprintTest.SarifPrints(const pProject: string; const pExtra: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var Text: string:= LintAll(pProject, pExtra + ['--format', 'sarif']);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Text);
  try
    Assert.IsTrue(Root is TJSONObject, 'no SARIF document: ' + Text);
    for var Item: TJSONValue in Root.GetValue<TJSONArray>('runs[0].results') do
    begin
      var Partial: TJSONValue:= TJSONObject(Item).GetValue('partialFingerprints');
      Result:= Result + [if Partial = nil then '' else TJSONObject(Partial).GetValue(PARTIAL_KEY).Value];
    end;
  finally
    Root.Free;
  end;
  TArray.Sort<string>(Result);
end;

{ A version 1 baseline of the project's findings: SHA-256 of rule | full path, lower case | trimmed line text (+ #0 + ordinal). }
function TDLV172PortableFingerprintTest.Version1File(const pProject: string): string;
begin
  var Prints: TJSONArray:= TJSONArray.Create;
  var Root: TJSONObject:= TJSONObject.Create;
  var Seen: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Found: TJSONValue:= TJSONObject.ParseJSONValue(LintAll(pProject, ['--json']));
  try
    Root.AddPair('version', TJSONNumber.Create(1));
    Root.AddPair('fingerprints', Prints);
    for var Item: TJSONValue in Found as TJSONArray do
    begin
      var FileName: string:= Item.GetValue<string>('file_path');
      var Lines: TArray<string>:= TFile.ReadAllLines(FileName);
      var Line: Integer:= Item.GetValue<Integer>('start_line');
      var LineText: string:= if InRange(Line, 1, Length(Lines)) then Trim(Lines[Line - 1]) else '';
      var Key: string:= LowerCase(Item.GetValue<string>('rule')) + '|' + LowerCase(FileName.Replace('/', '\')) + '|' + LineText;
      var Nth: Integer;
      if not Seen.TryGetValue(Key, Nth) then Nth:= 0;
      Seen.AddOrSetValue(Key, Nth + 1);
      Prints.Add(THashSHA2.GetHashString(Key + (if Nth = 0 then '' else #0 + Nth.ToString)));
    end;
    Result:= TPath.Combine(FDir, 'v1.json');
    TFile.WriteAllText(Result, Root.ToJSON, TEncoding.ASCII);
  finally
    Found.Free;
    Seen.Free;
    Root.Free;
  end;
end;

procedure TDLV172PortableFingerprintTest.BaselineOfOneFolderHoldsTheOther(pRepository: Boolean);
begin
  MakeBoth(pRepository);
  LintAll(FOne, ['--write-baseline', BASE]);
  Assert.IsTrue(CountOf(FTwo, []) >= EXPECTED_MIN, 'control: the second folder has findings');
  Assert.AreEqual(0, CountOf(FOne, ['--baseline', BASE]), 'the folder it was written in');
  Assert.AreEqual(0, CountOf(FTwo, ['--baseline', BASE]), 'the other folder');
end;

procedure TDLV172PortableFingerprintTest.SarifFingerprintsAgree(pRepository: Boolean);
begin
  MakeBoth(pRepository);
  var One: TArray<string>:= SarifPrints(FOne, []);
  Assert.AreEqual(CountOf(FOne, []), Integer(Length(One)), 'one fingerprint per finding');
  Assert.AreNotEqual('', One[0], 'a result has no fingerprint');
  Assert.AreEqual(string.Join(#10, One), string.Join(#10, SarifPrints(FTwo, [])));
end;

procedure TDLV172PortableFingerprintTest.TwoFindingsNeverShareOne;
begin
  MakeBoth(True);
  var Prints: TArray<string>:= SarifPrints(FOne, []);
  Assert.IsTrue(Length(Prints) >= EXPECTED_MIN, 'control: findings');
  Assert.AreNotEqual('', Prints[0], 'a result has no fingerprint');
  for var Index: Integer:= 1 to High(Prints) do
    Assert.AreNotEqual(Prints[Index - 1], Prints[Index], 'two findings share a fingerprint');
end;

procedure TDLV172PortableFingerprintTest.NewFindingIsStillReported;
begin
  MakeBoth(True);
  var InTree: string:= TPath.Combine(FOne, '_D-RAG\lint-baseline.json');
  LintAll(FOne, ['--write-baseline', InTree]);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(InTree, TEncoding.UTF8));
  try
    Assert.AreEqual(2, Root.GetValue<Integer>('version'), 'file version');
    Assert.AreEqual('../..', Root.GetValue<string>('root'), 'the root, relative to the baseline');
  finally
    Root.Free;
  end;
  Assert.AreEqual(0, CountOf(FTwo, ['--baseline', InTree]), 'control: nothing new yet');
  PutUnit(TPath.Combine(FTwo, 'src\b'), ROUTINES_AFTER);
  TDLEngine.Run(['index', TPath.Combine(FTwo, 'src'), '--db', Db(FTwo)], FDir);
  Assert.IsTrue(CountOf(FTwo, ['--baseline', InTree]) > 0, 'the added finding');
end;

procedure TDLV172PortableFingerprintTest.LintFileWithoutIndexHonoursTheBaseline;
begin
  MakeBoth(False);
  LintAll(FOne, ['--write-baseline', BASE]);
  var Args: TArray<string>:= ['lint', TPath.Combine(FOne, 'src\a\' + UNIT_SAME + '.pas'), '--rule', 'empty-except', '--json'];
  Assert.IsTrue(JsonCount(TDLEngine.Run(Args, FDir).StdOut) > 0, 'control: lint FILE has findings');
  Assert.AreEqual(0, JsonCount(TDLEngine.Run(Args + ['--baseline', BASE], FDir).StdOut));
end;

procedure TDLV172PortableFingerprintTest.BaselineDoesNotRenumberSarif;
begin
  FOne:= MakeProject(TPath.Combine(FDir, 'one'), True);
  LintAll(FOne, ['--write-baseline', BASE]);
  PutUnit(TPath.Combine(FOne, 'src\a'), ROUTINES_AFTER);
  TDLEngine.Run(['index', TPath.Combine(FOne, 'src'), '--db', Db(FOne)], FDir);
  var All: string:= string.Join(#10, SarifPrints(FOne, []));
  var Known: string:= TFile.ReadAllText(TPath.Combine(FDir, BASE), TEncoding.UTF8);
  var Fresh: TArray<string>:= SarifPrints(FOne, ['--baseline', BASE]);
  Assert.IsTrue(Length(Fresh) > 0, 'control: something new');
  for var Print: string in Fresh do
  begin
    Assert.AreNotEqual('', Print, 'a result has no fingerprint');
    Assert.Contains(All, Print);
    Assert.DoesNotContain(Known, Print);
  end;
end;

procedure TDLV172PortableFingerprintTest.Version1BaselineStillWorks;
begin
  MakeBoth(True);
  var Old: string:= Version1File(FOne);
  Assert.IsTrue(CountOf(FOne, []) >= EXPECTED_MIN, 'control: findings');
  Assert.AreEqual(0, CountOf(FOne, ['--baseline', Old]), 'its own folder');
  Assert.AreEqual(CountOf(FTwo, []), CountOf(FTwo, ['--baseline', Old]), 'another folder: as before, nothing');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV172PortableFingerprintTest);

end.