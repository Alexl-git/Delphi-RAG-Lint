unit DLT.V210tailsb.Tails;

/// <summary>2.1 tails found during the 2.1 wave (lane TAILS21B): lint-all --json after a stand-down, cycles --plan without a
/// library, the cycles --fix dry-run help, Louvain gains past Int64, an Obsidian note for a unit named index, the community of
/// two same-named units, explorer routines on line 0.</summary>
/// <remarks>Process route (the engine is SPAWNED, DLT.T3s1.Common) except the Louvain test, which calls
/// DRagLint.Graph.Community directly. Every test writes its own scratch folder. Category v210tailsb.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The TAILS21B items, one test each, every one with a positive control.</summary>
  [TestFixture]
  [Category('v210tailsb')]
  TDLV210TailsbTest = class
  public
    /// <summary>lint-all --json stopped by a stand-down prints the partial findings as a JSON array, not text lines. The array and the notices
    /// file hold a run-stopped notice with incomplete true, so it is no clean result (2.15); stderr names the real exit code 4.</summary>
    [Test] procedure LintAllJsonAfterStandDownIsJson;
    /// <summary>cycles --plan with no library named anywhere says so; --library-db none keeps its own note.</summary>
    [Test] procedure CyclesPlanWithoutLibrarySaysSo;
    /// <summary>--help says the cycles --fix dry run builds the untouched project, not the staged result.</summary>
    [Test] procedure CyclesFixHelpNamesTheBaselineBuild;
    /// <summary>Louvain at the largest --resolution on heavy links leaves every node alone; resolution 1.0 pairs them.</summary>
    [Test] procedure LouvainHugeResolutionDoesNotOverflow;
    /// <summary>graph --format obsidian: a unit named index gets index_.md; index.md stays the root index.</summary>
    [Test] procedure ObsidianUnitNamedIndexKeepsItsNote;
    /// <summary>Two units named Dup in two folders: the note of a\Dup carries a\Dup's community, not b\Dup's.</summary>
    [Test] procedure SameNamedUnitsKeepTheirOwnCommunity;
    /// <summary>explorer --json: an interface method and initialization / finalization carry their declaration line.</summary>
    [Test] procedure ExplorerRoutinesHaveNoLineZero;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4e7.Common,
  DRagLint.Graph.Community;

const
  STANDDOWN_UNITS = 30;
  STANDDOWN_DELAY_MS = '300';
  PROBE_WAIT_MS = 2500;
  CHILD_WAIT_MS = 60000;
  HEAVY_LINK = 1_015_838; { r * Sigma_tot * k at r = 999999.999 wraps NEGATIVE in Int64 for this weight }
  HUGE_RESOLUTION = 999_999_999;
  EXCERPT_LEN = 300;
  LIGHT_LINK = 1;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

