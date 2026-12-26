unit DLT.T4fs9.ReparseAcceptanceSelftest;

/// <summary>Twin of run_reparse_acceptance_selftest.ps1 (v163 TESTINFRA4 T8, 1.68 DTEST4F slice 9): the guard for reparse_acceptance.ps1, the re-parse acceptance table. Two tiny scratch DBs (OLD = one unit, NEW = the same plus one unit) drive the tool through every verdict it must reach: A unexplained table delta -> exit 1 (and an identical copy -> 0);
/// B the delta with an Explain row in the right direction -> 0, the wrong direction -> 1;
/// C OldDb == NewDb -> 2 and a DB inside a _D-RAG folder -> 2;
/// D logs: equal summaries 0, parse-errors grown 1, committed != attempted 1, a project in one log only 1, logs with no summary line 1;
/// E controls: true 0, false 1, failing query 1, empty file 1;
/// G 1.67 project copies on tests\fixtures\cond_index (copy-only growth passes with a '1 project copies' line, the copy rows counted apart, two CONTROLS fail);
/// H 1.67 COPYBIND-167 on tests\fixtures\v167\copybind (init_deps rows into a copy and the '?' row a copy replaced are copy rows;
/// a '?' row gone with no row into a copy fails);
/// I 1.68 REPARSE-FINDINGS (layered per-pair Explain files, the -WriteExplain draft, a Win32 vs Win64 index refused);
/// F the real-DB fingerprint (-Snapshot, -Compare unchanged 0, after a write 1).</summary>
/// <remarks>Twin of run_reparse_acceptance_selftest.ps1, check for check (37 labels, loop-free). The SUBJECT of this guard is the PowerShell product tool tools\reparse_acceptance.ps1, so the twin spawns pwsh.exe -NoProfile -File on that tool with -Exe = the private engine, exactly as the runner does (the tool is not ported: porting it would test a different product; this is the PWSH-ALLOW case of the parity gate P5). Every scratch DB, fixture copy and registry file lives in the TC4Fx folder; the real-DB fingerprint arm (F) runs on the scratch OLD DB. DRAGLINT_TEST_BDS_REGISTRY is set to a scratch registry JSON for the engine calls of G and H and restored afterwards. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reparse_acceptance_selftest.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9ReparseAcceptanceSelftestTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T9ReparseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Sqlite;

