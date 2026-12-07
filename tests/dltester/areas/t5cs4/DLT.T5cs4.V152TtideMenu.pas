unit DLT.T5cs4.V152TtideMenu;

/// <summary>Twin of tests\plugin\run_v152_TTIDE_menu.ps1: the Field Repository submenu -- 16 TTIDE rows under "Field
/// Repository", the six 1.52 items visible, every row off shows none, the generator / dry-run / command-line helpers, and the six
/// FULL ide-menu paths of features\entries\field-repository.json.</summary>
/// <remarks>54 tests: the 48 checks of the runner's generated FieldRepoMenuCheck.dpr (linked in-process: Cmd152 + Cmd.FieldRepo,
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
  CHECKS = 54;
  TTIDE_ROWS = 16;
  SUMMARY_CAP = 10;
  SUMMARY_SMALL_CAP = 2;
  ENTRY = 'features\entries\field-repository.json';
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
  lTable, lMine: TArray<TCmd152Command>;
  lRoot: TMenuItem;
  lVisible, lFull: string;
  lCmd: TCmd152Command;
begin
  try
    lTable:= Cmd152Table;
    SetLength(lMine, 0);
    for lCmd in lTable do
      if lCmd.OwnerLane = 'TTIDE' then lMine:= lMine + [lCmd];
    Check(Length(lMine) = TTIDE_ROWS, 'sixteen rows (six TTIDE, three TT-DIALOG, one 1.56 grid-copy, three 1.60 grid rows, two 1.61 gen rows, one 1.62 lookup-source row), got ' + IntToStr(Length(lMine)));
    for lCmd in lMine do Check(lCmd.ParentPath = 'Field Repository', lCmd.Id + ' parent path');
    lRoot:= Fixture;
    try
      BuildCmd152Menu(lRoot, lMine, S4AddItem);
      lVisible:= DumpMenuTree(lRoot, True);
      lFull:= DumpMenuTree(lRoot, False);
    finally
      lRoot.Free;
    end;
    Check(Pos('Field Repository', lFull) > 0, 'submenu in the full tree');
    for lCmd in lMine do Check(Pos(lCmd.Caption, lFull) > 0, lCmd.Caption + ' in the full tree');
    Check(Pos('Open Field Repository Editor...', lVisible) > 0, 'Open editor visible');
    Check(Pos('Refresh Schema from Database...', lVisible) > 0, 'Refresh visible');
    Check(Pos('FDMemTable from CSV...', lVisible) > 0, 'FDMemTable visible');
    Check(Pos('Generate / Update ORM Source...', lVisible) > 0, 'ORM visible');
    Check(Pos('Generate DataService Units...', lVisible) > 0, 'DataService visible');
    Check(Pos('Param Array Assistant...', lVisible) > 0, 'Param Array visible');
    { positive control: every row off shows none }
    for var i:= 0 to High(lMine) do lMine[i].Visible:= False;
    lRoot:= Fixture;
    try
      BuildCmd152Menu(lRoot, lMine, S4AddItem);
      lVisible:= DumpMenuTree(lRoot, True);
    finally
      lRoot.Free;
    end;
    Check(Pos('Param Array Assistant...', lVisible) = 0, 'control: switched-off row hidden');
    { 1b: generator arguments and the dry-run summary }
    Check(FieldRepoGenArgs('C:\c d', '', '', '', False) = '--code-dir "C:\c d"', 'gen args code dir: ' + FieldRepoGenArgs('C:\c d', '', '', '', False));
    Check(FieldRepoGenArgs('', 's', 'c', 'A,B', True) = '--server-dir "s" --client-dir "c" --table "A,B" --apply', 'gen args all: ' + FieldRepoGenArgs('', 's', 'c', 'A,B', True));
    Check(FieldRepoRunSummary('changed x.pas'#13#10'--- a'#13#10'+++ b'#13#10'@@ line 3 @@'#13#10'-old'#13#10'+new'#13#10'repo update-orm: 0 new, 1 changed', SUMMARY_CAP) =
      'changed x.pas'#13#10'repo update-orm: 0 new, 1 changed', 'summary drops diff lines');
    Check(Pos('more lines', FieldRepoRunSummary('a'#13#10'b'#13#10'c', SUMMARY_SMALL_CAP)) > 0, 'summary caps the line count');
    { command line }
    var s: string:= FieldRepoCommandLine('C:\x y\drag-lint.exe', 'refresh-schema', 'C:\p q\a.dproj', '--dry-run');
    Check(s = '"C:\x y\drag-lint.exe" repo refresh-schema --project "C:\p q\a.dproj" --dry-run', 'command line: ' + s);
    Check(FieldRepoCommandLine('e.exe', 'info', 'a.dproj', '') = '"e.exe" repo info --project "a.dproj"', 'command line without extra');
    { masked input: the VCL InputQuery masks the edit when the prompt starts with #31 }
    Check(MaskedPrompt('Pw:') = #31 + 'Pw:', 'MaskedPrompt prefixes #31');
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
    var Paths: TArray<string>:= S4EntrySurfaces(ENTRY, 'ide-menu', 'path');
    for var C: string in SHOWN do
      Check(S4Has(Paths, 'drag-lint > Field Repository > ' + C), 'entry lacks ide-menu path ''drag-lint > Field Repository > ' + C + '''');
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
