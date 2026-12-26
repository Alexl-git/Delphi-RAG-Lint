unit DLT.V171usessuffix.ScopeOrder;

/// <summary>1.71 lane USESSUFFIX: `uses Classes` with both System.Classes.pas and Other.Classes.pas indexed binds
/// through the unit scope names (DCC_Namespace) the indexed projects declare, in their order, and stays unresolved
/// when those names do not decide.</summary>
/// <remarks>Spawns the engine on three scratch trees: one project, two projects whose lists differ, no .dproj.
/// X* = the contract (RED before the lane); C* = controls that stay unresolved; P* = a name equality and a unique
/// last segment, bound before and after. Category v171usessuffix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>unit_uses.target_file_id of bare names that several dotted units carry.</summary>
  [TestFixture]
  [Category('v171usessuffix')]
  TDLV171ScopeOrderTest = class
  strict private
    FFx: TC4Fx;
    procedure IndexTree(const pTree, pScopes, pSecondScopes: string);
    function Target(const pTree, pUsed: string): string;
  public
    /// <summary>Writes and indexes the three trees.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One used name in one tree: the file it binds to, or UNRESOLVED.</summary>
    /// <param name="pTree">one = one project; two = two projects; none = no .dproj.</param>
    /// <param name="pUsed">The bare name Consumer.pas uses.</param>
    /// <param name="pExpect">File name of the target, or UNRESOLVED.</param>
    [Test]
    [TestCase('P1_ExactNameWins', 'one,Plain,Plain.pas')]
    [TestCase('P2_UniqueSegmentStillBinds', 'one,Beta,Ns.Beta.pas')]
    [TestCase('X1_FirstListedScopeWins', 'one,Gamma,Zed.Gamma.pas')]
    [TestCase('X2_DottedScope', 'one,Kappa,Zed.Sub.Kappa.pas')]
    [TestCase('X3_OnlyOneCandidateListed', 'one,Delta,Ns.Delta.pas')]
    [TestCase('C1_NoListedScopeHasIt', 'one,Omega,UNRESOLVED')]
    [TestCase('X6_ListedGuiScope', 'one,Widget,Vcl.Widget.pas')]
    [TestCase('X7_ListedGuiScopeFirst', 'one,Mixed,Vcl.Mixed.pas')]
    [TestCase('C2_GuiScopeNotInEveryList', 'two,Widget,UNRESOLVED')]
    [TestCase('C3_GuiScopeNeverInferred', 'none,Widget,UNRESOLVED')]
    [TestCase('C4_ProjectsDisagree', 'two,Gamma,UNRESOLVED')]
    [TestCase('X4_ProjectWithoutTheUnitHasNoVote', 'two,Kappa,Zed.Sub.Kappa.pas')]
    [TestCase('X5_ProjectsAgree', 'two,Delta,Ns.Delta.pas')]
    [TestCase('C5_NoScopeNamesKnown', 'none,Gamma,UNRESOLVED')]
    procedure S1(const pTree, pUsed, pExpect: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs13.Common;

const
  TREE_ONE     = 'one';
  TREE_TWO     = 'two';
  TREE_NONE    = 'none';
  SCOPES_FIRST = 'Vcl;Zed;Ns;Zed.Sub;$(DCC_Namespace)';
  SCOPES_OTHER = 'Ns;Zed;$(DCC_Namespace)';
  UNRESOLVED   = 'UNRESOLVED';
  DB_EXT       = '.sqlite';
  UNIT_NAMES: array[0..14] of string = ('Plain', 'Ns.Plain', 'Ns.Beta', 'Ns.Gamma', 'Zed.Gamma', 'Aaa.Kappa',
    'Zed.Sub.Kappa', 'Ns.Delta', 'Aaa.Delta', 'Aaa.Omega', 'Bbb.Omega', 'Vcl.Widget', 'FMX.Widget', 'Vcl.Mixed',
    'Ns.Mixed');
  STUB_TEXT     = 'unit %s;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  CONSUMER_TEXT = 'unit Consumer;'#13#10'interface'#13#10 +
                  'uses Plain, Beta, Gamma, Kappa, Delta, Omega, Widget, Mixed;'#13#10'implementation'#13#10'end.'#13#10;
  PROGRAM_TEXT  = 'program %s;'#13#10'begin'#13#10'end.'#13#10;
  DPROJ_TEXT    = '<Project><PropertyGroup><DCC_Namespace>%s</DCC_Namespace></PropertyGroup></Project>';
  TARGET_SQL    = 'SELECT COALESCE(f.path, ''' + UNRESOLVED + ''') FROM unit_uses u LEFT JOIN files f ' +
                  'ON f.id = u.target_file_id WHERE u.unit_name = ''%s''';

procedure WriteProject(const pDir, pName, pScopes: string);
begin
  TFile.WriteAllText(TPath.Combine(pDir, pName + '.dpr'), Format(PROGRAM_TEXT, [pName]), TEncoding.ASCII);
  if pScopes <> '' then
    TFile.WriteAllText(TPath.Combine(pDir, pName + '.dproj'), Format(DPROJ_TEXT, [pScopes]), TEncoding.ASCII);
end;

procedure TDLV171ScopeOrderTest.IndexTree(const pTree, pScopes, pSecondScopes: string);
begin
  var Dir: string:= FFx.P(pTree);
  TDirectory.CreateDirectory(Dir);
  for var N: string in UNIT_NAMES do
    TFile.WriteAllText(TPath.Combine(Dir, N + '.pas'), Format(STUB_TEXT, [N]), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'Consumer.pas'), CONSUMER_TEXT, TEncoding.ASCII);
  WriteProject(Dir, 'AppOne', pScopes);
  if pSecondScopes <> '' then WriteProject(Dir, 'AppTwo', pSecondScopes);
  var R: TDLProcResult:= TT3.Go(FFx, ['index', Dir, '--db', FFx.P(pTree + DB_EXT)]);
  Assert.AreEqual(0, R.ExitCode, pTree + ': index: ' + R.Both);
end;

function TDLV171ScopeOrderTest.Target(const pTree, pUsed: string): string;
begin
  var Rows: TArray<TArray<string>>:= TT4s13Sqlite.Query(FFx.P(pTree + DB_EXT), Format(TARGET_SQL, [pUsed]));
  Assert.AreEqual(1, Integer(Length(Rows)), 'unit_uses rows of ' + pUsed);
  Result:= ExtractFileName(Rows[0][0]);
end;

procedure TDLV171ScopeOrderTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v171usessuffix');
  IndexTree(TREE_ONE, SCOPES_FIRST, '');
  IndexTree(TREE_TWO, SCOPES_FIRST, SCOPES_OTHER);
  IndexTree(TREE_NONE, '', '');
end;

procedure TDLV171ScopeOrderTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV171ScopeOrderTest.S1(const pTree, pUsed, pExpect: string);
begin
  Assert.AreEqual(pExpect, Target(pTree, pUsed), pTree + ': uses ' + pUsed);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171ScopeOrderTest);

end.