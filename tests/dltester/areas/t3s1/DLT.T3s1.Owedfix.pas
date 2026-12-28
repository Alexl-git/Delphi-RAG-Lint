unit DLT.T3s1.Owedfix;

/// <summary>Twin of run_v162_OWEDFIX.ps1 (OWED-FIX 1.62, PLAN-162 row 7): R unwith refuses a `with` inside a generated region ({$REGION 'DB-RAD n'} / 'DLFR n', also a DB-RAD region inside the with's body; positive controls: a region of another name and a plain with stay candidates; the `lint --fix --fix-rule with-statement` route refuses it too); N find-unit / safe-delete --apply write through the compile gate BY DEFAULT: no project anywhere -> REFUSED (no-project), exit 2, file unchanged; --no-compile-gate writes unbuilt (control).</summary>
/// <remarks>COMPLETE (1.71 PARTIALTWINS): all 36 of the runner's checks in the runner's order, one test per Check line: R1-R6, N1 x3, N2, N3 x2, N4 (13, no compiler) then G (8: find-unit / safe-delete --apply through the compile gate: kept when the project builds after, refused and rolled back with the break seam DRAGLINT_GATE_TEST_BREAK), P (9: shutdown --db reaches the parked after-build of unwith / find-unit / safe-delete through an rsvars stub: exit 1, tree byte-identical) and M (6: MCP rename_symbol dry_run=false through serve, the gate's refusals dirty-baseline / compile-error, a control, and the ungated seam as the guard-can-fail check; the library is the ONE scratch copy of the platform library DB, DLT.T3s5b.Common TT3s5bLib).
/// Every compiling call holds one TT4eDcc gate slot. Without rsvars.bat the G / P / M tests pass as SKIP (the runner's -NoCompiler / missing-rsvars skip), M also without the platform library DB. Fixtures: the runner's here-strings kept verbatim as tests\dltester\areas\t3s1\fixtures\owedfix_1.txt (OwLib.pas) and owedfix_2.txt (OwNeed.pas); G / P / M copy tests\fixtures\refactor\narrowparam. The engine is SPAWNED; stdout and stderr merged with CRLF folded to LF as the runner's 2&gt;&amp;1 join. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_OWEDFIX.ps1 twin (R and N parts).</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1OwedfixTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1OwedfixCheck(const pId: string);
  private
    procedure RunCompiler(pFx: TC4Fx);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Hash,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Compiler,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5.Common,
  DLT.T3s5b.Common,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  PARK_WAIT_MS = 400000;
  END_WAIT_MS = 60000;
  POLL_MS = 250;
  SETTLE_MS = 500;
  RANDOM_SPAN = 248;
  RANDOM_BASE = 2;
  BUILD_TIMEOUT_S = '600';
  SHUTDOWN_WAIT_S = '60';
  SKIP_EXT: array[0..17] of string = ('.sqlite', '.dcu', '.exe', '.rsm', '.map', '.drc', '.sqlite-wal', '.sqlite-shm', '.res',
    '.identcache', '.local', '.flag', '.log', '.err', '.out', '.jsonl', '.txt', '.bck');

type
  /// <summary>One scratch project of the runner's New-Fx: folder, DB, project file, OwLib.pas, OwNeed.pas.</summary>
  TProjFx = record
    Dir, Db, Proj, Lib, Need: string;
  end;

  /// <summary>The runner's Invoke-ParkedShutdown result: parked, exit code (-1 = killed), tree byte-identical, the verb's output.</summary>
  TParkRes = record
    Parked: Boolean;
    Code: Integer;
    Same: Boolean;
    Out: string;
  end;

/// <summary>One scratch fixture of the runner's New-Fx -NoProject: OwLib.pas + OwNeed.pas indexed with --library-db none; returns the DB.</summary>
function NewFx(pFx: TC4Fx; const pTag: string): string;
begin
  TT3.PutFix(pFx, 'owedfix_1.txt', pTag + '\OwLib.pas');
  TT3.PutFix(pFx, 'owedfix_2.txt', pTag + '\OwNeed.pas');
  Result:= pFx.P(pTag + '\p.sqlite');
  var R: TDLProcResult:= TT3.Go(pFx, ['index', pFx.P(pTag), '--db', Result, '--library-db', 'none']);
  if R.ExitCode <> 0 then
    raise EInvalidOpException.Create('index ' + pTag + ' exit ' + IntToStr(R.ExitCode));
