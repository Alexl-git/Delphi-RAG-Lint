unit DLT.V230specgen23.Rules;

/// <summary>2.3 lane SPECGEN23: two false positives of the OFF-by-default structure rules. (1) speculative-generality is
/// silent for an interface that descends from a project interface whose implementing classes are more than its one
/// heir (an ORM contract / DI / mock seam) and for an interface a Spring4D container registers or resolves; a private
/// one-implementor interface still fires. (2) instability is silent for a TForm / TFrame / TDataModule descendant (a leaf
/// by definition); a plain class with I = 83 % still fires.</summary>
/// <remarks>One fixture project is written to a scratch folder, indexed with the platform library (read only) and linted
/// with lint-all --rule. Category v230specgen23.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be indexed.</summary>
  ESgSetup = class(Exception);

  /// <summary>speculative-generality and instability false positives.</summary>
  [TestFixture]
  [Category('v230specgen23')]
  TDLV230SpecGenRules = class
  strict private
    FWork, FDb, FSetupError: string;
    function Fires(const pRule, pName: string): Boolean;
  public
    /// <summary>Writes and indexes the fixture project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>An interface that descends from a root interface with another implementor family is silent.</summary>
    [Test] procedure FamilyInterfaceSilent;
    /// <summary>An interface registered through the Spring4D container is silent.</summary>
    [Test] procedure ContainerRegisteredInterfaceSilent;
    /// <summary>Positive control: a private one-implementor interface with no container still fires.</summary>
    [Test] procedure PrivateInterfaceFires;
    /// <summary>A TForm descendant with I = 100 % is not reported as unstable.</summary>
    [Test] procedure LeafFormSilent;
    /// <summary>Positive control: a non-form class with I = 83 % still fires.</summary>
    [Test] procedure PlainClassFires;
  end;

implementation

uses
  System.IOUtils,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  PROG = 'SgFx';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 SPECGEN23: the platform library DB lives at this fixed machine path; read only
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  DPR =
    'program SgFx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  SgCases in ''SgCases.pas'';'#10 +
    'begin'#10'  RunAll;'#10'end.'#10;
  CASES =
    'unit SgCases;'#10 +
    'interface'#10 +
    'uses System.SysUtils, Vcl.Forms, Spring.Container;'#10 +
    'type'#10 +
    '  IRootObj = interface'#10 +
    '    [''{0D5E3B9A-7A51-4C55-9C0B-3B8D1B6C2A01}'']'#10 +
    '  end;'#10 +
    '  IMemo = interface(IRootObj)'#10 +
    '    [''{0D5E3B9A-7A51-4C55-9C0B-3B8D1B6C2A02}'']'#10 +
    '  end;'#10 +
    '  IOther = interface(IRootObj)'#10 +
    '    [''{0D5E3B9A-7A51-4C55-9C0B-3B8D1B6C2A03}'']'#10 +
    '  end;'#10 +
    '  TMemoImpl = class(TInterfacedObject, IMemo)'#10 +
    '  end;'#10 +
    '  TOtherA = class(TInterfacedObject, IOther)'#10 +
    '  end;'#10 +
    '  TOtherB = class(TInterfacedObject, IOther)'#10 +
    '  end;'#10 +
    '  IPrivate = interface'#10 +
    '    [''{0D5E3B9A-7A51-4C55-9C0B-3B8D1B6C2A04}'']'#10 +
    '  end;'#10 +
    '  TPrivateImpl = class(TInterfacedObject, IPrivate)'#10 +
    '  end;'#10 +
    '  IReg = interface'#10 +
    '    [''{0D5E3B9A-7A51-4C55-9C0B-3B8D1B6C2A05}'']'#10 +
    '  end;'#10 +
    '  TRegImpl = class(TInterfacedObject, IReg)'#10 +
    '  end;'#10 +
    '  TD1 = class'#10 +
    '  end;'#10 +
    '  TD2 = class'#10 +
    '  end;'#10 +
    '  TD3 = class'#10 +
    '  end;'#10 +
    '  TD4 = class'#10 +
    '  end;'#10 +
    '  TD5 = class'#10 +
    '  end;'#10 +
    '  TLeafForm = class(TForm)'#10 +
    '  private'#10 +
    '    FA: TD1;'#10 +
    '    FB: TD2;'#10 +
    '    FC: TD3;'#10 +
    '    FD: TD4;'#10 +
    '    FE: TD5;'#10 +
    '  end;'#10 +
    '  TPlain = class'#10 +
    '  private'#10 +
    '    FA: TD1;'#10 +
    '    FB: TD2;'#10 +
    '    FC: TD3;'#10 +
    '    FD: TD4;'#10 +
    '    FE: TD5;'#10 +
    '  end;'#10 +
    '  TPlainUser = class'#10 +
    '  private'#10 +
    '    FP: TPlain;'#10 +
    '  end;'#10 +
    'procedure RunAll;'#10 +
    'implementation'#10 +
    'procedure RunAll;'#10 +
    'begin'#10 +
    '  GlobalContainer.RegisterType<TRegImpl>.Implements<IReg>;'#10 +
    'end;'#10 +
    'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

procedure TDLV230SpecGenRules.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230specgen23');
  try
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, PROG + '.dpr'), DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'SgCases.pas'), CASES);
    FDb:= TPath.Combine(FWork, 'sg.sqlite');
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(FWork, PROG + '.dpr'), '--db', FDb,
      '--library-db', LIBRARY_DB]);
    if not TFile.Exists(FDb) then
      raise ESgSetup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 SPECGEN23: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV230SpecGenRules.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ True when lint-all --rule pRule reports a finding whose message names pName ( pName  or pName has). }
function TDLV230SpecGenRules.Fires(const pRule, pName: string): Boolean;
begin
  var Run: TDLProcResult:= Engine(['lint-all', '--db', FDb, '--library-db', 'none', '--rule', pRule, '--format', 'json']);
  Result:= Run.StdOut.Contains('SgCases.' + pName + ' has') or Run.StdOut.Contains(': ' + pName + ' has');
end;

procedure TDLV230SpecGenRules.FamilyInterfaceSilent;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(Fires('speculative-generality', 'IMemo'), 'IMemo descends from IRootObj with TOtherA / TOtherB');
end;

procedure TDLV230SpecGenRules.ContainerRegisteredInterfaceSilent;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(Fires('speculative-generality', 'IReg'), 'IReg is registered through GlobalContainer');
end;

procedure TDLV230SpecGenRules.PrivateInterfaceFires;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Fires('speculative-generality', 'IPrivate'), 'IPrivate has one implementor, no family, no container');
end;

procedure TDLV230SpecGenRules.LeafFormSilent;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(Fires('instability', 'TLeafForm'), 'TLeafForm descends from TForm');
end;

procedure TDLV230SpecGenRules.PlainClassFires;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Fires('instability', 'TPlain'), 'TPlain: Ce=5, Ca=1, I=83 %');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230SpecGenRules);

end.