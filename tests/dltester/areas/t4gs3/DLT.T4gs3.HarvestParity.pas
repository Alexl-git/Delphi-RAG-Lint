unit DLT.T4gs3.HarvestParity;

/// <summary>Parity of the Delphi harvest port (DLT.T4gs3.FlagVerbMap + DLT.T4gs3.DocsHarvest) with the PowerShell
/// helpers it replaces (tests\autotest\lib\CliFlagVerbMap.ps1 + DocsSurfaceHarvest.ps1).</summary>
/// <remarks>LIVE parity, not a frozen fixture: fixtures\harvest-dump.ps1 dot-sources the two .ps1 helpers of this
/// tree and prints their results on the REAL sources (src\cli\DRagLint.CLI*.pas, src\delphi-plugin) and the
/// engine's --help as canonical ordinal-sorted lines; the port prints the same lines and the sets must be equal,
/// group by group. A checked-in capture would go stale on every CLI edit and then prove nothing; the live run
/// compares like with like on whatever the tree holds. Needs pwsh 7 on PATH (about 60 s); when the .ps1 helpers
/// are retired the parity tests pass as SKIP. Category t4gs3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-06 DTEST4G: DUnitX is resolved by the DLTester build search path; the lint DB is indexed with --library-db none
  DLT.T2c4.Common;

