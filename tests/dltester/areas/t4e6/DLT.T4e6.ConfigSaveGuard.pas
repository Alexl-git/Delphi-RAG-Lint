unit DLT.T4e6.ConfigSaveGuard;

/// <summary>Twin of run_config_save_guard.ps1: drag-lint-config never writes back a drag-lint.json that did not load, writes only
/// what the user edited, and both GUI writers (Save, the autosave before Build) go through Config.ManifestSession.</summary>
/// <remarks>FIXDCC: ConfigSaveHarness.dpr is copied into a TT4e6Fx scratch folder and built with the runner's dcc64 line, and
/// drag-lint-config.dproj is built with the runner's msbuild line (outputs redirected into the scratch folder), both through
/// TT4e6.GatedBat (one TT4eDcc slot). Arms A..N run the harness; D reads src\config (and a bent scratch copy); G/H launch the
/// built GUI and read its controls over user32 exactly as the runner's CfgGui class does. The check
/// "G: load-error dialog (&lt;class&gt;) closes" embeds the dialog class, so its id here is "G: load-error dialog closes".
/// A GUI check the runner only reaches after an earlier FAIL is left unrecorded here (it fails as "never ran"). The runner has no
/// SKIP. 73 checks -> 73 tests. Category t4e6.</remarks>

interface

uses
  System.JSON,
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e6.Common;

type
  /// <summary>run_config_save_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6ConfigSaveGuardTest = class
  strict private
    FRec: TC4Rec;
    FKeep: TObjectList<TJSONValue>;
    function ReadJson(const pPath: string): TJSONValue;
    procedure RunGui(pFx: TT4e6Fx; const pGui, pBadLeaf, pGood: string);  // dl:ok parameter-type-too-wide@d9ef -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
    procedure ArmsAToF(pFx: TT4e6Fx; const pExe, pBadLeaf, pNotJson, pGood: string);
    procedure ArmsIToN(pFx: TT4e6Fx; const pExe: string);
    procedure ArmD(pFx: TT4e6Fx; const pCfgDir: string);
    function KeysArm(pFx: TT4e6Fx; const pExe, pName: string; const pArgs: array of string; pSavedIdx: Integer;  // dl:ok parameter-type-too-wide@8564 -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
      out pPath: string): TJSONValue;
  public
    /// <summary>Runs the whole runner script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the parsed files.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6ConfigSaveGuardCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  Winapi.CommCtrl,
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.Diagnostics,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.GuiDriver,
  DLT.GuiStop,
  DLT.Process,
  DLT.Paths;

const
  FIRST_GUI_CHECK = 55; // the checks from here on drive the program
  CS: array[0..72] of string = (
    'ConfigSaveHarness.dpr builds (Win64)',
    'fixture: good.json differs from bad-leaf.json',
    'A: LOADERR names sqlOnlyMS',
    'A: SAVED=0',
    'A: REASON starts "Not saved:"',
    'A: file bytes unchanged',
    'B: LOADERR non-empty',
    'B: SAVED=0',
    'B: file bytes unchanged',
    'C: LOADERR empty',
    'C: SECTIONS=2',
    'C: SAVED=1',
    'C: saved file re-loads cleanly with 2 sections',
    'E: setup -- the file does not exist',
    'E: LOADERR empty',
    'E: SAVED=1',
    'E: the file now exists',
    'E: the created file re-loads with LOADERR empty',
    'F: setup -- the folder does not exist',
    'F: LOADERR names the folder condition',
    'F: LOADERR starts with the file path',
    'F: SAVED=0',
    'F: REASON starts "Not saved:"',
    'F: the folder still does not exist',
    'F: the file still does not exist',
    'I control: the engine merge DOES see the local section from that start dir',
    'I: target is <exeDir>\drag-lint.json',
    'I: loads EMPTY (no merge)',
    'I: SAVED=1',
    'I: the new global file holds none of the local sections',
    'I: nothing was edited, so the new file holds no key at all (no zeroed docs block)',
    'I: the local file is unchanged',
    'J: SAVED=1',
    'J: "_comment" survives',
    'J: "scan" survives',
    'J: settings.futureKnob survives',
    'J: section "_note" survives',
    'J: an unchanged Save is JSON-equal to the file it loaded',
    'K: SAVED=1',
    'K: the edit is written (settings.maxJobs=5)',
    'K: unmodelled keys survive the edit',
    'K: no defaulted key is added (no "docs", no settings.defaultPlatform, no section sqlOnlyMS)',
    'L: SAVED=1',
    'L: the added section is written',
    'L: the untouched sections keep their "_note"',
    'L: unmodelled top-level keys survive',
    'M: SAVED=1',
    'M: the deleted section is gone',
    'M: the other section keeps its "_note"',
    'N: SAVED=1',
    'N: a local-style file keeps exactly its own top-level keys',
    'D: src\config writes only through Config.ManifestSession',
    'D control: injection applied to the copy',
    'D control: a direct TManifestIO.Save in btnReloadClick is caught',
    'GUI: drag-lint-config.dproj builds into the work dir',
    'G: load-error dialog shown',
    'G: load-error dialog closes',
    'G: main form (TMainForm) found',
    'G: Save button found',
    'G: Save is DISABLED while the file did not load',
    'G: clicking Save anyway leaves the file unchanged',
    'G: Indexes frame page control (3 tabs) found',
    'G: Build All button found',
    'G: no engine resolvable beside the work-dir GUI (Build cannot run one)',
    'G: Build on an unloaded file SAYS it did not save',
    'G: Build (autosave) leaves the file unchanged',
    'G: Reload button found',
    'G: after the fix + Reload, Save is ENABLED',
    'G: Reload of the fixed file raises no dialog',
    'H: main form (TMainForm) found',
    'H: no dialog within 3 s on a good file',
    'H: Save button found',
    'H: Save is ENABLED on a file that loaded');

  BAD_LEAF_TEXT = '{"settings":{"maxJobs":2},"indexes":{"sections":[{"name":"Good","include":["C:\\x\\Good.dproj"]},' +
    '{"name":"Bad","include":["C:\\x\\Bad.dproj"],"sqlOnlyMS":"yes"}]}}';
  NOT_JSON_TEXT = '{ "indexes": [ this is not json';
  LOCAL_TEXT = '{"indexes":{"sections":[{"name":"LocalOnly","include":["C:\\x\\L.dproj"]}]}}';
  KEYS_TEXT = '{"_comment":"keep me","settings":{"maxJobs":2,"futureKnob":7},"indexes":{"sections":[{"name":"Good",' +
    '"include":["C:\\x\\Good.dproj"],"_note":"mine"},{"name":"Other","include":["C:\\x\\Other.dproj"],"_note":"theirs"}]},' +
    '"scan":{"x":1}}';
  N_TEXT = '{"_comment":"shared defaults","scan":{"exclude":["**\\__history\\**"]}}';
  MISSING = '<missing>';
  NOT_SAVED = 'Not saved:';
  BUILD_TAIL = 6;
  GUI_TAIL = 4;
  POLL_MS = 100;
  START_WAIT_MS = 10000;
  FORM_WAIT_MS = 5000;
  SETTLE_MS = 1000;
  TAB_SETTLE_MS = 500;
  H_DIALOG_WAIT_MS = 3000;
  BOTTOM_TABS = 3;
  BUILD_LOG_TAB = 2;
  TEXT_BUF = 512;
  CLASS_BUF = 256;
  K_SAVED = 38;
  L_SAVED = 42;
  M_SAVED = 46;
  NEEDLES: array[0..3] of string = ('TManifestIO.Save(', 'TManifestIO.ParseText(', 'TManifestIO.ParseTextEx(', 'TManifestIO.Load(');

