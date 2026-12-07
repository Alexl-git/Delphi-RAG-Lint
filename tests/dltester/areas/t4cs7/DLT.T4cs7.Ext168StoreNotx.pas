unit DLT.T4cs7.Ext168StoreNotx;

/// <summary>Twin of run_v168_EXT168_STORE_notx.ps1 (EXT168-STORE): when SQLite ends the batch transaction at one file's commit (test hook DRAGLINT_STORE_TEST_LOSE_TX_FILE), `index` neither dies with a FATAL nor masks the original error with "no transaction is active" / "no such savepoint"; it names the files of the lost batch as failed, goes on with the walk, exits non-zero, and a re-run without the hook re-parses the lost files. P = positive control (no hook), X = the contract.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1. Four generated one-procedure units (A..D), spawned `index` per run with the hook set in this process's environment for the child only (restored afterwards). Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_EXT168_STORE_notx.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7Ext168StoreNotxTest = class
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
    procedure T4cs7StoreNotxCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs7.Common;

const
  HOOK = 'DRAGLINT_STORE_TEST_LOSE_TX_FILE';
  ID_P1 = 'P1 clean run exits 0';
  ID_P2 = 'P2 clean run stores all four units';
  ID_X1 = 'X1 no FATAL (the run is not killed by a rollback / commit on a dead transaction)';
  ID_X2 = 'X2 no "no transaction is active" / "no such savepoint" replaces the error';
  ID_X3 = 'X3 the ORIGINAL error is reported for C.pas';
  ID_X4 = 'X4 the files of the lost batch are named as failed (A.pas, B.pas: 2)';
  ID_X5 = 'X5 the walk goes on after the loss: D.pas stored, A/B/C not';
  ID_X6 = 'X6 the run fails (non-zero exit: failed files)';
  ID_X7 = 'X7 a re-run without the hook re-parses the lost files: exit 0, all four stored';
  ALL_FOUR = 'ProcA,ProcB,ProcC,ProcD';

/// <summary>The runner's Procs: the unit-level procedures of the DB, sorted by name, joined with commas.</summary>
function Procs(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= '';
  var R: TTwinRows:= S7SqlDb(pFx, pDb, 'SELECT name FROM symbols WHERE kind = ''procedure'' AND parent_id IN (SELECT id FROM symbols WHERE kind = ''unit'') ORDER BY name');
  for var I: Integer:= 0 to R.Count - 1 do
    Result:= Result + (if Result = '' then '' else ',') + R.Cell(I, 'name');
end;

/// <summary>The runner's Run-Index: `index` of the fixture with the hook set for this run only.</summary>
function RunIndex(pFx: TC4Fx; const pDb, pHook: string): TDLProcResult;
begin
  if pHook = '' then
    SetEnvironmentVariable(PChar(HOOK), nil)
  else
    SetEnvironmentVariable(PChar(HOOK), PChar(pHook));
  try
    Result:= TT3.Go(pFx, ['index', pFx.P('fx'), '--db', pDb]);
  finally
    SetEnvironmentVariable(PChar(HOOK), nil);
  end;
end;

procedure TDLT4cs7Ext168StoreNotxTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7storenotx');
  try
    for var U: string in ['A', 'B', 'C', 'D'] do
      Fx.Put('fx\' + U + '.pas', 'unit u' + U + ';'#13#10#13#10'interface'#13#10#13#10'procedure Proc' + U + ';'#13#10#13#10'implementation'#13#10#13#10'procedure Proc' + U + ';'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10);
    var DbP: string:= Fx.P('clean.sqlite');
    var P: TDLProcResult:= RunIndex(Fx, DbP, '');
    FRec.Add(ID_P1, P.ExitCode = 0, P.Both);
    FRec.Add(ID_P2, Procs(Fx, DbP) = ALL_FOUR, Procs(Fx, DbP));
    var Db: string:= Fx.P('lost.sqlite');
    var R1: TDLProcResult:= RunIndex(Fx, Db, 'C.pas');
    var O: string:= R1.Both;
    FRec.Add(ID_X1, not TRegEx.IsMatch(O, 'FATAL', [roIgnoreCase]), O);
    FRec.Add(ID_X2, not TRegEx.IsMatch(O, 'no transaction is active|no such savepoint', [roIgnoreCase]), O);
    FRec.Add(ID_X3, TRegEx.IsMatch(O, 'ERROR indexing [^\r\n]*C\.pas: [^\r\n]*SQLite ended the transaction', [roIgnoreCase]), O);
    var Before: Integer:= TRegEx.Matches(O, '(?m)[\\/]([AB])\.pas -> ').Count;
    FRec.Add(ID_X4, (Before = 2) and TRegEx.IsMatch(O, 'ERROR [^\r\n]*2 file\(s\)[^\r\n]*batch', [roIgnoreCase]), O);
    FRec.Add(ID_X5, Procs(Fx, Db) = 'ProcD', Procs(Fx, Db));
    FRec.Add(ID_X6, (R1.ExitCode <> 0) and (R1.ExitCode <> 3), 'exit ' + IntToStr(R1.ExitCode));  // dl:ok magic-literal@6c7e -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var R2: TDLProcResult:= RunIndex(Fx, Db, '');
    FRec.Add(ID_X7, (R2.ExitCode = 0) and (Procs(Fx, Db) = ALL_FOUR), 'exit ' + IntToStr(R2.ExitCode) + ' procs=' + Procs(Fx, Db) + #10 + R2.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7Ext168StoreNotxTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7Ext168StoreNotxTest.T4cs7StoreNotxCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7StoreNotxCheck', [ID_P1, ID_P2, ID_X1, ID_X2, ID_X3, ID_X4, ID_X5, ID_X6, ID_X7]);
  TDUnitX.RegisterTestFixture(TDLT4cs7Ext168StoreNotxTest);

end.
