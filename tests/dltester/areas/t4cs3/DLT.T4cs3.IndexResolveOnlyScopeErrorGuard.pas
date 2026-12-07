unit DLT.T4cs3.IndexResolveOnlyScopeErrorGuard;

/// <summary>Twin of run_index_resolve_only_scope_error_guard.ps1: `index --resolve-only` with no <path> / --project must say why a scope is needed and name the no-scope form (`index --all --resolve-only`), while plain `index --db` keeps its own text "index requires a <path>" (positive control) and no database file is created (the scope check refuses before any store opens).</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner Check names). Two spawned hermetic engine calls, cwd = the scratch folder. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_resolve_only_scope_error_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3IndexResolveOnlyScopeErrorGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1IndexResolveOnlyScopeErrorGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4cs3.Common;

const
  ID_A_EXIT = 'A: exit 2';
  ID_A_NAMES = 'A: names --resolve-only and the scope it needs';
  ID_A_FORM = 'A: names the no-scope form index --all --resolve-only';
  ID_B = 'B control: plain index keeps "index requires a <path>", exit 2';
  ID_NODB = 'no DB file was created';


procedure TDLT4cs3IndexResolveOnlyScopeErrorGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3roscope');
  try
    var Db: string:= Fx.P('never.sqlite');
    var A: TDLProcResult:= TT4cs3.Eng(Fx, ['index', '--resolve-only', '--db', Db]);
    var B: TDLProcResult:= TT4cs3.Eng(Fx, ['index', '--db', Db]);
    var TA: string:= A.Both;
    FRec.Add(ID_A_EXIT, A.ExitCode = 2, 'exit=' + IntToStr(A.ExitCode));
    FRec.Add(ID_A_NAMES, TT4cs3.Rx(TA, 'index --resolve-only parses nothing') and TT4cs3.Rx(TA, '--project <file\.dproj>') and TT4cs3.Rx(TA, '<path>'), Trim(TA));
    FRec.Add(ID_A_FORM, TT4cs3.Rx(TA, 'index --all --resolve-only'), Trim(TA));
    FRec.Add(ID_B, TT4cs3.Rx(B.Both, 'index requires a <path>') and (B.ExitCode = 2), 'exit=' + IntToStr(B.ExitCode) + ' ' + Trim(B.Both));
    FRec.Add(ID_NODB, not TFile.Exists(Db), Db);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3IndexResolveOnlyScopeErrorGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3IndexResolveOnlyScopeErrorGuardTest.T1IndexResolveOnlyScopeErrorGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexResolveOnlyScopeErrorGuardCheck', [
    ID_A_EXIT,
    ID_A_NAMES,
    ID_A_FORM,
    ID_B,
    ID_NODB]);
  TDUnitX.RegisterTestFixture(TDLT4cs3IndexResolveOnlyScopeErrorGuardTest);

end.