type
  /// <summary>Invoke-Harness: the KEY=value lines (last one wins) and the raw output.</summary>
  THOut = record
    Raw: string;
    Keys: TArray<string>;
    Vals: TArray<string>;
    function Has(const pKey: string): Boolean;
    function V(const pKey: string): string;
    function Clean: Boolean;
  end;

  /// <summary>EnumWindows context: the process id and the collected handles.</summary>
  TEnumCtx = record
    Pid: DWORD;
    List: TList<HWND>;
  end;
  PEnumCtx = ^TEnumCtx;

function THOut.Has(const pKey: string): Boolean;
begin
  Result:= False;
  for var K: string in Keys do
    if K = pKey then
      Exit(True);
end;

function THOut.V(const pKey: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(Keys) do
    if Keys[I] = pKey then
      Result:= Vals[I];
end;

function THOut.Clean: Boolean;
begin
  Result:= Has('LOADERR') and (V('LOADERR') = '');
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  for var S: string in CS do
    Result:= Result + [S];
end;

function Flat(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText.Trim, '\r?\n', ' | ');
end;

function FileFlat(const pPath: string): string;  // dl:ok unused-global@a98b -- REVIEWED 2026-12-08 DTEST4E-LINT: kept for 1:1 parity with the runner helper set; the runner names it, this twin may drop out of use
begin
  Result:= TRegEx.Replace(TFile.ReadAllText(pPath), '\s+', ' ');
end;

function Sha(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath);
end;

function Harness(const pExe: string; const pArgs: array of string; const pCwd: string): THOut;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, pArgs, pCwd);
  Result.Raw:= Flat(R.Both);
  Result.Keys:= nil;
  Result.Vals:= nil;
  for var L: string in TT4e6.Lines(R.Both) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^(TARGET|LOADERR|SECTIONS|SAVED|REASON)=(.*)$', [roIgnoreCase]);
    if M.Success then
    begin
      Result.Keys:= Result.Keys + [M.Groups[1].Value.ToUpper];
      Result.Vals:= Result.Vals + [M.Groups[2].Value];
    end;
  end;
end;

