unit DLT.T5cs4.V152HbideMenu;

/// <summary>Twin of tests\plugin\run_v152_HBIDE_menu.ps1: "Check Initialization of Identifier at Cursor..." -- the check-init
/// row of the 1.52 command table (visible, HBIDE, Analyze + editor right-click, enabled on an identifier), CheckInitCommandLine,
/// CheckInitMessages on canned check-init --json answers, the registry entry, and the live leg against the lane engine.</summary>
/// <remarks>25 tests: the 21 checks of the runner's generated CheckInitMenuCheck.dpr (linked in-process: Cmd152 + Cmd.CheckInit,
/// whose ToolsAPI half sits behind {$IFNDEF CONSOLE}; DLTester builds with -CC), the 2 registry-entry checks and the 2 live-leg
/// checks. The runner runs the live leg only with -Engine; the twin always runs it with DLTESTER_ENGINE_EXE on a scratch
/// fixture index (no real DB), the command run as CheckInitCommandLine built it (asserted equal to the spawned argv).
/// Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_v152_HBIDE_menu.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4V152HbideMenuTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program's checks, the entry checks and the live leg once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4V152HbideMenuCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.IOUtils,
  Vcl.Menus,
  DLT.T3s1.Common,
  DLT.T5cs4.Common,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.Cmd.CheckInit;

const
  CHECKS = 25;
  CAPTION = 'Check Initialization of Identifier at Cursor...';
  ENTRY = 'features\entries\check-init.json';
  LIVE_LINE = 14;
  LIVE_COL = 12;
  CARET_LINE = 14;
  CARET_COL = 12;
  EXIT_ONE = 1;
  EXIT_TWO = 2;
  MAY_JSON =
    '{"target":{"qname":"UnitA.GCache","kind":"unit-var","file":"C:\\src\\UnitA.pas","line":9,"type":"TCache","zero_value":"nil"},' +
    ' "verdict":"MAY-BE-UNSET","proven":false,"scope":"at","summary":"1 of 1 use may run before a writer",' +
    ' "reasons":["no-writer-on-path"],' +
    ' "uses":[{"file":"C:\\src\\UnitB.pas","line":14,"col":12,"routine":"UnitB.TForm1.FormCreate","verdict":"MAY-BE-UNSET",' +
    '   "reasons":["no-writer-on-path","event-order"],"why":"FormCreate can run before InitCache",' +
    '   "witness":[{"step":1,"routine":"Project1","file":"C:\\src\\Project1.dpr","line":20,"col":3,"note":"Application.CreateForm(TForm1)"},' +
    '              {"step":2,"routine":"UnitB.TForm1.FormCreate","file":"C:\\src\\UnitB.pas","line":14,"col":12,"note":"reads GCache"}]}],' +
    ' "writers":[{"file":"C:\\src\\UnitA.pas","line":30,"col":5,"routine":"UnitA.InitCache","how":"assign","resolved":true,"counts":true,"fired_by":"","callers":{"count":2,"top":["UnitC.Boot"]}},' +
    '            {"file":"C:\\src\\UnitD.pas","line":7,"col":3,"routine":"UnitD.TDm.DataModuleCreate","how":"assign","resolved":false,"counts":false,"fired_by":"OnCreate","callers":{"count":0,"top":[]}}],' +
    ' "roots":{"ordered":["Project1"],"unordered":0},' +
    ' "limits":["budget: 500 routines"],' +
    ' "budget":{"routines":12,"ms":40,"exhausted":false}}';
  SET_JSON =
    '{"target":{"qname":"UnitA.GReady","kind":"unit-var","file":"C:\\src\\UnitA.pas","line":10,"type":"Boolean","zero_value":"False"},' +
    ' "verdict":"SET","proven":true,"scope":"at","summary":"","reasons":[],' +
    ' "uses":[{"file":"C:\\src\\UnitB.pas","line":15,"col":7,"routine":"UnitB.Go","verdict":"SET","reasons":[],"why":"","witness":[]}],' +
    ' "writers":[],"roots":{"ordered":[],"unordered":0},"limits":[],"budget":{"routines":3,"ms":5,"exhausted":false}}';
  UNK_JSON =
    '{"target":{"qname":"UnitA.GLog","kind":"unit-var","file":"C:\\src\\UnitA.pas","line":11,"type":"TLog","zero_value":"nil"},' +
    ' "verdict":"UNKNOWN-CALLEE","proven":false,"scope":"at","summary":"UnitB.Go calls Plugin.Setup, which the index cannot resolve",' +
    ' "reasons":["unknown-callee"],' +
    ' "uses":[{"file":"C:\\src\\UnitB.pas","line":16,"col":3,"routine":"UnitB.Go","verdict":"MAY-BE-UNSET","reasons":["unknown-callee"],"why":"","witness":[]}],' +
    ' "writers":[],"roots":{"ordered":[],"unordered":0},"limits":[],"budget":{"routines":3,"ms":5,"exhausted":false}}';
  ERR_TXT = 'ERROR: check-init: --at names no variable or field'#13#10;

