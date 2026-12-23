unit DLT.T4bs5.BkTtfinish;

/// <summary>Twin of run_v152_BK-TTFINISH.ps1 (1.52 BK-TTFINISH, B33 + U6): docs and help list the ORM / DataService generator verbs (repo gen-orm / update-orm / gen-dataservice, update-orm --save-form legacy|current, gen-param-array --prepare-queries), README / AI-USAGE / the field-repository wiki page no longer call them unavailable, the CHANGELOG no longer calls them internal; the engine rejects --save-form bogus (exit 1, names the values) and repo --help lists update-orm.</summary>
/// <remarks>COMPLETE: 15 of the runner's 18 checks; the other 3 are delegations to standalone suites that no longer need this runner: the IDE arm (run_v152_TTIDE_menu.ps1 was retired in 2.1 PSF16 into its own DLTester twin, so the runner's call fails on a script that is gone), the U6 sub-runner check (twin DLT.T4bs5.TtfinishPrepareQueries) and the golden arm (run_fieldrepo_ormgen_golden retired into the T4e2/T4e3 twins; it SKIPs without DL_TEST_ORM_REPO). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-TTFINISH.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5BkTtfinishTest = class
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
    procedure T1BkTtfinishCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs4.Common,
  DLT.T4bs5.Common;

procedure TDLT4bs5BkTtfinishTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Help: string:= TT5.Text('src\cli\DRagLint.CLI.HelpText.pas');
  for var V: string in ['gen-orm', 'update-orm', 'gen-dataservice'] do
    FRec.Add('help lists repo ' + V, TT4s.Rx(Help, 'Writeln\(''  drag-lint repo ' + V + ' '));
  FRec.Add('help: update-orm carries --save-form', TT4s.Rx(Help, 'repo update-orm [^\r\n]*--save-form legacy\|current'));
  FRec.Add('help: gen-param-array carries --prepare-queries', TT4s.Rx(Help, 'repo gen-param-array [^\r\n]*\[--prepare-queries\]'));
  for var D: string in ['README.md', 'docs\AI-USAGE.md', 'docs\wiki\field-repository.md'] do
  begin
    var T: string:= TT5.Text(D);
    FRec.Add(D + ' names update-orm', T.Contains('update-orm'));
    FRec.Add(D + ' no longer says not available', not TT4s.Rx(T, '(gen-orm|update-orm|gen-dataservice)[^\r\n]*not available'));
  end;
  FRec.Add('CHANGELOG no longer calls the generators internal', not TT4s.Rx(TT5.Text('CHANGELOG.md'), 'update-orm`? are\s+internal'));
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5ttf');
  try
    var R: TDLProcResult:= TT3.Go(Fx, ['repo', 'update-orm', '--repo', Fx.P('empty.dlrepo'), '--code-dir', Fx.Work, '--save-form', 'bogus']);
    FRec.Add('--save-form bogus -> exit 1', R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('--save-form bogus names the values', TT4s.Rx(R.Both, 'legacy or current'), R.Both);
    var Rh: string:= TT3.Go(Fx, ['repo', '--help']).Both;
    FRec.Add('repo --help lists update-orm', TT4s.Rx(Rh, 'repo update-orm '));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5BkTtfinishTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5BkTtfinishTest.T1BkTtfinishCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BkTtfinishCheck', ['help lists repo gen-orm', 'help lists repo update-orm', 'help lists repo gen-dataservice',
    'help: update-orm carries --save-form', 'help: gen-param-array carries --prepare-queries',
    'README.md names update-orm', 'README.md no longer says not available',
    'docs\AI-USAGE.md names update-orm', 'docs\AI-USAGE.md no longer says not available',
    'docs\wiki\field-repository.md names update-orm', 'docs\wiki\field-repository.md no longer says not available',
    'CHANGELOG no longer calls the generators internal', '--save-form bogus -> exit 1', '--save-form bogus names the values',
    'repo --help lists update-orm']);
  TDUnitX.RegisterTestFixture(TDLT4bs5BkTtfinishTest);

end.
