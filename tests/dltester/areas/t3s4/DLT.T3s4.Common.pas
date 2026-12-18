unit DLT.T3s4.Common;

/// <summary>Shared helpers of the DTEST3 slice-4 twins (the rename-family runners): one scratch lab per rename case, the `rename --plan --json` answer as a record, fixture-source hashes, the ref a source line binds to.</summary>
/// <remarks>Every engine call is a SPAWNED, hermetic engine (no drag-lint.json beside the exe, so no machine library): DLT.T3s1.Common TT3.Go with pHermetic. Scratch folders come from TC4Fx. Most rename twins skip the compile gate: a sound case is applied with DRAGLINT_RENAME_TEST_UNGATED=1 where its runner checks the written text (TT3s4.Sound); the twins at full parity (precise, residue, element_type, multiproject_gate) apply THROUGH the gate and build their fixtures with msbuild (TT3s4.SoundBuilt / BuildLab).</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>The answer of `rename --kind symbol ... --plan --json` (stdout only, stderr dropped like the runners' 2&gt;$null).</summary>
  TRnPlan = record
    /// <summary>Exit code of the engine.</summary>
    ExitCode: Integer;
    /// <summary>Raw stdout.</summary>
    Raw: string;
    /// <summary>True when stdout parsed to a JSON object.</summary>
    Parsed: Boolean;
    /// <summary>The "typed" count of the plan.</summary>
    Typed: Integer;
    /// <summary>The kind of every refusal.</summary>
    Kinds: TArray<string>;
    /// <summary>The file of every edit.</summary>
    EditFiles: TArray<string>;
    /// <summary>The line of every edit (same order as EditFiles).</summary>
    EditLines: TArray<Integer>;
    /// <summary>Runner idiom `$p.Exit -eq 0 -and $p.Json -and @($p.Json.refusals).Count -eq 0`.</summary>
    /// <returns>True when every occurrence was decided.</returns>
    function Decided: Boolean;
    /// <summary>`$p.Kinds -contains pKind` (case-insensitive).</summary>
    /// <param name="pKind">Refusal kind.</param>
    /// <returns>True when a refusal has that kind.</returns>
    function HasKind(const pKind: string): Boolean;
    /// <summary>Number of edits whose file name matches a wildcard-free suffix (case-insensitive).</summary>
    /// <param name="pSuffix">File name suffix such as ".dfm".</param>
    /// <returns>The count.</returns>
    function EditsIn(const pSuffix: string): Integer;
  end;

  /// <summary>One scratch lab: a copy of a rename fixture, indexed as a project.</summary>
  TRnLab = record
    /// <summary>Folder of the copied sources.</summary>
    Root: string;
    /// <summary>The project file.</summary>
    Dproj: string;
    /// <summary>The index DB of this lab.</summary>
    Db: string;
  end;

  /// <summary>State of one lab-based twin run: the fixture, the recorder, the library DB, which fixture / project the labs copy, and the lab counter.</summary>
  TRnRun = record
    /// <summary>The scratch fixture.</summary>
    Fx: TC4Fx;
    /// <summary>The check recorder.</summary>
    Rec: TC4Rec;
    /// <summary>Path of the miniature library DB.</summary>
    Lib: string;
    /// <summary>Repo-relative fixture folder the labs copy.</summary>
    FixtureRel: string;
    /// <summary>Project file name inside the fixture.</summary>
    Project: string;
    /// <summary>Labs made so far.</summary>
    N: Integer;
  end;
  /// <summary>One expected binding of the residue / element runners: the ref named RefName on the line holding Literal of FileName binds to Expected ('' = unbound).</summary>
  TBindRow = record
    /// <summary>Label of the case.</summary>
    Name: string;
    /// <summary>Plain text that identifies the source line.</summary>
    Literal: string;
    /// <summary>Name of the ref on that line.</summary>
    RefName: string;
    /// <summary>Wanted qualified name; empty for unbound.</summary>
    Expected: string;
    /// <summary>Source file name inside the lab.</summary>
    FileName: string;
  end;
  /// <summary>Static helpers of the t3s4 twins.</summary>
  TT3s4 = class  // dl:ok high-response@3dd0 -- REVIEWED 2026-12-05 DTEST3: static helper class shared by the t3s4 twins
  public
    /// <summary>Runs one hermetic engine verb in the fixture's scratch folder.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Verb and arguments.</param>
    /// <returns>Exit code and both streams.</returns>
    class function Eng(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
    /// <summary>Runs one hermetic engine verb with a given working folder.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pCwd">Working folder.</param>
    /// <param name="pArgs">Verb and arguments.</param>
    /// <returns>Exit code and both streams.</returns>
    class function EngIn(pFx: TC4Fx; const pCwd: string; const pArgs: array of string): TDLProcResult;
    /// <summary>Reads the plan JSON of a rename stdout.</summary>
    /// <param name="pStdOut">Engine stdout.</param>
    /// <param name="pExit">Engine exit code.</param>
    /// <returns>The plan record.</returns>
    class function ParsePlan(const pStdOut: string; pExit: Integer): TRnPlan;
    /// <summary>`rename --kind symbol --name Q --to To --db Db [--library-db Lib] --plan --json`.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Index DB.</param>
    /// <param name="pQ">Qualified name.</param>
    /// <param name="pTo">New name.</param>
    /// <param name="pLib">Value of --library-db; empty leaves the flag out.</param>
    /// <returns>The plan record.</returns>
    class function Plan(pFx: TC4Fx; const pDb, pQ, pTo, pLib: string): TRnPlan;
    /// <summary>`rename --kind symbol ... --apply --no-backup` (stdout and stderr together, like 2&gt;&amp;1).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Index DB.</param>
    /// <param name="pQ">Qualified name.</param>
    /// <param name="pTo">New name.</param>
    /// <param name="pLib">Value of --library-db; empty leaves the flag out.</param>
    /// <param name="pProject">Value of --project; empty leaves the flag out.</param>
    /// <param name="pExtra">More arguments.</param>
    /// <returns>Exit code and both streams.</returns>
    class function Apply(pFx: TC4Fx; const pDb, pQ, pTo, pLib, pProject: string; const pExtra: array of string): TDLProcResult;
    /// <summary>Copies a fixture folder's top-level .pas / .dpr / .dproj files into a new lab and indexes it as a project with no library.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pFixtureRel">Repo-relative fixture folder.</param>
    /// <param name="pName">Lab folder name.</param>
    /// <param name="pProject">Project file name inside the fixture.</param>
    /// <returns>The lab.</returns>
    class function NewLab(pFx: TC4Fx; const pFixtureRel, pName, pProject: string): TRnLab;
    /// <summary>The runners' New-Lab: a fresh numbered copy of the run's fixture, indexed as a project with no library.</summary>
    /// <param name="pRun">The run state (its lab counter is advanced).</param>
    /// <returns>The lab.</returns>
    class function RunLab(var pRun: TRnRun): TRnLab;
    /// <summary>The runners' Sound without its two build checks: a fresh lab, "plan: every occurrence decided", optionally "plan: at least N edits", then the apply WITHOUT the compile gate (DRAGLINT_RENAME_TEST_UNGATED=1 for that spawn) so the caller's text checks read the written sources.</summary>
    /// <param name="pRun">The run state.</param>
    /// <param name="pName">Case name, the prefix of the check ids.</param>
    /// <param name="pQ">Qualified name.</param>
    /// <param name="pTo">New name.</param>
    /// <param name="pMinEdits">Minimum plan edits; 0 skips the check.</param>
    /// <returns>The lab, after the apply.</returns>
    class function Sound(var pRun: TRnRun; const pName, pQ, pTo: string; pMinEdits: Integer): TRnLab;
    /// <summary>The runners' Build-Lab: msbuild (Debug, Win64) of one project of a lab through rsvars.bat, a wrapper .bat beside the lab, 10 minutes at most.</summary>
    /// <param name="pRoot">The lab folder.</param>
    /// <param name="pProject">Project file name inside it.</param>
    /// <param name="pDetail">Out: the tail of the build output when it failed.</param>
    /// <returns>True when msbuild exits 0.</returns>
    class function BuildLab(const pRoot, pProject: string; out pDetail: string): Boolean;
    /// <summary>The runners' Stdout-Of: runs the newest exe of that name under a lab and returns both streams ("&lt;no exe&gt;" when none was built).</summary>
    /// <param name="pRoot">The lab folder.</param>
    /// <param name="pExeName">Exe file name.</param>
    /// <returns>The program's output.</returns>
    class function StdoutOf(const pRoot, pExeName: string): string;
    /// <summary>The runners' Sound in full: a fresh lab, "plan: every occurrence decided", optionally "plan: at least N edits", then the apply THROUGH the compile gate ("apply: through the gate, exit 0" = exit 0 and "compile gate" in the output) and "stdout identical to the untouched build".</summary>
    /// <param name="pRun">The run state.</param>
    /// <param name="pName">Case name, the prefix of the check ids.</param>
    /// <param name="pQ">Qualified name.</param>
    /// <param name="pTo">New name.</param>
    /// <param name="pMinEdits">Minimum plan edits; 0 skips the check.</param>
    /// <param name="pExeName">Exe the lab builds.</param>
    /// <param name="pExpected">Stdout of the untouched build.</param>
    /// <returns>The lab, after the apply.</returns>
    class function SoundBuilt(var pRun: TRnRun; const pName, pQ, pTo: string; pMinEdits: Integer; const pExeName, pExpected: string): TRnLab;
    /// <summary>The runners' Refused, plan part: "plan names [kind]" (exit 0 and a refusal of that kind).</summary>
    /// <param name="pRun">The run state.</param>
    /// <param name="pName">Case name.</param>
    /// <param name="pQ">Qualified name.</param>
    /// <param name="pTo">New name.</param>
    /// <param name="pKind">Wanted refusal kind.</param>
    /// <param name="pLib">Value of --library-db.</param>
    /// <param name="pApply">True for the precise runner's two more checks: an apply exits 2 naming the kind, sources byte-identical.</param>
    class procedure Refused(var pRun: TRnRun; const pName, pQ, pTo, pKind, pLib: string; pApply: Boolean);
    /// <summary>The check id of a binding row: "name: literal -> expected" ("&lt;unbound&gt;" for an empty expectation), the runners' format string.</summary>
    /// <param name="pRow">The row.</param>
    /// <returns>The id.</returns>
    class function BindId(const pRow: TBindRow): string;
    /// <summary>The check ids of a list of binding rows.</summary>
    /// <param name="pRows">The rows.</param>
    /// <returns>One id per row.</returns>
    class function BindIds(const pRows: array of TBindRow): TArray<string>;
    /// <summary>Records one check per binding row, read from the lab's index (the LAST ref of the name on the line wins; PowerShell -eq is case-insensitive).</summary>
    /// <param name="pRun">The run state.</param>
    /// <param name="pLab">The lab.</param>
    /// <param name="pRows">The rows.</param>
    class procedure BindChecks(var pRun: TRnRun; const pLab: TRnLab; const pRows: array of TBindRow);
    /// <summary>The runners' Get-SrcHash: name=SHA256 of every .pas / .dpr of a folder, name order.</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>The joined hash text.</returns>
    class function SrcHash(const pDir: string): string;
    /// <summary>The miniature library of the rename fixtures: libstub\LibStub.pas indexed into a DB.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <returns>Path of the library DB.</returns>
    class function MakeLib(pFx: TC4Fx): string;
    /// <summary>Runs one hermetic engine verb with DRAGLINT_RENAME_TEST_UNGATED=1 for that one spawn (the rename test seam: no compile gate; every edit must sit under %TEMP%), restoring the variable after.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Verb and arguments.</param>
    /// <returns>Exit code and both streams.</returns>
    class function EngUngated(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
    /// <summary>1-based number of the first line of a file matching a regular expression (case-insensitive, like PowerShell -match); 0 when none.</summary>
    /// <param name="pPath">Absolute path.</param>
    /// <param name="pPattern">Regular expression.</param>
    /// <returns>The line number.</returns>
    class function LineMatching(const pPath, pPattern: string): Integer;
    /// <summary>True when every plain text occurs in the text (ordinal, case-sensitive).</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pParts">The needles.</param>
    /// <returns>True when all are contained.</returns>
    class function HasAll(const pText: string; const pParts: array of string): Boolean;
    /// <summary>Joins source lines with CRLF and a closing CRLF (the runners' WriteAscii).</summary>
    /// <param name="pLines">The lines.</param>
    /// <returns>The text.</returns>
    class function Lines(const pLines: array of string): string;
    /// <summary>Hash of every file of a folder except .bak, name order, so a byte change in any of them shows.</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>The joined hash text.</returns>
    class function AllHash(const pDir: string): string;
    /// <summary>Text of a file as ASCII.</summary>
    /// <param name="pPath">Absolute path.</param>
    /// <returns>The text.</returns>
    class function Txt(const pPath: string): string;
    /// <summary>Writes ASCII text with CRLF line ends.</summary>
    /// <param name="pPath">Absolute path.</param>
    /// <param name="pText">The text (LF or CRLF).</param>
    class procedure PutAscii(const pPath, pText: string);
    /// <summary>1-based number of the first line holding a literal; 0 when none.</summary>
    /// <param name="pPath">Absolute path.</param>
    /// <param name="pLiteral">Plain text.</param>
    /// <returns>The line number.</returns>
    class function LineHolding(const pPath, pLiteral: string): Integer;
    /// <summary>What the ref of pName on the source line holding pLiteral is bound to ('' unbound, '&lt;no ref&gt;' without a ref); the LAST ref of that name on the line wins.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Index DB.</param>
    /// <param name="pPath">Source file.</param>
    /// <param name="pLiteral">Plain text of the line.</param>
    /// <param name="pName">Ref name.</param>
    /// <returns>The qualified name or one of the markers.</returns>
    class function BoundAt(pFx: TC4Fx; const pDb, pPath, pLiteral, pName: string): string;
    /// <summary>Rows of `sql --json` over a spawned engine, mapped onto their column names.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Index DB.</param>
    /// <param name="pQuery">SELECT text.</param>
    /// <returns>The rows; empty when the verb failed.</returns>
    class function Rows(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;
    /// <summary>One cell of `sql --json` with a single wanted row.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Index DB.</param>
    /// <param name="pQuery">SELECT text.</param>
    /// <param name="pCol">Column name.</param>
    /// <returns>The cell of row 0, or "&lt;n rows&gt;" when the answer has not exactly one row.</returns>
    class function OneCell(pFx: TC4Fx; const pDb, pQuery, pCol: string): string;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.Math,
  System.StrUtils,
  System.RegularExpressions,
  Winapi.Windows,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s3.Common;

const
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-18 TESTCONVBI: the installed Delphi rsvars.bat as in the old runners (fixture builds need RAD Studio)
  BUILD_TIMEOUT_MS = 600000;
  RUN_TIMEOUT_MS = 60000;
  BUILD_TAIL_CHARS = 600;

function TRnPlan.Decided: Boolean;
begin
  Result:= (ExitCode = 0) and Parsed and (Length(Kinds) = 0);
end;

function TRnPlan.HasKind(const pKind: string): Boolean;
begin
  Result:= TTwinKit.Has(Kinds, pKind);
end;

function TRnPlan.EditsIn(const pSuffix: string): Integer;
begin
  Result:= 0;
  for var F: string in EditFiles do
    if EndsText(pSuffix, F) then
      Inc(Result);
end;

class function TT3s4.Eng(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  Result:= TT3.Go(pFx, pArgs, True);
end;

class function TT3s4.EngIn(pFx: TC4Fx; const pCwd: string; const pArgs: array of string): TDLProcResult;
begin
  var Keep: string:= pFx.Cwd;
  pFx.Cwd:= pCwd;
  try
    Result:= TT3.Go(pFx, pArgs, True);
  finally
    pFx.Cwd:= Keep;
  end;
end;

class function TT3s4.ParsePlan(const pStdOut: string; pExit: Integer): TRnPlan;
begin
  Result:= Default(TRnPlan);
  Result.ExitCode:= pExit;
  Result.Raw:= pStdOut;
  var B: Integer:= pStdOut.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pStdOut.Substring(B));
  try
    if J = nil then
      Exit;
    Result.Parsed:= True;
    Result.Typed:= C4Int(J, 'typed');
    for var O: TJSONObject in C4Objs(J, 'refusals') do
      Result.Kinds:= Result.Kinds + [C4Str(O, 'kind')];
    for var O: TJSONObject in C4Objs(J, 'edits') do
    begin
      Result.EditFiles:= Result.EditFiles + [C4Str(O, 'file')];
      Result.EditLines:= Result.EditLines + [C4Int(O, 'line')];
    end;
  finally
    J.Free;
  end;
end;

class function TT3s4.Plan(pFx: TC4Fx; const pDb, pQ, pTo, pLib: string): TRnPlan;
begin
  var A: TArray<string>:= ['rename', '--kind', 'symbol', '--name', pQ, '--to', pTo, '--db', pDb];
  if pLib <> '' then
    A:= A + ['--library-db', pLib];
  A:= A + ['--plan', '--json'];
  var R: TDLProcResult:= Eng(pFx, A);
  Result:= ParsePlan(R.StdOut, R.ExitCode);
end;

class function TT3s4.Apply(pFx: TC4Fx; const pDb, pQ, pTo, pLib, pProject: string; const pExtra: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['rename', '--kind', 'symbol', '--name', pQ, '--to', pTo, '--db', pDb];
  if pLib <> '' then
    A:= A + ['--library-db', pLib];
  if pProject <> '' then
    A:= A + ['--project', pProject];
  A:= A + ['--apply', '--no-backup'];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= Eng(pFx, A);
end;

class function TT3s4.NewLab(pFx: TC4Fx; const pFixtureRel, pName, pProject: string): TRnLab;
begin
  var Src: string:= TDLPaths.Repo(pFixtureRel);
  Result.Root:= pFx.P(pName);
  TDirectory.CreateDirectory(Result.Root);
  for var Pat: string in ['*.pas', '*.dpr', '*.dproj'] do
    for var F: string in TDirectory.GetFiles(Src, Pat) do
      TFile.Copy(F, TPath.Combine(Result.Root, TPath.GetFileName(F)), True);
  Result.Dproj:= TPath.Combine(Result.Root, pProject);
  Result.Db:= Result.Root + '.sqlite';
  Eng(pFx, ['index', '--project', Result.Dproj, '--db', Result.Db, '--library-db', 'none']);
end;

class function TT3s4.RunLab(var pRun: TRnRun): TRnLab;
begin
  Inc(pRun.N);
  Result:= NewLab(pRun.Fx, pRun.FixtureRel, 'p' + IntToStr(pRun.N), pRun.Project);
end;

class function TT3s4.Sound(var pRun: TRnRun; const pName, pQ, pTo: string; pMinEdits: Integer): TRnLab;
begin
  Result:= RunLab(pRun);
  var Pl: TRnPlan:= Plan(pRun.Fx, Result.Db, pQ, pTo, pRun.Lib);
  pRun.Rec.Add(pName + ' plan: every occurrence decided', Pl.Decided, Pl.Raw);
  if pMinEdits > 0 then
    pRun.Rec.Add(pName + ' plan: at least ' + IntToStr(pMinEdits) + ' edits', Length(Pl.EditFiles) >= pMinEdits, 'edits=' + IntToStr(Length(Pl.EditFiles)));
  EngUngated(pRun.Fx, ['rename', '--kind', 'symbol', '--name', pQ, '--to', pTo, '--db', Result.Db, '--library-db', pRun.Lib,
    '--project', Result.Dproj, '--build-timeout', '600', '--apply', '--no-backup']);
end;

class function TT3s4.BuildLab(const pRoot, pProject: string; out pDetail: string): Boolean;
begin
  var Bat: string:= pRoot + '.bld.bat';
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'cd /D "' + pRoot + '"'#13#10'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal ' + pProject + #13#10'exit /b %ERRORLEVEL%'#13#10, TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], pRoot, BUILD_TIMEOUT_MS);
  Result:= R.ExitCode = 0;
  pDetail:= (if Result then '' else Copy(R.Both, Max(1, Length(R.Both) - BUILD_TAIL_CHARS), BUILD_TAIL_CHARS));
end;

class function TT3s4.StdoutOf(const pRoot, pExeName: string): string;
begin
  var Best: string:= '';
  for var F: string in TDirectory.GetFiles(pRoot, pExeName, TSearchOption.soAllDirectories) do
    if (Best = '') or (TFile.GetLastWriteTime(F) > TFile.GetLastWriteTime(Best)) then
      Best:= F;
  Result:= (if Best = '' then '<no exe>' else TDLProcess.Run(Best, [], pRoot, RUN_TIMEOUT_MS).Both);
end;

class function TT3s4.SoundBuilt(var pRun: TRnRun; const pName, pQ, pTo: string; pMinEdits: Integer; const pExeName, pExpected: string): TRnLab;
begin
  Result:= RunLab(pRun);
  var Pl: TRnPlan:= Plan(pRun.Fx, Result.Db, pQ, pTo, pRun.Lib);
  pRun.Rec.Add(pName + ' plan: every occurrence decided', Pl.Decided, Pl.Raw);
  if pMinEdits > 0 then
    pRun.Rec.Add(pName + ' plan: at least ' + IntToStr(pMinEdits) + ' edits', Length(Pl.EditFiles) >= pMinEdits, 'edits=' + IntToStr(Length(Pl.EditFiles)));
  var A: TDLProcResult:= Apply(pRun.Fx, Result.Db, pQ, pTo, pRun.Lib, Result.Dproj, ['--build-timeout', '600']);
  pRun.Rec.Add(pName + ' apply: through the gate, exit 0', (A.ExitCode = 0) and (A.Both.IndexOf('compile gate') >= 0), A.Both);
  var S: string:= StdoutOf(Result.Root, pExeName);
  pRun.Rec.Add(pName + ' stdout identical to the untouched build', S = pExpected, S);
end;

class procedure TT3s4.Refused(var pRun: TRnRun; const pName, pQ, pTo, pKind, pLib: string; pApply: Boolean);
begin
  var P: TRnLab:= RunLab(pRun);
  var H: string:= SrcHash(P.Root);
  var Pl: TRnPlan:= Plan(pRun.Fx, P.Db, pQ, pTo, pLib);
  pRun.Rec.Add(pName + ' plan names [' + pKind + ']', (Pl.ExitCode = 0) and Pl.HasKind(pKind), Pl.Raw);
  if not pApply then
    Exit;
  var A: TDLProcResult:= Apply(pRun.Fx, P.Db, pQ, pTo, pLib, P.Dproj, ['--build-timeout', '600']);
  pRun.Rec.Add(pName + ' apply exit 2 naming [' + pKind + ']', (A.ExitCode = 2) and (A.Both.IndexOf('refused [' + pKind + ']') >= 0), A.Both);
  pRun.Rec.Add(pName + ' sources byte-identical', SrcHash(P.Root) = H);
end;
class function TT3s4.BindId(const pRow: TBindRow): string;
begin
  Result:= pRow.Name + ': ' + pRow.Literal + ' -> ' + (if pRow.Expected <> '' then pRow.Expected else '<unbound>');
end;

class function TT3s4.BindIds(const pRows: array of TBindRow): TArray<string>;
begin
  Result:= nil;
  for var R: TBindRow in pRows do
    Result:= Result + [BindId(R)];
end;

class procedure TT3s4.BindChecks(var pRun: TRnRun; const pLab: TRnLab; const pRows: array of TBindRow);
begin
  for var R: TBindRow in pRows do
  begin
    var Got: string:= BoundAt(pRun.Fx, pLab.Db, pLab.Root + '\' + R.FileName, R.Literal, R.RefName);
    pRun.Rec.Add(BindId(R), SameText(Got, R.Expected), 'got ''' + Got + '''');
  end;
end;
class function TT3s4.SrcHash(const pDir: string): string;
begin
  var Names: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir) do
      if MatchText(TPath.GetExtension(F), ['.pas', '.dpr']) then
        Names.Add(F);
    Names.Sort;
    Result:= '';
    for var F: string in Names do
      Result:= Result + (if Result = '' then '' else ';') + TPath.GetFileName(F) + '=' + THashSHA2.GetHashStringFromFile(F);
  finally
    Names.Free;
  end;
end;

class function TT3s4.MakeLib(pFx: TC4Fx): string;
begin
  var LibDir: string:= pFx.P('libsrc');
  TDirectory.CreateDirectory(LibDir);
  TFile.Copy(TDLPaths.Repo('tests\fixtures\refactor\rename\libstub\LibStub.pas'), TPath.Combine(LibDir, 'LibStub.pas'), True);
  Result:= pFx.P('lib.sqlite');
  Eng(pFx, ['index', LibDir, '--db', Result, '--library-db', 'none']);
end;

class function TT3s4.EngUngated(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    Result:= Eng(pFx, pArgs);
  finally
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
  end;
end;

class function TT3s4.LineMatching(const pPath, pPattern: string): Integer;
begin
  Result:= 0;
  var Ls: TArray<string>:= Txt(pPath).Split([#13#10]);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], pPattern, [roIgnoreCase]) then
      Exit(I + 1);
end;
class function TT3s4.HasAll(const pText: string; const pParts: array of string): Boolean;
begin
  Result:= True;
  for var S: string in pParts do
    if not pText.Contains(S) then
      Exit(False);
end;

class function TT3s4.Lines(const pLines: array of string): string;
begin
  Result:= '';
  for var S: string in pLines do
    Result:= Result + S + #13#10;
end;

class function TT3s4.AllHash(const pDir: string): string;
begin
  var Names: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir) do
      if not EndsText('.bak', F) then
        Names.Add(F);
    Names.Sort;
    Result:= '';
    for var F: string in Names do
      Result:= Result + (if Result = '' then '' else '|') + TPath.GetFileName(F) + '=' + THashSHA2.GetHashStringFromFile(F);
  finally
    Names.Free;
  end;
end;
class function TT3s4.Txt(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ASCII);
end;

class procedure TT3s4.PutAscii(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllText(pPath, pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

class function TT3s4.LineHolding(const pPath, pLiteral: string): Integer;
begin
  Result:= 0;
  var Ls: TArray<string>:= Txt(pPath).Split([#13#10]);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pLiteral) then
      Exit(I + 1);
end;

class function TT3s4.Rows(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;
begin
  Result:= TT3s3.Q(pFx, pDb, pQuery);
end;
class function TT3s4.OneCell(pFx: TC4Fx; const pDb, pQuery, pCol: string): string;
begin
  var R: TTwinRows:= TT3s3.Q(pFx, pDb, pQuery);
  Result:= (if R.Count = 1 then R.Cell(0, pCol) else '<' + IntToStr(R.Count) + ' rows>');
end;

class function TT3s4.BoundAt(pFx: TC4Fx; const pDb, pPath, pLiteral, pName: string): string;
begin
  var Ln: Integer:= LineHolding(pPath, pLiteral);
  if Ln = 0 then
    raise EFileNotFoundException.Create('fixture line not found: ' + pLiteral);
  var Q: string:= 'SELECT COALESCE(s.qualified_name, '''') AS q FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.start_line = ' + IntToStr(Ln) + ' AND r.name_text = ''' + pName + ''' AND f.path LIKE ''%' + TPath.GetFileName(pPath) + ''' ORDER BY r.start_col DESC LIMIT 1';
  var R: TTwinRows:= TT3s3.Q(pFx, pDb, Q);
  Result:= (if R.Count = 0 then '<no ref>' else R.Cell(0, 'q'));
end;

end.