procedure Check(pCond: Boolean; const pWhat: string);
begin
  S3Check(pWhat, pCond);
end;

function Render(const pMsgs: TArray<TCheckInitMsg>): string;
const
  KINDS: array[TCheckInitMsgKind] of string = ('T', 'M');
begin
  Result:= '';
  for var M in pMsgs do
    Result:= Result + Format('%s|%s|%d|%d|%s', [KINDS[M.Kind], M.FileName, M.Line, M.Col, M.Text]) + sLineBreak;
end;

procedure Expect(const pGot, pWant, pWhat: string);
begin
  Check(pGot = pWant, pWhat + sLineBreak + '--- got ---' + sLineBreak + pGot + '--- want ---' + sLineBreak + pWant);
end;

/// <summary>The generated CheckInitMenuCheck.dpr main block, verbatim apart from the console output and the canned files
/// (string constants here, files in the runner).</summary>
procedure RunProgram;
var
  lMine: TArray<TCmd152Command>;  // dl:ok local-var-casing@6f98 -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lRoot: TMenuItem;  // dl:ok local-var-casing@923f -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lVisible: string;  // dl:ok local-var-casing@a749 -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lCmd: TCmd152Command;  // dl:ok local-var-casing@3413 -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lGot, lWant: string;  // dl:ok local-var-casing@be8b -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
