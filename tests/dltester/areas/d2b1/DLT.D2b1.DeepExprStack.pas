unit DLT.D2b1.DeepExprStack;

/// <summary>A single deeply nested expression (a 900-operand string concatenation) must not be able to
/// kill the indexer: the engine exe declares a large {$MAXSTACKSIZE} and both index shapes (folder walk,
/// --project) index the deep unit and land its symbols.</summary>
/// <remarks>Twin of tests\autotest\run_deep_expr_stack.ps1 (13 checks -> 13 tests, same expectations
/// and fixtures built in code as the runner builds them). The contract is the ENGINE EXE's PE stack
/// reserve, so every engine call goes through TDLEngine.RunExe (a spawned drag-lint.exe) in every
/// engine mode: an in-process run would use the tester's own stack. The checks that read a DB the
/// run should have produced fail on a missing DB (the runner skips them). Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_deep_expr_stack.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDeepExprStackTest = class
  strict private
    FWork: string;
    FReserve: Int64;
    FDirective: Boolean;
    FWalkExit: Integer;
    FWalkText: string;
    FWalkFiles: TDLSqlResult;
    FWalkSyms: TDLSqlResult;
    FWalkDb: Boolean;
    FProjExit: Integer;
    FProjFiles: TDLSqlResult;
    FProjSyms: TDLSqlResult;
    FProjDb: Boolean;
  public
    /// <summary>Builds the fixtures and runs both index shapes once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>src\cli\drag-lint.dpr declares {$MAXSTACKSIZE}.</summary>
    [Test] procedure DprDeclaresMaxStackSize;
    /// <summary>The declared reserve is at least 16 MB.</summary>
    [Test] procedure ReserveAtLeast16Mb;
    /// <summary>index of the folder exits 0.</summary>
    [Test] procedure FolderIndexExitsZero;
    /// <summary>No file was skipped for a stack overflow.</summary>
    [Test] procedure NoFileSkippedForOverflow;
    /// <summary>The folder DB was produced.</summary>
    [Test] procedure FolderDbProduced;
    /// <summary>DeepConcat.pas (900 operands) is indexed.</summary>
    [Test] procedure DeepConcatIndexed;
    /// <summary>ShallowConcat.pas (550 operands) is indexed.</summary>
    [Test] procedure ShallowConcatIndexed;
    /// <summary>Plain.pas is indexed.</summary>
    [Test] procedure PlainIndexed;
    /// <summary>Both MakeBig functions landed as symbols.</summary>
    [Test] procedure BothMakeBigLanded;
    /// <summary>index --project exits 0 (not 0xC0000005).</summary>
    [Test] procedure ProjectIndexExitsZero;
    /// <summary>The project DB was produced.</summary>
    [Test] procedure ProjectDbProduced;
    /// <summary>DeepConcat.pas is indexed via the closure.</summary>
    [Test] procedure DeepConcatIndexedViaClosure;
    /// <summary>MakeBig landed as a symbol in the project DB.</summary>
    [Test] procedure MakeBigLandedInProject;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir;

const
  DeepOperands = 900;
  ShallowOperands = 550;
  MinReserve = 16_777_216;
  EngineTimeoutMs = 300_000;
  DprRelPath = 'src\cli\drag-lint.dpr';