procedure TDLV210TailsbTest.LintAllJsonAfterStandDownIsJson;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v210tailsb-sd');
  try
    for var I:= 1 to STANDDOWN_UNITS do
      Fx.Put('fx\L' + I.ToString + '.pas', 'unit L' + I.ToString + ';'#10'interface'#10'procedure P;'#10'implementation'#10 +
        'procedure P;'#10'var X: Integer;'#10'begin'#10'  X := 123456;'#10'end;'#10'end.'#10);
    var Db: string:= Fx.P('fx.sqlite');
    Assert.AreEqual(0, TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db, '--library-db', 'none']).ExitCode, 'index');
    var OutFile: string:= Fx.P('out.json');
    SetEnvironmentVariable('DRAGLINT_TEST_LINT_FILE_DELAY_MS', STANDDOWN_DELAY_MS);
    var Bg: TT4e7Bg;
    try
      Bg:= TT4e7Bg.Create(TT3.Exe, ['lint-all', '--db', Db, '--json', '--library-db', 'none', '--rule', 'goto-statement', '--notices-file', Fx.P('notices.json')],
        Fx.P(''), OutFile);
    finally
      SetEnvironmentVariable('DRAGLINT_TEST_LINT_FILE_DELAY_MS', nil);
    end;
    try
      Sleep(PROBE_WAIT_MS);
      TT3.Go(Fx, ['shut' + 'down', '--db', Db]);
      Assert.IsTrue(Bg.WaitFor(CHILD_WAIT_MS), 'lint-all did not end after the stand-down');
    finally
      Bg.Free;
    end;
    var ErrText: string:= TFile.ReadAllText(OutFile + '.err');
    var OutText: string:= TFile.ReadAllText(OutFile).Trim;
    { positive control: the run really stood down part way }
    Assert.IsTrue(Rx(ErrText, 'PARTIAL result'), 'no stand-down happened: ' + ErrText);
    Assert.IsFalse(Rx(OutText, '\[info\] |\[hint\] |\[warning\] '), 'stdout holds text finding lines: ' + Copy(OutText, 1, EXCERPT_LEN));
    var J: TJSONValue:= TJSONObject.ParseJSONValue(OutText);
    try
      Assert.IsTrue(J is TJSONArray, 'stdout is not one JSON array: ' + Copy(OutText, 1, EXCERPT_LEN));
      Assert.AreEqual(1, TJSONArray(J).Count, 'the fixture has no finding of the rule, so the notice is the only row: ' + Copy(OutText, 1, EXCERPT_LEN));
      Assert.AreEqual('run-stopped', J.GetValue<string>('[0].rule', ''));
      Assert.AreEqual('notice', J.GetValue<string>('[0].kind', ''));
      Assert.IsTrue(J.GetValue<Boolean>('[0].incomplete', False), 'incomplete');
    finally
      J.Free;
    end;
    Assert.IsTrue(Rx(TFile.ReadAllText(Fx.P('notices.json')), '"run-stopped"'), 'the notices file of a stopped run');
    Assert.IsTrue(Rx(ErrText, 'store\(s\), exiting 4'), 'stderr names the exit code: ' + ErrText);
  finally
    Fx.Free;
  end;
end;

