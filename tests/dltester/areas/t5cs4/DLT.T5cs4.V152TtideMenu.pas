unit DLT.T5cs4.V152TtideMenu;

/// <summary>Twin of tests\plugin\run_v152_TTIDE_menu.ps1: the Field Repository submenu -- 22 TTIDE rows under "Field
/// Repository", the six 1.52 items visible, every row off shows none, the generator / dry-run / command-line helpers, and the six
/// FULL ide-menu paths of features\entries\field-repository.json.</summary>
/// <remarks>78 tests: the 54 checks of the runner's generated FieldRepoMenuCheck.dpr and 7 of 2.14, 4 of 2.16, 7 of 2.20 (linked in-process: Cmd152 + Cmd.FieldRepo,
/// whose ToolsAPI half sits behind {$IFNDEF CONSOLE}; DLTester builds with -CC; the TTIDE rows are filtered from the process-global
/// table, as the program does) and the runner's 6 entry-path checks. Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_v152_TTIDE_menu.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4V152TtideMenuTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program's checks and the entry checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4V152TtideMenuCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  Vcl.Menus,
  DLT.T5cs4.Common,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.Cmd.FieldRepo;

const
  CHECKS = 78;
  TTIDE_ROWS = 22;
  SUMMARY_CAP = 10;
  SUMMARY_SMALL_CAP = 2;
  ENTRY = 'features\entries\field-repository.json';
  DOMAIN_ENTRY = 'features\entries\repo-suggest-by-domain.json';
  DOMAIN_CAPTION = 'Suggest Formats and Alignment by Domain...';
  SHOWN: array[0..5] of string = ('Open Field Repository Editor...', 'Refresh Schema from Database...', 'FDMemTable from CSV...',
    'Generate / Update ORM Source...', 'Generate DataService Units...', 'Param Array Assistant...');

procedure Check(pCond: Boolean; const pWhat: string);
begin
  S3Check(pWhat, pCond);
end;

function Fixture: TMenuItem;
begin
  Result:= TMenuItem.Create(nil);
  S4AddItem(Result, 'Rename Symbol...', nil);
end;

/// <summary>The generated FieldRepoMenuCheck.dpr main block, verbatim apart from the console output.</summary>
procedure RunProgram;
var
  lTable, lMine: TArray<TCmd152Command>;  // dl:ok local-var-casing@48a8 -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lRoot: TMenuItem;  // dl:ok local-var-casing@923f -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lVisible, lFull: string;  // dl:ok local-var-casing@a822 -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lCmd: TCmd152Command;  // dl:ok local-var-casing@3413 -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