function Got(const pH: THOut): string;
begin
  Result:= 'got=''' + pH.Raw + '''';
end;

/// <summary>Get-Section: the sections whose name equals pName (case-insensitive).</summary>
function Sections(pJ: TJSONValue; const pName: string): TArray<TJSONObject>;
begin
  Result:= nil;
  for var S: TJSONObject in C4Objs(pJ, 'indexes.sections') do
    if SameText(C4Str(S, 'name'), pName) then
      Result:= Result + [S];
end;

function Note(pJ: TJSONValue; const pName: string): string;
begin
  var S: TArray<TJSONObject>:= Sections(pJ, pName);
  Result:= (if Length(S) > 0 then C4Str(S[0], '_note') else '');
end;

function HasKey(pO: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pO is TJSONObject) and (TJSONObject(pO).GetValue(pKey) <> nil);
end;

/// <summary>Test-ConfigWriters: the problems found in one folder of config units.</summary>
function ConfigWriters(const pDir: string): TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(pDir, '*.pas') do
  begin
    var Name: string:= TPath.GetFileName(F);
    if SameText(Name, 'Config.ManifestSession.pas') then
      Continue;
    var Text: string:= TFile.ReadAllText(F);
    for var Needle: string in NEEDLES do
      if Text.Contains(Needle) then
        Result:= Result + [Name + ' calls ' + Needle];
  end;
  var Main: string:= TPath.Combine(pDir, 'Config.MainForm.pas');
  if not TFile.Exists(Main) then  // dl:ok negated-condition-with-else@e183 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
    Result:= Result + ['Config.MainForm.pas not found']
  else
  begin
    var N: Integer:= C4Occ(TFile.ReadAllText(Main), 'TrySaveConfigManifest(');
    if N < 2 then
      Result:= Result + ['Config.MainForm.pas calls TrySaveConfigManifest( ' + N.ToString + ' time(s), expected >= 2'];
  end;
end;

{ user32 (the runner's CfgGui class) }

function EnumTopProc(pH: HWND; pL: LPARAM): BOOL; stdcall;
begin
  var Ctx: PEnumCtx:= PEnumCtx(pL);
  var P: DWORD:= 0;
  GetWindowThreadProcessId(pH, P);
  if P = Ctx.Pid then
    Ctx.List.Add(pH);
  Result:= True;
end;

function EnumChildProc(pH: HWND; pL: LPARAM): BOOL; stdcall;
begin
  TList<HWND>(Pointer(pL)).Add(pH);
  Result:= True;
end;

function TopWindows(pPid: DWORD): TArray<HWND>;
begin
  var Ctx: TEnumCtx;
  Ctx.Pid:= pPid;
  Ctx.List:= TList<HWND>.Create;
  try
    EnumWindows(@EnumTopProc, LPARAM(@Ctx));
    Result:= Ctx.List.ToArray;
  finally
    Ctx.List.Free;
  end;
end;

function Children(pParent: HWND): TArray<HWND>;
begin
  var L: TList<HWND>:= TList<HWND>.Create;
  try
    EnumChildWindows(pParent, @EnumChildProc, LPARAM(Pointer(L)));
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function ClassOf(pH: HWND): string;
begin
  var Buf: array[0..CLASS_BUF - 1] of Char;
  var N: Integer:= GetClassName(pH, Buf, CLASS_BUF);
  SetString(Result, PChar(@Buf[0]), N);
end;

function TextOf(pH: HWND): string;
begin
  var Buf: array[0..TEXT_BUF - 1] of Char;
  var N: Integer:= GetWindowText(pH, Buf, TEXT_BUF);
  SetString(Result, PChar(@Buf[0]), N);
end;

function Visible(pH: HWND): Boolean;
begin
  Result:= TDLGuiStop.Shown(pH);
end;

function Enabled(pH: HWND): Boolean;
begin
  Result:= IsWindowEnabled(pH);
end;

function Alive(pH: HWND): Boolean;
begin
  var W: Boolean:= IsWindow(pH);
  Result:= W and Visible(pH);
end;

/// <summary>Get-Dialog: a visible TMessageForm or #32770 of the process, else 0.</summary>
function GetDialog(pPid: DWORD): HWND;
begin
  Result:= 0;
  for var H: HWND in TopWindows(pPid) do
  begin
    var Cls: string:= ClassOf(H);
    if ((Cls = 'TMessageForm') or (Cls = '#32770')) and Visible(H) then
      Exit(H);
  end;
end;

function WaitDialog(pPid: DWORD; pMs: Int64): HWND;
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  while Sw.ElapsedMilliseconds < pMs do
  begin
    Result:= GetDialog(pPid);
    if Result <> 0 then
      Exit;
    Sleep(POLL_MS);
  end;
  Result:= 0;
end;

function CloseDialog(pH: HWND): Boolean;
begin
  if ClassOf(pH) = '#32770' then
    PostMessage(pH, WM_COMMAND, IDOK, 0)
  else
    PostMessage(pH, WM_CLOSE, 0, 0);
  var Sw: TStopwatch:= TStopwatch.StartNew;
  while (Sw.ElapsedMilliseconds < FORM_WAIT_MS) and Alive(pH) do
    Sleep(POLL_MS);
  Result:= not Alive(pH);
end;

function DescribeTop(pPid: DWORD): string;
begin
  var Parts: TArray<string>:= nil;
  for var H: HWND in TopWindows(pPid) do
    Parts:= Parts + [ClassOf(H) + '"' + TextOf(H) + '"' + (if Visible(H) then '' else '(hidden)')];
  Result:= 'top windows: ' + string.Join(', ', Parts);
end;

function WaitMainForm(pPid: DWORD; pMs: Int64): HWND;
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  while Sw.ElapsedMilliseconds < pMs do
  begin
    for var H: HWND in TopWindows(pPid) do
      if ClassOf(H) = 'TMainForm' then
        Exit(H);
    Sleep(POLL_MS);
  end;
  Result:= 0;
end;

/// <summary>Get-Buttons: caption -&gt; first TButton child with it.</summary>
procedure GetButtons(pForm: HWND; pInto: TDictionary<string, HWND>);
begin
  pInto.Clear;
  for var H: HWND in Children(pForm) do
    if ClassOf(H) = 'TButton' then
    begin
      var T: string:= TextOf(H);
      if not pInto.ContainsKey(T) then
        pInto.Add(T, H);
    end;
end;

function ButtonNames(pBtns: TDictionary<string, HWND>): string;
begin
  var A: TArray<string>:= pBtns.Keys.ToArray;
  TArray.Sort<string>(A, TIStringComparer.Ordinal);
  Result:= string.Join(', ', A);
end;

function Button(pBtns: TDictionary<string, HWND>; const pCaption: string): HWND;
begin
  if not pBtns.TryGetValue(pCaption, Result) then
    Result:= 0;
end;

function WaitEnabled(pH: HWND; pWant: Boolean; pMs: Int64): Boolean;  // dl:ok boolean-flag-parameter@beca -- REVIEWED 2026-12-06 DTEST4E t4e6: the switch mirrors the same switch of the runner helper it ports
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  while Sw.ElapsedMilliseconds < pMs do
  begin
    if Enabled(pH) = pWant then
      Exit(True);
    Sleep(POLL_MS);
  end;
  Result:= Enabled(pH) = pWant;
end;

function TabCount(pH: HWND): Integer;
begin
  Result:= Integer(SendMessage(pH, TCM_GETITEMCOUNT, 0, 0));
end;

/// <summary>Start-Process -PassThru: launches the GUI without waiting.</summary>
function Launch(const pExe, pConfig: string): TProcessInformation;
begin
  var Si: TStartupInfo;
  FillChar(Si, SizeOf(Si), 0);
  Si.cb:= SizeOf(Si);
  var Desk: string:= TDLProcess.ChildDesktop;
  if Desk <> '' then
    Si.lpDesktop:= PChar(Desk);
  FillChar(Result, SizeOf(Result), 0);
  var Cmd: string:= '"' + pExe + '" --config "' + pConfig + '"';
  UniqueString(Cmd);
  if not CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, False, 0, nil, PChar(TPath.GetDirectoryName(pExe)), Si, Result) then
    RaiseLastOSError;
end;

/// <summary>Ends the program when it still runs (its windows are closed first, DLT.GuiStop); closes the handles.</summary>
procedure Kill(var pPi: TProcessInformation);
begin
  if pPi.hProcess = 0 then
    Exit;
  if not TDLGuiStop.CloseWindows(pPi.hProcess, pPi.dwProcessId) then
    TerminateProcess(pPi.hProcess, 1);
  CloseHandle(pPi.hThread);
  CloseHandle(pPi.hProcess);
  pPi.hProcess:= 0;
end;

{ TDLT4e6ConfigSaveGuardTest }

function TDLT4e6ConfigSaveGuardTest.ReadJson(const pPath: string): TJSONValue;
begin
  Result:= nil;
  if not TFile.Exists(pPath) then
    Exit;
  Result:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath));
  if Result <> nil then
    FKeep.Add(Result);
end;

procedure TDLT4e6ConfigSaveGuardTest.RunGui(pFx: TT4e6Fx; const pGui, pBadLeaf, pGood: string);
begin
  var Why: string;
  if TDLGuiStop.ShortOfAtoms(Why) then
  begin
    for var I: Integer:= FIRST_GUI_CHECK to High(CS) do
      FRec.Add(CS[I], True, Why);
    Exit;
  end;
  TDLGuiApp.OnPrivateDesktop(
    procedure
    begin
      var Btns: TDictionary<string, HWND>:= TDictionary<string, HWND>.Create;
      try
        // --- G: a file that does not load
        var GJson: string:= pFx.P('g.json');
        TFile.WriteAllText(GJson, pBadLeaf, TEncoding.ASCII);
        var GBefore: string:= Sha(GJson);
        var Gp: TProcessInformation:= Launch(pGui, GJson);
        try
          var Pid: DWORD:= Gp.dwProcessId;
          var Dlg: HWND:= WaitDialog(Pid, START_WAIT_MS);
          FRec.Add(CS[55], Dlg <> 0, DescribeTop(Pid));
          if Dlg <> 0 then
            FRec.Add(CS[56], CloseDialog(Dlg), ClassOf(Dlg));
          var Main: HWND:= WaitMainForm(Pid, FORM_WAIT_MS);
          FRec.Add(CS[57], Main <> 0, DescribeTop(Pid));
          if Main <> 0 then
          begin
            GetButtons(Main, Btns);
            var Names: string:= ButtonNames(Btns);
            var Save: HWND:= Button(Btns, 'Save');
            FRec.Add(CS[58], Save <> 0, 'buttons: ' + Names);
            if Save <> 0 then
            begin
              FRec.Add(CS[59], WaitEnabled(Save, False, FORM_WAIT_MS));
              PostMessage(Save, BM_CLICK, 0, 0);
              Sleep(SETTLE_MS);
              var D2: HWND:= GetDialog(Pid);
              if D2 <> 0 then
                CloseDialog(D2);  // dl:ok function-result-ignored@168b -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
              FRec.Add(CS[60], Sha(GJson) = GBefore);
            end;
            var Pcs: TArray<HWND>:= nil;
            for var H: HWND in Children(Main) do
              if ClassOf(H) = 'TPageControl' then
                Pcs:= Pcs + [H];
            var PcDesc: TArray<string>:= nil;
            var Bottom: TArray<HWND>:= nil;
            for var H: HWND in Pcs do
            begin
              PcDesc:= PcDesc + ['TPageControl(' + TabCount(H).ToString + ' tabs)'];
              if TabCount(H) = BOTTOM_TABS then
                Bottom:= Bottom + [H];
            end;
            FRec.Add(CS[61], Length(Bottom) = 1, 'page controls: ' + string.Join(', ', PcDesc));
            if Length(Bottom) = 1 then
            begin
              SendMessage(Bottom[0], TCM_SETCURFOCUS, BUILD_LOG_TAB, 0);
              Sleep(TAB_SETTLE_MS);
              GetButtons(Main, Btns);
              Names:= ButtonNames(Btns);
            end;
            // Paths that must NOT exist, not an engine this twin runs (exe-freshness: absent).
            var Build: HWND:= Button(Btns, 'Build All');
            FRec.Add(CS[62], Build <> 0, 'buttons: ' + Names);
            var GuiDir: string:= TPath.GetDirectoryName(pGui);
            var Present: TArray<string>:= nil;
            var Cands: TArray<string>:= [TPath.Combine(GuiDir, 'drag-lint.exe'),
              TPath.GetFullPath(TPath.Combine(GuiDir, '..\..\third_party\dll-win64\drag-lint.exe'))];
            for var C: string in Cands do
              if TFile.Exists(C) then
                Present:= Present + [C];
            FRec.Add(CS[63], Length(Present) = 0, string.Join('; ', Present));
            if (Build <> 0) and (Length(Present) = 0) then
            begin
              PostMessage(Build, BM_CLICK, 0, 0);
              var D3: HWND:= WaitDialog(Pid, FORM_WAIT_MS);
              FRec.Add(CS[64], D3 <> 0, DescribeTop(Pid));
              if D3 <> 0 then
                CloseDialog(D3);  // dl:ok function-result-ignored@bdc7 -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
              Sleep(SETTLE_MS);
              FRec.Add(CS[65], Sha(GJson) = GBefore);
            end;
            var Reload: HWND:= Button(Btns, 'Reload');
            FRec.Add(CS[66], Reload <> 0, 'buttons: ' + Names);
            if (Reload <> 0) and (Save <> 0) then
            begin
              TFile.WriteAllText(GJson, pGood, TEncoding.ASCII);
              PostMessage(Reload, BM_CLICK, 0, 0);
              var Ok: Boolean:= WaitEnabled(Save, True, FORM_WAIT_MS);
              var D4: HWND:= GetDialog(Pid);
              if D4 <> 0 then
                CloseDialog(D4);  // dl:ok function-result-ignored@ec24 -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
              FRec.Add(CS[67], Ok);
              FRec.Add(CS[68], D4 = 0);
            end;
          end;
        finally
          Kill(Gp);
        end;

        // --- H: positive control -- a good file
        var HJson: string:= pFx.P('h.json');
        TFile.WriteAllText(HJson, pGood, TEncoding.ASCII);
        var Hp: TProcessInformation:= Launch(pGui, HJson);
        try
          var HPid: DWORD:= Hp.dwProcessId;
          var HMain: HWND:= WaitMainForm(HPid, START_WAIT_MS);
          FRec.Add(CS[69], HMain <> 0, DescribeTop(HPid));
          var HDlg: HWND:= WaitDialog(HPid, H_DIALOG_WAIT_MS);
          FRec.Add(CS[70], HDlg = 0, DescribeTop(HPid));
          if HMain <> 0 then
          begin
            GetButtons(HMain, Btns);
            var HSave: HWND:= Button(Btns, 'Save');
            FRec.Add(CS[71], HSave <> 0, 'buttons: ' + ButtonNames(Btns));
            if HSave <> 0 then
              FRec.Add(CS[72], Enabled(HSave));
          end;
        finally
          Kill(Hp);
        end;
      finally
        Btns.Free;
      end;
    end);
end;

procedure TDLT4e6ConfigSaveGuardTest.ArmsAToF(pFx: TT4e6Fx; const pExe, pBadLeaf, pNotJson, pGood: string);
begin
  var Exe: string:= pExe;
  var Work: string:= pFx.Work;
  var Fx: TT4e6Fx:= pFx;
  var BadLeaf: string:= pBadLeaf;
  var NotJson: string:= pNotJson;
  var Good: string:= pGood;
  // --- A: one bad leaf
  var Before: string:= Sha(BadLeaf);
  var A: THOut:= Harness(Exe, [BadLeaf], Work);
  FRec.Add(CS[2], C4Rx(A.V('LOADERR'), 'sqlOnlyMS'), Got(A));
  FRec.Add(CS[3], A.V('SAVED') = '0', 'SAVED=''' + A.V('SAVED') + '''');
  FRec.Add(CS[4], A.V('REASON').StartsWith(NOT_SAVED, True), 'REASON=''' + A.V('REASON') + '''');
  FRec.Add(CS[5], Sha(BadLeaf) = Before);

  // --- B: not JSON
  Before:= Sha(NotJson);
  var Bh: THOut:= Harness(Exe, [NotJson], Work);
  FRec.Add(CS[6], Bh.Has('LOADERR') and (Bh.V('LOADERR') <> ''), Got(Bh));
  FRec.Add(CS[7], Bh.V('SAVED') = '0', 'SAVED=''' + Bh.V('SAVED') + '''');
  FRec.Add(CS[8], Sha(NotJson) = Before);

  // --- C: positive control
  var C: THOut:= Harness(Exe, [Good], Work);
  FRec.Add(CS[9], C.Clean, Got(C));
  FRec.Add(CS[10], C.V('SECTIONS') = '2', 'SECTIONS=''' + C.V('SECTIONS') + '''');
  FRec.Add(CS[11], C.V('SAVED') = '1', 'REASON=''' + C.V('REASON') + '''');
  var C2: THOut:= Harness(Exe, [Good], Work);
  FRec.Add(CS[12], C2.Clean and (C2.V('SECTIONS') = '2'), Got(C2));

  // --- E: a --config path that does not exist yet
  var Missing: string:= Fx.P('not-yet.json');
  FRec.Add(CS[13], not TFile.Exists(Missing));
  var E: THOut:= Harness(Exe, [Missing], Work);
  FRec.Add(CS[14], E.Clean, Got(E));
  FRec.Add(CS[15], E.V('SAVED') = '1', 'REASON=''' + E.V('REASON') + '''');
  FRec.Add(CS[16], TFile.Exists(Missing));
  var E2: THOut:= Harness(Exe, [Missing], Work);
  FRec.Add(CS[17], E2.Clean, Got(E2));

  // --- F: a --config path whose FOLDER does not exist
  var NoDir: string:= Fx.P('no-such-dir');
  var NoDirFile: string:= TPath.Combine(NoDir, 'new.json');
  FRec.Add(CS[18], not TDirectory.Exists(NoDir));
  var F: THOut:= Harness(Exe, [NoDirFile], Work);
  FRec.Add(CS[19], C4Rx(F.V('LOADERR'), 'folder not found or not reachable'), Got(F));
  FRec.Add(CS[20], F.V('LOADERR').StartsWith(NoDirFile, True), 'LOADERR=''' + F.V('LOADERR') + '''');
  FRec.Add(CS[21], F.V('SAVED') = '0', 'SAVED=''' + F.V('SAVED') + ''' REASON=''' + F.V('REASON') + '''');
  FRec.Add(CS[22], F.V('REASON').StartsWith(NOT_SAVED, True), 'REASON=''' + F.V('REASON') + '''');
  FRec.Add(CS[23], not TDirectory.Exists(NoDir));
  FRec.Add(CS[24], not TFile.Exists(NoDirFile));
end;

/// <summary>One of arms K/L/M: the keys file, the harness with an edit flag, the SAVED=1 check, the file re-read.</summary>
function TDLT4e6ConfigSaveGuardTest.KeysArm(pFx: TT4e6Fx; const pExe, pName: string; const pArgs: array of string;
  pSavedIdx: Integer; out pPath: string): TJSONValue;
begin
  pPath:= pFx.P(pName);
  TFile.WriteAllText(pPath, KEYS_TEXT, TEncoding.ASCII);
  var A: TArray<string>:= [pPath];
  for var X: string in pArgs do
    A:= A + [X];
  var H: THOut:= Harness(pExe, A, pFx.Work);
  Result:= ReadJson(pPath);
  FRec.Add(CS[pSavedIdx], H.V('SAVED') = '1', Got(H));
end;

procedure TDLT4e6ConfigSaveGuardTest.ArmsIToN(pFx: TT4e6Fx; const pExe: string);  // dl:ok method-order@6d81 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  var Exe: string:= pExe;
  var Work: string:= pFx.Work;
  var Fx: TT4e6Fx:= pFx;
  // --- I: no --config -- never save the engine's MERGED view (B-22)
  var IExe: string:= Fx.P('i-engine');
  var ILocal: string:= Fx.P('i-proj');
  TDirectory.CreateDirectory(IExe);
  TDirectory.CreateDirectory(TPath.Combine(ILocal, 'sub'));
  var ILocalFile: string:= TPath.Combine(ILocal, '.drag-lint.json');
  TFile.WriteAllText(ILocalFile, LOCAL_TEXT, TEncoding.ASCII);
  var ILocalSha: string:= Sha(ILocalFile);
  var Ic: THOut:= Harness(Exe, ['--discover', IExe, TPath.Combine(ILocal, 'sub')], Work);
  FRec.Add(CS[25], Ic.V('SECTIONS') = '1', Got(Ic));
  var I: THOut:= Harness(Exe, ['--no-config', IExe, TPath.Combine(ILocal, 'sub')], Work);
  var ITarget: string:= TPath.Combine(IExe, 'drag-lint.json');
  FRec.Add(CS[26], SameText(I.V('TARGET'), ITarget), 'TARGET=''' + I.V('TARGET') + '''');
  FRec.Add(CS[27], I.Clean and (I.V('SECTIONS') = '0'), Got(I));
  FRec.Add(CS[28], I.V('SAVED') = '1', 'REASON=''' + I.V('REASON') + '''');
  var IText: string:= (if TFile.Exists(ITarget) then TFile.ReadAllText(ITarget) else MISSING);
  var IFlat: string:= 'file=''' + TRegEx.Replace(IText, '\s+', ' ') + '''';
  FRec.Add(CS[29], (IText <> MISSING) and not C4Rx(IText, 'LocalOnly'), IFlat);
  var IJ: TJSONValue:= (if IText <> MISSING then ReadJson(ITarget) else nil);
  FRec.Add(CS[30], (IJ is TJSONObject) and (TJSONObject(IJ).Count = 0), IFlat);
  FRec.Add(CS[31], Sha(ILocalFile) = ILocalSha);

  // --- J..N: Save writes only what the user edited
  var Jp: string:= Fx.P('j.json');
  TFile.WriteAllText(Jp, KEYS_TEXT, TEncoding.ASCII);
  var J0: TJSONValue:= ReadJson(Jp);
  var JBefore: string:= (if J0 <> nil then J0.ToJSON else '');
  var Jh: THOut:= Harness(Exe, [Jp], Work);
  FRec.Add(CS[32], Jh.V('SAVED') = '1', Got(Jh));
  var Jj: TJSONValue:= ReadJson(Jp);
  FRec.Add(CS[33], SameText(C4Str(Jj, '_comment'), 'keep me'));
  FRec.Add(CS[34], C4Str(Jj, 'scan.x') = '1');
  FRec.Add(CS[35], C4Str(Jj, 'settings.futureKnob') = '7');
  FRec.Add(CS[36], SameText(Note(Jj, 'Good'), 'mine'));
  var JAfter: string:= (if Jj <> nil then Jj.ToJSON else '');
  FRec.Add(CS[37], (Jj <> nil) and SameText(JAfter, JBefore), 'after=''' + JAfter + '''');

  var Kp: string;
  var Kj: TJSONValue:= KeysArm(Fx, Exe, 'k.json', ['--set-maxjobs', '5'], K_SAVED, Kp);
  FRec.Add(CS[39], C4Str(Kj, 'settings.maxJobs') = '5', 'maxJobs=''' + C4Str(Kj, 'settings.maxJobs') + '''');
  FRec.Add(CS[40], SameText(C4Str(Kj, '_comment'), 'keep me') and (C4Str(Kj, 'scan.x') = '1') and
    (C4Str(Kj, 'settings.futureKnob') = '7') and SameText(Note(Kj, 'Good'), 'mine'));
  var KGood: TArray<TJSONObject>:= Sections(Kj, 'Good');
  var KSettings: TJSONValue:= (if Kj <> nil then Kj.FindValue('settings') else nil);
  FRec.Add(CS[41], not HasKey(Kj, 'docs') and not HasKey(KSettings, 'defaultPlatform') and
    not ((Length(KGood) > 0) and HasKey(KGood[0], 'sqlOnlyMS')), TRegEx.Replace(TFile.ReadAllText(Kp), '\s+', ' '));

  var Lp: string;
  var Lj: TJSONValue:= KeysArm(Fx, Exe, 'l.json', ['--add-section', 'NewOne'], L_SAVED, Lp);
  FRec.Add(CS[43], Length(Sections(Lj, 'NewOne')) = 1, TRegEx.Replace(TFile.ReadAllText(Lp), '\s+', ' '));
  FRec.Add(CS[44], SameText(Note(Lj, 'Good'), 'mine') and SameText(Note(Lj, 'Other'), 'theirs'));
  FRec.Add(CS[45], SameText(C4Str(Lj, '_comment'), 'keep me') and (C4Str(Lj, 'scan.x') = '1'));  // dl:ok duplicate-code@7b74 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side

  var Mp: string;
  var Mj: TJSONValue:= KeysArm(Fx, Exe, 'm.json', ['--drop-section', 'Good'], M_SAVED, Mp);
  FRec.Add(CS[47], Length(Sections(Mj, 'Good')) = 0, TRegEx.Replace(TFile.ReadAllText(Mp), '\s+', ' '));
  FRec.Add(CS[48], SameText(Note(Mj, 'Other'), 'theirs'));

  var Np: string:= Fx.P('n.json');
  TFile.WriteAllText(Np, N_TEXT, TEncoding.ASCII);
  var Nn: THOut:= Harness(Exe, [Np], Work);
  var Nj: TJSONValue:= ReadJson(Np);
  FRec.Add(CS[49], Nn.V('SAVED') = '1', Got(Nn));
  var NKeys: TArray<string>:= nil;
  if Nj is TJSONObject then
    for var Pair: TJSONPair in TJSONObject(Nj) do
      NKeys:= NKeys + [Pair.JsonString.Value];
  TArray.Sort<string>(NKeys, TIStringComparer.Ordinal);
  var NJoined: string:= string.Join(',', NKeys);
  FRec.Add(CS[50], SameText(NJoined, '_comment,scan'), 'keys=''' + NJoined + '''');
end;

procedure TDLT4e6ConfigSaveGuardTest.ArmD(pFx: TT4e6Fx; const pCfgDir: string);
begin
  var Fx: TT4e6Fx:= pFx;
  var CfgDir: string:= pCfgDir;
  // --- D: structural -- one door in and out of the manifest file
  var D: TArray<string>:= ConfigWriters(CfgDir);
  FRec.Add(CS[51], Length(D) = 0, string.Join('; ', D));
  var CopyDir: string:= Fx.P('cfgcopy');
  TDirectory.CreateDirectory(CopyDir);
  for var Pas: string in TDirectory.GetFiles(CfgDir, '*.pas') do
    TFile.Copy(Pas, TPath.Combine(CopyDir, TPath.GetFileName(Pas)), True);
  var CopyMain: string:= TPath.Combine(CopyDir, 'Config.MainForm.pas');
  var Orig: string:= TFile.ReadAllText(CopyMain);
  var Bent: string:= Orig;
  // the runner's [regex]::Replace on "procedure TMainForm.btnReloadClick(Sender: TObject);<NL>begin<NL>", done by position
  var Hd: Integer:= Orig.ToLower.IndexOf('procedure tmainform.btnreloadclick(sender: tobject);');
  var Bg: Integer:= if Hd < 0 then -1 else Orig.IndexOf(#10, Hd);
  var Nl: Integer:= if Bg < 0 then -1 else Orig.IndexOf(#10, Bg + 1);
  if (Nl > 0) and SameText(Orig.Substring(Bg + 1, Nl - Bg - 1).TrimRight([#13]), 'begin') then
    Bent:= Orig.Substring(0, Nl + 1) + '  TManifestIO.Save(FManifest, FConfigPath);'#13#10 + Orig.Substring(Nl + 1); // not Orig.Insert: the string helper's Insert changes Orig too
  FRec.Add(CS[52], Bent <> Orig, Format('header at %d, next lines at %d / %d in %s (%d chars)', [Hd, Bg, Nl, CopyMain, Orig.Length]));
  TFile.WriteAllText(CopyMain, Bent, TEncoding.ASCII);
  var Dc: TArray<string>:= ConfigWriters(CopyDir);
  FRec.Add(CS[53], C4Rx(string.Join(';', Dc), 'Config\.MainForm\.pas calls TManifestIO\.Save\('), string.Join('; ', Dc));
end;

procedure TDLT4e6ConfigSaveGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FKeep:= TObjectList<TJSONValue>.Create(True);
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6configsave');
  try
    var Work: string:= Fx.Work;
    var CfgDir: string:= TDLPaths.Repo('src\config');
    var Src: string:= TDLPaths.Repo('src');
    Fx.CopyFixture('tests\autotest\fixtures\configsave', 'fx');
    TDirectory.CreateDirectory(Fx.P('dcu'));

    // --- Build ConfigSaveHarness.dpr (Win64) into the scratch folder
    var B: TDLProcResult:= TT4e6.GatedBat(Work, ['cd /d "' + Fx.P('fx') + '"', 'dcc64 -CC -U"' + CfgDir + ';' + Src + '\index;' +
      Src + '\project;' + Src + '\core;' + Src + '\preprocess" -E"' + Work + '" -NU"' + Fx.P('dcu') + '" ConfigSaveHarness.dpr']);
    var Log: string:= B.StdOut;
    var BuildOk: Boolean:= C4Rx(Log, 'BUILD_EXITCODE=0') and not C4Rx(Log, 'Error:') and not C4Rx(Log, 'Fatal:');
    FRec.Add(CS[0], BuildOk, TT4e6.Tail(Log, BUILD_TAIL));
    var Exe: string:= Fx.P('ConfigSaveHarness.exe');
    if not (BuildOk and TFile.Exists(Exe)) then
    begin
      TT4e6.NotReached(FRec, CS, 1, 'FATAL: harness exe not found at ' + Exe);
      Exit;
    end;

    // --- Fixtures
    var GoodText: string:= BAD_LEAF_TEXT.Replace(',"sqlOnlyMS":"yes"', '');
    FRec.Add(CS[1], GoodText <> BAD_LEAF_TEXT);
    var BadLeaf: string:= Fx.P('bad-leaf.json');
    var NotJson: string:= Fx.P('not-json.json');
    var Good: string:= Fx.P('good.json');
    TFile.WriteAllText(BadLeaf, BAD_LEAF_TEXT, TEncoding.ASCII);
    TFile.WriteAllText(NotJson, NOT_JSON_TEXT, TEncoding.ASCII);
    TFile.WriteAllText(Good, GoodText, TEncoding.ASCII);

    ArmsAToF(Fx, Exe, BadLeaf, NotJson, Good);
    ArmsIToN(Fx, Exe);
    ArmD(Fx, CfgDir);


    // --- G/H: drive the GUI
    var GuiDir: string:= Fx.P('gui');
    TDirectory.CreateDirectory(TPath.Combine(GuiDir, 'dcu'));
    // msbuild runs on a scratch copy of src\config and the folders its search path names: nothing is written into the tree
    for var SrcSub: string in ['config', 'index', 'project', 'core', 'preprocess', 'common'] do
      Fx.CopyFixture('src\' + SrcSub, 'guisrc\src\' + SrcSub);
    var G: TDLProcResult:= TT4e6.GatedBat(Work, ['cd /d "' + Fx.P('guisrc\src\config') + '"',
      'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /p:DCC_ExeOutput="' + GuiDir + '" /p:DCC_DcuOutput="' + GuiDir +
      '\dcu" /v:minimal drag-lint-config.dproj']);
    var GLog: string:= G.StdOut;
    var Gui: string:= TPath.Combine(GuiDir, 'drag-lint-config.exe');
    var GuiOk: Boolean:= C4Rx(GLog, 'BUILD_EXITCODE=0') and not C4Rx(GLog, '\[dcc64 (Error|Fatal)\]') and TFile.Exists(Gui);
    FRec.Add(CS[54], GuiOk, TT4e6.Tail(GLog, GUI_TAIL));
    if GuiOk then
      RunGui(Fx, Gui, BAD_LEAF_TEXT, GoodText);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6ConfigSaveGuardTest.TearDownFixture;
begin
  FKeep.Free;
  FRec.Free;
end;

procedure TDLT4e6ConfigSaveGuardTest.TT4e6ConfigSaveGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6ConfigSaveGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6ConfigSaveGuardTest);

end.
