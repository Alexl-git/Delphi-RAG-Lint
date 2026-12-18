unit DLT.T3s5.Common;

/// <summary>Shared helpers of the t3s5 twins (DTEST3 slice 5, 1.67): the `cycles --plan` machinery of the run_cyclefix_* runners (copy a fixture, index it as a project, plan with the plan dump on, parse the Markdown plan, follow it with tools\follow-cycle-plan.ps1) and the AfDemo labs of the run_v166_AUTOFIX_* runners.</summary>
/// <remarks>Every engine call is a SPAWNED, hermetic engine (DLT.T3s1.Common TT3.Go with pHermetic: a copy of the lane engine beside no drag-lint.json), the follower runs in a pwsh child through TDLProcess. Scratch folders come from TC4Fx (run root, hygiene rule). Nothing here runs dcc or msbuild.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>One cycle row of the plan dump (DRAGLINT_TEST_DUMP_PLAN): its number, verdict and refusal kinds.</summary>
  TCfCycle = record
    /// <summary>True when the dump has a row for this cycle (the runners' `$null -ne $dump[n]`).</summary>
    Found: Boolean;
    /// <summary>Cycle number.</summary>
    No: Integer;
    /// <summary>The verdict ("mechanical" / "refused").</summary>
    Verdict: string;
    /// <summary>The refusal kinds, comma separated ('' when none).</summary>
    Refusals: string;
    /// <summary>The runners' `($d.refusals -split ',') -contains kind`.</summary>
    /// <param name="pKind">Refusal kind.</param>
    /// <returns>True when the kind is among the refusals.</returns>
    function HasKind(const pKind: string): Boolean;
    /// <summary>The runners' "[verdict / refusals]" detail text.</summary>
    /// <returns>The detail.</returns>
    function Detail: string;
  end;

  /// <summary>What one `cycles` run produced: exit code, stdout, the file the stdout went to (the plan file the follower reads) and the parsed plan dump.</summary>
  TCfRun = record
    /// <summary>Exit code of the engine.</summary>
    ExitCode: Integer;
    /// <summary>stdout of the engine.</summary>
    Text: string;
    /// <summary>stderr of the engine (run_cyclefix_r2 i1 / i3 read the library note from it).</summary>
    ErrText: string;
    /// <summary>Absolute path of the file holding stdout.</summary>
    PlanFile: string;
    /// <summary>The raw plan dump text ('' when the engine wrote none).</summary>
    DumpRaw: string;
    /// <summary>The dump rows.</summary>
    Rows: TArray<TCfCycle>;
    /// <summary>The dump row of one cycle (Found false when none).</summary>
    /// <param name="pNo">Cycle number.</param>
    /// <returns>The row.</returns>
    function Cycle(pNo: Integer): TCfCycle;
  end;

  /// <summary>What tools\follow-cycle-plan.ps1 printed: exit code and its merged output on one line.</summary>
  TCfFollow = record
    /// <summary>Exit code of the follower.</summary>
    ExitCode: Integer;
    /// <summary>Merged output, trimmed, line ends replaced by " | ".</summary>
    Text: string;
  end;

  /// <summary>Static helpers shared by the t3s5 twins.</summary>
  TT3s5 = class  // dl:ok high-response@b6e9 -- REVIEWED 2026-12-05 DTEST3: static helper class shared by the t3s5 twins
  public
    /// <summary>The runners' Copy-Tree (sources only: .pas .dpr .dproj of the top level) or Prepare's copy of every top-level file.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pFromRepoRel">Repo-relative source folder.</param>
    /// <param name="pToName">Target folder name inside the scratch folder.</param>
    /// <param name="pSourcesOnly">True to copy only .pas .dpr .dproj files.</param>
    /// <returns>Absolute path of the target folder.</returns>
    class function Tree(pFx: TC4Fx; const pFromRepoRel, pToName: string; pSourcesOnly: Boolean): string;
    /// <summary>Copies an absolute folder the same way (the runners' Copy-Tree of circular-demo or of a variant source).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pFromAbs">Absolute source folder.</param>
    /// <param name="pToName">Target folder name inside the scratch folder.</param>
    /// <param name="pSourcesOnly">True to copy only .pas .dpr .dproj files.</param>
    /// <returns>Absolute path of the target folder.</returns>
    class function TreeFrom(pFx: TC4Fx; const pFromAbs, pToName: string; pSourcesOnly: Boolean): string;
    /// <summary>`index --project &lt;pProject&gt; --db &lt;pDb&gt;` (hermetic spawn; output dropped like the runners' `*&gt; log`).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pProject">Project (or package) file.</param>
    /// <param name="pDb">Index DB.</param>
    /// <returns>The exit code.</returns>
    class function IndexProject(pFx: TC4Fx; const pProject, pDb: string): Integer;
    /// <summary>`cycles --db &lt;pDb&gt; &lt;pArgs&gt;` with DRAGLINT_TEST_DUMP_PLAN pointing at a scratch file for that one spawn; stdout is written to a scratch file (the plan file) and the dump is parsed.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Index DB.</param>
    /// <param name="pTag">Unique tag of the run (names the out and dump files).</param>
    /// <param name="pArgs">Arguments after `cycles --db &lt;pDb&gt;`.</param>
    /// <returns>The run.</returns>
    class function RunCycles(pFx: TC4Fx; const pDb, pTag: string; const pArgs: array of string): TCfRun;
    /// <summary>Plain `cycles --db` text report (stderr dropped, as 2&gt;$null).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Index DB.</param>
    /// <returns>stdout.</returns>
    class function CyclesText(pFx: TC4Fx; const pDb: string): string;
    /// <summary>The runners' `-split "`r?`n"`.</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The lines (a trailing newline gives a trailing empty line, as in PowerShell).</returns>
    class function Split(const pText: string): TArray<string>;
    /// <summary>Joins lines with a separator.</summary>
    /// <param name="pLines">The lines.</param>
    /// <param name="pSep">Separator.</param>
    /// <returns>The text.</returns>
    class function Join(const pLines: TArray<string>; const pSep: string): string;
    /// <summary>Get-CycleBlock: the lines of cycle pNo's block of a plan (after its "## Cycle N:" heading).</summary>
    /// <param name="pPlan">The plan text.</param>
    /// <param name="pNo">Cycle number.</param>
    /// <returns>The block lines.</returns>
    class function Block(const pPlan: string; pNo: Integer): TArray<string>;
    /// <summary>Get-Step4 (run_cyclefix_r1): Step 4 of a block from its first file heading on, without blank lines, Pascal comment lines and "# " comment lines.</summary>
    /// <param name="pBlk">Block or oracle lines.</param>
    /// <returns>The code lines.</returns>
    class function Step4(const pBlk: TArray<string>): TArray<string>;
    /// <summary>Get-FileEdits: the lines Step 4 lists for one file.</summary>
    /// <param name="pBlk">Block lines.</param>
    /// <param name="pFile">File name of the "#### `file`  (" heading.</param>
    /// <returns>The lines under that heading.</returns>
    class function FileEdits(const pBlk: TArray<string>; const pFile: string): TArray<string>;
    /// <summary>Get-NewUnits: the unit names Step 3 creates.</summary>
    /// <param name="pBlk">Block lines.</param>
    /// <returns>The unit names.</returns>
    class function NewUnits(const pBlk: TArray<string>): TArray<string>;
    /// <summary>Get-Groups: the group lines of a `cycles` text report, members sorted, sorted and joined by " | ".</summary>
    /// <param name="pLines">Report or predicted lines.</param>
    /// <returns>The joined groups.</returns>
    class function Groups(const pLines: TArray<string>): string;
    /// <summary>Get-Predicted: the output the plan's last checklist item says `cycles` must print.</summary>
    /// <param name="pBlk">Block lines.</param>
    /// <returns>The predicted lines.</returns>
    class function Predicted(const pBlk: TArray<string>): TArray<string>;
    /// <summary>Invoke-Follow: tools\follow-cycle-plan.ps1 in a pwsh child (no -Root when pRoot is '').</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pPlanFile">The plan file.</param>
    /// <param name="pCycle">Cycle number.</param>
    /// <param name="pRoot">Value of -Root, or ''.</param>
    /// <returns>Exit code and merged text.</returns>
    class function Follow(pFx: TC4Fx; const pPlanFile: string; pCycle: Integer; const pRoot: string): TCfFollow;
    /// <summary>Text of a scratch file (ASCII).</summary>
    /// <param name="pPath">Absolute path.</param>
    /// <returns>The text; '' when the file does not exist.</returns>
    class function ReadText(const pPath: string): string;
    /// <summary>Replaces a plain text in a scratch file and writes it back with CRLF line ends (the runners' `Set-Text $p ($t.Replace(a, b))`).</summary>
    /// <param name="pPath">Absolute path.</param>
    /// <param name="pOld">Text to find (ordinal).</param>
    /// <param name="pNew">Replacement.</param>
    /// <returns>True when the file text changed.</returns>
    class function Edit(const pPath, pOld, pNew: string): Boolean;
  end;

  /// <summary>One scratch copy of the AfDemo project holding one variant of a rule's fixture unit (the runners' New-Copy).</summary>
  TAfCopy = record
    /// <summary>The copy's folder.</summary>
    Dir: string;
    /// <summary>The copy's AfDemo.dproj.</summary>
    Proj: string;
    /// <summary>The copy's AfUnit.pas (the variant).</summary>
    UnitPath: string;
    /// <summary>The copy's index DB.</summary>
    Db: string;
  end;

  /// <summary>The shared per-rule arms of the AUTOFIX runners and which of the optional checks a rule has.</summary>
  TAfRule = record
    /// <summary>Rule id.</summary>
    Id: string;
    /// <summary>The fixer is a manual-only suggestion: the catalog row says fix_manual_only and a plain --fix (no --fix-rule) changes no byte (AUTOFIX_B).</summary>
    Manual: Boolean;
    /// <summary>decline.pas must still fire (the decline is the fixer's, not a silent rule; AUTOFIX_B).</summary>
    DeclineFires: Boolean;
  end;
  /// <summary>Static helpers of the run_v166_AUTOFIX_* twins: `lint --fix` over AfDemo copies, through the compile gate (dcc) like the runners.</summary>
  TAf = class
  public
    /// <summary>The runners' New-Copy: AfDemo.dpr / .dproj plus tests\fixtures\v166\autofix\&lt;rule&gt;\&lt;variant&gt;.pas as AfUnit.pas in a numbered scratch folder, indexed as a project with no library.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pSeq">Copy counter (advanced).</param>
    /// <param name="pRule">Rule id (fixture folder).</param>
    /// <param name="pVariant">Variant file name without .pas (before, after, decline, ...).</param>
    /// <returns>The copy.</returns>
    class function NewCopy(pFx: TC4Fx; var pSeq: Integer; const pRule, pVariant: string): TAfCopy;
    /// <summary>The runners' Index-Copy: `index --project --db --library-db none`.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pC">The copy.</param>
    /// <exception cref="EInvalidOpException">Raised when the index run does not exit 0.</exception>
    class procedure Reindex(pFx: TC4Fx; const pC: TAfCopy);
    /// <summary>The runners' Found: number of findings of `lint --in unit --db --enable rule --rule rule --json`.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pC">The copy.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The count of "rule" keys in stdout.</returns>
    class function Found(pFx: TC4Fx; const pC: TAfCopy; const pRule: string): Integer;
    /// <summary>The runners' Fix: `lint --in unit --db --enable rule --fix [--fix-rule rule] --apply --no-backup --rsvars R --project P [extra]`, stdout and stderr merged.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pC">The copy.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pProj">Project given to --project.</param>
    /// <param name="pExtra">More arguments (the twins add --no-compile-gate where a runner check needs the compile gate only for its proof).</param>
    /// <param name="pNamesRule">False leaves --fix-rule out (the plain --fix of the manual-only rules).</param>
    /// <returns>Exit code and both streams.</returns>
    class function Fix(pFx: TC4Fx; const pC: TAfCopy; const pRule, pProj: string; const pExtra: array of string; pNamesRule: Boolean = True): TDLProcResult;
    /// <summary>True when two files hold the same bytes (the runners' Same-Bytes over SHA1).</summary>
    /// <param name="pA">First file.</param>
    /// <param name="pB">Second file.</param>
    /// <returns>True when equal.</returns>
    class function SameBytes(const pA, pB: string): Boolean;
    /// <summary>The per-rule arms both AUTOFIX runners share, as checks of pRec: A (catalog row fixable), B (fires on before.pas), C (the gated fix writes after.pas: exit 0, proof line, no marker left), D (silent on the fixed unit, a second fix changes no byte), E (decline.pas changes no byte and runs no gate); AUTOFIX_B adds "A fix_manual_only", "M plain --fix" and "E decline.pas still fires" per its spec.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pRec">The check recorder.</param>
    /// <param name="pSeq">Copy counter (advanced).</param>
    /// <param name="pSpec">The rule and its optional checks.</param>
    class procedure RuleArms(pFx: TC4Fx; pRec: TC4Rec; var pSeq: Integer; const pSpec: TAfRule);
    /// <summary>The runners' NoMarker: True when no .pas / .dpr under the copy's folder still holds a compile-gate proof directive (text `dlgp-`).</summary>
    /// <param name="pC">The copy.</param>
    /// <returns>True when no source file holds the marker.</returns>
    class function NoMarker(const pC: TAfCopy): Boolean;
    /// <summary>The compile-error refusal arms (runner arm G): the gated fix of the refuse.pas copy exits 1 with REFUSED (compile-error) and leaves the unit byte-identical.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pRec">The check recorder.</param>
    /// <param name="pG">The refuse.pas copy.</param>
    /// <param name="pRule">Rule id.</param>
    class procedure RefuseArms(pFx: TC4Fx; pRec: TC4Rec; const pG: TAfCopy; const pRule: string);
    /// <summary>A rule spec.</summary>
    /// <param name="pId">Rule id.</param>
    /// <param name="pManual">True for a manual-only suggestion rule.</param>
    /// <param name="pDeclineFires">True when decline.pas must still fire.</param>
    /// <returns>The spec.</returns>
    class function Spec(const pId: string; pManual, pDeclineFires: Boolean): TAfRule;    /// <summary>True when two byte arrays are equal.</summary>
    /// <param name="pA">First.</param>
    /// <param name="pB">Second.</param>
    /// <returns>True when equal.</returns>
    class function BytesEq(const pA, pB: TBytes): Boolean;
    /// <summary>The runners' `rules --json` lookup of one rule.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pCount">Number of catalog rows with that id.</param>
    /// <param name="pFixable">The row's fixable flag (JSON true).</param>
    /// <param name="pManual">The row's fix_manual_only flag (JSON true).</param>
    /// <param name="pRaw">The row as JSON text (the check detail).</param>
    class procedure RuleRow(pFx: TC4Fx; const pRule: string; out pCount: Integer; out pFixable, pManual: Boolean; out pRaw: string);
    /// <summary>Path of a fixture file of the AUTOFIX rules.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pVariant">Variant name without .pas.</param>
    /// <returns>Absolute path.</returns>
    class function FixturePath(const pRule, pVariant: string): string;
  end;
