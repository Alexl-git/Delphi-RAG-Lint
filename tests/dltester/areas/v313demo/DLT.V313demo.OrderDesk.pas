unit DLT.V313demo.OrderDesk;

/// <summary>The demo program OrderDesk keeps its promises: both versions build, the table in FAULTS.md is the report of the
/// linter, the repaired version has no finding, the certain repairs keep the program building, and the circles are gone after
/// the steps of the README.</summary>
/// <remarks>Works on copies only. Needs the Win32 platform library (read only): DLTESTER_LIBRARY_WIN32, else the one of this PC;
/// without it the fixture skips. Category v313demo.</remarks>

interface

uses
  System.Classes,
  System.Generics.Collections,
  System.SysUtils,
  DUnitX.TestFramework;

type
  /// <summary>One fixture: the two versions are copied and indexed once.</summary>
  [TestFixture]
  [Category('v313demo')]
  TDLTV313OrderDeskTest = class
  strict private
    FRoot: string;
    FLibrary: string;
    function CopyOf(const pVersion, pName: string): string;
    function Index(const pDir: string): string;
    function Findings(const pDb: string; const pEnable: string = ''): TStringList;
    class function TableRows(const pHeading: string; pOnlyFixed: Boolean = False): TStringList;
    class procedure Build(const pDir: string);
    function CopyOfTiers(const pName: string): string;
    class procedure BuildTiers(const pDir: string);
    class procedure Generate(const pDir: string);
    function Skipped: Boolean;
  public
    /// <summary>Looks for the library and makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>before and after build without an error.</summary>
    [Test] procedure BothVersionsBuild;
    /// <summary>The server, the client and the tests of the version with three tiers compile for Win64.</summary>
    [Test] procedure TiersCompile;
    /// <summary>The commands of its README, with empty folders, write the units that are shipped (but for the GUIDs of the rows), and the three programs
    /// compile with them.</summary>
    [Test] procedure TiersCompileWithFreshUnits;
    /// <summary>The first table of FAULTS.md and lint-all with the default rules name the same places, both ways.</summary>
    [Test] procedure TableIsTheReport;
    /// <summary>The second table is what the four rules that are off by default report.</summary>
    [Test] procedure OptInTableIsTheReport;
    /// <summary>The repaired version has no finding.</summary>
    [Test] procedure RepairedHasNoFinding;
    /// <summary>lint-all --fix --apply on a copy removes the findings marked "yes" and no other, and the copy builds.</summary>
    [Test] procedure CertainRepairsBuild;
    /// <summary>Both circles are there before, gone after `cycles --fix`, and the copy builds.</summary>
    [Test] procedure CirclesAreOpened;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  DLT.Compiler,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  TIERS = 'demos\OrderDesk\tiers';
  OPT_IN = 'dfm-text-cut,dfm-control-overlap,input-text-not-checked,form-no-ui-path,circular-uses,cycle-participant-unit,unused-public-symbol';
  DEFAULT_HEADING = '## Found with the default rules';
  OPT_IN_HEADING = '## Rules that are off by default';
  BUILD_TIMEOUT_MS = 600000;
  NO_LIBRARY = 'SKIP: no Win32 platform library on this PC';
  // cells of a table row, between the bars: empty, No, Fault, File, Line, Rule, --fix, Picture
  CELL_FILE = 3;
  CELL_LINE = 4;
  CELL_RULE = 5;
  CELL_FIX = 6;
  CELLS = 8;

function Place(const pFile, pLine, pRule: string): string;
begin
  Result:= LowerCase(pFile) + ':' + pLine + ' ' + pRule;
end;

function Missing(pFrom, pIn: TStringList): string;
begin
  Result:= '';
  for var S in pFrom do
    if pIn.IndexOf(S) < 0 then
      Result:= Result + sLineBreak + S;
end;

procedure TDLTV313OrderDeskTest.SetupFixture;
begin
  FLibrary:= GetEnvironmentVariable('DLTESTER_LIBRARY_WIN32');
  if FLibrary = '' then
    FLibrary:= 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // the library of this PC, read only
  TDLProcess.PlainDefaults:= True;  { the subject is what a user gets who switched nothing on }
  FRoot:= TDLWorkDir.New('v313demo');
end;

procedure TDLTV313OrderDeskTest.TearDownFixture;
begin
  TDLProcess.PlainDefaults:= False;
  TDLWorkDir.Drop(FRoot);