begin
  try
    SetLength(lMine, 0);
    for lCmd in Cmd152Table do
      if lCmd.Id = 'check-init' then lMine:= lMine + [lCmd];
    Check(Length(lMine) = 1, 'one check-init row, got ' + IntToStr(Length(lMine)));
    if Length(lMine) = 1 then
    begin
      lCmd:= lMine[0];
      Check(lCmd.OwnerLane = 'HBIDE', 'owner lane');
      Check(lCmd.Visible, 'check-init row is visible');
      Check(lCmd.ParentPath = 'Analyze', 'parent path Analyze');
      Check(lCmd.Caption = CAPTION, 'caption: ' + lCmd.Caption);
      Check(lCmd.Surfaces = [csMainMenu, csEditorContext], 'main menu and editor right-click');
      Check(lCmd.Needs = cnSymbol, 'needs an identifier under the caret');
      Check(not Cmd152Enabled(lCmd, False, True), 'disabled without an identifier');
      Check(Cmd152Enabled(lCmd, True, False), 'enabled on an identifier');
      Check(Cmd152EditorPath(lCmd) = 'Editor context > drag-lint > ' + CAPTION, 'editor path: ' + Cmd152EditorPath(lCmd));
      lRoot:= TMenuItem.Create(nil);
      try
        BuildCmd152Menu(lRoot, lMine, S4AddItem);
        lVisible:= DumpMenuTree(lRoot, True);
      finally
        lRoot.Free;
      end;
      Check(lVisible = 'Analyze' + sLineBreak + '  ' + CAPTION + sLineBreak, 'visible tree Analyze > caption');
      { positive control: the same row switched off is not in the visible tree }
      lMine[0].Visible:= False;
      lRoot:= TMenuItem.Create(nil);
      try
        BuildCmd152Menu(lRoot, lMine, S4AddItem);
        Check(DumpMenuTree(lRoot, True) = '', 'control: a hidden row shows nothing');
      finally
        lRoot.Free;
      end;
    end;

    { command line for a caret position }
    lGot:= CheckInitCommandLine('C:\x y\drag-lint.exe', 'C:\p q\UnitB.pas', 'C:\d b\App.sqlite', CARET_LINE, CARET_COL);  // dl:ok hardcoded-absolute-path@6913 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Expect(lGot, '"C:\x y\drag-lint.exe" check-init --at "C:\p q\UnitB.pas:14:12" --db "C:\d b\App.sqlite" --json', 'command line');

    { MAY-BE-UNSET: use, witness hops, writers, limits }
    lGot:= Render(CheckInitMessages(MAY_JSON, EXIT_ONE));
    lWant:=
      'T||0|0|check-init UnitA.GCache: MAY-BE-UNSET -- 1 of 1 use may run before a writer' + sLineBreak +
      'M|C:\src\UnitB.pas|14|12|use in UnitB.TForm1.FormCreate: MAY-BE-UNSET [no-writer-on-path, event-order] -- FormCreate can run before InitCache' + sLineBreak +
      'M|C:\src\Project1.dpr|20|3|  1. Project1: Application.CreateForm(TForm1)' + sLineBreak +
      'M|C:\src\UnitB.pas|14|12|  2. UnitB.TForm1.FormCreate: reads GCache' + sLineBreak +
      'M|C:\src\UnitA.pas|30|5|writer UnitA.InitCache (assign), 2 caller(s)' + sLineBreak +
      'M|C:\src\UnitD.pas|7|3|writer UnitD.TDm.DataModuleCreate (assign, fired by OnCreate, unresolved, not counted), 0 caller(s)' + sLineBreak +
      'M||0|0|limit: budget: 500 routines' + sLineBreak;
    Expect(lGot, lWant, 'MAY-BE-UNSET lines');

    { SET: title, the use, no hint }
    lGot:= Render(CheckInitMessages(SET_JSON, 0));
    lWant:=
      'T||0|0|check-init UnitA.GReady: SET' + sLineBreak +
      'M|C:\src\UnitB.pas|15|7|use in UnitB.Go: SET' + sLineBreak;
    Expect(lGot, lWant, 'SET lines');
    Check(Pos('checkInit', lGot) = 0, 'SET carries no callee hint');  // dl:ok pos-for-contains@4b58 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

    { UNKNOWN-CALLEE (HBTAIL): the hint is there -- positive control of the check above }
    lGot:= Render(CheckInitMessages(UNK_JSON, EXIT_ONE));
    lWant:=
      'T||0|0|check-init UnitA.GLog: UNKNOWN-CALLEE -- UnitB.Go calls Plugin.Setup, which the index cannot resolve' + sLineBreak +
      'M||0|0|UNKNOWN-CALLEE: a call the index cannot resolve may set it; answer the callee in <project>\_D-RAG\drag-lint-project.json "checkInit": {"callees": {"<Name>": "sets" or "reads"}}' + sLineBreak +
      'M|C:\src\UnitB.pas|16|3|use in UnitB.Go: MAY-BE-UNSET [unknown-callee]' + sLineBreak;
    Expect(lGot, lWant, 'UNKNOWN-CALLEE lines');
    Check(Pos('checkInit', lGot) > 0, 'UNKNOWN-CALLEE carries the callee hint');  // dl:ok pos-for-contains@4b63 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

    { engine error: one title with the first output line }
    lGot:= Render(CheckInitMessages(ERR_TXT, EXIT_TWO));
    Expect(lGot, 'T||0|0|check-init failed (exit 2): ERROR: check-init: --at names no variable or field' + sLineBreak, 'error line');
    lGot:= Render(CheckInitMessages('', EXIT_TWO));
    Expect(lGot, 'T||0|0|check-init failed (exit 2): no output' + sLineBreak, 'error without output');
    lGot:= Render(CheckInitMessages('not json', EXIT_ONE));
    Expect(lGot, 'T||0|0|check-init failed (exit 1): not json' + sLineBreak, 'exit 1 without a JSON answer');
  except
    on E: Exception do
      Check(False, 'EXCEPTION: ' + E.ClassName + ': ' + E.Message);
  end;