procedure TDLV210TailsbTest.CyclesPlanWithoutLibrarySaysSo;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v210tailsb-cy');
  try
    Fx.Put('fx\A.pas', 'unit A;'#10'interface'#10'uses B;'#10'procedure PA;'#10'implementation'#10'procedure PA;'#10'begin'#10'  PB;'#10'end;'#10'end.'#10);
    Fx.Put('fx\B.pas', 'unit B;'#10'interface'#10'uses A;'#10'procedure PB;'#10'implementation'#10'procedure PB;'#10'begin'#10'end;'#10'end.'#10);
    Fx.Put('fx\App.dpr', 'program App;'#10'uses A in ''A.pas'', B in ''B.pas'';'#10'begin'#10'end.'#10);
    var Db: string:= Fx.P('fx.sqlite');
    Assert.AreEqual(0, TT3.Go(Fx, ['index', '--project', Fx.P('fx\App.dpr'), '--db', Db, '--library-db', 'none']).ExitCode, 'index');
    var Bare: string:= TT3.Go(Fx, ['cycles', '--db', Db, '--plan']).Both;
    Assert.IsTrue(Rx(Bare, 'reads no platform library \(no drag-lint\.json names one, no --library-db\)'), 'no note: ' + Bare);
    Assert.IsTrue(Rx(Bare, 'planner''s plan is used instead'), 'the note does not say the planner is used: ' + Bare);
    { positive control: --library-db none keeps the note it always printed, and not the new one }
    var NoneRun: string:= TT3.Go(Fx, ['cycles', '--db', Db, '--plan', '--library-db', 'none']).Both;
    Assert.IsTrue(Rx(NoneRun, 'reads no platform library \(--library-db none\)'), 'none note gone: ' + NoneRun);
    Assert.IsFalse(Rx(NoneRun, 'no drag-lint\.json names one'), 'the new note under --library-db none: ' + NoneRun);
  finally
    Fx.Free;
  end;
end;

procedure TDLV210TailsbTest.CyclesFixHelpNamesTheBaselineBuild;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v210tailsb-help');
  try
    var Help: string:= TT3.Go(Fx, ['--help']).Both;
    Assert.IsTrue(Rx(Help, 'stages the result in a shadow tree'), 'positive control: the dry-run sentence is in --help');
    Assert.IsTrue(Rx(Help, 'builds the untouched \(baseline; the staged result is built only by --apply\) project'),
      '--help still says the dry run builds the project as if the staged result were built');
  finally
    Fx.Free;
  end;
end;

procedure TDLV210TailsbTest.LouvainHugeResolutionDoesNotOverflow;
const
  NODES = 4;
begin
  { two pairs (0-1, 2-3) on heavy links, one light link between them }
  var G: TCommunityGraph;
  SetLength(G.Next, NODES);
  SetLength(G.Loops, NODES);
  G.Next[0]:= [TCommunityNeighbour.Create(1, HEAVY_LINK), TCommunityNeighbour.Create(2, LIGHT_LINK)];
  G.Next[1]:= [TCommunityNeighbour.Create(0, HEAVY_LINK)];
  G.Next[2]:= [TCommunityNeighbour.Create(0, LIGHT_LINK), TCommunityNeighbour.Create(NODES - 1, HEAVY_LINK)];
  G.Next[3]:= [TCommunityNeighbour.Create(2, HEAVY_LINK)];
  var Groups: Integer;
  var One:= LouvainCommunities(G, Groups, COMMUNITY_RESOLUTION_ONE);
  Assert.AreEqual(2, Groups, 'positive control: resolution 1.0 makes the two pairs');
  Assert.AreEqual(One[0], One[1]);
  Assert.AreEqual(One[2], One[3]);
  LouvainCommunities(G, Groups, HUGE_RESOLUTION);
  Assert.AreEqual(NODES, Groups, 'at the largest resolution every node stays alone (the Int64 gain wrapped)');
end;

procedure TDLV210TailsbTest.ObsidianUnitNamedIndexKeepsItsNote;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v210tailsb-obs');
  try
    Fx.Put('fx\Index.pas', 'unit Index;'#10'interface'#10'procedure PI;'#10'implementation'#10'uses Other;'#10'procedure PI;'#10'begin'#10'  PO;'#10'end;'#10'end.'#10);
    Fx.Put('fx\Other.pas', 'unit Other;'#10'interface'#10'procedure PO;'#10'implementation'#10'procedure PO;'#10'begin'#10'end;'#10'end.'#10);
    var Db: string:= Fx.P('fx.sqlite');
    Assert.AreEqual(0, TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db, '--library-db', 'none']).ExitCode, 'index');
    var Vault: string:= Fx.P('vault');
    var R: TDLProcResult:= TT3.Go(Fx, ['graph', '--db', Db, '--format', 'obsidian', '--output', Vault]);
    Assert.AreEqual(0, R.ExitCode, R.Both);
    Assert.IsTrue(TFile.Exists(TPath.Combine(Vault, 'Other.md')), 'positive control: Other.md written');
    Assert.IsTrue(Rx(TFile.ReadAllText(TPath.Combine(Vault, 'index.md')), '(?m)^- \[\[_communities/'), 'index.md is not the root index');
    var Note: string:= TPath.Combine(Vault, 'Index_.md');
    Assert.IsTrue(TFile.Exists(Note), 'the unit Index has no note of its own');
    Assert.IsTrue(Rx(TFile.ReadAllText(Note), '(?m)^unit: Index'), 'Index_.md is not the note of the unit');
    Assert.IsTrue(Rx(TFile.ReadAllText(TPath.Combine(Vault, 'Other.md')), '\[\[Index_\]\]'), 'Other.md does not link to Index_');
  finally
    Fx.Free;
  end;
end;

procedure TDLV210TailsbTest.SameNamedUnitsKeepTheirOwnCommunity;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v210tailsb-dup');
  try
    for var Folder in ['a', 'b'] do
    begin
      var Names: TArray<string>:= [UpperCase(Folder) + '1', UpperCase(Folder) + '2', UpperCase(Folder) + '3', 'Dup'];
      for var Name in Names do
      begin
        var Others: string:= '';
        var Calls: string:= '';
        for var Other in Names do
          if Other <> Name then
          begin
            Others:= Others + (if Others = '' then '' else ', ') + Other;
            Calls:= Calls + '  P' + Other + ';'#10;
          end;
        Fx.Put('fx\' + Folder + '\' + Name + '.pas', 'unit ' + Name + ';'#10'interface'#10'procedure P' + Name + ';'#10 +
          'implementation'#10'uses ' + Others + ';'#10'procedure P' + Name + ';'#10'begin'#10 + Calls + 'end;'#10'end.'#10);
      end;
    end;
    var Db: string:= Fx.P('fx.sqlite');
    Assert.AreEqual(0, TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db, '--library-db', 'none']).ExitCode, 'index');
    { positive control: the two groups are communities 0 (folder a, first in key order) and 1 }
    var Comm: string:= TT3.Go(Fx, ['communities', '--db', Db]).Both;
    Assert.IsTrue(Rx(Comm, '#0 +4 members.*\(a\)'), 'community 0 is not folder a: ' + Comm);
    var Vault: string:= Fx.P('vault');
    Assert.AreEqual(0, TT3.Go(Fx, ['graph', '--db', Db, '--format', 'obsidian', '--output', Vault]).ExitCode, 'graph');
    var Note: string:= TFile.ReadAllText(TPath.Combine(Vault, 'Dup.md'));
    Assert.IsTrue(Rx(Note, '(?m)^folder: "a"'), 'the Dup note is not a\Dup''s: ' + Note);
    Assert.IsTrue(Rx(Note, '(?m)^community: 0'), 'a\Dup took b\Dup''s community: ' + Note);
    Assert.IsTrue(Rx(TFile.ReadAllText(TPath.Combine(Vault, 'B1.md')), '(?m)^community: 1'), 'positive control: B1 in 1');
  finally
    Fx.Free;
  end;
end;

procedure TDLV210TailsbTest.ExplorerRoutinesHaveNoLineZero;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v210tailsb-exp');
  try
    Fx.Put('fx\U2.pas', 'unit U2;'#10'interface'#10'type'#10'  IMap = interface'#10'    function Map(const A: string): Integer;'#10 +
      '  end;'#10'procedure Foo;'#10'implementation'#10'procedure Foo;'#10'begin'#10'end;'#10'initialization'#10'  Foo;'#10 +
      'finalization'#10'  Foo;'#10'end.'#10);
    Fx.Put('fx\App.dpr', 'program App;'#10'uses U2 in ''U2.pas'';'#10'begin'#10'  Foo;'#10'end.'#10);
    var Db: string:= Fx.P('fx.sqlite');
    Assert.AreEqual(0, TT3.Go(Fx, ['index', '--project', Fx.P('fx\App.dpr'), '--db', Db, '--library-db', 'none']).ExitCode, 'index');
    var OutFile: string:= Fx.P('x.json');
    var R: TDLProcResult:= TT3.Go(Fx, ['explorer', '--db', Db, '--json', '--output', OutFile]);
    Assert.AreEqual(0, R.ExitCode, R.Both);
    var J: string:= TFile.ReadAllText(OutFile);
    Assert.IsTrue(Rx(J, '"name":"Foo","line":9,'), 'positive control: Foo at its body line 9');
    Assert.IsTrue(Rx(J, '"name":"Map","line":5,'), 'the interface method has no line: ' + TRegEx.Match(J, '"name":"Map"[^}]{0,40}').Value);
    Assert.IsTrue(Rx(J, '"name":"initialization","line":12,'), 'initialization has no line');
    Assert.IsTrue(Rx(J, '"name":"finalization","line":14,'), 'finalization has no line');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210TailsbTest);

end.