function DeepUnit(const pName: string; pOperands: Integer): string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= 0 to pOperands - 1 do
    begin
      if I > 0 then
        Sb.Append(' + ');
      Sb.Append('''x').Append(I).Append('''');
    end;
    Result:= 'unit ' + pName + ';'#13#10#13#10'interface'#13#10#13#10'function MakeBig: string;'#13#10#13#10 +
      'implementation'#13#10#13#10'function MakeBig: string;'#13#10'begin'#13#10'  Result := ' + Sb.ToString +
      ';'#13#10'end;'#13#10#13#10'end.'#13#10;
  finally
    Sb.Free;
  end;
end;

/// <summary>Spawns the engine exe (never in-process: the contract is the exe's own stack reserve).</summary>
function RunEngine(const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pWork, EngineTimeoutMs);
end;

function ReadDb(const pDb, pWork, pQuery: string; out pRows: TDLSqlResult): Boolean;
begin
  pRows:= Default(TDLSqlResult);
  Result:= TFile.Exists(pDb);
  if not Result then
    Exit;
  var Txt: string:= RunEngine(['sql', '--db', pDb, '--json', '--query', pQuery], pWork).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  if B >= 0 then
    pRows:= TDLJson.Sql(Txt.Substring(B));
end;

function HasLeaf(const pRows: TDLSqlResult; const pLeaf: string): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to pRows.RowCount - 1 do
    if pRows.Cell(I, 'path').EndsWith('\' + pLeaf, True) then
      Exit(True);
end;

function SymCount(const pRows: TDLSqlResult; const pName: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to pRows.RowCount - 1 do
    if pRows.Cell(I, 'name') = pName then
      Inc(Result);
end;

procedure TDLD2bDeepExprStackTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('deepexpr');
  var DprText: string:= '';
  if TFile.Exists(TDLPaths.Repo(DprRelPath)) then
    DprText:= TFile.ReadAllText(TDLPaths.Repo(DprRelPath));
  var M: TMatch:= TRegEx.Match(DprText, '(?im)^\s*\{\$MAXSTACKSIZE\s+(\d+)\s*\}');
  FDirective:= M.Success;
  FReserve:= if M.Success then StrToInt64(M.Groups[1].Value) else 0;
  var WalkDir: string:= TPath.Combine(FWork, 'walk');
  TDirectory.CreateDirectory(WalkDir);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(WalkDir, 'DeepConcat.pas'), DeepUnit('DeepConcat', DeepOperands));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(WalkDir, 'ShallowConcat.pas'), DeepUnit('ShallowConcat', ShallowOperands));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(WalkDir, 'Plain.pas'),
    'unit Plain;'#13#10#13#10'interface'#13#10#13#10'procedure Nothing;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure Nothing;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10);
  var ProjDir: string:= TPath.Combine(FWork, 'proj');
  TDirectory.CreateDirectory(ProjDir);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(ProjDir, 'DeepConcat.pas'), DeepUnit('DeepConcat', DeepOperands));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(ProjDir, 'App.dpr'),
    'program App;'#13#10#13#10'uses'#13#10'  DeepConcat in ''DeepConcat.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(ProjDir, 'App.dproj'),
    '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '    <PropertyGroup>'#13#10'        <MainSource>App.dpr</MainSource>'#13#10 +
    '        <ProjectVersion>20.3</ProjectVersion>'#13#10'        <Platform>Win64</Platform>'#13#10 +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10'    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10'        <DelphiCompile Include="App.dpr">'#13#10 +
    '            <MainSource>MainSource</MainSource>'#13#10'        </DelphiCompile>'#13#10 +
    '        <DCCReference Include="DeepConcat.pas"/>'#13#10'    </ItemGroup>'#13#10'</Project>'#13#10);
  var WalkDb: string:= TPath.Combine(FWork, 'walk.sqlite');
  var Walk: TDLProcResult:= RunEngine(['index', WalkDir, '--db', WalkDb], FWork);
  FWalkExit:= Walk.ExitCode;
  FWalkText:= Walk.StdOut + Walk.StdErr;
  FWalkDb:= ReadDb(WalkDb, FWork, 'SELECT path FROM files', FWalkFiles);
  ReadDb(WalkDb, FWork, 'SELECT name FROM symbols', FWalkSyms);
  var ProjDb: string:= TPath.Combine(FWork, 'proj.sqlite');
  FProjExit:= RunEngine(['index', '--project', TPath.Combine(ProjDir, 'App.dproj'), '--db', ProjDb,
    '--platform', 'Win64'], FWork).ExitCode;
  FProjDb:= ReadDb(ProjDb, FWork, 'SELECT path FROM files', FProjFiles);
  ReadDb(ProjDb, FWork, 'SELECT name FROM symbols', FProjSyms);
end;

procedure TDLD2bDeepExprStackTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDeepExprStackTest.DprDeclaresMaxStackSize;
begin
  Assert.IsTrue(FDirective, DprRelPath + ' declares {$MAXSTACKSIZE}');
end;

procedure TDLD2bDeepExprStackTest.ReserveAtLeast16Mb;
begin
  Assert.IsTrue(FReserve >= MinReserve, Format('the declared reserve is at least 16 MB; declared %d bytes', [FReserve]));
end;

procedure TDLD2bDeepExprStackTest.FolderIndexExitsZero;
begin
  Assert.AreEqual(0, FWalkExit, 'index <folder> exit code');
end;

procedure TDLD2bDeepExprStackTest.NoFileSkippedForOverflow;
begin
  var N: Integer:= 0;
  for var L: string in FWalkText.Split([#10]) do
    if TRegEx.IsMatch(L, 'SKIP|EStackOverflow|Stack overflow') then
      Inc(N);
  Assert.AreEqual(0, N, 'lines naming a skipped file or a stack overflow');
end;

procedure TDLD2bDeepExprStackTest.FolderDbProduced;
begin
  Assert.IsTrue(FWalkDb, 'folder DB was produced');
end;

procedure TDLD2bDeepExprStackTest.DeepConcatIndexed;
begin
  Assert.IsTrue(HasLeaf(FWalkFiles, 'DeepConcat.pas'), 'DeepConcat.pas (900 operands) is indexed');
end;

procedure TDLD2bDeepExprStackTest.ShallowConcatIndexed;
begin
  Assert.IsTrue(HasLeaf(FWalkFiles, 'ShallowConcat.pas'), 'ShallowConcat.pas (550 operands) is indexed');
end;

procedure TDLD2bDeepExprStackTest.PlainIndexed;
begin
  Assert.IsTrue(HasLeaf(FWalkFiles, 'Plain.pas'), 'Plain.pas is indexed');
end;

procedure TDLD2bDeepExprStackTest.BothMakeBigLanded;
begin
  Assert.IsTrue(SymCount(FWalkSyms, 'MakeBig') >= 2, Format('both MakeBig functions landed as symbols; found %d', [SymCount(FWalkSyms, 'MakeBig')]));
end;

procedure TDLD2bDeepExprStackTest.ProjectIndexExitsZero;
begin
  Assert.AreEqual(0, FProjExit, 'index --project exit code (-1073741819 is the stack guard page)');
end;

procedure TDLD2bDeepExprStackTest.ProjectDbProduced;
begin
  Assert.IsTrue(FProjDb, 'project DB was produced');
end;

procedure TDLD2bDeepExprStackTest.DeepConcatIndexedViaClosure;
begin
  Assert.IsTrue(HasLeaf(FProjFiles, 'DeepConcat.pas'), 'DeepConcat.pas is indexed via the closure');
end;

procedure TDLD2bDeepExprStackTest.MakeBigLandedInProject;
begin
  Assert.IsTrue(SymCount(FProjSyms, 'MakeBig') >= 1, 'MakeBig landed as a symbol');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDeepExprStackTest);

end.