end;

/// <summary>The runner's live leg (5.): a two-unit fixture indexed by the lane engine, the built command line run, its output parsed.</summary>
procedure RunLive(pFx: TC4Fx);
const
  UNIT_SRC = 'unit HbCfg;'#13#10#13#10'interface'#13#10#13#10'var'#13#10'  GCount: Integer;'#13#10#13#10'procedure Bump;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure Bump;'#13#10'begin'#13#10'  GCount:= GCount + 1;'#13#10'end;'#13#10#13#10 +
    'initialization'#13#10'  GCount:= 1;'#13#10'end.'#13#10;
  PROG_SRC = 'program HbLive;'#13#10#13#10'uses'#13#10'  HbCfg in ''HbCfg.pas'';'#13#10#13#10'begin'#13#10'  Bump;'#13#10'end.'#13#10;
begin
  var Dir: string:= pFx.P('live');
  TDirectory.CreateDirectory(Dir);
  TFile.WriteAllText(TPath.Combine(Dir, 'HbCfg.pas'), UNIT_SRC, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'HbLive.dpr'), PROG_SRC, TEncoding.ASCII);
  var Db: string:= pFx.P('live.sqlite');
  TT3.Go(pFx, ['index', Dir, '--db', Db]);
  var UnitPath: string:= TPath.Combine(Dir, 'HbCfg.pas');
  var At: string:= UnitPath + ':' + IntToStr(LIVE_LINE) + ':' + IntToStr(LIVE_COL);
  var Built: string:= CheckInitCommandLine(TT3.Exe, UnitPath, Db, LIVE_LINE, LIVE_COL);
  var R:= TT3.Go(pFx, ['check-init', '--at', At, '--db', Db, '--json']);
  var Lines: TArray<string>:= Render(CheckInitMessages(R.StdOut, R.ExitCode)).Split([sLineBreak], TStringSplitOptions.ExcludeEmpty);
  Check((Built = Format('"%s" check-init --at "%s" --db "%s" --json', [TT3.Exe, At, Db])) and (Length(Lines) >= 1) and
    Lines[0].StartsWith('T||0|0|check-init HbCfg.GCount: SET'),
    'live: title is ''' + (if Length(Lines) > 0 then Lines[0] else '') + ''' (exit ' + IntToStr(R.ExitCode) + '; built: ' + Built + ')');
  var N: Integer:= 0;
  for var L: string in Lines do
    if L.StartsWith('M|' + UnitPath + '|14|12|use in ') and L.Contains(': SET') then
      Inc(N);
  Check(N = 1, 'live: no use line at HbCfg.pas:14:12');
end;

procedure TDLT5cs4V152HbideMenuTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs4hbide');
  try
    RunProgram;
    var Menu: TArray<string>:= S4EntrySurfaces(ENTRY, 'ide-menu', 'path', '');
    var Ctx: TArray<string>:= S4EntrySurfaces(ENTRY, 'ide-context', 'caption', 'Editor');
    Check(S4Has(Menu, 'drag-lint > Analyze > ' + CAPTION), 'entry lacks ide-menu path ''drag-lint > Analyze > ' + CAPTION + ''' (has: ' + string.Join('; ', Menu) + ')');
    Check(S4Has(Ctx, 'drag-lint > ' + CAPTION), 'entry lacks ide-context caption ''drag-lint > ' + CAPTION + ''' (has: ' + string.Join('; ', Ctx) + ')');
    RunLive(Fx);
  finally
    Fx.Free;
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4V152HbideMenuTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4V152HbideMenuTest.T5cs4V152HbideMenuCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4V152HbideMenuCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4V152HbideMenuTest);

end.