end;

function TDLTV313OrderDeskTest.Skipped: Boolean;
begin
  Result:= not TFile.Exists(FLibrary);
end;

function TDLTV313OrderDeskTest.CopyOf(const pVersion, pName: string): string;
begin
  Result:= TPath.Combine(FRoot, pName);
  ForceDirectories(Result);
  for var F in TDirectory.GetFiles(TDLPaths.Repo('demos\OrderDesk\' + pVersion)) do
    if MatchText(ExtractFileExt(F), ['.pas', '.dfm', '.dpr', '.dproj']) then
      TFile.Copy(F, TPath.Combine(Result, ExtractFileName(F)), True);
  TFile.Copy(TDLPaths.Repo('demos\OrderDesk\drag-lint-lint.json'), TPath.Combine(FRoot, 'drag-lint-lint.json'), True);
end;

function TDLTV313OrderDeskTest.Index(const pDir: string): string;
begin
  Result:= pDir + '.sqlite';
  var R:= TDLEngine.Run(['index', '--project', TPath.Combine(pDir, 'OrderDesk.dproj'), '--db', Result, '--library-db', FLibrary,
    '--rebuild'], FRoot);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

function TDLTV313OrderDeskTest.Findings(const pDb: string; const pEnable: string): TStringList;
var
  Args: TArray<string>;
begin
  Args:= ['lint-all', '--db', pDb, '--library-db', FLibrary, '--json'];
  if pEnable <> '' then
    Args:= Args + ['--enable', pEnable];
  var R:= TDLEngine.Run(Args, FRoot);
  Assert.IsTrue(R.ExitCode in [0, 1], R.Both);
  var Text:= string.Join(sLineBreak, R.OutLines);
  var First:= Pos('[', Text);
  Assert.IsTrue(First > 0, 'no JSON array: ' + R.Both);
  var Doc:= TJSONObject.ParseJSONValue(Copy(Text, First, MaxInt));
  try
    Assert.IsTrue(Doc is TJSONArray, 'no JSON array: ' + R.Both);
    Result:= TStringList.Create;
    for var Item in TJSONArray(Doc) do
      Result.Add(Place(ExtractFileName(Item.GetValue<string>('file_path')), IntToStr(Item.GetValue<Integer>('start_line')),
        Item.GetValue<string>('rule')));
  finally
    Doc.Free;
  end;
end;

class function TDLTV313OrderDeskTest.TableRows(const pHeading: string; pOnlyFixed: Boolean): TStringList;
begin
  Result:= TStringList.Create;
  var Inside:= False;
  for var Line in TFile.ReadAllLines(TDLPaths.Repo('demos\OrderDesk\FAULTS.md')) do
  begin
    if Line.StartsWith('## ') then
      Inside:= Line = pHeading;
    var Cell:= Line.Split(['|']);
    if Inside and (Length(Cell) >= CELLS) and (StrToIntDef(Trim(Cell[CELL_LINE]), 0) > 0) and
      (not pOnlyFixed or (Trim(Cell[CELL_FIX]) = 'yes')) then
      Result.Add(Place(Trim(Cell[CELL_FILE]), Trim(Cell[CELL_LINE]), Trim(Cell[CELL_RULE])));
  end;
end;

class procedure TDLTV313OrderDeskTest.Build(const pDir: string);
begin
  var Bat:= TPath.Combine(pDir, 'build.bat');
  TDLWorkDir.WriteAsciiCrlf(Bat, '@echo off' + sLineBreak + StudioCall + sLineBreak + 'cd /d "' + pDir + '"' + sLineBreak +
    'msbuild /nologo /t:Build /p:Config=Debug /p:Platform=Win32 /v:minimal OrderDesk.dproj' + sLineBreak + 'exit /b %ERRORLEVEL%');
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], pDir, BUILD_TIMEOUT_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsTrue(TFile.Exists(TPath.Combine(pDir, 'Win32\Debug\OrderDesk.exe')), 'no program: ' + R.Both);
end;

procedure TDLTV313OrderDeskTest.BothVersionsBuild;
begin
  Build(CopyOf('before', 'build-before'));
  Build(CopyOf('after', 'build-after'));
end;

function TDLTV313OrderDeskTest.CopyOfTiers(const pName: string): string;
begin
  var From:= TDLPaths.Repo(TIERS);
  Result:= TPath.Combine(FRoot, pName);
  for var F in TDirectory.GetFiles(From, '*', TSearchOption.soAllDirectories) do
    if MatchText(ExtractFileExt(F), ['.pas', '.dpr', '.dproj', '.sql']) then
    begin
      var Target:= Result + F.Substring(From.Length);
      ForceDirectories(ExtractFilePath(Target));
      TFile.Copy(F, Target, True);
    end;
end;

class procedure TDLTV313OrderDeskTest.BuildTiers(const pDir: string);
const
  PROGRAMS: TArray<string> = ['OrderDeskServer', 'OrderDeskClient', 'OrderDeskTests'];
begin
  var Lines:= '@echo off' + sLineBreak + StudioCall + sLineBreak + 'cd /d "' + pDir + '"';
  for var Name in PROGRAMS do
    Lines:= Lines + sLineBreak + 'msbuild /nologo /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal ' + Name + '.dproj' + sLineBreak +
      'if errorlevel 1 exit /b 1';
  var Bat:= TPath.Combine(pDir, 'build.bat');
  TDLWorkDir.WriteAsciiCrlf(Bat, Lines);
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], pDir, BUILD_TIMEOUT_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  for var Name in PROGRAMS do
    Assert.IsTrue(TFile.Exists(TPath.Combine(pDir, 'Win64\Debug\' + Name + '.exe')), Name + ': no program. ' + R.Both);
end;

procedure TDLTV313OrderDeskTest.TiersCompile;
begin
  BuildTiers(CopyOfTiers('tiers'));
end;

{ Runs the first commands under "Write the units again". }
class procedure TDLTV313OrderDeskTest.Generate(const pDir: string);
const
  HEADING = '## Write the units again';
  FENCE = '```';
  COMMAND = 'drag-lint ';
  COMMANDS = 5;
begin
  var Inside:= False;
  var Fences:= 0;
  var Count:= 0;
  for var Line in TFile.ReadAllLines(TDLPaths.Repo(TIERS + '\README.md')) do
  begin
    Inside:= Inside or (Line = HEADING);
    if Inside and Line.StartsWith(FENCE) then Inc(Fences);
    if (Fences <> 1) or not Line.StartsWith(COMMAND) then Continue;
    var R:= TDLEngine.Run(Line.Substring(Length(COMMAND)).Split([' ']), pDir);
    Assert.AreEqual(0, R.ExitCode, Line + ': ' + R.Both);
    Inc(Count);
  end;
  Assert.AreEqual(COMMANDS, Count, 'commands in the README');
end;

procedure TDLTV313OrderDeskTest.TiersCompileWithFreshUnits;
const
  FOLDERS: TArray<string> = ['shared', 'server', 'tests'];
  GUID = '\[''\{[0-9A-F-]{36}\}''\]';

  function TextOf(const pFile: string): string;
  begin
    Result:= TRegEx.Replace(TFile.ReadAllText(pFile).Replace(#13#10, #10), GUID, 'GUID');
  end;

begin
  var Dir:= CopyOfTiers('fresh');
  for var Folder in FOLDERS do
  begin
    TDirectory.Delete(TPath.Combine(Dir, Folder), True);  { the copy of this test }
    TDirectory.CreateDirectory(TPath.Combine(Dir, Folder));
  end;
  Generate(Dir);
  BuildTiers(Dir);
  var Old:= '';
  for var Folder in FOLDERS do
  begin
    var Fresh:= TDirectory.GetFiles(TPath.Combine(Dir, Folder));
    Assert.AreEqual(Integer(Length(TDirectory.GetFiles(TDLPaths.Repo(TIERS + '\' + Folder)))), Integer(Length(Fresh)), 'files in ' + Folder);
    for var F in Fresh do
    begin
      var Shipped:= TDLPaths.Repo(TIERS + '\' + Folder + '\' + ExtractFileName(F));
      if not TFile.Exists(Shipped) or (TextOf(Shipped) <> TextOf(F)) then Old:= Old + ' ' + Folder + '\' + ExtractFileName(F);
    end;
  end;
  Assert.AreEqual('', Old, 'write these units of the demo again');
end;
procedure TDLTV313OrderDeskTest.TableIsTheReport;
begin
  if Skipped then
  begin
    Assert.Pass(NO_LIBRARY);
  end;
  var Table:= TableRows(DEFAULT_HEADING);
  var Report: TStringList:= nil;
  try
    Report:= Findings(Index(CopyOf('before', 'table')));
    Assert.IsTrue(Table.Count > 0, 'the table has no row');
    Assert.AreEqual('', Missing(Table, Report), 'in the table, not reported');
    Assert.AreEqual('', Missing(Report, Table), 'reported, not in the table');
    Assert.AreEqual(Table.Count, Report.Count);
  finally
    Report.Free;
    Table.Free;
  end;
end;

procedure TDLTV313OrderDeskTest.OptInTableIsTheReport;
begin
  if Skipped then
    Assert.Pass(NO_LIBRARY);
  var Table:= TableRows(OPT_IN_HEADING);
  var Report: TStringList:= nil;
  try
    Report:= Findings(Index(CopyOf('before', 'optin')), OPT_IN);
    Assert.IsTrue(Table.Count > 0, 'the table has no row');
    Assert.AreEqual('', Missing(Table, Report), 'in the table, not reported');
    var Extra:= '';
    for var S in Report do
      if MatchStr(Copy(S, Pos(' ', S) + 1, MaxInt), OPT_IN.Split([','])) and (Table.IndexOf(S) < 0) then
        Extra:= Extra + sLineBreak + S;
    Assert.AreEqual('', Extra, 'reported, not in the table');
  finally
    Report.Free;
    Table.Free;
  end;
end;

procedure TDLTV313OrderDeskTest.RepairedHasNoFinding;
begin
  if Skipped then
    Assert.Pass(NO_LIBRARY);
  var Report:= Findings(Index(CopyOf('after', 'clean')));
  try
    Assert.AreEqual('', Report.Text.Trim);
  finally
    Report.Free;
  end;
end;

procedure TDLTV313OrderDeskTest.CertainRepairsBuild;
begin
  if Skipped then
    Assert.Pass(NO_LIBRARY);
  var Dir:= CopyOf('before', 'fix');
  var Db:= Index(Dir);
  var R:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', FLibrary, '--fix', '--apply'], FRoot);
  Assert.IsTrue(R.ExitCode in [0, 1], R.Both);
  Build(Dir);
  Index(Dir);
  var All:= TableRows(DEFAULT_HEADING);
  var Fixed: TStringList:= nil;
  var Left: TStringList:= nil;
  try
    Fixed:= TableRows(DEFAULT_HEADING, True);
    Left:= Findings(Db);
    Assert.IsTrue(Fixed.Count > 0, 'no row says "yes"');
    // lines move with the repairs: compare how often each rule of a file is left
    var Want:= TStringList.Create;
    var Got:= TStringList.Create;
    try
      for var S in All do
        if Fixed.IndexOf(S) < 0 then
          Want.Add(Copy(S, 1, Pos(':', S)) + Copy(S, Pos(' ', S), MaxInt));
      for var S in Left do
        Got.Add(Copy(S, 1, Pos(':', S)) + Copy(S, Pos(' ', S), MaxInt));
      Want.Sort;
      Got.Sort;
      Assert.AreEqual(Want.Text, Got.Text, R.Both);
    finally
      Got.Free;
      Want.Free;
    end;
  finally
    Left.Free;
    Fixed.Free;
    All.Free;
  end;
end;

procedure TDLTV313OrderDeskTest.CirclesAreOpened;
begin
  if Skipped then
    Assert.Pass(NO_LIBRARY);
  var Dir:= CopyOf('before', 'circles');
  var Db:= Index(Dir);
  var Before:= TDLEngine.Run(['cycles', '--db', Db, '--library-db', FLibrary], FRoot);
  Assert.Contains(Before.Both, '2 circular unit group(s) found', 'positive control');
  for var UnitName in TArray<string>.Create('uCustomers', 'uSettings') do
  begin
    var R:= TDLEngine.Run(['cycles', '--db', Db, '--library-db', FLibrary, '--fix', '--project', TPath.Combine(Dir, 'OrderDesk.dproj'),
      '--unit', UnitName, '--part', 'all', '--apply', '--no-backup'], FRoot);
    Assert.AreEqual(0, R.ExitCode, R.Both);
  end;
  var After:= TDLEngine.Run(['cycles', '--db', Db, '--library-db', FLibrary], FRoot);
  Assert.Contains(After.Both, 'No circular unit dependencies found', After.Both);
  Build(Dir);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313OrderDeskTest);

end.
