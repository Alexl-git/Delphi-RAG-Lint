unit DLT.T210c19.V1511RenameT09Gate;

/// <summary>Twin of run_v1511_RENAME_t09_gate.ps1 (T09, 1.51.1): a `lint --fix --apply` naming rename in a unit SEVERAL projects compile is built in
/// EVERY one of them, and an IDE-style call with only --db (a DB at &lt;project&gt;\_D-RAG\&lt;base&gt;.sqlite) is gated by that project, as `rename --apply` already is.
/// Fixture (real msbuild in scratch, engine COPY with its own manifest, no real DB read or written): shared\uShared.pas (const My_Const), A.dproj
/// (uShared + uOnlyA + uA) and B.dproj (uShared + uB). t1: uB reads My_Const through a {$I} text the index cannot see; with --project A the gate must
/// build B: refused [compile-error] naming B.dproj, sources byte-identical, exit 1. t2: the rename lands in uShared, uA and uB, the gate built B too, B's
/// exe prints 42. t3: as t1 with NO --project: the DB's own project gates it. t4: positive control, a unit only A compiles: renamed, B not built.</summary>
/// <remarks>Check for check with the runner: 9 checks -> 9 tests. The engine apply runs through TT4eDcc.GatedRun (one dcc slot per apply, the engine's
/// compile gate builds with msbuild inside it); everything else is scratch. Without rsvars.bat every test passes with a SKIP text, as the runner
/// exits 0. Category t210c19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_RENAME_t09_gate.ps1 twin (9 checks).</summary>
  [TestFixture]
  [Category('t210c19')]
  TDLT210c19V1511RenameT09GateTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the four labs once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T210c19V1511RenameT09GateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T4e.Dcc,
  DLT.T3s1.Common,
  DLT.T4fs12.H2Common;

const
  BUILD_TIMEOUT_S = 600;
  L_T1_REFUSED = 't1 B breaks after, A alone would pass: refused [compile-error] naming B.dproj, exit 1';
  L_T1_ROLLED = 't1 rolled back: sources byte-identical';
  L_T2_EXIT = 't2 apply: exit 0';
  L_T2_READ = 't2 uShared, uA AND uB read MyConst';
  L_T2_BUILT_B = 't2 the gate built B too (B.dproj named)';
  L_T2_RUN_B = 't2 B''s binary, rebuilt after the rename, prints 42';
  L_T3_REFUSED = 't3 no --project: the DB''s project gates it -- refused naming B.dproj, exit 1';
  L_T3_NOTHING = 't3 nothing written';
  L_T4_CONTROL = 't4 POSITIVE CONTROL: a unit only A compiles: renamed, exit 0, B not built';
  GUID_TEMPLATE = '{6A1F3C52-91B7-4D3E-8E20-5C7A2B9D1E44}';

type
  /// <summary>The run: private engine copy, work folder, library index, exit code of the last call.</summary>
  TRun = class
  public
    Work: string;
    Eng: string;
    Exe: string;
    Lib: string;
    LastExit: Integer;
  end;

function Txt(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ASCII);
end;