const
  RegEnv = 'DRAGLINT_TEST_BDS_REGISTRY';
  ToolTimeoutMs = 300000;
  IdSetup = 'setup: both scratch DBs exist';
  IdA1 = 'A: an unexplained table delta fails (exit 1)';
  IdA2 = 'A: CONTROL: old vs an identical copy passes (exit 0)';
  IdB1 = 'B: at least one table changed between the two DBs';
  IdB2 = 'B: every changed table explained in the right direction -> exit 0';
  IdB3 = 'B: CONTROL: an Explain row with the wrong direction does not explain (exit 1)';
  IdB4 = 'B: a new, empty table needs an explanation; up explains it, and the draft proposes up';
  IdB5 = 'B: CONTROL: down does not explain a new, empty table';
  IdC1 = 'C: OldDb == NewDb -> exit 2';
  IdC2 = 'C: a DB inside a _D-RAG folder is refused -> exit 2';
  IdD1 = 'D: equal summaries pass';
  IdD2 = 'D: parse-errors grown fails';
  IdD3 = 'D: committed != attempted fails';
  IdD4 = 'D: a project in one log only fails';
  IdD5 = 'D: logs with no summary line fail (not vacuous)';
  IdE1 = 'E: true controls pass';
  IdE2 = 'E: a false control fails';
  IdE3 = 'E: a control whose query fails is a FAIL, not a skip';
  IdE4 = 'E: an empty controls file fails';
  IdG1 = 'G: setup: OLD holds 0 project copies, NEW exactly 1 (the instrument)';
  IdG2 = 'G: a run whose only growth is a project copy passes, with a 1 project copies line';
  IdG3 = 'G: the copy rows are counted apart (files / symbols same, [copy rows 0 -> n])';
  IdG4 = 'G: setup: the drop fixture really changes ProjA.dpr';
  IdG5 = 'G: CONTROL: a symbol dropped from a common file still fails (symbols UNEXPLAINED)';
  IdG6 = 'G: CONTROL: a new file that is not a copy still fails (files UNEXPLAINED, named not a copy)';
  IdH1 = 'H: setup: OLD 2 ''?'' rows and no copy; NEW 2 copies, 3 rows naming a copy unit, 1 ''?'' row (the instrument)';
  IdH2 = 'H: rows naming a copy unit and the ''?'' row a copy replaced are copy rows (init_deps same, [copy rows 1 -> 3]); exit 0';
  IdH3 = 'H: setup: the control really edits GInit2.pas';
  IdH4 = 'H: CONTROL: a ''?'' row that vanished with NO row into a copy still fails (init_deps down, UNEXPLAINED)';
  IdI1 = 'I: layered Explain files (base,pair in one argument) -> exit 0';
  IdI2 = 'I: the later (pair) file overrides the base row for its table, and says so';
  IdI3 = 'I: -WriteExplain writes the per-pair draft (run still exit 1: the draft is not yet accepted)';
  IdI4 = 'I: a delta only on a NEW file (B.pas) is drafted as an active SRC-EDIT row (symbols)';
  IdI5 = 'I: the drafted rows explain symbols on the next run';
  IdI6 = 'I: CONTROL: copy gains on sha-UNCHANGED common files stay a commented TODO, never an active row (ref_types)';
  IdI7 = 'I: a Win32 OLD vs a Win64 NEW index is not comparable -> exit 2 naming the platform';
  IdF1 = 'F: -Snapshot writes the fingerprint';
  IdF2 = 'F: -Compare on an untouched DB passes';
  IdF3 = 'F: -Compare after a write fails';
  UnitA = 'unit A;'#13#10'interface'#13#10'procedure PA;'#13#10'implementation'#13#10'procedure PA; begin end;'#13#10'end.'#13#10;
  UnitB = 'unit B;'#13#10'interface'#13#10'procedure PB;'#13#10'implementation'#13#10'procedure PB; begin end;'#13#10'end.'#13#10;
  UnitExtra = 'unit Extra;'#13#10'interface'#13#10'procedure PE;'#13#10'implementation'#13#10'procedure PE; begin end;'#13#10'end.'#13#10;

type
  /// <summary>One run of reparse_acceptance.ps1: exit code and merged output.</summary>
  TToolRun = record
    Code: Integer;
    Out: string;
  end;

  /// <summary>The runner's helper functions over one scratch fixture folder.</summary>
  TReparseScript = class
  strict private
    FFx: TC4Fx;
    FWork: string;
    FExe: string;
    FTool: string;
  public
    /// <summary>Binds the helpers.</summary>
    /// <param name="pFx">The scratch fixture (owned by the caller).</param>
    constructor Create(pFx: TC4Fx);
    /// <summary>The runner's Run-Tool: pwsh -NoProfile -File reparse_acceptance.ps1 -Exe ... plus the arguments, output merged.</summary>
    /// <param name="pArgs">The tool arguments.</param>
    /// <returns>Exit code and output.</returns>
    function RunTool(const pArgs: array of string): TToolRun;
    /// <summary>The runner's Write-Scratch: ASCII text, no line-end conversion.</summary>
    /// <param name="pName">Name in the scratch folder.</param>
    /// <param name="pText">The text.</param>
    /// <returns>The path.</returns>
    function WriteScratch(const pName, pText: string): string;
    /// <summary>The runner's Get-Count: the first cell of a `sql` query, -1 when it cannot be read.</summary>
    /// <param name="pDb">The scratch DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The number.</returns>
    function GetCount(const pDb, pQuery: string): Int64;
    /// <summary>The runner's Invoke-Cx / Invoke-Hx: an engine call with the fixture folder as cwd.</summary>
    /// <param name="pCwd">The fixture folder.</param>
    /// <param name="pArgs">The engine arguments.</param>
    procedure InvokeIn(const pCwd: string; const pArgs: array of string);
    /// <summary>The runner's Index-Cx / Index-Hx: writes .drag-lint.json with conditionalCopies and indexes the project against the library DB.</summary>
    /// <param name="pCwd">The fixture folder.</param>
    /// <param name="pProject">The .dproj name.</param>
    /// <param name="pCopies">off or auto.</param>
    /// <param name="pDb">The scratch project DB.</param>
    /// <param name="pLibDb">The scratch library DB.</param>
    procedure IndexProject(const pCwd, pProject, pCopies, pDb, pLibDb: string);
    /// <summary>The scratch registry JSON the runner builds with ConvertTo-Json: one BDS 37.0 whose library search path is pLib.</summary>
    /// <param name="pName">File name in the scratch folder.</param>
    /// <param name="pLib">The library folder.</param>
    /// <returns>The path.</returns>
    function RegistryFile(const pName, pLib: string): string;
    /// <summary>The scratch folder.</summary>
    /// <returns>The path.</returns>
    function Work: string;
  end;

