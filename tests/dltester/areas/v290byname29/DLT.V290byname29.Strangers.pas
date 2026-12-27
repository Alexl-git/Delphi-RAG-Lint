unit DLT.V290byname29.Strangers;

/// <summary>2.9 BYNAME29. Small projects, each linted with a unit that nobody uses and that declares one of its names as
/// something else. The findings must be those the first line of the project names.</summary>
/// <remarks>One folder per case under fixture: app has the project (first line '// rule: N', N the number of findings),
/// stranger the unit nobody uses. The cases under fixture-fix name a rule whose fix changes Main.pas. Category v290byname29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Runs every folder of fixture.</summary>
  [TestFixture]
  [Category('v290byname29')]
  TDLTV290StrangersTest = class
  public
    /// <summary>The findings with the stranger are those the project names.</summary>
    /// <remarks>Only a case that fails is linted without the stranger as well: the message says whether the stranger is the reason.</remarks>
    [Test] procedure AStrangerChangesNothing;
    /// <summary>A fix that is written without the stranger is written with it.</summary>
    [Test] procedure AStrangerKeepsTheFix;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  DLT.Paths,
  DLT.T2c4.Common;

const
  AREA = 'v290byname29';
  FIXTURE = 'tests\dltester\areas\v290byname29\fixture';
  FIX_FIXTURE = 'tests\dltester\areas\v290byname29\fixture-fix';
  LIBRARY_UNITS = 'tests\fixtures\v280examples28\library';
  LIBRARY_DB = 'lib\library.sqlite';
  MAIN_FILE = 'app\Main.pas';

procedure IndexLibrary(const pFx: TC4Fx);
begin
  pFx.CopyFixture(LIBRARY_UNITS, 'library');
  ForceDirectories(pFx.P('lib'));
  pFx.Run(['index', pFx.P('library'), '--db', pFx.P(LIBRARY_DB), '--library-db', 'none']);
end;

{ Copies the folders of a case into a project of its own and indexes it; the path of the index. }
function IndexCase(const pFx: TC4Fx; const pFixture, pCase, pName: string; const pFolders: TArray<string>): string;
begin
  for var Folder: string in pFolders do
    if TDirectory.Exists(TPath.Combine(TDLPaths.RepoRoot, pFixture + '\' + pCase + '\' + Folder)) then
      pFx.CopyFixture(pFixture + '\' + pCase + '\' + Folder, pCase + '\' + pName + '\src');
  Result:= pFx.P(pCase + '\' + pName + '\app.sqlite');
  pFx.Run(['index', pFx.P(pCase + '\' + pName + '\src'), '--db', Result, '--library-db', pFx.P(LIBRARY_DB)]);
end;

{ Main.pas after the fixes of the rule, in the project made of the folders. }
function Fixed(const pFx: TC4Fx; const pCase, pRule, pName: string; const pFolders: TArray<string>): string;
begin
  var Db: string:= IndexCase(pFx, FIX_FIXTURE, pCase, pName, pFolders);
  var Source: string:= pFx.P(pCase + '\' + pName + '\src\Main.pas');
  pFx.Run(['lint', Source, '--db', Db, '--library-db', pFx.P(LIBRARY_DB), '--rule', pRule, '--fix', '--fix-rule', pRule, '--apply', '--no-compile-gate']);
  Result:= TFile.ReadAllText(Source);
end;

{ The number of findings of the rule in the project made of the folders. }
function Findings(const pFx: TC4Fx; const pCase, pRule, pName: string; const pFolders: TArray<string>): Integer;
begin
  var Db: string:= IndexCase(pFx, FIXTURE, pCase, pName, pFolders);
  var Text: string:= pFx.Run(['lint-all', '--db', Db, '--library-db', pFx.P(LIBRARY_DB), '--rule', pRule, '--json']).Out;
  Result:= TRegEx.Matches(Text, '"rule(?:_id)?"\s*:\s*"' + TRegEx.Escape(pRule) + '"').Count;
end;

procedure TDLTV290StrangersTest.AStrangerChangesNothing;
begin
  var Faults: TStringList:= TStringList.Create;
  var Fx: TC4Fx:= TC4Fx.Create(AREA);
  try
    var Cases: TArray<string>:= TDirectory.GetDirectories(TPath.Combine(TDLPaths.RepoRoot, FIXTURE));
    Assert.IsTrue(Length(Cases) > 0, 'no case found');
    IndexLibrary(Fx);
    for var Folder: string in Cases do
    begin
      var Name: string:= ExtractFileName(Folder);
      var Head: TMatch:= TRegEx.Match(TFile.ReadAllText(TPath.Combine(Folder, MAIN_FILE)), '^// ([\w-]+): (\d+)');
      Assert.IsTrue(Head.Success, Name + ': the first line does not say "// rule: number"');
      var Rule: string:= Head.Groups[1].Value;
      var Company: Integer:= Findings(Fx, Name, Rule, 'company', ['app', 'stranger']);
      if Company <> Head.Groups[2].Value.ToInteger then
        Faults.Add(Format('%s: %s reports %d alone and %d with the stranger, expected %s',
          [Name, Rule, Findings(Fx, Name, Rule, 'alone', ['app']), Company, Head.Groups[2].Value]));
    end;
    Assert.AreEqual('', Faults.Text);
  finally
    Fx.Free;
    Faults.Free;
  end;
end;

procedure TDLTV290StrangersTest.AStrangerKeepsTheFix;
begin
  var Faults: TStringList:= TStringList.Create;
  var Fx: TC4Fx:= TC4Fx.Create(AREA);
  try
    var Cases: TArray<string>:= TDirectory.GetDirectories(TPath.Combine(TDLPaths.RepoRoot, FIX_FIXTURE));
    Assert.IsTrue(Length(Cases) > 0, 'no case found');
    IndexLibrary(Fx);
    for var Folder: string in Cases do
    begin
      var Name: string:= ExtractFileName(Folder);
      var Before: string:= TFile.ReadAllText(TPath.Combine(Folder, MAIN_FILE));
      var Head: TMatch:= TRegEx.Match(Before, '^// ([\w-]+)');
      Assert.IsTrue(Head.Success, Name + ': the first line does not name a rule');
      var Alone: string:= Fixed(Fx, Name, Head.Groups[1].Value, 'alone', ['app']);
      if Alone = Before then Faults.Add(Name + ': no fix without the stranger');
      if Fixed(Fx, Name, Head.Groups[1].Value, 'company', ['app', 'stranger']) <> Alone then Faults.Add(Name + ': the stranger changes the fix');
    end;
    Assert.AreEqual('', Faults.Text);
  finally
    Fx.Free;
    Faults.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290StrangersTest);

end.