procedure WriteAscii(const pPath: string; const pLines: array of string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllText(pPath, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

/// <summary>The runners' Run: the engine exe in the work folder, stdin closed.</summary>
function RunEng(pRun: TRun; const pArgs: array of string; pGated: Boolean): string;  // dl:ok boolean-flag-parameter@1a1b -- REVIEWED 2026-12-20 CONV19: mirrors the runner (index vs gated apply)
begin
  var R: TDLProcResult;
  if pGated then
    R:= TT4eDcc.GatedRun(pRun.Exe, pArgs, pRun.Work)
  else
    R:= TDLProcess.Run(pRun.Exe, pArgs, pRun.Work);
  pRun.LastExit:= R.ExitCode;
  Result:= R.Both;
end;

/// <summary>The runners' Write-Project: A.dproj / B.dproj from the PrecRen template, and the .dpr.</summary>
procedure WriteProject(const pTemplate, pDir, pName, pGuid: string; const pUnits: array of string);
begin
  var X: string:= StringReplace(pTemplate, 'PrecRen', pName, [rfReplaceAll]);
  X:= StringReplace(X, GUID_TEMPLATE, '{' + pGuid + '}', [rfReplaceAll]);
  var Kept: TStringList:= TStringList.Create;
  try
    Kept.Text:= X;
    for var I: Integer:= Kept.Count - 1 downto 0 do
      if (Trim(Kept[I]) = '<DCCReference Include="RnTypes.pas"/>') or (Trim(Kept[I]) = '<DCCReference Include="RnUse.pas"/>') then
        Kept.Delete(I);
    X:= Kept.Text;
  finally
    Kept.Free;
  end;
  var Refs: string:= '<DCCReference Include="..\shared\uShared.pas"/>';
  for var U: string in pUnits do
    Refs:= Refs + #13#10'        <DCCReference Include="' + U + '.pas"/>';
  var At: Integer:= Pos('<DelphiCompile ', X);
  X:= Copy(X, 1, At - 1) + Refs + #13#10'        ' + Copy(X, At, MaxInt);
  TFile.WriteAllText(TPath.Combine(pDir, pName + '.dproj'), X, TEncoding.ASCII);
  var UnitList: string:= '  uShared in ''..\shared\uShared.pas''';
  for var U: string in pUnits do
    UnitList:= UnitList + ','#13#10'  ' + U + ' in ''' + U + '.pas''';
  WriteAscii(TPath.Combine(pDir, pName + '.dpr'), ['program ' + pName + ';', '', '{$APPTYPE CONSOLE}', '', 'uses', UnitList + ';', '', 'begin',
    '  Writeln(u' + pName + '.Get);', 'end.']);
end;

function UnitUser(const pName: string; const pBody, pUses: array of string): TArray<string>;
begin
  Result:= ['unit ' + pName + ';', '', 'interface', '', 'function Get: Integer;', '', 'implementation', '', 'uses', '  ' + string.Join(', ', pUses) + ';', '',
    'function Get: Integer;', 'begin'];
  for var L: string in pBody do
    Result:= Result + [L];
  Result:= Result + ['end;', '', 'end.'];
end;

/// <summary>The runners' New-Lab: shared + A + B trees, the manifest naming both, both indexed.</summary>
function NewLab(pRun: TRun; const pTemplate, pName: string; pHiddenB: Boolean): string;
begin
  Result:= TPath.Combine(pRun.Work, pName);
  TDirectory.CreateDirectory(Result + '\shared');
  TDirectory.CreateDirectory(Result + '\A\_D-RAG');
  TDirectory.CreateDirectory(Result + '\B\_D-RAG');
  WriteAscii(Result + '\shared\uShared.pas', ['unit uShared;', '', 'interface', '', 'const', '  My_Const = 42;', '', 'implementation', '', 'end.']);
  WriteAscii(Result + '\A\uOnlyA.pas', ['unit uOnlyA;', '', 'interface', '', 'const', '  Only_Const = 1;', '', 'implementation', '', 'end.']);
  WriteAscii(Result + '\A\uA.pas', UnitUser('uA', ['  Result:= My_Const + Only_Const;'], ['uShared', 'uOnlyA']));
  if pHiddenB then
    WriteAscii(Result + '\B\uB.pas', UnitUser('uB', ['  {$I refs.txt}'], ['uShared']))
  else
    WriteAscii(Result + '\B\uB.pas', UnitUser('uB', ['  Result:= My_Const;'], ['uShared']));
  WriteProject(pTemplate, Result + '\A', 'A', 'A1A1A1A1-0000-4000-8000-000000000011', ['uOnlyA', 'uA']);
  WriteProject(pTemplate, Result + '\B', 'B', 'B2B2B2B2-0000-4000-8000-000000000012', ['uB']);
  var J: string:= StringReplace(Result, '\', '\\', [rfReplaceAll]);
  WriteAscii(TPath.Combine(pRun.Eng, 'drag-lint.json'), ['{ "indexes": { "sections": [',
    '  { "name": "A", "include": ["' + J + '\\A\\A.dproj"], "db": "' + J + '\\A\\_D-RAG\\A.sqlite" },',
    '  { "name": "B", "include": ["' + J + '\\B\\B.dproj"], "db": "' + J + '\\B\\_D-RAG\\B.sqlite" }', ']}}']);
  for var P: string in ['A', 'B'] do
    RunEng(pRun, ['index', '--project', Result + '\' + P + '\' + P + '.dproj', '--db', Result + '\' + P + '\_D-RAG\' + P + '.sqlite', '--library-db', 'none'], False);
end;

function Sources(const pRoot: string): string;
begin
  Result:= Txt(pRoot + '\shared\uShared.pas') + Txt(pRoot + '\A\uA.pas') + Txt(pRoot + '\A\uOnlyA.pas') + Txt(pRoot + '\B\uB.pas');
end;

function Fix(pRun: TRun; const pRoot, pFile: string; pLine: Integer; pNoProject: Boolean): string;  // dl:ok boolean-flag-parameter@1a1b -- REVIEWED 2026-12-20 CONV19: mirrors the runner -NoProject switch
begin
  var A: TArray<string>:= ['lint', '--file', pFile, '--db', pRoot + '\A\_D-RAG\A.sqlite', '--library-db', pRun.Lib, '--fix', '--fix-line', pLine.ToString,
    '--fix-rule', 'const-casing', '--apply', '--no-backup', '--build-in-project', '--build-timeout', BUILD_TIMEOUT_S.ToString]; { t2 runs the program the gate built }
  if not pNoProject then
    A:= A + ['--project', pRoot + '\A\A.dproj'];
  Result:= RunEng(pRun, A, True);
end;

/// <summary>The newest B.exe under the B folder run for its stdout.</summary>
function BProgramPrints(const pRoot: string): string;
begin
  Result:= '';
  var Best: string:= '';
  for var F: string in TDirectory.GetFiles(pRoot + '\B', 'B.exe', TSearchOption.soAllDirectories) do
    if (Best = '') or (TFile.GetLastWriteTime(F) > TFile.GetLastWriteTime(Best)) then
      Best:= F;
  if Best <> '' then
    Result:= Trim(TDLProcess.Run(Best, [], ExtractFileDir(Best)).StdOut);
end;

procedure RunLabs(pRec: TC4Rec; pRun: TRun);
begin
  var Template: string:= Txt(TDLPaths.Repo('tests\fixtures\refactor\rename\PrecRen.dproj'));
  // t1: B reads My_Const through a {$I} text the index cannot see
  var P: string:= NewLab(pRun, Template, 't1', True);
  WriteAscii(P + '\B\refs.txt', ['  Result:= My_Const;']);
  var H: string:= Sources(P);
  var O: string:= Fix(pRun, P, P + '\shared\uShared.pas', 6, False);
  pRec.Add(L_T1_REFUSED, (pRun.LastExit = 1) and TH12.Match(O, 'compile-error') and TH12.Match(O, 'B\.dproj'), O);
  pRec.Add(L_T1_ROLLED, Sources(P) = H);
  // t2: plain
  P:= NewLab(pRun, Template, 't2', False);
  O:= Fix(pRun, P, P + '\shared\uShared.pas', 6, False);
  pRec.Add(L_T2_EXIT, pRun.LastExit = 0, O);
  pRec.Add(L_T2_READ, TRegEx.IsMatch(Txt(P + '\shared\uShared.pas'), 'MyConst = 42') and TRegEx.IsMatch(Txt(P + '\A\uA.pas'), 'MyConst \+') and
    TRegEx.IsMatch(Txt(P + '\B\uB.pas'), 'Result:= MyConst;'), Sources(P));
  pRec.Add(L_T2_BUILT_B, TH12.Match(O, 'B\.dproj'), O);
  pRec.Add(L_T2_RUN_B, BProgramPrints(P) = '42');
  // t3: no --project
  P:= NewLab(pRun, Template, 't3', True);
  WriteAscii(P + '\B\refs.txt', ['  Result:= My_Const;']);
  H:= Sources(P);
  O:= Fix(pRun, P, P + '\shared\uShared.pas', 6, True);
  pRec.Add(L_T3_REFUSED, (pRun.LastExit = 1) and TH12.Match(O, 'compile-error') and TH12.Match(O, 'B\.dproj'), O);
  pRec.Add(L_T3_NOTHING, Sources(P) = H);
  // t4: positive control
  P:= NewLab(pRun, Template, 't4', False);
  O:= Fix(pRun, P, P + '\A\uOnlyA.pas', 6, False);
  pRec.Add(L_T4_CONTROL, (pRun.LastExit = 0) and TRegEx.IsMatch(Txt(P + '\A\uOnlyA.pas'), 'OnlyConst = 1') and not TH12.Match(O, 'B\.dproj'), O);
end;

procedure TDLT210c19V1511RenameT09GateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Root: string:= TDLWorkDir.New('c19t09');
  var Run: TRun:= TRun.Create;
  try
    Run.Work:= TPath.Combine(Root, 'work');
    TDirectory.CreateDirectory(Run.Work);
    Run.Eng:= TPath.Combine(Root, 'eng');
    Run.Exe:= TH12.NewEngine(TT3.Exe, Run.Eng, '');
    var LibSrc: string:= TPath.Combine(Root, 'libsrc');
    TDirectory.CreateDirectory(LibSrc);
    TFile.Copy(TDLPaths.Repo('tests\fixtures\refactor\rename\libstub\LibStub.pas'), TPath.Combine(LibSrc, 'LibStub.pas'));
    Run.Lib:= TPath.Combine(Root, 'lib.sqlite');
    RunEng(Run, ['index', LibSrc, '--db', Run.Lib, '--library-db', 'none'], False);
    WriteAscii(TPath.Combine(Run.Work, 'drag-lint-lint.json'), ['{ "autofix": ["const-casing"] }']);
    TT4eDcc.BeginTwinBudget;
    try
      RunLabs(FRec, Run);
    finally
      TT4eDcc.EndTwinBudget;
    end;
  finally
    Run.Free;
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLT210c19V1511RenameT09GateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c19V1511RenameT09GateTest.T210c19V1511RenameT09GateCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T210c19V1511RenameT09GateCheck', [L_T1_REFUSED, L_T1_ROLLED, L_T2_EXIT, L_T2_READ, L_T2_BUILT_B, L_T2_RUN_B, L_T3_REFUSED, L_T3_NOTHING,
    L_T4_CONTROL]);
  TDUnitX.RegisterTestFixture(TDLT210c19V1511RenameT09GateTest);

end.