begin
  try
    lTable:= Cmd152Table;
    SetLength(lMine, 0);
    for lCmd in lTable do
      if lCmd.OwnerLane = 'TTIDE' then lMine:= lMine + [lCmd];
    Check(Length(lMine) = TTIDE_ROWS, 'twenty-two rows (six TTIDE, three TT-DIALOG, one 1.56 grid-copy, three 1.60 grid rows, two 1.61 gen rows, one 1.62 lookup-source row, one 2.14 setup-like row, one 2.14 suggest-by-name row, one 2.14 preview-change row, two 2.16 field event rows, one 2.20 suggest-by-domain row), got ' + IntToStr(Length(lMine)));
    for lCmd in lMine do Check(lCmd.ParentPath = 'Field Repository', lCmd.Id + ' parent path');
    lRoot:= Fixture;
    try
      BuildCmd152Menu(lRoot, lMine, S4AddItem);
      lVisible:= DumpMenuTree(lRoot, True);
      lFull:= DumpMenuTree(lRoot, False);
    finally
      lRoot.Free;
    end;
    Check(Pos('Field Repository', lFull) > 0, 'submenu in the full tree');  // dl:ok pos-for-contains@46c1 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    for lCmd in lMine do Check(Pos(lCmd.Caption, lFull) > 0, lCmd.Caption + ' in the full tree');  // dl:ok pos-for-contains@d379 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check(Pos('Open Field Repository Editor...', lVisible) > 0, 'Open editor visible');  // dl:ok pos-for-contains@9cab -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check(Pos('Refresh Schema from Database...', lVisible) > 0, 'Refresh visible');  // dl:ok pos-for-contains@45eb -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check(Pos('FDMemTable from CSV...', lVisible) > 0, 'FDMemTable visible');  // dl:ok pos-for-contains@011c -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check(Pos('Generate / Update ORM Source...', lVisible) > 0, 'ORM visible');  // dl:ok pos-for-contains@65c9 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check(Pos('Generate DataService Units...', lVisible) > 0, 'DataService visible');  // dl:ok pos-for-contains@a0a4 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check(Pos('Param Array Assistant...', lVisible) > 0, 'Param Array visible');  // dl:ok pos-for-contains@d1b9 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    { positive control: every row off shows none }
    for var i:= 0 to High(lMine) do lMine[i].Visible:= False;
    lRoot:= Fixture;
    try
      BuildCmd152Menu(lRoot, lMine, S4AddItem);
      lVisible:= DumpMenuTree(lRoot, True);
    finally
      lRoot.Free;
    end;
    Check(Pos('Param Array Assistant...', lVisible) = 0, 'control: switched-off row hidden');  // dl:ok pos-for-contains@74b7 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    { 1b: generator arguments and the dry-run summary }
    Check(FieldRepoGenArgs('C:\c d', '', '', '', False) = '--code-dir "C:\c d"', 'gen args code dir: ' + FieldRepoGenArgs('C:\c d', '', '', '', False));  // dl:ok hardcoded-absolute-path@5225 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check(FieldRepoGenArgs('', 's', 'c', 'A,B', True) = '--server-dir "s" --client-dir "c" --table "A,B" --apply', 'gen args all: ' + FieldRepoGenArgs('', 's', 'c', 'A,B', True));
    Check(FieldRepoRunSummary('changed x.pas'#13#10'--- a'#13#10'+++ b'#13#10'@@ line 3 @@'#13#10'-old'#13#10'+new'#13#10'repo update-orm: 0 new, 1 changed', SUMMARY_CAP) =
      'changed x.pas'#13#10'repo update-orm: 0 new, 1 changed', 'summary drops diff lines');
    Check(Pos('more lines', FieldRepoRunSummary('a'#13#10'b'#13#10'c', SUMMARY_SMALL_CAP)) > 0, 'summary caps the line count');  // dl:ok pos-for-contains@1f2d -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    { command line }
    var s: string:= FieldRepoCommandLine('C:\x y\drag-lint.exe', 'refresh-schema', 'C:\p q\a.dproj', '--dry-run');  // dl:ok hardcoded-absolute-path@8ac8 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check(s = '"C:\x y\drag-lint.exe" repo refresh-schema --project "C:\p q\a.dproj" --dry-run', 'command line: ' + s);
    Check(FieldRepoCommandLine('e.exe', 'info', 'a.dproj', '') = '"e.exe" repo info --project "a.dproj"', 'command line without extra');
    { masked input: the VCL InputQuery masks the edit when the prompt starts with #31 }
    Check(MaskedPrompt('Pw:') = #31 + 'Pw:', 'MaskedPrompt prefixes #31');
    { 2.20: what the two suggest rows ask }
    Check(FieldRepoSuggestArgs(True, ' ORDERS, "RET" ') = '--table "ORDERS,RET" --all', 'domain with tables: ' + FieldRepoSuggestArgs(True, ' ORDERS, "RET" '));
    Check(FieldRepoSuggestArgs(True, ' ') = '', 'domain without tables: ' + FieldRepoSuggestArgs(True, ' '));
    Check((FieldRepoSuggestArgs(False, '') = '--offers-only') and (FieldRepoSuggestArgs(False, 'A') = '--table "A"'), 'by name as before');
    { 2.14: the index of the project goes to the engine, else "uses clauses not cleaned: no index (--db)" }
    Check(FieldRepoIndexArgs('C:\p q\a.sqlite', 'L.sqlite') = '--db "C:\p q\a.sqlite" --library-db "L.sqlite"', 'index args: ' + FieldRepoIndexArgs('C:\p q\a.sqlite', 'L.sqlite'));  // dl:ok hardcoded-absolute-path -- fixture path, never opened on disk
    Check(FieldRepoIndexArgs('a.sqlite', '') = '--db "a.sqlite"', 'index args without a library: ' + FieldRepoIndexArgs('a.sqlite', ''));
    Check(FieldRepoIndexArgs('', 'L.sqlite') = '', 'no project index: no index args');
    { 2.14: one of the two folders is enough; the run goes on and its title says which units it leaves out }
    var Note: string;
    Check(OrmTwinScope('s', 'c', Note) and (Note = ''), 'both folders: no note');
    Check(OrmTwinScope('s', '', Note) and (Note = '_SERVER units only: no folder chosen for the _CLIENT units'), 'server folder alone: ' + Note);
    Check(OrmTwinScope('', 'c', Note) and (Note = '_CLIENT units only: no folder chosen for the _SERVER units'), 'client folder alone: ' + Note);
    Check(not OrmTwinScope('', '', Note) and Note.StartsWith('stopped: '), 'no folder: stopped with a message: ' + Note);
  except
    on E: Exception do
      Check(False, 'EXCEPTION: ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TDLT5cs4V152TtideMenuTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunProgram;
    var Paths: TArray<string>:= S4EntrySurfaces(ENTRY, 'ide-menu', 'path', '');
    for var C: string in SHOWN do
      Check(S4Has(Paths, 'drag-lint > Field Repository > ' + C), 'entry lacks ide-menu path ''drag-lint > Field Repository > ' + C + '''');
    { 2.20: the row of repo suggest-by-domain, its entry and its caption }
    Check(S4Has(S4EntrySurfaces(DOMAIN_ENTRY, 'ide-menu', 'path', ''), 'drag-lint > Field Repository > ' + DOMAIN_CAPTION), 'the entry of suggest-by-domain names the menu item');
    var HasRow: Boolean:= False;
    for var Row: TCmd152Command in Cmd152Table do
      HasRow:= HasRow or (Row.Visible and (Row.Id = 'field-repository-22-suggest-by-domain') and (Row.Caption = DOMAIN_CAPTION));
    Check(HasRow, 'a visible row for suggest-by-domain');
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4V152TtideMenuTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4V152TtideMenuTest.T5cs4V152TtideMenuCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4V152TtideMenuCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4V152TtideMenuTest);

end.