implementation

uses
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  Winapi.Windows,
  DLT.T4e.Dcc,
  DLT.Paths,
  DLT.T3s1.Common;

const
  /// <summary>Hard limit of one gated fix (ms): the build may queue behind the machine's other builds (the runners wait without a limit).</summary>
  GATE_FIX_TIMEOUT_MS = 600000;
  /// <summary>Hard limit of one follower child (ms).</summary>
  FollowTimeoutMs = 300000;

{ TCfCycle }

function TCfCycle.HasKind(const pKind: string): Boolean;
begin
  Result:= False;
  for var K: string in Refusals.Split([',']) do
    if K = pKind then
      Exit(True);
end;

function TCfCycle.Detail: string;
begin
  Result:= '[' + Verdict + ' / ' + Refusals + ']';
end;

{ TCfRun }

function TCfRun.Cycle(pNo: Integer): TCfCycle;
begin
  for var R: TCfCycle in Rows do
    if R.No = pNo then
      Exit(R);
  Result:= Default(TCfCycle);
end;

{ TT3s5 }

class function TT3s5.TreeFrom(pFx: TC4Fx; const pFromAbs, pToName: string; pSourcesOnly: Boolean): string;
begin
  Result:= pFx.P(pToName);
  TDirectory.CreateDirectory(Result);
  for var F: string in TDirectory.GetFiles(pFromAbs) do
  begin
    var Ext: string:= LowerCase(ExtractFileExt(F));
    if (not pSourcesOnly) or (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') then
      TFile.Copy(F, TPath.Combine(Result, ExtractFileName(F)), True);
  end;
end;

class function TT3s5.Tree(pFx: TC4Fx; const pFromRepoRel, pToName: string; pSourcesOnly: Boolean): string;
begin
  Result:= TreeFrom(pFx, TDLPaths.Repo(pFromRepoRel), pToName, pSourcesOnly);
end;

class function TT3s5.IndexProject(pFx: TC4Fx; const pProject, pDb: string): Integer;
begin
  Result:= TT3.Go(pFx, ['index', '--project', pProject, '--db', pDb], True).ExitCode;
end;

class function TT3s5.RunCycles(pFx: TC4Fx; const pDb, pTag: string; const pArgs: array of string): TCfRun;
begin
  var Dump: string:= pFx.P('dump-' + pTag + '.txt');  // a fresh tag per run: no stale dump to clear
  var A: TArray<string>:= ['cycles', '--db', pDb];
  for var S: string in pArgs do
    A:= A + [S];
  SetEnvironmentVariable('DRAGLINT_TEST_DUMP_PLAN', PChar(Dump));
  var R: TDLProcResult;
  try
    R:= TT3.Go(pFx, A, True);
  finally
    SetEnvironmentVariable('DRAGLINT_TEST_DUMP_PLAN', nil);
  end;
  Result.ExitCode:= R.ExitCode;
  Result.Text:= R.StdOut;
  Result.ErrText:= R.StdErr;
  Result.PlanFile:= pFx.P(pTag + '.out');
  var Enc: TUTF8Encoding:= TUTF8Encoding.Create(False);
  try
    TFile.WriteAllText(Result.PlanFile, R.StdOut, Enc);
  finally
    Enc.Free;
  end;
  Result.DumpRaw:= '';
  Result.Rows:= nil;
  if TFile.Exists(Dump) then
  begin
    Result.DumpRaw:= TFile.ReadAllText(Dump);
    for var L: string in TFile.ReadAllLines(Dump) do
    begin
      var Row: TCfCycle:= Default(TCfCycle);
      var Has: Boolean:= False;
      for var Kv: string in L.Split([#9]) do
      begin
        var I: Integer:= Kv.IndexOf('=');
        if I <= 0 then
          Continue;
        var K: string:= Kv.Substring(0, I);
        var V: string:= Kv.Substring(I + 1);
        if K = 'cycle' then
        begin
          Row.No:= StrToIntDef(V, 0);
          Has:= True;
        end
        else if K = 'verdict' then
          Row.Verdict:= V
        else if K = 'refusals' then
          Row.Refusals:= V;
      end;
      if Has then
      begin
        Row.Found:= True;
        Result.Rows:= Result.Rows + [Row];
      end;
    end;
  end;
end;

class function TT3s5.CyclesText(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= TT3.Go(pFx, ['cycles', '--db', pDb], True).StdOut;
end;

class function TT3s5.Split(const pText: string): TArray<string>;
begin
  Result:= TRegEx.Split(pText, '\r?\n');
end;

class function TT3s5.Join(const pLines: TArray<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pLines);
end;

class function TT3s5.Block(const pPlan: string; pNo: Integer): TArray<string>;
begin
  Result:= nil;
  var InBlock: Boolean:= False;
  for var L: string in Split(pPlan) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^## Cycle (\d+):', [roIgnoreCase]);
    if M.Success then
    begin
      InBlock:= StrToInt(M.Groups[1].Value) = pNo;
      Continue;
    end;
    if InBlock then
      Result:= Result + [L];
  end;
end;

class function TT3s5.Step4(const pBlk: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var InStep: Boolean:= False;
  var Files: Boolean:= False;
  for var L: string in pBlk do
  begin
    if TRegEx.IsMatch(L, '^### Step 4', [roIgnoreCase]) then
    begin
      InStep:= True;
      Continue;
    end;
    if InStep and TRegEx.IsMatch(L, '^### ') then
      Break;
    if not InStep then
      Continue;
    if TRegEx.IsMatch(L, '^#### ') then
      Files:= True;
    if not Files then
      Continue;
    var T: string:= L.Trim;
    if (T = '') or T.StartsWith('//') or L.StartsWith('# ') then
      Continue;
    Result:= Result + [L.TrimRight];
  end;
end;

class function TT3s5.FileEdits(const pBlk: TArray<string>; const pFile: string): TArray<string>;
begin
  Result:= nil;
  var InFile: Boolean:= False;
  for var L: string in pBlk do
  begin
    if TRegEx.IsMatch(L, '^####? ') then
    begin
      InFile:= L.StartsWith('#### `' + pFile + '`  (');
      Continue;
    end;
    if InFile then
      Result:= Result + [L];
  end;
end;

class function TT3s5.NewUnits(const pBlk: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var InStep: Boolean:= False;
  for var L: string in pBlk do
  begin
    if TRegEx.IsMatch(L, '^### Step 3', [roIgnoreCase]) then
    begin
      InStep:= True;
      Continue;
    end;
    if TRegEx.IsMatch(L, '^### ') then
      InStep:= False;
    if InStep then
    begin
      var M: TMatch:= TRegEx.Match(L, '^#### `([^`]+)` -> `');
      if M.Success then
        Result:= Result + [M.Groups[1].Value];
    end;
  end;
end;

class function TT3s5.Groups(const pLines: TArray<string>): string;
begin
  var G: TArray<string>:= nil;
  for var L: string in pLines do
  begin
    var M: TMatch:= TRegEx.Match(L, '^\s*\[(\d+) units\] (.+?)   (\(.+\))\s*$', [roIgnoreCase]);
    if M.Success then
    begin
      var Members: TArray<string>:= M.Groups[2].Value.Split([' <-> ']);
      TArray.Sort<string>(Members, TComparer<string>.Construct(
        function(const pA, pB: string): Integer
        begin
          Result:= CompareText(pA, pB);
        end));
      G:= G + ['[' + M.Groups[1].Value + '] ' + string.Join(',', Members) + ' ' + M.Groups[3].Value];
    end
    else if TRegEx.IsMatch(L, '^\d+ circular unit group\(s\) found:$|^No circular unit dependencies found\.$', [roIgnoreCase]) then
      G:= G + [L];
  end;
  TArray.Sort<string>(G, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
  Result:= string.Join(' | ', G);
end;

class function TT3s5.Predicted(const pBlk: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var InPred: Boolean:= False;
  for var L: string in pBlk do
  begin
    if L.Contains('It must print exactly:') then
    begin
      InPred:= True;
      Continue;
    end;
    if InPred and (L = '```text') then
      Continue;
    if InPred and (L = '```') then
      Break;
    if InPred then
      Result:= Result + [L];
  end;
end;

class function TT3s5.Follow(pFx: TC4Fx; const pPlanFile: string; pCycle: Integer; const pRoot: string): TCfFollow;
begin
  var A: TArray<string>:= ['-NoProfile', '-File', TDLPaths.Repo('tools\follow-cycle-plan.ps1'), '-PlanFile', pPlanFile, '-Cycle', IntToStr(pCycle)];
  if pRoot <> '' then
    A:= A + ['-Root', pRoot];
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', A, pFx.Work, FollowTimeoutMs);
  Result.ExitCode:= R.ExitCode;
  Result.Text:= TRegEx.Replace(R.Both.Trim, '\r?\n', ' | ');
end;

class function TT3s5.ReadText(const pPath: string): string;
begin
  Result:= if TFile.Exists(pPath) then TFile.ReadAllText(pPath, TEncoding.ASCII) else '';
end;

class function TT3s5.Edit(const pPath, pOld, pNew: string): Boolean;
begin
  var T: string:= ReadText(pPath);
  var N: string:= T.Replace(pOld, pNew);
  Result:= N <> T;
  TFile.WriteAllText(pPath, TRegEx.Replace(N, '\r?\n', #13#10), TEncoding.ASCII);
end;

{ TAf }

class function TAf.FixturePath(const pRule, pVariant: string): string;
begin
  Result:= TDLPaths.Repo('tests\fixtures\v166\autofix\' + pRule + '\' + pVariant + '.pas');
end;

class function TAf.NewCopy(pFx: TC4Fx; var pSeq: Integer; const pRule, pVariant: string): TAfCopy;
begin
  Inc(pSeq);
  Result.Dir:= pFx.P('c' + IntToStr(pSeq));
  TDirectory.CreateDirectory(Result.Dir);
  var Fx: string:= TDLPaths.Repo('tests\fixtures\v166\autofix');
  TFile.Copy(TPath.Combine(Fx, 'AfDemo.dpr'), TPath.Combine(Result.Dir, 'AfDemo.dpr'), True);
  TFile.Copy(TPath.Combine(Fx, 'AfDemo.dproj'), TPath.Combine(Result.Dir, 'AfDemo.dproj'), True);
  Result.UnitPath:= TPath.Combine(Result.Dir, 'AfUnit.pas');
  TFile.Copy(FixturePath(pRule, pVariant), Result.UnitPath, True);
  Result.Proj:= TPath.Combine(Result.Dir, 'AfDemo.dproj');
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  Reindex(pFx, Result);
end;

class procedure TAf.Reindex(pFx: TC4Fx; const pC: TAfCopy);
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['index', '--project', pC.Proj, '--db', pC.Db, '--library-db', 'none'], True);
  if R.ExitCode <> 0 then
    raise EInvalidOpException.Create('index ' + pC.Dir + ' exit ' + IntToStr(R.ExitCode));
end;

class function TAf.Found(pFx: TC4Fx; const pC: TAfCopy; const pRule: string): Integer;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['lint', '--in', pC.UnitPath, '--db', pC.Db, '--enable', pRule, '--rule', pRule, '--json'], True);
  Result:= C4Cnt(R.StdOut, '"rule"\s*:');
end;

class function TAf.Fix(pFx: TC4Fx; const pC: TAfCopy; const pRule, pProj: string; const pExtra: array of string; pNamesRule: Boolean): TDLProcResult;
const
  Rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-05 DTEST3: the runners' -Rsvars default; since 1.70 TESTCONVCE the twins run the compile gate like the runners (C, D second fix, F, G, J arms)
begin
  var A: TArray<string>:= ['lint', '--in', pC.UnitPath, '--db', pC.Db, '--enable', pRule, '--fix'];
  if pNamesRule then
    A:= A + ['--fix-rule', pRule];
  A:= A + ['--apply', '--no-backup', '--rsvars', Rsvars, '--project', pProj];
  var Gated: Boolean:= True;
  for var S: string in pExtra do
  begin
    A:= A + [S];
    if S = '--no-compile-gate' then
      Gated:= False;
  end;
  if not Gated then
  begin
    Result:= TT3.Go(pFx, A, True);
    Exit;
  end;
  // the gate spawns msbuild: hold one of the machine-wide dcc slots (ENGDCC) for the call, as the t4e10 gate twins do
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 TESTCONVCE: the reference IS the held gate slot; dropping it releases the slot
  Result:= TT3.Go(pFx, A, True, GATE_FIX_TIMEOUT_MS);
  Held:= nil;
end;

class function TAf.NoMarker(const pC: TAfCopy): Boolean;
begin
  Result:= True;
  for var Pat: string in ['*.pas', '*.dpr'] do
    for var F: string in TDirectory.GetFiles(pC.Dir, Pat, TSearchOption.soAllDirectories) do
      if TFile.ReadAllText(F).Contains('dlgp-') then
        Result:= False;
end;

class procedure TAf.RefuseArms(pFx: TC4Fx; pRec: TC4Rec; const pG: TAfCopy; const pRule: string);
begin
  var HG: TBytes:= TFile.ReadAllBytes(pG.UnitPath);
  var R: TDLProcResult:= Fix(pFx, pG, pRule, pG.Proj, []);
  pRec.Add(pRule + ' G gate refuses: exit 1, REFUSED (compile-error)', (R.ExitCode = 1) and C4Rx(R.Both, 'REFUSED \(compile-error\)'), 'exit ' + IntToStr(R.ExitCode) + ' ' + R.Both);
  pRec.Add(pRule + ' G unit byte-identical after the refusal', BytesEq(HG, TFile.ReadAllBytes(pG.UnitPath)));
end;

class function TAf.SameBytes(const pA, pB: string): Boolean;
begin
  var BA: TBytes:= TFile.ReadAllBytes(pA);
  var BB: TBytes:= TFile.ReadAllBytes(pB);
  Result:= (Length(BA) = Length(BB)) and ((Length(BA) = 0) or CompareMem(@BA[0], @BB[0], Length(BA)));
end;

class function TAf.Spec(const pId: string; pManual, pDeclineFires: Boolean): TAfRule;
begin
  Result.Id:= pId;
  Result.Manual:= pManual;
  Result.DeclineFires:= pDeclineFires;
end;

class procedure TAf.RuleArms(pFx: TC4Fx; pRec: TC4Rec; var pSeq: Integer; const pSpec: TAfRule);
begin
  var Rule: string:= pSpec.Id;
  var Cnt: Integer;
  var Fixable, ManualOnly: Boolean;
  var Raw: string;
  RuleRow(pFx, Rule, Cnt, Fixable, ManualOnly, Raw);
  pRec.Add(Rule + ' A rules --json fixable=true', (Cnt = 1) and Fixable, Raw);
  if pSpec.Manual then
    pRec.Add(Rule + ' A fix_manual_only=true', (Cnt = 1) and ManualOnly, Raw);
  var C: TAfCopy:= NewCopy(pFx, pSeq, Rule, 'before');
  var N: Integer:= Found(pFx, C, Rule);
  pRec.Add(Rule + ' B fires on before.pas', N >= 1, 'findings=' + IntToStr(N));
  var HBefore: TBytes:= TFile.ReadAllBytes(C.UnitPath);
  var R: TDLProcResult;
  if pSpec.Manual then
  begin
    R:= Fix(pFx, C, Rule, C.Proj, [], False);
    pRec.Add(Rule + ' M plain --fix (no --fix-rule) changes no byte', BytesEq(HBefore, TFile.ReadAllBytes(C.UnitPath)), 'exit ' + IntToStr(R.ExitCode) + ' ' + R.Both);
  end;
  R:= Fix(pFx, C, Rule, C.Proj, []);
  pRec.Add(Rule + ' C exit 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ' ' + R.Both);
  pRec.Add(Rule + ' C proof line', C4Rx(R.Both, 'compile gate: proof: build 2 compiled every rewritten source file \(1\)'), R.Both);
  pRec.Add(Rule + ' C unit byte-identical to after.pas', SameBytes(C.UnitPath, FixturePath(Rule, 'after')));
  pRec.Add(Rule + ' C no proof line left', NoMarker(C));
  Reindex(pFx, C);
  N:= Found(pFx, C, Rule);
  pRec.Add(Rule + ' D rule silent on the fixed unit', N = 0, 'findings=' + IntToStr(N));
  var H1: TBytes:= TFile.ReadAllBytes(C.UnitPath);
  var R2: TDLProcResult:= Fix(pFx, C, Rule, C.Proj, []);
  pRec.Add(Rule + ' D second --fix: exit 0, no byte changed', (R2.ExitCode = 0) and BytesEq(H1, TFile.ReadAllBytes(C.UnitPath)), 'exit ' + IntToStr(R2.ExitCode) + ' ' + R2.Both);
  var D: TAfCopy:= NewCopy(pFx, pSeq, Rule, 'decline');
  if pSpec.DeclineFires then
    pRec.Add(Rule + ' E decline.pas still fires (the decline is the fixer''s, not a silent rule)', Found(pFx, D, Rule) >= 1);
  var HD: TBytes:= TFile.ReadAllBytes(D.UnitPath);
  R:= Fix(pFx, D, Rule, D.Proj, []);
  pRec.Add(Rule + ' E decline.pas: no byte changed, no gate run', BytesEq(HD, TFile.ReadAllBytes(D.UnitPath)) and (not R.Both.Contains('compile gate: build 1')),
    'exit ' + IntToStr(R.ExitCode) + ' ' + R.Both);
  // F: the gate refuses (a sibling copy's project never compiles this unit)
  var FA: TAfCopy:= NewCopy(pFx, pSeq, Rule, 'before');
  var FB: TAfCopy:= NewCopy(pFx, pSeq, Rule, 'before');
  var HA: TBytes:= TFile.ReadAllBytes(FA.UnitPath);
  R:= Fix(pFx, FA, Rule, FB.Proj, []);
  pRec.Add(Rule + ' F gate refuses: exit 1, REFUSED (not-compiled)', (R.ExitCode = 1) and C4Rx(R.Both, 'REFUSED \(not-compiled\)'), 'exit ' + IntToStr(R.ExitCode) + ' ' + R.Both);
  pRec.Add(Rule + ' F unit byte-identical after the refusal', BytesEq(HA, TFile.ReadAllBytes(FA.UnitPath)));
end;

class function TAf.BytesEq(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

class procedure TAf.RuleRow(pFx: TC4Fx; const pRule: string; out pCount: Integer; out pFixable, pManual: Boolean; out pRaw: string);
begin
  pCount:= 0;
  pFixable:= False;
  pManual:= False;
  pRaw:= '';
  var Txt: string:= TT3.Go(pFx, ['rules', '--json'], True).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J = nil then
      Exit;
    for var Row: TJSONObject in C4Objs(J, 'rules') do
      if C4Str(Row, 'id') = pRule then
      begin
        Inc(pCount);
        pFixable:= C4IsTrue(Row, 'fixable');
        pManual:= C4IsTrue(Row, 'fix_manual_only');
        pRaw:= Row.ToJSON;
      end;
  finally
    J.Free;
  end;
end;
end.
