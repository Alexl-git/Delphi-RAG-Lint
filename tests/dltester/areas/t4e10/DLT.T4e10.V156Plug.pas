unit DLT.T4e10.V156Plug;

/// <summary>Twin of run_v156_PLUG.ps1: lane PLUG (1.56), the IDE panel's "new only" filter (G-55) and live routine metrics (G-54): the fixture PlugFix.pas is indexed, a CLI baseline is written, the first finding and the routine metrics are read from the engine, and tests\PlugPanelTests.dpr is built and run on them.</summary>
/// <remarks>FIXDCC: the harness build goes through TT4e10.GatedBat into a scratch folder (dcu and exe there). The runner's -ExpectRed switch (base-tree RED check) is not twinned: it is off in the battery. rsvars missing: the runner has no SKIP (its build step fails), the twin fails the build check the same way. 5 gate checks and the checks PlugPanelTests prints (73) -> one test each. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_PLUG.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V156PlugTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10PlugCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e10.Common;

const
  RUN_TIMEOUT_MS = 300000;
  C_INDEX = 'index of the fixture exits 0 (runner exit 2 otherwise)';
  C_BASE = 'the engine wrote a baseline';
  C_FIRST = 'the fixture produced a line finding (not unused-public-symbol)';
  C_BUILD = 'PlugPanelTests.dpr builds';
  C_RUN = 'PlugPanelTests exits 0 and prints "N passed, 0 failed"';
  PASS_PREFIX = 'PASS  ';
  FAIL_PREFIX = 'FAIL  ';
  // the checks PlugPanelTests prints ('PASS  <name>'): the runner shows them as its own, so the twin records one test per line
  InnerChecks: array[0..72] of string = (
    'path: setting wins',
    'path: default under _D-RAG',
    'path: nothing known',
    'no baseline: state',
    'no baseline: all kept',
    'caption applied',
    'caption no baseline',
    'keep rows: display order kept, dropped rows gone',
    'keep rows: nothing kept',
    'caret: inner wins',
    'caret: outer body',
    'caret: last body line',
    'caret: after outer',
    'caret: before any',
    'text',
    'text: no routine',
    'parse: stderr prefix skipped',
    'parse: not JSON',
    'parse: brace inside a stderr note skipped',
    'cache: baselined row dropped',
    'cache: same path + mtime serves the parsed baseline (no re-read)',
    'cache: a new mtime reloads the baseline',
    'buffer: unedited buffer = saved text, the baselined row is dropped',
    'buffer: an edited unsaved line reads as new although the file on disk is unchanged',
    'buffer: only the edited line is new, the row 2 was never in the baseline, so it is new too',
    'buffer: the buffer wins over a changed file on disk; LF, indent and no final EOL are fine',
    'buffer: a row beyond the buffer reads as empty text and is new',
    'buffer: no baseline file keeps every row',
    'parity: disk path drops the two baselined duplicates, keeps the third',
    'parity: buffer path gives the same answer as the disk path',
    'row: place= after [impl]',
    'row: place= right after the location',
    'row: forward at line suffix + place=',
    'row: columns',
    'row: header is not a row',
    'row: separator is not a row',
    'row: summary is not a row',
    'row: note is not a row',
    'qname: one row -> its qualified name',
    'qname: forward + impl rows of ONE symbol -> that name',
    'qname: two different symbols -> empty (ambiguous)',
    'qname: no row -> empty',
    'qname: not JSON -> empty',
    'allow: rule of the finding on line 13',
    'allow: second finding, line 20',
    'allow: no finding on the line -> empty',
    'allow: not JSON -> empty',
    'dbs: all three kept',
    'dbs: project databases first in their order, library last',
    'dbs: no --db -> none',
    'dbs: label is the file name without extension',
    'sql: blank text builds nothing',
    'sql: anywhere pattern is %a%b%c%',
    'sql: contains pattern is %abc%',
    'sql: starts pattern is abc%',
    'sql: one letter is always starts-with',
    'sql: _ and % in the text are escaped',
    'sql: single quotes in the text come out doubled (even count)',
    'sql: a backslash never precedes a quote it could escape on the command line',
    'sql: no double quote survives',
    'sql: ranked before the limit',
    'sql: word-start glob for OT',
    'sql json: rows parsed',
    'sql json: no rows is still an answer',
    'sql json: garbage is no answer',
    'cmd line',
    'engine baseline: applied',
    'engine baseline: baselined finding dropped, other rule kept',
    'engine baseline: same rule on another line text is new',
    'engine metrics: routine rows read',
    'engine metrics: Classify has cyclomatic > 1',
    'engine metrics: caret in Classify body names it',
    'engine metrics: caret in Inner picks Inner, not Outer');

function Ids: TArray<string>;
begin
  Result:= [C_INDEX, C_BASE, C_FIRST, C_BUILD, C_RUN];
  for var S: string in InnerChecks do
    Result:= Result + [S];