function Cat(const pLines: TArray<string>): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #13#10;
end;

constructor TReparseScript.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
  FWork:= pFx.Work;
  FExe:= TT3.Exe;
  FTool:= TDLPaths.Repo('tools\reparse_acceptance.ps1');
end;

function TReparseScript.Work: string;
begin
  Result:= FWork;
end;

function TReparseScript.RunTool(const pArgs: array of string): TToolRun;
begin
  var Args: TArray<string>:= ['-NoProfile', '-File', FTool, '-Exe', FExe];
  for var A: string in pArgs do
    Args:= Args + [A];
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', Args, FWork, ToolTimeoutMs);
  Result.Code:= R.ExitCode;
  Result.Out:= R.Both;
end;

function TReparseScript.WriteScratch(const pName, pText: string): string;
begin
  Result:= FFx.P(pName);
  TFile.WriteAllText(Result, pText, TEncoding.ASCII);
end;

function TReparseScript.GetCount(const pDb, pQuery: string): Int64;
begin
  Result:= -1;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TDLProcess.Run(FExe, ['sql', '--db', TT4fDb.Guard(pDb), '--json', '--query', pQuery], FWork).StdOut);
  try
    if J is TJSONObject then
    begin
      var Rows: TJSONValue:= TJSONObject(J).GetValue('rows');
      if (Rows is TJSONArray) and (TJSONArray(Rows).Count > 0) and (TJSONArray(Rows).Items[0] is TJSONArray) and (TJSONArray(TJSONArray(Rows).Items[0]).Count > 0) then
        Result:= StrToInt64Def(TJSONArray(TJSONArray(Rows).Items[0]).Items[0].Value, -1);
    end;
  finally
    J.Free;
  end;
end;

procedure TReparseScript.InvokeIn(const pCwd: string; const pArgs: array of string);
begin
  TDLProcess.Run(FExe, pArgs, pCwd);
end;

procedure TReparseScript.IndexProject(const pCwd, pProject, pCopies, pDb, pLibDb: string);
begin
  TFile.WriteAllText(TPath.Combine(pCwd, '.drag-lint.json'), '{ "settings": { "conditionalCopies": "' + pCopies + '" } }', TEncoding.ASCII);
  InvokeIn(pCwd, ['index', '--project', TPath.Combine(pCwd, pProject), '--db', TT4fDb.Guard(pDb), '--library-db', TT4fDb.Guard(pLibDb)]);
end;

function TReparseScript.RegistryFile(const pName, pLib: string): string;
begin
  var Lib: string:= '{"Search Path":' + TT4fRpc.JStr(pLib) + ',"Browsing Path":""}';
  Result:= WriteScratch(pName, '{"37.0":{"RootDir":"C:\\NoStudio","Library":{"Win32":' + Lib + ',"Win64":' + Lib + '},"Environment Variables":{}}}');
end;

