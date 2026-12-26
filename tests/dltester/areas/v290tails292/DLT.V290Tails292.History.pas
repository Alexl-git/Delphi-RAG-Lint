unit DLT.V290Tails292.History;

/// <summary>2.9: a history that git cannot give is said. `document --since` leaves the dates out and names the reason on stderr;
/// `routine-history` with a failing git ends with exit 2.</summary>
/// <remarks>Category v290tails292. Needs git on PATH.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One project without a repository and one in a repository without a commit.</summary>
  [TestFixture]
  [Category('v290tails292')]
  TDLV290Tails292HistoryTest = class
  private
    FFx: TC4Fx;
    procedure Project(const pFolder: string);
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Exit 0 as before; one line on stderr that says dates are left out, and why.</summary>
    /// <param name="pFolder">The project folder.</param>
    [Test]
    [TestCase('no repository', 'loose')]
    [TestCase('git fails', 'empty')]
    procedure DocumentSince_SaysWhy(const pFolder: string);
    /// <summary>A git that fails is no answer: exit 2 and the reason.</summary>
    [Test] procedure RoutineHistory_FailingGit_IsRefused;
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.TwinKit;

const
  RUN_MS       = 180000;
  EXIT_REFUSED = 2;

procedure TDLV290Tails292HistoryTest.Project(const pFolder: string);
begin
  FFx.Put(pFolder + '\Worker.pas', 'unit Worker;'#10#10'interface'#10#10'procedure Work;'#10#10'implementation'#10#10'procedure Work;'#10'begin'#10'  Beep;'#10'end;'#10#10'end.'#10);
  FFx.Put(pFolder + '\App.dpr', 'program App;'#10#10'uses'#10'  Worker in ''Worker.pas'';'#10#10'begin'#10'  Work;'#10'end.'#10);
  Assert.AreEqual(0, FFx.IndexProject(FFx.P(pFolder + '\App.dpr'), FFx.P(pFolder + '.sqlite')).Code, pFolder + ' is indexed');
end;

procedure TDLV290Tails292HistoryTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290hist');
  Project('loose');
  Project('empty');
  TTwinKit.Tool(FFx.P('empty'), 'git', ['init', '-q']);
end;

procedure TDLV290Tails292HistoryTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290Tails292HistoryTest.DocumentSince_SaysWhy(const pFolder: string);
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['document', '--unit', FFx.P(pFolder + '\Worker.pas'), '--db',
    FFx.P(pFolder + '.sqlite'), '--since'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdErr, '--since: dates are left out', Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdErr, 'fatal:', 'the reason git gave');
end;

procedure TDLV290Tails292HistoryTest.RoutineHistory_FailingGit_IsRefused;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['routine-history', '--db', FFx.P('empty.sqlite')], FFx.Work, RUN_MS);
  Assert.AreEqual(EXIT_REFUSED, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdErr, 'unknown revision');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290Tails292HistoryTest);

end.
