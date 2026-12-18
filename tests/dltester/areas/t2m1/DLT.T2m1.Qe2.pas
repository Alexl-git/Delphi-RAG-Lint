unit DLT.T2m1.Qe2;

/// <summary>Twin of run_v156_QE2.ps1: `compare` reads a snapshot written before 1.56 and one written by 1.56 in each of the three formats (.txt report, .csv forms map, graph .dot / bundle): old to new with no change is exit 0, with one known change (Reset starts writing TFoo.FName) is exit 1 with the same difference.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_QE2.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1Qe2Test = class
  strict private
    FRec: TC4Rec;
    FSkip: string;  // non-empty: the machine has no Graphviz dot.exe, every check reports SKIP with this reason
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure M1Qe2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Engine,
  DLT.Process,
  DLT.Paths;

const
  SpawnTimeoutMs = 120000;
  ExpectedChecks = 25;

/// <summary>Runs the engine as a child process (an argument with a double quote cannot go through the in-process ParamStr) in the scratch folder; the environment is inherited.</summary>
/// <param name="pFx">The scratch fixture.</param>
/// <param name="pArgs">Verb and arguments.</param>
/// <returns>Exit code and both streams.</returns>
function Spawn(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pFx.Work, SpawnTimeoutMs);
end;

/// <summary>The five spellings a who-writes answer of this fixture can hold, 1.56 to 1.55.</summary>
function ToOldStyle(const pText: string): string;
begin
  Result:= pText.Replace('--target ', '-Target ').Replace('--project ', '-Project ').Replace('--depth ', '-Depth ').Replace('--cap ', '-Cap ').Replace('--max-rows ', '-MaxRows ');
end;