end;

procedure TDLT4e10V156PlugTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10plug');
  var Mine: TArray<string>:= Ids;
  try
    try
      var Src: string:= Fx.P('src');
      var Dcu: string:= Fx.P('dcu');
      TDirectory.CreateDirectory(Src);
      TDirectory.CreateDirectory(Dcu);
      var Fixture: string:= TPath.Combine(Src, 'PlugFix.pas');
      TFile.Copy(TDLPaths.Repo('tests\fixtures\v156\PLUG\PlugFix.pas'), Fixture, True);
      var Baseline: string:= Fx.P('lint-baseline.json');
      var MetricsFile: string:= Fx.P('metrics.json');
      var Ix: TC4Res:= Fx.Run(['index', Src, '--db', Fx.Db]);
      FRec.Add(C_INDEX, Ix.Code = 0, 'exit ' + Ix.Code.ToString);
      if Ix.Code <> 0 then
      begin
        TT4e10.NotReached(FRec, Mine, FRec.Count, 'index failed');
        Exit;
      end;
      var W: TC4Res:= Fx.Run(['lint', Fixture, '--db', Fx.Db, '--write-baseline', Baseline]);
      Fx.OutOnly:= True;
      var L: TC4Res:= Fx.Run(['lint', Fixture, '--db', Fx.Db, '--json']);
      var M: TC4Res:= Fx.Run(['metrics', '--db', Fx.Db, '--level', 'routine', '--in', Fixture, '--top', '0', '--json']);
      TFile.WriteAllText(MetricsFile, M.Out, TUTF8Encoding.Create(False));
      FRec.Add(C_BASE, TFile.Exists(Baseline), 'exit ' + W.Code.ToString + ' ' + TT4e10.Tail(W.Out, 3));  // dl:ok magic-literal@df67 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      var FirstRule: string:= '';
      var FirstLine: Integer:= 0;
      if L.J is TJSONArray then
        for var V: TJSONValue in TJSONArray(L.J) do
          if (FirstRule = '') and (V is TJSONObject) and (C4Str(V, 'rule') <> 'unused-public-symbol') then
          begin
            FirstRule:= C4Str(V, 'rule');
            FirstLine:= C4Int(V, 'start_line');
          end;
      FRec.Add(C_FIRST, FirstRule <> '', 'first=' + FirstRule + ' line ' + FirstLine.ToString);
      if (not TFile.Exists(Baseline)) or (FirstRule = '') or (not TT4eDcc.Available) then
      begin
        if not TT4eDcc.Available then  // dl:ok negated-condition-with-else@f9f9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test branch order mirrors the runner
          FRec.Add(C_BUILD, False, 'rsvars.bat not found')
        else
          FRec.Add(C_BUILD, False, 'not reached: no baseline or no finding');
        TT4e10.NotReached(FRec, Mine, FRec.Count, 'no build');
        Exit;
      end;
      var S: string:= TDLPaths.Repo('src');
      var Units: string:= S + '\core;' + S + '\lint;' + S + '\delphi-plugin';
      var B: TDLProcResult:= TT4e10.GatedBat(Fx.Work, 'build.bat', ['cd /d "' + TDLPaths.Repo('tests') + '"',
        'dcc64 -B -Q -E"' + Fx.Work + '" -N0"' + Dcu + '" -U"' + Units + '" -NSSystem;Winapi PlugPanelTests.dpr']);
      var Built: Boolean:= C4Rx(B.StdOut, 'BUILD_EXITCODE=0');
      FRec.Add(C_BUILD, Built, TT4e10.Tail(B.StdOut, 4));  // dl:ok magic-literal@e74a -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      if not Built then
      begin
        FRec.Add(C_RUN, False, 'not reached: compile failed');
        TT4e10.NotReached(FRec, Mine, FRec.Count, 'compile failed');
        Exit;
      end;
      var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(Fx.Work, 'PlugPanelTests.exe'), [Fixture, Baseline, MetricsFile, FirstRule,
        FirstLine.ToString], Fx.Work, RUN_TIMEOUT_MS);
      FRec.Add(C_RUN, (R.ExitCode = 0) and C4Rx(R.Both, '(\d+) passed, 0 failed'), 'exit ' + R.ExitCode.ToString + ' ' + TT4e10.Tail(R.Both, 4));  // dl:ok magic-literal@5322 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      for var Line: string in TT4e10.Lines(R.Both) do
        if Line.StartsWith(PASS_PREFIX) then
          FRec.Add(Line.Substring(PASS_PREFIX.Length).TrimRight, True, Line)
        else if Line.StartsWith(FAIL_PREFIX) then
          FRec.Add(Line.Substring(FAIL_PREFIX.Length).TrimRight, False, Line);
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Mine, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e10V156PlugTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V156PlugTest.TT4e10PlugCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10PlugCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V156PlugTest);

end.