end;

/// <summary>The runner's LineOf: the line AFTER the one holding the tag (the with sits under its tag comment).</summary>
function LineAfterTag(const pPath, pTag: string): Integer;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(pPath);
  Result:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pTag) then
      Exit(I + 2);
end;

/// <summary>The site of an unwith plan on a line (nil when none).</summary>
function SiteAt(pJ: TJSONValue; pLine: Integer): TJSONValue;
begin
  Result:= nil;
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('sites'));
  if A is TJSONArray then
    for var S: TJSONValue in TJSONArray(A) do
      if C4Int(S, 'line') = pLine then
        Exit(S);
end;

/// <summary>Merged stdout + stderr with CRLF folded to LF.</summary>
function Merged(const pRes: TDLProcResult): string;
begin
  Result:= pRes.Both.Replace(#13#10, #10);
end;

/// <summary>The runner's Tree-Hash: name|SHA1 of every source file but build output, logs and scratch (no times), newline-joined.</summary>
function TreeHash(const pDir: string): string;
begin
  var Rows: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    begin
      var Skip: Boolean:= SameText(TPath.GetFileName(F), 'nul') or F.Contains('\Win64\') or F.Contains('\Win32\') or
        F.Contains('\__history\') or F.Contains('\__recovery\');
      for var X: string in SKIP_EXT do
        if LowerCase(TPath.GetExtension(F)) = X then
          Skip:= True;
      if not Skip then
        Rows.Add(TPath.GetFileName(F) + '|' + THashSHA1.GetHashStringFromFile(F));
    end;
    Rows.Sort;
    Result:= string.Join(#10, Rows.ToArray);
  finally
    Rows.Free;
  end;
end;

/// <summary>The runner's New-Fx: the narrowparam project + OwLib (+ OwNeed when pDirty: TWidget used without OwLib in uses, so the project does not build), indexed with --project.</summary>
function NewProjFx(pFx: TC4Fx; const pTag: string; pDirty: Boolean): TProjFx;
begin
  var Dir: string:= TT3s5.Tree(pFx, 'tests\fixtures\refactor\narrowparam', pTag, False);
  TT3.PutFix(pFx, 'owedfix_1.txt', pTag + '\OwLib.pas');
  TT3.PutFix(pFx, 'owedfix_2.txt', pTag + '\OwNeed.pas');
  var Dpr: string:= TPath.Combine(Dir, 'NarrowParam.dpr');
  var Add: string:= 'NpUse in ''NpUse.pas'',' + #13#10 + '  OwLib in ''OwLib.pas''' + (if pDirty then ',' + #13#10 + '  OwNeed in ''OwNeed.pas''' else '') + ';';
  TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr, TEncoding.ASCII).Replace('NpUse in ''NpUse.pas'';', Add), TEncoding.ASCII);
  Result.Dir:= Dir;
  Result.Db:= TPath.Combine(Dir, 'p.sqlite');
  Result.Proj:= TPath.Combine(Dir, 'NarrowParam.dproj');
  Result.Lib:= TPath.Combine(Dir, 'OwLib.pas');
  Result.Need:= TPath.Combine(Dir, 'OwNeed.pas');
  var R: TDLProcResult:= TT3.Go(pFx, ['index', '--project', Result.Proj, '--db', Result.Db, '--library-db', 'none']);
  if R.ExitCode <> 0 then
    raise EInvalidOpException.Create('index ' + pTag + ' exit ' + IntToStr(R.ExitCode));
end;

/// <summary>Runs an engine verb that compiles, holding one dcc gate slot; pBreak sets the gate's break seam (DRAGLINT_GATE_TEST_BREAK=1) for the call only.</summary>
function GatedVerb(pFx: TC4Fx; const pArgs: array of string; pBreak: Boolean): TDLProcResult;
begin
  if pBreak then
    SetEnvironmentVariable('DRAGLINT_GATE_TEST_BREAK', '1');
  try
    Result:= TT4eDcc.GatedRun(TT3.Exe, pArgs, pFx.Work);
  finally
    SetEnvironmentVariable('DRAGLINT_GATE_TEST_BREAK', nil);
  end;
end;

/// <summary>Pings parked on the host: counts them (and kills them when pKill), through a spawned pwsh as the runner's Get-CimInstance does.</summary>
function ParkedPings(const pHost: string; pKill: Boolean): Integer;
begin
  var Script: string:= '$p = @(Get-CimInstance Win32_Process -Filter "Name = ''PING.EXE''" | Where-Object { "$($_.CommandLine)" -match [regex]::Escape(''' +
    pHost + ''') }); ' + (if pKill then 'foreach ($x in $p) { try { [Diagnostics.Process]::GetProcessById([int]$x.ProcessId).Kill() } catch { } }; ' else '') +
    '$p.Count';
  Result:= StrToIntDef(TT4e8.Pwsh(Script), 0);
end;

/// <summary>The runner's Invoke-ParkedShutdown: starts the verb with an rsvars stub that parks the AFTER-build (a .BCK backup exists = the write happened), sends `shutdown --db`, and reports whether it parked, its exit code (-1 = had to be killed) and whether the tree is byte-identical.</summary>
function ParkedShutdown(pFx: TC4Fx; const pTag: string; const pP: TProjFx; const pVerb: TArray<string>): TParkRes;
begin
  var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 PARTIALTWINS: the reference IS the held gate slot; dropping it releases the slot
  var Before: string:= TreeHash(pP.Dir);
  var Host: string:= Format('127.%d.%d.%d', [Random(RANDOM_SPAN) + RANDOM_BASE, Random(RANDOM_SPAN) + RANDOM_BASE, Random(RANDOM_SPAN) + RANDOM_BASE]);
  var Flag: string:= pFx.P(pTag + '-parked.flag');
  var Bat: string:= pFx.P(pTag + '-rsvars.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10 + StudioCall + #13#10'if not exist "' + pP.Dir + '\*.BCK*" goto :eof'#13#10 +
    'echo.> "' + Flag + '"'#13#10'ping -n 300 ' + Host + ' > nul'#13#10, TEncoding.ASCII);
  Result.Parked:= False;
  Result.Code:= -1;
  Result.Same:= False;
  var Run: TT4e8Bg:= TT4e8Bg.Create(TT3.Exe, pVerb + ['--rsvars', Bat, '--build-timeout', BUILD_TIMEOUT_S], pFx.Work, pFx.P(pTag + '.out'));
  try
    var T0: UInt64:= GetTickCount64;
    while (GetTickCount64 - T0 < PARK_WAIT_MS) and not TFile.Exists(Flag) and not Run.HasExited do
      Sleep(POLL_MS);
    Result.Parked:= TFile.Exists(Flag) and not Run.HasExited;
    if Result.Parked then
    begin
      TDLProcess.Run(TT3.Exe, ['shutdown', '--db', pP.Db, '--wait', SHUTDOWN_WAIT_S], pFx.Work);
      if Run.WaitFor(END_WAIT_MS) then
        Result.Code:= Run.ExitCode
      else
        Run.Kill;
      Sleep(SETTLE_MS);
      Result.Same:= TreeHash(pP.Dir) = Before;
    end
    else
      Run.Kill;
    Result.Out:= TT4e8.ReadShared(pFx.P(pTag + '.out')) + TT4e8.ReadShared(pFx.P(pTag + '.out.err'));
  finally
    Run.Free;
    ParkedPings(Host, True);
  end;
end;

/// <summary>The runner's Invoke-McpRename: one `serve` session, one rename_symbol call (dry_run=false).</summary>
/// <returns>The tool payload (parsed JSON; the caller frees it), or nil.</returns>
function McpRename(const pP: TProjFx; const pTo: string): TJSONValue;
begin
  Result:= nil;
  var Args1: string:= '{"qname":"OwLib.LiveProc","to":"' + pTo + '","dry_run":"false","project":"' + pP.Proj.Replace('\', '\\') +
    '","library_db":"' + TT3s5bLib.Path.Replace('\', '\\') + '"}';
  var Req: string:= TPath.Combine(pP.Dir, 'req.jsonl');
  TFile.WriteAllText(Req, '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"guard","version":"1"}}}'#10 +
    '{"jsonrpc":"2.0","method":"notifications/initialized"}'#10 +
    '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"rename_symbol","arguments":' + Args1 + '}}'#10, TEncoding.ASCII);
  var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 PARTIALTWINS: the reference IS the held gate slot; dropping it releases the slot
  var Res: TDLProcResult:= TDLProcess.RunStdIn(TT3.Exe, ['serve', '--db', pP.Db], Req, pP.Dir, T4E_BUILD_TIMEOUT_MS);
  Held:= nil;
  for var L: string in Res.StdOut.Split([#10]) do
  begin
    var O: TJSONValue:= TJSONObject.ParseJSONValue(L.Trim);
    try
      var Text: string;
      if (O <> nil) and (C4Int(O, 'id') = 2) and O.TryGetValue<string>('result.content[0].text', Text) then
        Exit(TJSONObject.ParseJSONValue(Text));
    finally
      O.Free;
    end;
  end;
end;

/// <summary>Whether a payload field is the JSON boolean pWant.</summary>
function IsBool(pO: TJSONValue; const pName: string; pWant: Boolean): Boolean;
begin
  var B: Boolean;
  Result:= (pO <> nil) and pO.TryGetValue<Boolean>(pName, B) and (B = pWant);
end;

procedure TDLT3s1OwedfixTest.RunCompiler(pFx: TC4Fx);
begin
  // ---- G: gated writes
  var G: TProjFx:= NewProjFx(pFx, 'g1', True);
  var R: TDLProcResult:= GatedVerb(pFx, ['find-unit', '--name', 'TWidget', '--in', G.Need, '--db', G.Db, '--apply', '--no-backup'], False);
  FRec.Add('G1 find-unit on a project that does not build before: kept (exit 0)', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
  FRec.Add('G1 ... through the compile gate (note on stderr)', C4Rx(Merged(R), 'find-unit: note: --apply writes through the compile gate'), Merged(R));
  FRec.Add('G1 ... OwLib is in the uses clause', C4Rx(TFile.ReadAllText(G.Need), 'uses\s+OwLib;'));
  G:= NewProjFx(pFx, 'g2', True);
  var Before: string:= TreeHash(G.Dir);
  R:= GatedVerb(pFx, ['find-unit', '--name', 'TWidget', '--in', G.Need, '--db', G.Db, '--apply'], True);
  FRec.Add('G2 find-unit, after-build broken (seam): exit 1, REFUSED (compile-error)', (R.ExitCode = 1) and C4Rx(Merged(R), 'REFUSED \(compile-error\)'), 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
  FRec.Add('G2 ... tree byte-identical', TreeHash(G.Dir) = Before);
  G:= NewProjFx(pFx, 'g3', False);
  R:= GatedVerb(pFx, ['safe-delete', '--name', 'OwLib.DeadProc', '--db', G.Db, '--apply', '--no-backup'], False);
  FRec.Add('G3 safe-delete through the gate: kept (exit 0), deleted', (R.ExitCode = 0) and not C4Rx(TFile.ReadAllText(G.Lib), 'Writeln\(''dead''\)') and
    C4Rx(Merged(R), 'safe-delete: note: --apply writes through the compile gate'), 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
  G:= NewProjFx(pFx, 'g4', False);
  Before:= TreeHash(G.Dir);
  R:= GatedVerb(pFx, ['safe-delete', '--name', 'OwLib.DeadProc', '--db', G.Db, '--apply'], True);
  FRec.Add('G4 safe-delete, after-build broken (seam): exit 1, REFUSED (compile-error)', (R.ExitCode = 1) and C4Rx(Merged(R), 'REFUSED \(compile-error\)'), 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
  FRec.Add('G4 ... tree byte-identical', TreeHash(G.Dir) = Before);

  // ---- P: stand-down channel
  var P: TProjFx:= NewProjFx(pFx, 'p1', False);
  var S: TParkRes:= ParkedShutdown(pFx, 'p1', P, ['unwith', '--db', P.Db, '--apply', '--project', P.Proj, '--in', P.Lib, '--line',
    IntToStr(LineAfterTag(P.Lib, 'OW-LIVE')), '--library-db', 'none']);
  FRec.Add('P1a unwith: the after-build parked', S.Parked, S.Out);
  FRec.Add('P1b unwith: shutdown stops it, exit 1 (rolled back), not killed', S.Code = 1, 'exit ' + IntToStr(S.Code));
  FRec.Add('P1c unwith: tree byte-identical', S.Same);
  P:= NewProjFx(pFx, 'p2', True);
  S:= ParkedShutdown(pFx, 'p2', P, ['find-unit', '--name', 'TWidget', '--in', P.Need, '--db', P.Db, '--apply']);
  FRec.Add('P2a find-unit: the after-build parked', S.Parked, S.Out);
  FRec.Add('P2b find-unit: exit 1, not killed', S.Code = 1, 'exit ' + IntToStr(S.Code));
  FRec.Add('P2c find-unit: tree byte-identical', S.Same);
  P:= NewProjFx(pFx, 'p3', False);
  S:= ParkedShutdown(pFx, 'p3', P, ['safe-delete', '--name', 'OwLib.DeadProc', '--db', P.Db, '--apply']);
  FRec.Add('P3a safe-delete: the after-build parked', S.Parked, S.Out);
  FRec.Add('P3b safe-delete: exit 1, not killed', S.Code = 1, 'exit ' + IntToStr(S.Code));
  FRec.Add('P3c safe-delete: tree byte-identical', S.Same);

  // ---- M: MCP rename_symbol apply path (reads the platform library: the ONE scratch copy)
  if not TT3s5bLib.Available then
    Exit;
  var M: TProjFx:= NewProjFx(pFx, 'm1', True);
  Before:= TreeHash(M.Dir);
  var O: TJSONValue:= McpRename(M, 'LiveProc2');
  try
    FRec.Add('M1 dirty project: applied=false, refused [dirty-baseline]', IsBool(O, 'applied', False) and C4Rx(C4Str(O, 'error'), 'dirty-baseline'), 'error=' + C4Str(O, 'error'));
  finally
    O.Free;
  end;
  FRec.Add('M1 ... tree byte-identical', TreeHash(M.Dir) = Before);
  M:= NewProjFx(pFx, 'm2', False);
  Before:= TreeHash(M.Dir);
  SetEnvironmentVariable('DRAGLINT_GATE_TEST_BREAK', '1');
  try
    O:= McpRename(M, 'LiveProc2');
  finally
    SetEnvironmentVariable('DRAGLINT_GATE_TEST_BREAK', nil);
  end;
  try
    FRec.Add('M2 after-build broken (seam): applied=false, refused [compile-error]', IsBool(O, 'applied', False) and C4Rx(C4Str(O, 'error'), 'compile-error'), 'error=' + C4Str(O, 'error'));
  finally
    O.Free;
  end;
  FRec.Add('M2 ... tree byte-identical', TreeHash(M.Dir) = Before);
  M:= NewProjFx(pFx, 'm3', False);
  O:= McpRename(M, 'LiveProc2');
  try
    FRec.Add('M3 control: a clean project: applied=true, the file holds LiveProc2', IsBool(O, 'applied', True) and C4Rx(TFile.ReadAllText(M.Lib), 'procedure LiveProc2;'), 'error=' + C4Str(O, 'error'));
  finally
    O.Free;
  end;
  M:= NewProjFx(pFx, 'm4', False);
  SetEnvironmentVariable('DRAGLINT_GATE_TEST_BREAK', '1');
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    O:= McpRename(M, 'LiveProc2');
  finally
    SetEnvironmentVariable('DRAGLINT_GATE_TEST_BREAK', nil);
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
  end;
  try
    FRec.Add('M4 the guard can fail: the ungated seam writes the M2 request', IsBool(O, 'applied', True), 'error=' + C4Str(O, 'error'));
  finally
    O.Free;
  end;
end;

procedure TDLT3s1OwedfixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1owedfix');
  var J: TJSONValue:= nil;
  try
    // ---- R: generated regions
    var RDb: string:= NewFx(Fx, 'r');
    var RLib: string:= Fx.P('r\OwLib.pas');
    var Plan: TDLProcResult:= TT3.Go(Fx, ['unwith', '--db', RDb, '--plan', '--json', '--in', RLib, '--library-db', 'none']);
    var Last: string:= '';
    for var L: string in Merged(Plan).Split([#10]) do
      if L.StartsWith('{') then
        Last:= L;
    J:= TJSONObject.ParseJSONValue(Last);
    var S: TJSONValue:= SiteAt(J, LineAfterTag(RLib, 'OW-GEN'));
    FRec.Add('R1 with inside DB-RAD: refused generated-region', (S <> nil) and (C4Str(S, 'refusal') = 'generated-region'), 'refusal=' + C4Str(S, 'refusal') + ' ' + C4Str(S, 'detail'));
    S:= SiteAt(J, LineAfterTag(RLib, 'OW-DLFR'));
    FRec.Add('R2 with inside DLFR: refused generated-region', (S <> nil) and (C4Str(S, 'refusal') = 'generated-region'), 'refusal=' + C4Str(S, 'refusal'));
    S:= SiteAt(J, LineAfterTag(RLib, 'OW-BODY'));
    FRec.Add('R3 DB-RAD region inside the with body: refused generated-region', (S <> nil) and (C4Str(S, 'refusal') = 'generated-region'), 'refusal=' + C4Str(S, 'refusal'));
    S:= SiteAt(J, LineAfterTag(RLib, 'OW-NOTES'));
    FRec.Add('R4 control: with in a region of another name stays a candidate', (S <> nil) and (S.FindValue('refusal') <> nil) and (C4Str(S, 'refusal') = ''), 'refusal=' + C4Str(S, 'refusal') + ' ' + C4Str(S, 'detail'));
    S:= SiteAt(J, LineAfterTag(RLib, 'OW-LIVE'));
    FRec.Add('R5 control: a plain with stays a candidate', (S <> nil) and (S.FindValue('refusal') <> nil) and (C4Str(S, 'refusal') = ''), 'refusal=' + C4Str(S, 'refusal') + ' ' + C4Str(S, 'detail'));
    var Lf: string:= Merged(TT3.Go(Fx, ['lint', '--file', RLib, '--db', RDb, '--library-db', 'none', '--fix', '--fix-rule', 'with-statement', '--fix-line', IntToStr(LineAfterTag(RLib, 'OW-GEN'))]));
    FRec.Add('R6 lint --fix --fix-rule with-statement (the unwith route) refuses it too', C4Rx(Lf, 'refused generated-region'), Lf);

    // ---- N: no project -> refused; --no-compile-gate writes
    var NDb: string:= NewFx(Fx, 'n');
    var Need: string:= Fx.P('n\OwNeed.pas');
    var Lib: string:= Fx.P('n\OwLib.pas');
    var Before: string:= TFile.ReadAllText(Need);
    var R: TDLProcResult:= TT3.Go(Fx, ['find-unit', '--name', 'TWidget', '--in', Need, '--db', NDb, '--apply']);
    FRec.Add('N1 find-unit --apply, no project: exit 2', R.ExitCode = 2, 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
    FRec.Add('N1 ... says REFUSED (no-project)', C4Rx(Merged(R), 'REFUSED \(no-project\)'));
    FRec.Add('N1 ... file unchanged', TFile.ReadAllText(Need) = Before);
    R:= TT3.Go(Fx, ['find-unit', '--name', 'TWidget', '--in', Need, '--db', NDb, '--apply', '--no-compile-gate', '--no-backup']);
    FRec.Add('N2 control: --no-compile-gate writes the uses clause', (R.ExitCode = 0) and C4Rx(TFile.ReadAllText(Need), 'uses\s+OwLib;'), 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
    Before:= TFile.ReadAllText(Lib);
    R:= TT3.Go(Fx, ['safe-delete', '--name', 'OwLib.DeadProc', '--db', NDb, '--apply']);
    FRec.Add('N3 safe-delete --apply, no project: exit 2, REFUSED (no-project)', (R.ExitCode = 2) and C4Rx(Merged(R), 'REFUSED \(no-project\)'), 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
    FRec.Add('N3 ... file unchanged', TFile.ReadAllText(Lib) = Before);
    R:= TT3.Go(Fx, ['safe-delete', '--name', 'OwLib.DeadProc', '--db', NDb, '--apply', '--no-compile-gate', '--no-backup']);
    FRec.Add('N4 control: --no-compile-gate deletes', (R.ExitCode = 0) and not C4Rx(TFile.ReadAllText(Lib), 'Writeln\(''dead''\)'), 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
    if TT4eDcc.Available then
      RunCompiler(Fx);
  finally
    J.Free;
    Fx.Free;
  end;
end;

procedure TDLT3s1OwedfixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1OwedfixTest.T1OwedfixCheck(const pId: string);
begin
  if CharInSet(pId[1], ['G', 'P', 'M']) and not TT4eDcc.Available then
    Assert.Pass('SKIP G/P/M: no compiler (no ' + T4E_RSVARS + ')');
  if (pId[1] = 'M') and not TT3s5bLib.Available then
    Assert.Pass('SKIP M: no platform library (' + TT3s5bLib.Source + ')');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OwedfixCheck', ['R1 with inside DB-RAD: refused generated-region', 'R2 with inside DLFR: refused generated-region', 'R3 DB-RAD region inside the with body: refused generated-region',
    'R4 control: with in a region of another name stays a candidate', 'R5 control: a plain with stays a candidate', 'R6 lint --fix --fix-rule with-statement (the unwith route) refuses it too',
    'N1 find-unit --apply, no project: exit 2', 'N1 ... says REFUSED (no-project)', 'N1 ... file unchanged', 'N2 control: --no-compile-gate writes the uses clause',
    'N3 safe-delete --apply, no project: exit 2, REFUSED (no-project)', 'N3 ... file unchanged', 'N4 control: --no-compile-gate deletes',
    'G1 find-unit on a project that does not build before: kept (exit 0)', 'G1 ... through the compile gate (note on stderr)', 'G1 ... OwLib is in the uses clause',
    'G2 find-unit, after-build broken (seam): exit 1, REFUSED (compile-error)', 'G2 ... tree byte-identical',
    'G3 safe-delete through the gate: kept (exit 0), deleted', 'G4 safe-delete, after-build broken (seam): exit 1, REFUSED (compile-error)', 'G4 ... tree byte-identical',
    'P1a unwith: the after-build parked', 'P1b unwith: shutdown stops it, exit 1 (rolled back), not killed', 'P1c unwith: tree byte-identical',
    'P2a find-unit: the after-build parked', 'P2b find-unit: exit 1, not killed', 'P2c find-unit: tree byte-identical',
    'P3a safe-delete: the after-build parked', 'P3b safe-delete: exit 1, not killed', 'P3c safe-delete: tree byte-identical',
    'M1 dirty project: applied=false, refused [dirty-baseline]', 'M1 ... tree byte-identical', 'M2 after-build broken (seam): applied=false, refused [compile-error]',
    'M2 ... tree byte-identical', 'M3 control: a clean project: applied=true, the file holds LiveProc2', 'M4 the guard can fail: the ungated seam writes the M2 request']);
  TDUnitX.RegisterTestFixture(TDLT3s1OwedfixTest);

end.