{ The runner's Get-SumLine: one engine summary line of a fake log. }
function SumLine(const pName: string; pFiles, pWalked, pAtt, pCom, pPerr: Integer): string;
begin
  Result:= Format('=== %s [X] -> C:\x.sqlite : files=%d symbols=5 refs=3 walked=%d attempted=%d up-to-date=0 committed=%d [1.0s, 4 attempted/min] parse-errors=%d ===' + #13#10,
    [pName, pFiles, pWalked, pAtt, pCom, pPerr]);
end;

procedure TDLT4fs9ReparseAcceptanceSelftestTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= GetEnvironmentVariable(RegEnv);
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-reparse');
  var Sc: TReparseScript:= TReparseScript.Create(Fx);
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Sc.Work;
    var Fa: string:= Fx.P('fxa');
    var Fb: string:= Fx.P('fxb');
    TDirectory.CreateDirectory(Fa);
    TDirectory.CreateDirectory(Fb);
    TFile.WriteAllText(TPath.Combine(Fa, 'A.pas'), UnitA, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Fb, 'A.pas'), UnitA, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Fb, 'B.pas'), UnitB, TEncoding.ASCII);
    var Old: string:= TT4fDb.Guard(Fx.P('old.sqlite'));
    var New: string:= TT4fDb.Guard(Fx.P('new.sqlite'));
    TDLProcess.Run(Eng, ['index', Fa, '--db', Old], Work);
    TDLProcess.Run(Eng, ['index', Fb, '--db', New], Work);
    FRec.Add(IdSetup, TFile.Exists(Old) and TFile.Exists(New));

    // A
    var R: TToolRun:= Sc.RunTool(['-OldDb', Old, '-NewDb', New]);
    FRec.Add(IdA1, (R.Code = 1) and C4Rx(R.Out, 'UNEXPLAINED'), 'exit=' + IntToStr(R.Code));
    var OldCopy: string:= TT4fDb.Guard(Fx.P('oldcopy.sqlite'));
    TFile.Copy(Old, OldCopy);
    var R0: TToolRun:= Sc.RunTool(['-OldDb', Old, '-NewDb', OldCopy]);
    FRec.Add(IdA2, R0.Code = 0, 'exit=' + IntToStr(R0.Code));

    // B
    var BaseText: string:= '';
    var PairT: string:= '';
    var Changed: TList<TPair<string, Integer>>:= TList<TPair<string, Integer>>.Create;
    try
      for var M: TMatch in TRegEx.Matches(R.Out, '^\s{2}(\S+)\s+\d+\s+\d+\s+(-?\d+)\s+changed UNEXPLAINED', [roMultiLine, roIgnoreCase]) do
        Changed.Add(TPair<string, Integer>.Create(M.Groups[1].Value, StrToInt(M.Groups[2].Value)));
      FRec.Add(IdB1, Changed.Count > 0, 'tables=' + IntToStr(Changed.Count));
      for var P: TPair<string, Integer> in Changed do
        BaseText:= BaseText + P.Key + '|X-BASE|any'#13#10;
      if Changed.Count > 0 then
        PairT:= Changed[0].Key;
      var UpText: string:= '';
      var BadText: string:= '';
      for var P: TPair<string, Integer> in Changed do
      begin
        UpText:= UpText + (if UpText = '' then '' else #13#10) + P.Key + '|X-TEST|' + (if P.Value > 0 then 'up' else 'down');
        BadText:= BadText + (if BadText = '' then '' else #13#10) + P.Key + '|X-TEST|' + (if P.Value > 0 then 'down' else 'up');
      end;
      UpText:= UpText + #13#10;
      BadText:= BadText + #13#10;
      var Rb: TToolRun:= Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Sc.WriteScratch('explain-ok.txt', UpText)]);
      FRec.Add(IdB2, (Rb.Code = 0) and C4Rx(Rb.Out, 'explained by X-TEST'), 'exit=' + IntToStr(Rb.Code));
      Rb:= Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Sc.WriteScratch('explain-bad.txt', BadText)]);
      FRec.Add(IdB3, Rb.Code = 1, 'exit=' + IntToStr(Rb.Code));
      var Added: string:= TT4fDb.Guard(Fx.P('added.sqlite'));
      TFile.Copy(Old, Added);
      TT4fSqlite.Exec(Added, 'CREATE TABLE later_facts (id INTEGER PRIMARY KEY)');
      var DraftB: string:= Fx.P('draft-added.txt');
      Rb:= Sc.RunTool(['-OldDb', Old, '-NewDb', Added, '-WriteExplain', DraftB]);
      var ByUp: TToolRun:= Sc.RunTool(['-OldDb', Old, '-NewDb', Added, '-Explain', Sc.WriteScratch('explain-added.txt', 'later_facts|X-NEW|up'#13#10)]);
      FRec.Add(IdB4, (Rb.Code = 1) and (ByUp.Code = 0) and C4Rx(ByUp.Out, 'ADDED explained by X-NEW') and TFile.Exists(DraftB)
        and TRegEx.IsMatch(TFile.ReadAllText(DraftB), 'later_facts\|.*\|up'), Format('alone=%d up=%d', [Rb.Code, ByUp.Code]));
      Rb:= Sc.RunTool(['-OldDb', Old, '-NewDb', Added, '-Explain', Sc.WriteScratch('explain-added-down.txt', 'later_facts|X-NEW|down'#13#10)]);
      FRec.Add(IdB5, Rb.Code = 1, 'exit=' + IntToStr(Rb.Code));

      // C
      var Rc: TToolRun:= Sc.RunTool(['-OldDb', Old, '-NewDb', Old]);
      FRec.Add(IdC1, Rc.Code = 2, 'exit=' + IntToStr(Rc.Code));
      var Realish: string:= Fx.P('_D-RAG');
      TDirectory.CreateDirectory(Realish);
      TFile.Copy(New, TPath.Combine(Realish, 'R.sqlite'));
      Rc:= Sc.RunTool(['-OldDb', Old, '-NewDb', TPath.Combine(Realish, 'R.sqlite')]);
      FRec.Add(IdC2, (Rc.Code = 2) and C4Rx(Rc.Out, '_D-RAG'), 'exit=' + IntToStr(Rc.Code));

      // D
      var Exp: string:= Sc.WriteScratch('explain-all.txt', UpText);
      var Lg1: string:= Sc.WriteScratch('old.log', SumLine('P1', 10, 10, 10, 10, 2) + SumLine('P2', 5, 5, 5, 5, 0));
      var LgOk: string:= Sc.WriteScratch('new-ok.log', SumLine('P1', 10, 10, 10, 10, 2) + SumLine('P2', 5, 5, 5, 5, 0));
      var LgPe: string:= Sc.WriteScratch('new-perr.log', SumLine('P1', 10, 10, 10, 10, 3) + SumLine('P2', 5, 5, 5, 5, 0));
      var LgRb: string:= Sc.WriteScratch('new-rb.log', SumLine('P1', 10, 10, 10, 9, 2) + SumLine('P2', 5, 5, 5, 5, 0));
      var LgMs: string:= Sc.WriteScratch('new-missing.log', SumLine('P1', 10, 10, 10, 10, 2));
      var LgNo: string:= Sc.WriteScratch('new-empty.log', 'nothing to see here'#13#10);
      FRec.Add(IdD1, Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Exp, '-OldLog', Lg1, '-NewLog', LgOk]).Code = 0);
      FRec.Add(IdD2, Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Exp, '-OldLog', Lg1, '-NewLog', LgPe]).Code = 1);
      FRec.Add(IdD3, Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Exp, '-OldLog', Lg1, '-NewLog', LgRb]).Code = 1);
      FRec.Add(IdD4, Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Exp, '-OldLog', Lg1, '-NewLog', LgMs]).Code = 1);
      FRec.Add(IdD5, Sc.RunTool(['-OldDb', Old, '-NewDb', OldCopy, '-OldLog', LgNo, '-NewLog', LgNo]).Code = 1);

      // E
      var Good: string:= Sc.WriteScratch('ctl-good.txt', '# comment'#13#10'X-A|new|select count(*) from symbols|ge|1'#13#10'X-B|old|select count(*) from symbols|lt|100000'#13#10);
      var False1: string:= Sc.WriteScratch('ctl-false.txt', 'X-C|new|select count(*) from symbols|eq|123456'#13#10);
      var Broken: string:= Sc.WriteScratch('ctl-broken.txt', 'X-D|new|select count(*) from no_such_table|ge|0'#13#10);
      var Empty: string:= Sc.WriteScratch('ctl-empty.txt', '# nothing'#13#10);
      FRec.Add(IdE1, Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Exp, '-Controls', Good]).Code = 0);
      FRec.Add(IdE2, Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Exp, '-Controls', False1]).Code = 1);
      FRec.Add(IdE3, Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Exp, '-Controls', Broken]).Code = 1);
      FRec.Add(IdE4, Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Exp, '-Controls', Empty]).Code = 1);
    finally
      Changed.Free;
    end;

    // G -- lib\ is a registry library path (the closure stops there)
    var Cx: string:= Fx.P('cx');
    TDirectory.Copy(TDLPaths.Repo('tests\fixtures\cond_index'), Cx);
    Winapi.Windows.SetEnvironmentVariable(RegEnv, PChar(Sc.RegistryFile('bds-registry.json', TPath.Combine(Cx, 'lib'))));
    var LibDb: string:= TT4fDb.Guard(Fx.P('cx-lib.sqlite'));
    Sc.InvokeIn(Cx, ['index', TPath.Combine(Cx, 'lib'), '--db', LibDb]);
    var COld: string:= TT4fDb.Guard(Fx.P('cx-old.sqlite'));
    var CNew: string:= TT4fDb.Guard(Fx.P('cx-new.sqlite'));
    Sc.IndexProject(Cx, 'ProjA.dproj', 'off', COld, LibDb);
    Sc.IndexProject(Cx, 'ProjA.dproj', 'auto', CNew, LibDb);
    var NOld: Int64:= Sc.GetCount(COld, 'SELECT count(*) FROM project_copies');
    var NNew: Int64:= Sc.GetCount(CNew, 'SELECT count(*) FROM project_copies');
    FRec.Add(IdG1, (NOld = 0) and (NNew = 1), 'old=' + IntToStr(NOld) + ' new=' + IntToStr(NNew));
    var Rg: TToolRun:= Sc.RunTool(['-OldDb', COld, '-NewDb', CNew]);
    FRec.Add(IdG2, (Rg.Code = 0) and TRegEx.IsMatch(Rg.Out, '^\s+1 project copies in the new DB', [roMultiLine, roIgnoreCase]), 'exit=' + IntToStr(Rg.Code));
    FRec.Add(IdG3, TRegEx.IsMatch(Rg.Out, '^\s{2}files\s+(\d+)\s+\1\s+0\s+same\s+\[copy rows 0 -> 1\]', [roMultiLine, roIgnoreCase])
      and TRegEx.IsMatch(Rg.Out, '^\s{2}symbols\s+(\d+)\s+\1\s+0\s+same\s+\[copy rows 0 -> [1-9]\d*\]', [roMultiLine, roIgnoreCase]), Rg.Out);
    var Dpr: string:= TPath.Combine(Cx, 'ProjA.dpr');
    var DprText: string:= TFile.ReadAllText(Dpr, TEncoding.ASCII);
    var DropText: string:= TRegEx.Replace(DprText, '^var\r?\n\s+T: TLibThing;\r?\n', '', [roMultiLine]);
    FRec.Add(IdG4, DropText <> DprText);
    TFile.WriteAllText(Dpr, DropText, TEncoding.ASCII);
    var CDrop: string:= TT4fDb.Guard(Fx.P('cx-drop.sqlite'));
    Sc.IndexProject(Cx, 'ProjA.dproj', 'auto', CDrop, LibDb);
    var Rd: TToolRun:= Sc.RunTool(['-OldDb', COld, '-NewDb', CDrop]);
    FRec.Add(IdG5, (Rd.Code = 1) and TRegEx.IsMatch(Rd.Out, '^\s{2}symbols\s+\d+\s+\d+\s+-\d+\s+changed UNEXPLAINED', [roMultiLine, roIgnoreCase]), 'exit=' + IntToStr(Rd.Code));
    TFile.WriteAllText(Dpr, DprText.Replace('  LibPlain;', '  LibPlain,'#13#10'  Extra in ''Extra.pas'';'), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Cx, 'Extra.pas'), UnitExtra, TEncoding.ASCII);
    var CExtra: string:= TT4fDb.Guard(Fx.P('cx-extra.sqlite'));
    Sc.IndexProject(Cx, 'ProjA.dproj', 'auto', CExtra, LibDb);
    var Rx: TToolRun:= Sc.RunTool(['-OldDb', COld, '-NewDb', CExtra]);
    FRec.Add(IdG6, (Rx.Code = 1) and TRegEx.IsMatch(Rx.Out, '^\s{2}files\s+\d+\s+\d+\s+1\s+changed UNEXPLAINED', [roMultiLine, roIgnoreCase]) and C4Rx(Rx.Out, '1 not a copy'),
      'exit=' + IntToStr(Rx.Code));

    // H -- COPYBIND-167 C2: init_deps names a reached unit by TEXT; fixture v167\copybind
    var Hx: string:= Fx.P('hx');
    TDirectory.Copy(TDLPaths.Repo('tests\fixtures\v167\copybind'), Hx);
    Winapi.Windows.SetEnvironmentVariable(RegEnv, PChar(Sc.RegistryFile('bds-registry-h.json', TPath.Combine(Hx, 'lib'))));
    var HLib: string:= TT4fDb.Guard(Fx.P('hx-lib.sqlite'));
    Sc.InvokeIn(Hx, ['index', TPath.Combine(Hx, 'lib'), '--db', HLib]);
    var HOld: string:= TT4fDb.Guard(Fx.P('hx-old.sqlite'));
    var HNew: string:= TT4fDb.Guard(Fx.P('hx-new.sqlite'));
    Sc.IndexProject(Hx, 'ProjG.dproj', 'off', HOld, HLib);
    Sc.IndexProject(Hx, 'ProjG.dproj', 'auto', HNew, HLib);
    var Hq: string:= IntToStr(Sc.GetCount(HOld, 'SELECT count(*) FROM init_deps WHERE target_unit = ''?''')) + ',' + IntToStr(Sc.GetCount(HOld, 'SELECT count(*) FROM project_copies')) + ',' +
      IntToStr(Sc.GetCount(HNew, 'SELECT count(*) FROM project_copies')) + ',' +
      IntToStr(Sc.GetCount(HNew, 'SELECT count(*) FROM init_deps WHERE target_unit IN (''System.Classes'', ''System.Generics.Collections'')')) + ',' +
      IntToStr(Sc.GetCount(HNew, 'SELECT count(*) FROM init_deps WHERE target_unit = ''?'''));
    FRec.Add(IdH1, Hq = '2,0,2,3,1', 'old ?,copies / new copies,copy-unit rows,? = ' + Hq);
    var HExp: string:= Sc.WriteScratch('hx-explain.txt', 'member_accesses|H copy gains|up'#13#10'ref_types|H copy gains|up'#13#10);
    var Rh: TToolRun:= Sc.RunTool(['-OldDb', HOld, '-NewDb', HNew, '-Explain', HExp]);
    FRec.Add(IdH2, (Rh.Code = 0) and TRegEx.IsMatch(Rh.Out, '^\s{2}init_deps\s+1\s+1\s+0\s+same\s+\[copy rows 1 -> 3\]', [roMultiLine, roIgnoreCase]), 'exit=' + IntToStr(Rh.Code));
    var G2: string:= TPath.Combine(Hx, 'GInit2.pas');
    var G2Text: string:= TFile.ReadAllText(G2, TEncoding.ASCII);
    var G2Drop: string:= G2Text.Replace('  GClassesOnly;'#13#10, '');
    FRec.Add(IdH3, G2Drop <> G2Text);
    TFile.WriteAllText(G2, G2Drop, TEncoding.ASCII);
    var HGone: string:= TT4fDb.Guard(Fx.P('hx-gone.sqlite'));
    Sc.IndexProject(Hx, 'ProjG.dproj', 'auto', HGone, HLib);
    var Rq: TToolRun:= Sc.RunTool(['-OldDb', HOld, '-NewDb', HGone, '-Explain', HExp]);
    FRec.Add(IdH4, (Rq.Code = 1) and TRegEx.IsMatch(Rq.Out, '^\s{2}init_deps\s+\d+\s+\d+\s+-\d+\s+changed UNEXPLAINED', [roMultiLine, roIgnoreCase]), 'exit=' + IntToStr(Rq.Code));

    // I -- 1.68 REPARSE-FINDINGS: layered per-pair Explain files, the -WriteExplain draft, a platform mismatch refused
    var Ri: TToolRun:= Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Sc.WriteScratch('x-base.txt', BaseText) + ',' + Sc.WriteScratch('x-pair.txt', PairT + '|X-PAIR|any'#13#10)]);
    FRec.Add(IdI1, Ri.Code = 0, 'exit=' + IntToStr(Ri.Code));
    FRec.Add(IdI2, TRegEx.IsMatch(Ri.Out, '^\s{2}' + TRegEx.Escape(PairT) + '\s.*explained by X-PAIR', [roMultiLine, roIgnoreCase])
      and TRegEx.IsMatch(Ri.Out, 'override.*''' + TRegEx.Escape(PairT) + '''', [roIgnoreCase]));
    var Draft: string:= Fx.P('draft-ab.txt');
    var Rw: TToolRun:= Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-WriteExplain', Draft]);
    var Dt: string:= if TFile.Exists(Draft) then TFile.ReadAllText(Draft) else '';
    FRec.Add(IdI3, (Rw.Code = 1) and (Dt.Length > 0), 'exit=' + IntToStr(Rw.Code));
    FRec.Add(IdI4, TRegEx.IsMatch(Dt, '^symbols\|SRC-EDIT auto: [^|]*\|up\r?$', [roMultiLine, roIgnoreCase]));
    var Rr: TToolRun:= Sc.RunTool(['-OldDb', Old, '-NewDb', New, '-Explain', Draft]);
    FRec.Add(IdI5, TRegEx.IsMatch(Rr.Out, '^\s{2}symbols\s.*explained by SRC-EDIT auto', [roMultiLine, roIgnoreCase]), 'exit=' + IntToStr(Rr.Code));
    var DraftH: string:= Fx.P('draft-h.txt');
    Sc.RunTool(['-OldDb', HOld, '-NewDb', HNew, '-WriteExplain', DraftH]);
    var Dh: string:= if TFile.Exists(DraftH) then TFile.ReadAllText(DraftH) else '';
    FRec.Add(IdI6, TRegEx.IsMatch(Dh, '^# ref_types\|TODO', [roMultiLine, roIgnoreCase]) and not TRegEx.IsMatch(Dh, '^ref_types\|', [roMultiLine, roIgnoreCase]));
    var P32: string:= TT4fDb.Guard(Fx.P('p32.sqlite'));
    var P64: string:= TT4fDb.Guard(Fx.P('p64.sqlite'));
    TDLProcess.Run(Eng, ['index', Fa, '--db', P32, '--platform', 'Win32'], Work);
    TDLProcess.Run(Eng, ['index', Fb, '--db', P64, '--platform', 'Win64'], Work);
    var Rp: TToolRun:= Sc.RunTool(['-OldDb', P32, '-NewDb', P64]);
    FRec.Add(IdI7, (Rp.Code = 2) and TRegEx.IsMatch(Rp.Out, 'plat', [roIgnoreCase]), 'exit=' + IntToStr(Rp.Code));

    // F -- real-DB fingerprint (on the scratch OLD DB)
    var Snap: string:= Fx.P('real.snap');
    var Rf: TToolRun:= Sc.RunTool(['-Snapshot', Snap, '-RealDb', Old]);
    FRec.Add(IdF1, (Rf.Code = 0) and TFile.Exists(Snap), 'exit=' + IntToStr(Rf.Code));
    FRec.Add(IdF2, Sc.RunTool(['-Compare', Snap]).Code = 0);
    TFile.AppendAllText(Old, 'x');
    FRec.Add(IdF3, Sc.RunTool(['-Compare', Snap]).Code = 1);
  finally
    if Saved = '' then Winapi.Windows.SetEnvironmentVariable(RegEnv, nil)
    else Winapi.Windows.SetEnvironmentVariable(RegEnv, PChar(Saved));
    Sc.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs9ReparseAcceptanceSelftestTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9ReparseAcceptanceSelftestTest.T9ReparseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T9ReparseCheck', [IdSetup, IdA1, IdA2, IdB1, IdB2, IdB3, IdB4, IdB5, IdC1, IdC2, IdD1, IdD2, IdD3, IdD4, IdD5, IdE1, IdE2, IdE3, IdE4, IdG1, IdG2, IdG3, IdG4, IdG5, IdG6,
    IdH1, IdH2, IdH3, IdH4, IdI1, IdI2, IdI3, IdI4, IdI5, IdI6, IdI7, IdF1, IdF2, IdF3]);
  TDUnitX.RegisterTestFixture(TDLT4fs9ReparseAcceptanceSelftestTest);

end.
