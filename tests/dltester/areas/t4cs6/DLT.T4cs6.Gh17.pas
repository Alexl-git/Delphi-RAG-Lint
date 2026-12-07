unit DLT.T4cs6.Gh17;

/// <summary>Twin of run_v152_GH17.ps1 (GitHub #17, owner ruling 1.52): an empty find-callees exits 1 (as query find-callers), and a sql stopped by the --timeout-ms cap exits 2 ("nothing was answered") with "time cap" on stderr; controls: find-callees on a routine that calls something exits 0, a fast sql with rows exits 0, an empty sql SELECT still exits 0.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (ids = the runner Check names). One-unit fixture written by the twin, indexed by the spawned engine; the answers are read as the runners' 2&gt;&amp;1 capture. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_GH17.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6Gh17Test = class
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
    procedure T4cs6Gh17_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_INDEXED = 'fixture indexed';
  ID_EMPTY_CALLEES = 'find-callees, no callee: exit 1';
  ID_CALLEES = 'control: find-callees with a callee: exit 0';
  ID_TIME_CAP = 'sql time cap: exit 2';
  ID_FAST_SQL = 'control: fast sql with rows exits 0';
  ID_EMPTY_SQL = 'control: empty sql SELECT exits 0';
  EXIT_NOTHING_ANSWERED = 2;
  SLOW_SQL = 'WITH RECURSIVE c(x) AS (SELECT 1 UNION ALL SELECT x+1 FROM c LIMIT 50000000) SELECT count(*) FROM c';

procedure TDLT4cs6Gh17Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6gh17');
  try
    Fx.Put('fx\Shapes.pas', TT4cs6.Src(['unit Shapes;', 'interface', 'procedure DoNothing;', 'procedure DoSome;', 'implementation',
      'procedure DoNothing; begin end;', 'procedure DoSome; begin DoNothing; end;', 'end.']));
    var Db: string:= Fx.P('fx.sqlite');
    FRec.Add(ID_INDEXED, TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]).ExitCode = 0, 'index failed');
    var R: TDLProcResult:= TT3.Go(Fx, ['find-callees', '--qname', 'Shapes.DoNothing', '--db', Db]);
    FRec.Add(ID_EMPTY_CALLEES, R.ExitCode = 1, 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.Both.Trim);
    R:= TT3.Go(Fx, ['find-callees', '--qname', 'Shapes.DoSome', '--db', Db]);
    FRec.Add(ID_CALLEES, (R.ExitCode = 0) and TT4cs6.Rx(R.Both, 'DoNothing'), 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.Both.Trim);
    R:= TT3.Go(Fx, ['sql', '--query', SLOW_SQL, '--timeout-ms', '200', '--db', Db]);
    FRec.Add(ID_TIME_CAP, (R.ExitCode = EXIT_NOTHING_ANSWERED) and TT4cs6.Rx(R.Both, 'time cap'), 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.Both.Trim);
    R:= TT3.Go(Fx, ['sql', '--query', 'SELECT name FROM symbols', '--db', Db]);
    FRec.Add(ID_FAST_SQL, (R.ExitCode = 0) and TT4cs6.Rx(R.Both, 'DoNothing'), 'exit ' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['sql', '--query', 'SELECT id FROM symbols WHERE 0', '--db', Db]);
    FRec.Add(ID_EMPTY_SQL, R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6Gh17Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6Gh17Test.T4cs6Gh17_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6Gh17_Check', [
    ID_INDEXED,
    ID_EMPTY_CALLEES,
    ID_CALLEES,
    ID_TIME_CAP,
    ID_FAST_SQL,
    ID_EMPTY_SQL]);
  TDUnitX.RegisterTestFixture(TDLT4cs6Gh17Test);

end.
