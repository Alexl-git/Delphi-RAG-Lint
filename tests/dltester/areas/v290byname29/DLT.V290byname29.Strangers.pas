unit DLT.V290byname29.Strangers;

/// <summary>2.9 BYNAME29. Small projects, each linted alone and with a unit that nobody uses and that declares one of its
/// names as something else. The findings must be the same, and they must be those the first line of the project names.</summary>
/// <remarks>One folder per case under fixture: app has the project (first line '// rule: N', N the number of findings),
/// stranger the unit nobody uses. Category v290byname29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Runs every folder of fixture.</summary>
  [TestFixture]
  [Category('v290byname29')]
  TDLTV290StrangersTest = class
  public
    /// <summary>The findings with the stranger are those without it.</summary>
    [Test] procedure AStrangerChangesNothing;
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
  LIBRARY_UNITS = 'tests\fixtures\v280examples28\library';
  LIBRARY_DB = 'lib\library.sqlite';
  MAIN_FILE = 'app\Main.pas';

{ The number of findings of the rule in the project made of the folders. }
function Findings(const pFx: TC4Fx; const pCase, pRule, pName: string; const pFolders: TArray<string>): Integer;
begin
  for var Folder: string in pFolders do
    if TDirectory.Exists(TPath.Combine(TDLPaths.RepoRoot, FIXTURE + '\' + pCase + '\' + Folder)) then
      pFx.CopyFixture(FIXTURE + '\' + pCase + '\' + Folder, pCase + '\' + pName + '\src');
  var Db: string:= pFx.P(pCase + '\' + pName + '\app.sqlite');
  pFx.Run(['index', pFx.P(pCase + '\' + pName + '\src'), '--db', Db, '--library-db', pFx.P(LIBRARY_DB)]);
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
    Fx.CopyFixture(LIBRARY_UNITS, 'library');
    ForceDirectories(Fx.P('lib'));
    Fx.Run(['index', Fx.P('library'), '--db', Fx.P(LIBRARY_DB), '--library-db', 'none']);
    for var Folder: string in Cases do
    begin
      var Name: string:= ExtractFileName(Folder);
      var Head: TMatch:= TRegEx.Match(TFile.ReadAllText(TPath.Combine(Folder, MAIN_FILE)), '^// ([\w-]+): (\d+)');
      Assert.IsTrue(Head.Success, Name + ': the first line does not say "// rule: number"');
      var Rule: string:= Head.Groups[1].Value;
      var Alone: Integer:= Findings(Fx, Name, Rule, 'alone', ['app']);
      var Company: Integer:= Findings(Fx, Name, Rule, 'company', ['app', 'stranger']);
      if (Alone <> Head.Groups[2].Value.ToInteger) or (Company <> Alone) then
        Faults.Add(Format('%s: %s reports %d alone and %d with the stranger, expected %s', [Name, Rule, Alone, Company, Head.Groups[2].Value]));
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
