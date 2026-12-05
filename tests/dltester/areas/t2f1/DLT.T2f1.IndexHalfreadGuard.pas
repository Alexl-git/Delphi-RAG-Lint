unit DLT.T2f1.IndexHalfreadGuard;

/// <summary>1.41 IDX-HALFREAD (the in-process half): `index --resolve-only` ends 0 with the same resolved-ref count as before (HR2), a
/// reader while the &lt;db&gt;.indexing.lock is held prints the "an index run is writing" NOTE (HR3) and, without the lock, no such NOTE
/// (HR4, positive control).</summary>
/// <remarks>The reader checks (HR3, HR4) use a second database built by a plain index: in-process, the .indexing.lock of a folder scan (index dir --db) stays held until the tester exits (engine observation, see TWINNED.txt), so the lock is taken on a database built by index --project. Twin of tests\autotest\run_index_halfread_guard.ps1, PARTIAL (HR2, HR3, HR4 + setup = 4 tests). NOT twinned: HR1 (a python reader
/// polling the DB from a second process while `--resolve-only` holds its calls pass open through the DRAGLINT_TEST_RESOLVE_DELAY_MS
/// seam: needs a concurrent second process and python). Category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_halfread_guard.ps1 twin (HR2-HR4).</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexHalfreadGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the in-process part of the script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure F1HalfreadCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  DLT.Engine,
  DLT.T2f1.Common;

const
  UNIT_COUNT = 4;

function Resolved(pFx: TC4Fx; const pDb: string): Integer;
begin
  Result:= -1;
  var C: TArray<string>:= TT2f.Col0(pFx, pDb, 'SELECT count(*) FROM refs WHERE symbol_id IS NOT NULL');
  if Length(C) = 1 then
    Result:= StrToIntDef(C[0], -1);
end;

procedure TDLT2f1IndexHalfreadGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1halfread');
  try
    for var I: Integer:= 1 to UNIT_COUNT do
    begin
      var J: Integer:= (if I < UNIT_COUNT then I + 1 else 1);
      Fx.Put(Format('src\HalfUnit%d.pas', [I]), Format('unit HalfUnit%d;'#10#10'interface'#10#10'procedure Work%d(A: Integer);'#10#10'implementation'#10#10 +
        'uses HalfUnit%d;'#10#10'procedure Work%d(A: Integer);'#10'begin'#10'  if A > 0 then begin Work%d(A - 1); Work%d(A - 1); end;'#10'end;'#10#10'end.'#10,
        [I, I, J, I, I, J]));
    end;
    var Db: string:= Fx.P('half.sqlite');
    var First: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db]);
    var R0: Integer:= Resolved(Fx, Db);
    FRec.Add('setup', (First.Code = 0) and (R0 > 0), Format('exit=%d resolved=%d', [First.Code, R0]));
    var Db2: string:= Fx.P('half2.sqlite');
    Fx.Put('proj\Half.dpr', 'program Half;'#10'uses'#10'  HalfUnit1 in ''..\src\HalfUnit1.pas'','#10'  HalfUnit2 in ''..\src\HalfUnit2.pas'';'#10'begin'#10'end.'#10);
    Fx.Run(['index', '--project', Fx.P('proj\Half.dpr'), '--db', Db2]);
    var Lock: TFileStream:= TFileStream.Create(Db2 + '.indexing.lock', fmCreate or fmShareExclusive);
    var Q: TDLRunResult;
    try
      Q:= TT2f.Eng(Fx, ['query', '--name', 'Work1', '--db', Db2]);
    finally
      Lock.Free;
      { the engine's lock is DELETE_ON_CLOSE and vanishes with its holder; this planted one must too, or HR4
        still sees it (TAILS166-D: HR4 passed before 1.66 INPROC only because the note was once per PROCESS) }
      System.SysUtils.DeleteFile(Db2 + '.indexing.lock');
    end;
    FRec.Add('HR3', (Q.ExitCode = 0) and C4Rx(Q.StdErr, 'an index run is writing'), Format('exit=%d err=%s', [Q.ExitCode, Q.StdErr.Trim]));
    var Q2: TDLRunResult:= TT2f.Eng(Fx, ['query', '--name', 'Work1', '--db', Db2]);
    FRec.Add('HR4', (Q2.ExitCode = 0) and not C4Rx(Q2.StdErr, 'an index run is writing'), 'exit=' + IntToStr(Q2.ExitCode));
    var V: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--resolve-only']);
    var R1: Integer:= Resolved(Fx, Db);
    FRec.Add('HR2', (V.Code = 0) and (R1 = R0), Format('exit=%d before=%d after=%d', [V.Code, R0, R1]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexHalfreadGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexHalfreadGuardTest.F1HalfreadCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1HalfreadCheck', ['setup', 'HR2', 'HR3', 'HR4']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexHalfreadGuardTest);

end.
