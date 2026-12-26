unit DLT.V290Tails292.Since;

/// <summary>2.9: `lint-all --changed-since` finds the repository from the project or index root, wherever it was started. Started in
/// another repository it reported 0 findings with exit 0; started outside every repository it was refused.</summary>
/// <remarks>Category v290tails292. Needs git on PATH.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>One repository with an uncommitted finding, its index in _D-RAG and a copy of the index elsewhere.</summary>
  [TestFixture]
  [Category('v290tails292')]
  TDLV290Tails292SinceTest = class
  private
    FFx: TC4Fx;
    function Ask(const pVerb, pDb, pFolder: string; const pMore: array of string): TDLProcResult;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The changed finding is reported, from the repository, from a plain folder and from another repository.</summary>
    /// <param name="pDb">The index, relative to the scratch folder.</param>
    /// <param name="pFolder">The current folder of the run.</param>
    [Test]
    [TestCase('inside', 'repo\_D-RAG\app.sqlite,repo')]
    [TestCase('plain folder', 'repo\_D-RAG\app.sqlite,plain')]
    [TestCase('another repository', 'repo\_D-RAG\app.sqlite,other')]
    [TestCase('index outside, plain folder', 'aside\app.sqlite,plain')]
    [TestCase('index outside, another repository', 'aside\app.sqlite,other')]
    procedure FoundFromTheIndex(const pDb, pFolder: string);
    /// <summary>No repository at the sources: exit 2 with the reason, also when the current folder is one.</summary>
    [Test] procedure NoRepository_IsRefused;
    /// <summary>`lint` has no --changed-since; it says so instead of reporting every finding.</summary>
    [Test] procedure Lint_RefusesTheFlag;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.TwinKit;

const
  RUN_MS        = 180000;
  EXIT_FINDINGS = 1;
  EXIT_REFUSED  = 2;
  FOUND         = 'empty-except';
  UNIT_HEAD     = 'unit Worker;'#10#10'interface'#10#10'procedure Work;'#10#10'implementation'#10#10'procedure Work;'#10'begin'#10;
  UNIT_OLD      = UNIT_HEAD + '  Beep;'#10'end;'#10#10'end.'#10;
  UNIT_NEW      = UNIT_HEAD + '  try'#10'    Beep;'#10'  except'#10'  end;'#10'end;'#10#10'end.'#10;
  APP           = 'program App;'#10#10'uses'#10'  Worker in ''Worker.pas'';'#10#10'begin'#10'  Work;'#10'end.'#10;

procedure Commit(const pFolder: string);
begin
  TTwinKit.Tool(pFolder, 'git', ['init', '-q']);
  TTwinKit.Tool(pFolder, 'git', ['add', '-A']);
  TTwinKit.Tool(pFolder, 'git', ['-c', 'user.name=t', '-c', 'user.email=t@example.invalid', '-c', 'commit.gpgsign=false', 'commit', '-q', '-m', 'one']);
end;

procedure TDLV290Tails292SinceTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290since');
  FFx.Put('repo\Worker.pas', UNIT_OLD);
  FFx.Put('repo\App.dpr', APP);
  Commit(FFx.P('repo'));
  FFx.Put('repo\Worker.pas', UNIT_NEW);
  FFx.Put('other\note.txt', 'x');
  Commit(FFx.P('other'));
  FFx.Put('plain\note.txt', 'x');
  FFx.Put('loose\Worker.pas', UNIT_NEW);
  FFx.Put('loose\App.dpr', APP);
  ForceDirectories(FFx.P('repo\_D-RAG'));
  ForceDirectories(FFx.P('aside'));
  Assert.AreEqual(0, FFx.IndexProject(FFx.P('repo\App.dpr'), FFx.P('repo\_D-RAG\app.sqlite')).Code, 'the repository is indexed');
  Assert.AreEqual(0, FFx.IndexProject(FFx.P('loose\App.dpr'), FFx.P('aside\loose.sqlite')).Code, 'the loose folder is indexed');
  TFile.Copy(FFx.P('repo\_D-RAG\app.sqlite'), FFx.P('aside\app.sqlite'));
end;

procedure TDLV290Tails292SinceTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV290Tails292SinceTest.Ask(const pVerb, pDb, pFolder: string; const pMore: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= [pVerb];
  for var More: string in pMore do Args:= Args + [More];
  Args:= Args + ['--db', FFx.P(pDb), '--changed-since', 'HEAD'];
  Result:= TDLProcess.Run(TT3.Exe, Args, FFx.P(pFolder), RUN_MS);
end;

procedure TDLV290Tails292SinceTest.FoundFromTheIndex(const pDb, pFolder: string);
begin
  var Ran: TDLProcResult:= Ask('lint-all', pDb, pFolder, ['--library-db', 'none', '--json']);
  Assert.Contains(Ran.StdOut, FOUND, Ran.StdOut + Ran.StdErr);
  Assert.AreEqual(EXIT_FINDINGS, Ran.ExitCode, Ran.StdErr);
end;

procedure TDLV290Tails292SinceTest.NoRepository_IsRefused;
begin
  var Ran: TDLProcResult:= Ask('lint-all', 'aside\loose.sqlite', 'other', ['--library-db', 'none']);
  Assert.AreEqual(EXIT_REFUSED, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdOut + Ran.StdErr, 'under no version control');
  Assert.Contains(Ran.StdOut + Ran.StdErr, FFx.P('loose'), 'the reason names the sources, not the current folder');
end;

procedure TDLV290Tails292SinceTest.Lint_RefusesTheFlag;
begin
  var Ran: TDLProcResult:= Ask('lint', 'repo\_D-RAG\app.sqlite', 'repo', [FFx.P('repo\Worker.pas')]);
  Assert.AreEqual(EXIT_REFUSED, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdErr, '--changed-since is a flag of lint-all');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290Tails292SinceTest);

end.