/// <summary>The +/- lines of a text compare, sorted: what the diff says, whatever order the hunks print in.</summary>
function DiffLines(const pOut: string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pOut.Split([#10]) do
  begin
    var Ln: string:= S.TrimRight([#13]);
    if Ln.StartsWith('+ ') or Ln.StartsWith('- ') then
      Result:= Result + [Ln];
  end;
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
end;

/// <summary>The elements of an array path joined by a comma.</summary>
function Joined(pRoot: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  var V: TJSONValue:= pRoot.FindValue(pPath);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + (if Result = '' then '' else ',') + E.Value;
end;
const
  Cases: array[0..2] of array[0..2] of string = (('bundle, 1.55-style', 'B', 'O'), ('bundle, 1.56-style', 'B', 'N'), ('.dot file, 1.55-style', 'D', 'O'));

procedure TDLT2m1Qe2Test.SetupFixture;  // dl:ok cyclomatic-complexity@d51b -- REVIEWED 2026-12-04 DTEST2m: one-script twin: straight-line list of the runner checks
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mqe2');
  SetEnvironmentVariable('DRAGLINT_ASK_REPORT', PChar(Fx.P('no-such-Ask-Report.ps1')));
  try
    Fx.CopyFixture('tests\fixtures\compare-verb', 'proj');
    var Proj: string:= Fx.P('proj\Cmp.dproj');
    var Db: string:= Fx.P('cmp.sqlite');
    var PasU: string:= Fx.P('proj\Unit1.pas');
    var Target: string:= 'Unit1.TFoo.FName';
    var Bundles: string:= Fx.P('bundles');
    var Index: TFunc<string, Boolean>:=
      function(pId: string): Boolean
      begin
        var X: TDLRunResult:= TTwinKit.Eng(Fx, ['index', '--project', Proj, '--db', Db]);
        Result:= (X.ExitCode = 0) and FileExists(Db);
        FRec.Add(pId, Result, 'exit=' + IntToStr(X.ExitCode) + ' err=' + X.StdErr);
      end;
    Index('setup: index the fixture into the temp DB');
    // the 1.56 answer (cap 1) and its 1.55 spelling
    var Ask: TDLRunResult:= TTwinKit.Eng(Fx, ['ask', 'who-writes', '--target', Target, '--project', Proj, '--db', Db, '--cap', '1', '--plain', '--out-root', Bundles]);
    if Ask.StdErr.Contains('Graphviz dot not found') then
    begin
      // 1.67 INT: no dot.exe on this machine (DRAGLINT_DOT unset, not on PATH, no %ProgramFiles%\Graphviz) -- a missing
      // dependency, not a product failure: every check of this twin reports SKIP with the reason.
      FSkip:= 'Graphviz dot.exe not found (set DRAGLINT_DOT or install Graphviz): ' + Ask.StdErr.Trim;
      Exit;
    end;
    var CapNote: string:= '(--cap 1; raise --cap to see them)';
    FRec.Add('setup: 1.56 answer has a CLI-style COMMAND and the cap note', (Ask.ExitCode = 0) and TRegEx.IsMatch(Ask.StdOut, '^COMMAND who-writes --target ', [roMultiLine]) and Ask.StdOut.Contains(CapNote), 'exit=' + IntToStr(Ask.ExitCode) + ' out=' + Ask.StdOut + ' err=' + Ask.StdErr);
    var New156: string:= Fx.P('new156.txt');
    var Old155: string:= Fx.P('old155.txt');
    TFile.WriteAllText(New156, Ask.StdOut, TEncoding.UTF8);
    var OldText: string:= ToOldStyle(Ask.StdOut);
    TFile.WriteAllText(Old155, OldText, TEncoding.UTF8);
    FRec.Add('setup: the 1.55 spelling differs in the COMMAND and the note', TRegEx.IsMatch(OldText, '^COMMAND who-writes -Target ', [roMultiLine]) and OldText.Contains('(-Cap 1; raise -Cap to see them)') and not OldText.Contains('--cap'), OldText);
    // the chart is asked WITHOUT a cap: a capped chart keeps its nodes when a writer is added
    var AskG: TDLRunResult:= TTwinKit.Eng(Fx, ['ask', 'who-writes', '--target', Target, '--project', Proj, '--db', Db, '--plain', '--out-root', Bundles]);
    var Bundle: string:= '';
    var M: TMatch:= TRegEx.Match(AskG.StdOut, '^BUNDLE (.+?)\s*$', [roMultiLine]);
    if M.Success then
      Bundle:= M.Groups[1].Value;
    var OldBundle: string:= Fx.P('oldbundle');
    var HaveGraph: Boolean:= (Bundle <> '') and FileExists(TPath.Combine(Bundle, 'graph.dot'));
    FRec.Add('setup: the answer''s bundle holds graph.dot', HaveGraph, 'bundle=' + Bundle);
    var OldDot: string:= Fx.P('old-chart.dot');
    if HaveGraph then
    begin
      TDirectory.Copy(Bundle, OldBundle);
      TFile.Copy(TPath.Combine(OldBundle, 'graph.dot'), OldDot);
    end;
    var CmdOld: string:= Format('who-writes -Target "%s" -Project "%s" -Cap 1', [Target, Proj]);
    var ChartOld: string:= Format('who-writes -Target "%s" -Project "%s"', [Target, Proj]);
    var ChartNew: string:= Format('who-writes --target "%s" --project "%s"', [Target, Proj]);

    // nothing changed yet
    var R: TDLProcResult:= Spawn(Fx, ['compare', '--old', Old155, '--db', Db]);
    FRec.Add('Q2-TXT-SAME exit 0 for a 1.55-style report', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' out=' + R.StdOut + ' err=' + R.StdErr);
    FRec.Add('Q2-TXT-SAME says no differences, no WARNING', R.StdOut.Contains('result: no differences') and not (R.StdOut + R.StdErr).Contains('WARNING', True), R.StdOut + R.StdErr);
    R:= Spawn(Fx, ['compare', '--old', Old155, '--new', New156]);
    FRec.Add('Q2-TXT-TWO 1.55 file against 1.56 file is exit 0', (R.ExitCode = 0) and R.StdOut.Contains('result: no differences'), 'exit=' + IntToStr(R.ExitCode) + ' out=' + R.StdOut + ' err=' + R.StdErr);
    R:= Spawn(Fx, ['compare', '--old', New156, '--command', CmdOld, '--db', Db]);
    FRec.Add('Q2-TXT-CMD a 1.55-style --command is the same question', (R.ExitCode = 0) and not (R.StdOut + R.StdErr).Contains('WARNING', True), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut + R.StdErr);
    R:= Spawn(Fx, ['compare', '--old', Old155, '--command', CmdOld.Replace('-Cap 1', '-Cap 2'), '--db', Db]);
    FRec.Add('Q2-TXT-CMD a real cap change is named as the flag', (R.StdOut + R.StdErr).Contains('differs from the report''s COMMAND: --cap: 1 vs 2', True), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut + R.StdErr);

    var CsvA: string:= TFile.ReadAllText(TDLPaths.Repo('tests\charts\fixtures\forms\a.csv'));
    var CsvA2: string:= Fx.P('a-refooted.csv');
    TFile.WriteAllText(CsvA2, CsvA.Replace('forms-csv algorithm v7', 'forms-csv algorithm v8').Replace('2026-10-10 14:32:00', '2026-11-27 09:00:00'), TEncoding.UTF8);
    FRec.Add('setup: the re-footed CSV is another file', CsvA <> TFile.ReadAllText(CsvA2), 'same file');
    R:= Spawn(Fx, ['compare', '--old', TDLPaths.Repo('tests\charts\fixtures\forms\a.csv'), '--new', CsvA2]);
    FRec.Add('Q2-CSV-SAME an old CSV against the same rows under a newer footer is exit 0', (R.ExitCode = 0) and R.StdOut.Contains('result: no differences'), 'exit=' + IntToStr(R.ExitCode) + ' out=' + R.StdOut + ' err=' + R.StdErr);
    R:= Spawn(Fx, ['compare', '--old', TDLPaths.Repo('tests\charts\fixtures\forms\a.csv'), '--new', TDLPaths.Repo('tests\charts\fixtures\forms\b.csv')]);
    var CsvDiff: TArray<string>:= DiffLines(R.StdOut);
    FRec.Add('Q2-CSV-DIFF a.csv -> b.csv is exit 1', R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode) + ' err=' + R.StdErr);
    var Gone: string:= '';
    var Came: string:= '';
    for var S: string in CsvDiff do
    begin
      var F: TMatch:= TRegEx.Match(S, '"(Tfrm\w+)"');
      if F.Success and S.StartsWith('- ') then
        Gone:= Gone + (if Gone = '' then '' else ',') + F.Groups[1].Value;
      if F.Success and S.StartsWith('+ ') then
        Came:= Came + (if Came = '' then '' else ',') + F.Groups[1].Value;
    end;
    FRec.Add('Q2-CSV-DIFF exactly the known rows', (Gone = 'TfrmOrders,TfrmCustomers') and (Came = 'TfrmCustomers,TfrmHelp'), string.Join(' | ', CsvDiff));
    if HaveGraph then
    begin
      R:= Spawn(Fx, ['compare', '--old', OldBundle, '--command', ChartOld, '--db', Db, '--out-root', Bundles]);
      FRec.Add('Q2-GRAPH-SAME old bundle, 1.55-style --command, exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' out=' + R.StdOut + ' err=' + R.StdErr);
      R:= Spawn(Fx, ['compare', '--old', OldBundle, '--command', ChartNew, '--db', Db, '--out-root', Bundles]);
      FRec.Add('Q2-GRAPH-SAME old bundle, 1.56-style --command, exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' out=' + R.StdOut + ' err=' + R.StdErr);
    end;

    // the known difference: Reset now writes FName
    var T: string:= TFile.ReadAllText(PasU);
    var From: string:= 'procedure TFoo.Reset;'#13#10'begin'#13#10;
    FRec.Add('setup: Unit1.pas holds the empty Reset', T.Contains(From), 'no empty Reset');
    TFile.WriteAllText(PasU, T.Replace(From, From + '  FName:= '''';'#13#10), TEncoding.ASCII);
    Index('setup: re-index after the edit');
    var RNew: TDLProcResult:= Spawn(Fx, ['compare', '--old', New156, '--db', Db]);
    var Want: TArray<string>:= DiffLines(RNew.StdOut);
    FRec.Add('control: the 1.56-style old side sees the change', (RNew.ExitCode = 1) and (Length(Want) >= 2), 'exit=' + IntToStr(RNew.ExitCode) + ' out=' + RNew.StdOut + ' err=' + RNew.StdErr);
    var ROld: TDLProcResult:= Spawn(Fx, ['compare', '--old', Old155, '--db', Db]);
    var Got: TArray<string>:= DiffLines(ROld.StdOut);
    FRec.Add('Q2-TXT-DIFF exit 1 for the 1.55-style report', ROld.ExitCode = 1, 'exit=' + IntToStr(ROld.ExitCode) + ' err=' + ROld.StdErr);
    var Folded: TArray<string>:= nil;
    var SpelledOld: Integer:= 0;
    for var S: string in Got do
    begin
      Folded:= Folded + [S.Replace('-Cap', '--cap')];
      if S.StartsWith('- ') and S.Contains('--cap') then
        Inc(SpelledOld);
    end;
    FRec.Add('Q2-TXT-DIFF the same +/- lines as the 1.56-style old side, nothing more', string.Join(#10, Folded) = string.Join(#10, Want), 'got: ' + string.Join(' | ', Got) + '   want: ' + string.Join(' | ', Want));
    FRec.Add('Q2-TXT-DIFF the deleted line is shown in the spelling the old file holds', SpelledOld = 0, string.Join(' | ', Got));
    if HaveGraph then
    begin
      var Counts: TArray<string>:= nil;
      for var C: Integer:= 0 to High(Cases) do
      begin
        R:= Spawn(Fx, ['compare', '--old', (if Cases[C][1] = 'B' then OldBundle else OldDot), '--command', (if Cases[C][2] = 'O' then ChartOld else ChartNew), '--db', Db, '--format', 'json', '--out-root', Bundles]);
        var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
        try
          var Added: TJSONArray:= (if J <> nil then J.FindValue('graph.nodes_added') as TJSONArray else nil);
          var Removed: TJSONArray:= (if J <> nil then J.FindValue('graph.nodes_removed') as TJSONArray else nil);
          FRec.Add('Q2-GRAPH-DIFF ' + Cases[C][0] + ': exit 1, exactly the Reset node added, none removed', (R.ExitCode = 1) and (Added <> nil) and (Added.Count = 1) and Added.Items[0].Value.Contains('Reset', True) and (Removed <> nil) and (Removed.Count = 0), 'exit=' + IntToStr(R.ExitCode) + ' out=' + R.StdOut + ' err=' + R.StdErr);  // dl:ok boolean-expression-complexity@4d78 -- REVIEWED 2026-12-04 DTEST2m: conjunction of the runner check conditions
          if J <> nil then
            Counts:= Counts + [Joined(J, 'graph.nodes_added') + ' / ' + Joined(J, 'graph.nodes_removed') + ' / ' + Joined(J, 'graph.edges_added') + ' / ' + Joined(J, 'graph.edges_removed')];
        finally
          J.Free;
        end;
      end;
      FRec.Add('Q2-GRAPH-DIFF the same nodes and edges whichever style and form', (Length(Counts) = 3) and (Counts[0] = Counts[1]) and (Counts[1] = Counts[2]), string.Join('   |   ', Counts));  // dl:ok magic-literal@f252 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    end;
    // a check that silently did not run must not read as a pass (the runner's closing count check)
    FRec.Add('all ' + IntToStr(ExpectedChecks) + ' checks ran', FRec.Count = ExpectedChecks, 'ran ' + IntToStr(FRec.Count));
  finally
    SetEnvironmentVariable('DRAGLINT_ASK_REPORT', nil);
    Fx.Free;
  end;
end;

procedure TDLT2m1Qe2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1Qe2Test.M1Qe2Check(const pId: string);
begin
  if FSkip <> '' then
  begin
    Assert.Pass('SKIP: ' + FSkip);
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('M1Qe2Check', ['setup: index the fixture into the temp DB',
    'setup: 1.56 answer has a CLI-style COMMAND and the cap note',
    'setup: the 1.55 spelling differs in the COMMAND and the note',
    'setup: the answer''s bundle holds graph.dot',
    'Q2-TXT-SAME exit 0 for a 1.55-style report',
    'Q2-TXT-SAME says no differences, no WARNING',
    'Q2-TXT-TWO 1.55 file against 1.56 file is exit 0',
    'Q2-TXT-CMD a 1.55-style --command is the same question',
    'Q2-TXT-CMD a real cap change is named as the flag',
    'setup: the re-footed CSV is another file',
    'Q2-CSV-SAME an old CSV against the same rows under a newer footer is exit 0',
    'Q2-CSV-DIFF a.csv -> b.csv is exit 1',
    'Q2-CSV-DIFF exactly the known rows',
    'Q2-GRAPH-SAME old bundle, 1.55-style --command, exit 0',
    'Q2-GRAPH-SAME old bundle, 1.56-style --command, exit 0',
    'setup: Unit1.pas holds the empty Reset',
    'setup: re-index after the edit',
    'control: the 1.56-style old side sees the change',
    'Q2-TXT-DIFF exit 1 for the 1.55-style report',
    'Q2-TXT-DIFF the same +/- lines as the 1.56-style old side, nothing more',
    'Q2-TXT-DIFF the deleted line is shown in the spelling the old file holds',
    'Q2-GRAPH-DIFF bundle, 1.55-style: exit 1, exactly the Reset node added, none removed',
    'Q2-GRAPH-DIFF bundle, 1.56-style: exit 1, exactly the Reset node added, none removed',
    'Q2-GRAPH-DIFF .dot file, 1.55-style: exit 1, exactly the Reset node added, none removed',
    'Q2-GRAPH-DIFF the same nodes and edges whichever style and form',
    'all 25 checks ran']);
  TDUnitX.RegisterTestFixture(TDLT2m1Qe2Test);

end.