type
  /// <summary>Delphi port vs PowerShell helper, one test per output group.</summary>
  [TestFixture]
  [Category('t4gs3')]
  TDLT4gs3HarvestParityTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs both dumps once and compares them per group.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per parity group.</summary>
    /// <param name="pId">Group id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1HarvestParityCheck(const pId: string);
  end;

  /// <summary>The Delphi side of the parity dump (the same lines fixtures\harvest-dump.ps1 prints).</summary>
  TT4gHarvestDump = class
  public
    /// <summary>Builds the canonical lines for one tree.</summary>
    /// <param name="pRepo">Repository root.</param>
    /// <param name="pHelpText">The engine's --help text.</param>
    /// <returns>The lines, sorted ordinal.</returns>
    class function Lines(const pRepo, pHelpText: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.Generics.Defaults,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process,
  DLT.T4gs3.FlagVerbMap,
  DLT.T4gs3.DocsHarvest;

const
  PARITY_TIMEOUT_MS = 600000;
  MAX_SHOWN = 8;
  PARITY_GROUPS = 4;
  MAX_LINE_SHOWN = 240;
  MIN_PS_LINES = 1000;
  MAX_ERR_SHOWN = 400;

function JoinSorted(const pItems: TArray<string>): string;
begin
  var A: TArray<string>:= Copy(pItems);
  TArray.Sort<string>(A, TStringComparer.Ordinal);
  Result:= string.Join(' ', A);
end;

function StrHash(const pS: string): string;
begin
  Result:= THashSHA2.GetHashString(pS).ToLowerInvariant;
end;

class function TT4gHarvestDump.Lines(const pRepo, pHelpText: string): TArray<string>;
begin
  var Out: TList<string>:= TList<string>.Create;
  try
    var Cli: string:= TPath.Combine(pRepo, 'src\cli\DRagLint.CLI.pas');
    var Raw: string:= TFile.ReadAllText(Cli);
    var Lx: TT4gProjections:= TT4gFlagVerbMap.Lex(Raw);
    var Res: TT4gResolved:= TT4gFlagVerbMap.ResolveConditionals(Lx.NoComments, Lx.Code);
    Out.Add(Format('LEX %d %s %s', [Length(Raw), StrHash(Lx.NoComments), StrHash(Lx.Code)]));
    Out.Add('RES ' + StrHash(Res.NoComments) + ' ' + StrHash(Res.Code));
    for var U: string in Res.Unevaluated do Out.Add('UE ' + U);
    Out.Add('SPLIT ' + string.Join(' ', TT4gFlagVerbMap.SplitUnitNames(Cli)));
    Out.Add('SPLITCODE ' + StrHash(TT4gFlagVerbMap.SplitUnitCode(Cli)));

    var Map: TT4gVerbFlagMap:= TT4gFlagVerbMap.VerbFlagMap(Cli);
    try
      for var V: string in Map.VerbFlags.SortedKeys do Out.Add('VF ' + V + ' ' + JoinSorted(Map.VerbFlags[V].Sorted));
      for var F: string in Map.FlagFields.SortedKeys do Out.Add('FF ' + F + ' ' + JoinSorted(Map.FlagFields[F].Sorted));
      for var F: string in Map.FieldFlags.SortedKeys do Out.Add('FD ' + F + ' ' + JoinSorted(Map.FieldFlags[F].Sorted));
      for var R: TPair<string, TT4gRoutine> in Map.Routines do
        Out.Add('RT ' + R.Key + ' R:' + JoinSorted(R.Value.Reads.Sorted) + ' C:' + JoinSorted(R.Value.Calls.Sorted));
      for var V: string in Map.Dispatch.SortedKeys do Out.Add('DP ' + V + ' ' + JoinSorted(Map.Dispatch[V].Sorted));
      Out.Add('GL ' + JoinSorted(Map.GlobalFields));
      Out.Add('NF ' + JoinSorted(Map.NoField));
      Out.Add('NR ' + JoinSorted(Map.NoReader));
      Out.Add('NE ' + JoinSorted(Map.NoEntry));
      for var O: string in Map.Orphan do Out.Add('OR ' + O);
    finally
      Map.Free;
    end;

    var Sub: TT4gVerbSubMap:= TT4gFlagVerbMap.VerbSubcommandMap(Cli);
    try
      for var V: string in Sub.VerbSubs.SortedKeys do Out.Add('VS ' + V + ' ' + JoinSorted(Sub.VerbSubs[V].Sorted));
      Out.Add('SA ' + JoinSorted(Sub.All));
      Out.Add('SU ' + JoinSorted(Sub.Unbound));
    finally
      Sub.Free;
    end;

    Out.Add('HV ' + JoinSorted(TT4gDocsHarvest.HelpVerbList(pHelpText)));
    var Menu: string:= TT4gDocsHarvest.MenuSourceText(pRepo);
    Out.Add(Format('MS %d %s', [Length(Menu), StrHash(Menu)]));
    var DV: TT4gStrSet:= TT4gDocsHarvest.DialogButtonVariableNames(Menu);
    try
      Out.Add('DV ' + JoinSorted(DV.Sorted));
    finally
      DV.Free;
    end;
    for var C: string in TT4gDocsHarvest.LiveDialogButtonCaptions(pRepo) do Out.Add('DB ' + C);
    var MC: TT4gStrSet:= TT4gDocsHarvest.LiveMenuCaptions(pRepo);
    try
      for var C: string in MC.Sorted do
      begin
        Out.Add('MC ' + C);
        Out.Add('CK ' + C + ' => ' + TT4gDocsHarvest.CaptionKey(C));
      end;
    finally
      MC.Free;
    end;
    var MX: TT4gStrSet:= TT4gDocsHarvest.LiveMenuCaptions(pRepo, True);
    try
      for var C: string in MX.Sorted do Out.Add('MX ' + C);
    finally
      MX.Free;
    end;
    var Names: TArray<string>:= TDirectory.GetFiles(TPath.Combine(pRepo, 'src\cli'), 'DRagLint.CLI.Repo*.pas');
    TArray.Sort<string>(Names, TIStringComparer.Ordinal);
    var Srcs: TT4gSources;
    SetLength(Srcs, Length(Names));
    for var I: Integer:= 0 to High(Names) do
      Srcs[I]:= TPair<string, string>.Create(ExtractFileName(Names[I]), TFile.ReadAllText(Names[I]));
    var Rvf: TT4gSetMap:= TT4gDocsHarvest.CommandLineFlagVerbs(Srcs);
    try
      for var V: string in Rvf.SortedKeys do Out.Add('CL ' + V + ' ' + JoinSorted(Rvf[V].Sorted));
      for var X: string in TT4gDocsHarvest.UndocumentedRepoVerbFlags(Rvf, pHelpText, nil) do Out.Add('UR ' + X);
    finally
      Rvf.Free;
    end;
    Result:= Out.ToArray;
    TArray.Sort<string>(Result, TStringComparer.Ordinal);
  finally
    Out.Free;
  end;
end;

type
  TParityGroup = record
    Id: string;
    Prefixes: TArray<string>;
  end;

function Groups: TArray<TParityGroup>;
begin
  SetLength(Result, PARITY_GROUPS);
  Result[0].Id:= 'P1 lexer + conditional resolver (LEX RES UE SPLIT SPLITCODE)';
  Result[0].Prefixes:= ['LEX', 'RES', 'UE', 'SPLIT', 'SPLITCODE'];
  Result[1].Id:= 'P2 Get-CliVerbFlagMap (VF FF FD RT DP GL NF NR NE OR)';
  Result[1].Prefixes:= ['VF', 'FF', 'FD', 'RT', 'DP', 'GL', 'NF', 'NR', 'NE', 'OR'];
  Result[2].Id:= 'P3 Get-CliVerbSubcommandMap (VS SA SU)';
  Result[2].Prefixes:= ['VS', 'SA', 'SU'];
  Result[3].Id:= 'P4 DocsSurfaceHarvest (HV MS DV DB MC MX CK CL UR)';
  Result[3].Prefixes:= ['HV', 'MS', 'DV', 'DB', 'MC', 'MX', 'CK', 'CL', 'UR'];
end;

function InGroup(const pLine: string; const pG: TParityGroup): Boolean;
begin
  var Sp: Integer:= Pos(' ', pLine);
  var Tag: string:= pLine;
  if Sp > 0 then Tag:= Copy(pLine, 1, Sp - 1);
  Result:= TT4gFlagVerbMap.HasCI(pG.Prefixes, Tag) and (Tag = Tag.ToUpperInvariant);
end;

function Diff(const pA, pB: TArray<string>; const pG: TParityGroup; out pCount: Integer): string;
begin
  var InB: TT4gStrSet:= TT4gStrSet.Create;
  try
    for var S: string in pB do InB.Add(S);
    var Shown: TList<string>:= TList<string>.Create;
    try
      pCount:= 0;
      for var S: string in pA do
        if InGroup(S, pG) and not InB.Contains(S) then
        begin
          Inc(pCount);
          if Shown.Count < MAX_SHOWN then Shown.Add(Copy(S, 1, MAX_LINE_SHOWN));
        end;
      Result:= string.Join(' || ', Shown.ToArray);
    finally
      Shown.Free;
    end;
  finally
    InB.Free;
  end;
end;

procedure TDLT4gs3HarvestParityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Repo: string:= TDLPaths.RepoRoot;
  var Script: string:= TPath.Combine(Repo, 'tests\dltester\areas\t4gs3\fixtures\harvest-dump.ps1');
  if not (TFile.Exists(TPath.Combine(Repo, 'tests\autotest\lib\CliFlagVerbMap.ps1'))
    and TFile.Exists(TPath.Combine(Repo, 'tests\autotest\lib\DocsSurfaceHarvest.ps1'))) then
  begin
    FSkip:= 'SKIP the PowerShell harvest helpers are gone: nothing left to be at parity with';
    Exit;
  end;
  var Exe: string:= TDLPaths.EngineExe;
  var Help: TDLProcResult:= TDLProcess.Run(Exe, ['--help']);
  var Ps: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-NonInteractive', '-File', Script, '-Repo', Repo,
    '-Exe', Exe], '', PARITY_TIMEOUT_MS);
  var PsLines: TArray<string>:= TT4gFlagVerbMap.SplitLines(Ps.StdOut.TrimRight);
  FRec.Add('P0 the PowerShell probe ran (exit 0, > 1000 lines)', (Ps.ExitCode = 0) and (Length(PsLines) > MIN_PS_LINES),
    Format('exit=%d lines=%d err=%s', [Ps.ExitCode, Length(PsLines), Copy(Ps.StdErr, 1, MAX_ERR_SHOWN)]));
  var DLines: TArray<string>:= TT4gHarvestDump.Lines(Repo, Help.StdOut + Help.StdErr);
  for var G: TParityGroup in Groups do
  begin
    var Miss, Extra: Integer;
    var DMiss: string:= Diff(PsLines, DLines, G, Miss);
    var DExtra: string:= Diff(DLines, PsLines, G, Extra);
    var Seen: Integer:= 0;
    for var S: string in PsLines do
      if InGroup(S, G) then Inc(Seen);
    FRec.Add(G.Id, (Seen > 0) and (Miss = 0) and (Extra = 0),
      Format('ps-lines=%d only-in-ps=%d [%s] only-in-delphi=%d [%s]', [Seen, Miss, DMiss, Extra, DExtra]));
  end;
end;

procedure TDLT4gs3HarvestParityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs3HarvestParityTest.T1HarvestParityCheck(const pId: string);
begin
  if FSkip <> '' then Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HarvestParityCheck', ['P0 the PowerShell probe ran (exit 0, > 1000 lines)',
    'P1 lexer + conditional resolver (LEX RES UE SPLIT SPLITCODE)',
    'P2 Get-CliVerbFlagMap (VF FF FD RT DP GL NF NR NE OR)',
    'P3 Get-CliVerbSubcommandMap (VS SA SU)',
    'P4 DocsSurfaceHarvest (HV MS DV DB MC MX CK CL UR)']);
  TDUnitX.RegisterTestFixture(TDLT4gs3HarvestParityTest);

end.
