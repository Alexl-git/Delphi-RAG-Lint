unit DLT.V169ttreconview.Gui;

/// <summary>GUI acceptance of the field repository editor's Reconcile tab (lane TT-RECON-VIEW, 1.69): the DevExpress
/// build of dl-field-repo.exe is built, LAUNCHED over a scratch copy of the TT-RECON fixture, and driven through its
/// window messages; 15 checks -> 15 tests.</summary>
/// <remarks>
/// Drive: the banner (the only TStaticText of the window) is read with WM_GETTEXT after every step; the master grid
/// gets a posted VK_DOWN (the form's key preview moves the row); the alternatives grid (the lower visible
/// TcxGridSite) gets real WM_LBUTTONDOWN/UP clicks, scanned from its top until alternative 2 is focused, then a
/// WM_LBUTTONDBLCLK there picks it; the toolbar buttons get BM_CLICK. The repository is read back through the
/// engine (`repo reconcile --json --include-agree`): a positive control first proves nothing was written before
/// "Save picks", and the unpicked tie T|J proves the apply wrote only the picks. Engine: TDLPaths.EngineExe (must
/// have `repo reconcile`: DLTESTER_ENGINE_EXE = the lane engine). Category v169ttreconview.
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Reconcile tab GUI acceptance on the launched exe.</summary>
  [TestFixture]
  [Category('v169ttreconview')]
  TDLV169TtReconViewGuiTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds, launches and drives the editor once; records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V169TtReconViewCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  Winapi.Messages,
  DLT.GuiDriver,
  DLT.GuiStop,
  DLT.Paths,
  DLT.Process,
  DLT.T4e2.Common;

const
  CHECKS: array[0..14] of string = (
    'build: dl-field-repo.exe (DevExpress) builds',
    'fixture: repository restored and migrated to schema 14',
    'launch: the editor window shows the Reconcile banner',
    'report: 12 rows, 10 to decide, 0 picked',
    'preselect: T|A|DISPLAY_LABEL winner Alpha (preselect)',
    'keyboard: Down moves to the tie row T|B, no winner',
    'click: a click on the second alternative focuses it',
    'pick: a double-click picks Beta for T|B (pick 2)',
    'bulk: Accept all preselected -> 8 picked, 2 to decide',
    'control: before Save picks the repository has no T|B caption',
    'save: Save picks applies 8 and lists 4 rows',
    'repository: T|B DISPLAY_LABEL = Beta, decided by owner',
    'repository: T|A DISPLAY_LABEL = Alpha, decided by preselect',
    'repository: the unpicked tie T|J has no value',
    'close: the editor exits 0 on WM_CLOSE');
  WAIT_MS = 20000;
  POLL_MS = 100;
  CLICK_X = 40;
  SCAN_STEP = 3;
  EXIT_WAIT_MS = 10000;
  FORM_CLASS = 'TRepoEditorForm';
  SITE_CLASS = 'TcxGridSite';
  BANNER_CLASS = 'TStaticText';
  WORD_BITS = 16;  // MAKELPARAM: y in the high word
  LOW_WORD = $FFFF;

type
  TWin = record
    H: HWND;
    Cls: string;
    Text: string;
    Top: Integer;
    Height: Integer;
  end;

  TGui = class
  strict private
    FProc: THandle;
    FPid: DWORD;
    FForm: HWND;
  public
    destructor Destroy; override;
    function Launch(const pExe: string; const pArgs: array of string): Boolean;
    function Children: TArray<TWin>;
    function Banner: string;
    function WaitBanner(const pPattern: string): Boolean;
    function Button(const pCaption: string): HWND;
    function Sites: TArray<TWin>;
    procedure GiveFocus(pH: HWND);
    function Close: Integer;
    property Form: HWND read FForm;
  end;

var
  GKids: TArray<TWin>;
  GFormFound: HWND;
  GFormPid: DWORD;

function WinText(pH: HWND): string;
var
  Len: Integer;
begin
  Len := SendMessage(pH, WM_GETTEXTLENGTH, 0, 0);
  SetLength(Result, Len);
  if Len > 0 then
    SendMessage(pH, WM_GETTEXT, Len + 1, LPARAM(PChar(Result)));
end;

function WinClass(pH: HWND): string;
var
  Buf: array[0..255] of Char;
begin
  SetString(Result, Buf, GetClassName(pH, Buf, Length(Buf)));
end;

function EnumKid(pH: HWND; pL: LPARAM): BOOL; stdcall;
var
  W: TWin;
  R: TRect;
begin
  if TDLGuiStop.Shown(pH) then
  begin
    GetWindowRect(pH, R);
    W.H := pH;
    W.Cls := WinClass(pH);
    W.Text := if SameText(W.Cls, BANNER_CLASS) or SameText(W.Cls, 'TButton') then WinText(pH) else '';
    W.Top := R.Top;
    W.Height := R.Height;
    GKids := GKids + [W];
  end;
  Result := True;
end;

function EnumTop(pH: HWND; pL: LPARAM): BOOL; stdcall;
var
  Pid: DWORD;
begin
  GetWindowThreadProcessId(pH, Pid);
  if (Pid = GFormPid) and TDLGuiStop.Shown(pH) and SameText(WinClass(pH), FORM_CLASS) then
    GFormFound := pH;
  Result := GFormFound = 0;
end;

destructor TGui.Destroy;
begin
  if FProc <> 0 then
  begin
    if not TDLGuiStop.CloseWindows(FProc, FPid) then
      TerminateProcess(FProc, 1);
    CloseHandle(FProc);
  end;
  inherited;
end;

function TGui.Launch(const pExe: string; const pArgs: array of string): Boolean;
var
  Cmd, Arg: string;
  Si: TStartupInfo;
  Pi: TProcessInformation;
  Stop: UInt64;
begin
  Cmd := TDLProcess.QuoteArg(pExe);
  for Arg in pArgs do
    Cmd := Cmd + ' ' + TDLProcess.QuoteArg(Arg);
  Si := Default(TStartupInfo);
  Si.cb := SizeOf(Si);
  var Desk: string := TDLProcess.ChildDesktop;
  if Desk <> '' then
    Si.lpDesktop := PChar(Desk);
  UniqueString(Cmd);
  Result := CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, False, CREATE_NEW_CONSOLE, nil,
    PChar(TPath.GetDirectoryName(pExe)), Si, Pi);
  if not Result then
    Exit;
  CloseHandle(Pi.hThread);
  FProc := Pi.hProcess;
  FPid := Pi.dwProcessId;
  Stop := GetTickCount64 + WAIT_MS;
  while (FForm = 0) and (GetTickCount64 < Stop) and (WaitForSingleObject(FProc, POLL_MS) = WAIT_TIMEOUT) do
  begin
    GFormFound := 0;
    GFormPid := FPid;
    EnumWindows(@EnumTop, 0);
    FForm := GFormFound;
  end;
  Result := FForm <> 0;
end;

function TGui.Children: TArray<TWin>;
begin
  GKids := nil;
  EnumChildWindows(FForm, @EnumKid, 0);
  Result := GKids;
end;

function TGui.Banner: string;
var
  W: TWin;
begin
  Result := '';
  for W in Children do
    if SameText(W.Cls, BANNER_CLASS) then
      Exit(W.Text);
end;

function TGui.WaitBanner(const pPattern: string): Boolean;
var
  Stop: UInt64;
begin
  Stop := GetTickCount64 + WAIT_MS;
  repeat
    Result := TRegEx.IsMatch(Banner, pPattern);
    if Result or (GetTickCount64 > Stop) then
      Exit;
    Sleep(POLL_MS);
  until False;
end;

function TGui.Button(const pCaption: string): HWND;
var
  W: TWin;
begin
  Result := 0;
  for W in Children do
    if SameText(W.Cls, 'TButton') and (W.Text = pCaption) then
      Exit(W.H);
end;

{ Visible grid sites, top first: [0] = master rows, [1] = alternatives. }
function TGui.Sites: TArray<TWin>;
var
  W, T: TWin;
  I, J: Integer;
begin
  Result := nil;
  for W in Children do
    if SameText(W.Cls, SITE_CLASS) then
      Result := Result + [W];
  for I := 0 to High(Result) do
    for J := I + 1 to High(Result) do
      if Result[J].Top < Result[I].Top then
      begin
        T := Result[I];
        Result[I] := Result[J];
        Result[J] := T;
      end;
end;

{ A click selects a grid row only in a focused grid. A desktop that is not shown gives no window the focus by itself, but the focus
  belongs to the input queue of a thread, so a thread that joins the queue can set it there too. }
procedure TGui.GiveFocus(pH: HWND);
begin
  var Theirs: DWORD := GetWindowThreadProcessId(pH, nil);
  if not AttachThreadInput(GetCurrentThreadId, Theirs, True) then
    Exit;
  try
    SetActiveWindow(FForm);
    Winapi.Windows.SetFocus(pH);
  finally
    AttachThreadInput(GetCurrentThreadId, Theirs, False);
  end;
end;

function TGui.Close: Integer;
var
  Code: DWORD;
begin
  PostMessage(FForm, WM_CLOSE, 0, 0);
  if WaitForSingleObject(FProc, EXIT_WAIT_MS) <> WAIT_OBJECT_0 then
    Exit(-1);
  GetExitCodeProcess(FProc, Code);
  Result := Integer(Code);
end;

function MakeLParam(pX, pY: Integer): LPARAM;
begin
  Result := LPARAM((pY shl WORD_BITS) or (pX and LOW_WORD));
end;

{ Reads one row of `repo reconcile --json --include-agree` from the repository on disk. }
function RepoRow(const pWork, pRepo, pDfms, pKey: string; out pCurrent, pProv: string): Boolean;
var
  R: TDLProcResult;
  Root: TJSONValue;
  Fields, Rows: TJSONArray;
  FieldItem, RowItem: TJSONValue;
  Row: TJSONObject;
begin
  Result := False;
  pCurrent := '';
  pProv := '';
  R := TDLProcess.Run(TDLPaths.EngineExe, ['repo', 'reconcile', '--repo', pRepo, '--dfm', pDfms, '--include-agree',
    '--json'], pWork);
  Root := TJSONObject.ParseJSONValue(R.StdOut);
  try
    if Root is not TJSONObject then
      Exit;
    Fields := TJSONObject(Root).GetValue('fields') as TJSONArray;
    for FieldItem in Fields do
    begin
      Rows := TJSONObject(FieldItem).GetValue('rows') as TJSONArray;
      for RowItem in Rows do
      begin
        Row := RowItem as TJSONObject;
        if Row.GetValue('key').Value = pKey then
        begin
          if Row.GetValue('current') is not TJSONNull then
            pCurrent := Row.GetValue('current').Value;
          if Row.GetValue('currentProvenance') is not TJSONNull then
            pProv := Row.GetValue('currentProvenance').Value;
          Exit(True);
        end;
      end;
    end;
  finally
    Root.Free;
  end;
end;

procedure Drive(pSeq: TT4e2Seq; pGui: TGui; const pWork, pRepo, pDfms: string);
var
  Alt: TWin;
  Y, Hit: Integer;
  Cur, Prov: string;
begin
  pSeq.Add(TRegEx.IsMatch(pGui.Banner, '^12 rows, 10 to decide, 0 picked'), pGui.Banner);
  pSeq.Add(pGui.Banner.Contains('T|A|DISPLAY_LABEL conflict: winner ''Alpha'' (preselect)'), pGui.Banner);
  PostMessage(pGui.Sites[0].H, WM_KEYDOWN, VK_DOWN, 0);
  if not pSeq.Add(pGui.WaitBanner('T\|B\|DISPLAY_LABEL tie: winner '''' \(none\) \| alternative 1'), pGui.Banner, True) then
    Exit;
  Alt := pGui.Sites[High(pGui.Sites)];
  pGui.GiveFocus(Alt.H);
  Hit := -1;
  Y := SCAN_STEP;
  while (Hit < 0) and (Y < Alt.Height) do
  begin
    SendMessage(Alt.H, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(CLICK_X, Y));
    SendMessage(Alt.H, WM_LBUTTONUP, 0, MakeLParam(CLICK_X, Y));
    if pGui.Banner.Contains('| alternative 2') then
      Hit := Y;
    Inc(Y, SCAN_STEP);
  end;
  if not pSeq.Add(Hit >= 0, Format('sites=%d banner=[%s]', [Length(pGui.Sites), pGui.Banner]), True) then
    Exit;
  SendMessage(Alt.H, WM_LBUTTONDBLCLK, MK_LBUTTON, MakeLParam(CLICK_X, Hit));
  SendMessage(Alt.H, WM_LBUTTONUP, 0, MakeLParam(CLICK_X, Hit));
  pSeq.Add(pGui.WaitBanner('^12 rows, 9 to decide, 1 picked \| T\|B\|DISPLAY_LABEL tie: winner ''Beta'' \(pick 2\)'),
    pGui.Banner);
  SendMessage(pGui.Button('Accept all preselected'), BM_CLICK, 0, 0);
  pSeq.Add(pGui.WaitBanner('^12 rows, 2 to decide, 8 picked .*accepted 7 preselects'), pGui.Banner);
  pSeq.Add(RepoRow(pWork, pRepo, pDfms, 'T|B|DISPLAY_LABEL', Cur, Prov) and (Cur = '') and (Prov = ''),
    Format('current=[%s] provenance=[%s]', [Cur, Prov]));
  PostMessage(pGui.Button('Save picks'), BM_CLICK, 0, 0);
  pSeq.Add(pGui.WaitBanner('^4 rows, .*applied 8 picks; backup '), pGui.Banner);
  pSeq.Add(RepoRow(pWork, pRepo, pDfms, 'T|B|DISPLAY_LABEL', Cur, Prov) and (Cur = 'Beta') and Prov.StartsWith('owner '),
    Format('current=[%s] provenance=[%s]', [Cur, Prov]));
  pSeq.Add(RepoRow(pWork, pRepo, pDfms, 'T|A|DISPLAY_LABEL', Cur, Prov) and (Cur = 'Alpha')
    and Prov.StartsWith('preselect '), Format('current=[%s] provenance=[%s]', [Cur, Prov]));
  pSeq.Add(RepoRow(pWork, pRepo, pDfms, 'T|J|ONGETTEXT_BODY', Cur, Prov) and (Cur = '') and (Prov = ''),
    Format('current=[%s] provenance=[%s]', [Cur, Prov]));
end;

procedure Execute(pRec: TC4Rec);
var
  Fx: TC4Fx;
  Seq: TT4e2Seq;
  Gui: TGui;
  Exe, FixDir, Repo, Dfms, SavedLib, Dx: string;
  R: TDLProcResult;
  Code: Integer;
begin
  Fx := TC4Fx.Create('v169ttreconview');
  SavedLib := GetEnvironmentVariable('DL_DEVEX_LIB');
  Seq := TT4e2Seq.Create(pRec, CHECKS);
  Gui := TGui.Create;
  try
    if SavedLib = '' then
    begin
      Dx := GetEnvironmentVariable('DXVCL');
      if Dx = '' then
        Dx := 'C:\Program Files (x86)\DevExpress\VCL';  // dl:ok hardcoded-absolute-path@73b2 -- REVIEWED 2026-12-12 TT-RECON-VIEW: the build bat's own default when DXVCL is unset (as t4e2)
      TT4e2.Env('DL_DEVEX_LIB', TPath.Combine(Dx, 'Library\RS37\Win64'));
    end;
    Exe := TDLPaths.Repo('src\tools\field-repo\dl-field-repo.exe');
    if not TT4e2.Build(Seq, 'build\_build_field_repo_local.bat', [], '\[dcc\w*\] Error|: error |Fatal: ', Exe) then
      Exit;
    FixDir := TDLPaths.Repo('tests\fixtures\v169\tt-recon');
    Dfms := string.Join(';', [TPath.Combine(FixDir, 'uRc1.dfm'), TPath.Combine(FixDir, 'uRc2.dfm'),
      TPath.Combine(FixDir, 'uRc3.dfm')]);
    Repo := TPath.Combine(Fx.Work, 'recon.dlrepo');
    R := TDLProcess.Run(TDLPaths.EngineExe, ['repo', 'restore', '--repo', Repo, '--in',
      TPath.Combine(FixDir, 'repo4.txt')], Fx.Work);
    if R.ExitCode = 0 then
      R := TDLProcess.Run(TDLPaths.EngineExe, ['repo', 'migrate', '--repo', Repo, '--apply'], Fx.Work);
    if not Seq.Add(R.ExitCode = 0, TDLPaths.EngineExe + ': ' + R.Both, True) then
      Exit;
    if not Seq.Add(Gui.Launch(Exe, ['--repo', Repo, '--dfm', Dfms, '--engine', TDLPaths.EngineExe, '--reconcile'])
      and Gui.WaitBanner('report: \d+ of \d+ rows listed'), Format('form=%x banner=[%s]', [Gui.Form, Gui.Banner]), True) then
      Exit;
    Drive(Seq, Gui, Fx.Work, Repo, Dfms);
    Code := Gui.Close;
    Seq.Add(Code = 0, Format('exit=%d', [Code]));
  finally
    Gui.Free;
    Seq.Free;
    TT4e2.Env('DL_DEVEX_LIB', SavedLib);
    Fx.Free;
  end;
end;

procedure TDLV169TtReconViewGuiTest.SetupFixture;
var
  Why: string;
begin
  if TDLGuiStop.ShortOfAtoms(Why) then
  begin
    FRec := TC4Rec.Create;
    for var Id: string in CHECKS do
      FRec.Add(Id, True, Why);
    Exit;
  end;
  TDLGuiApp.OnPrivateDesktop(
    procedure
    begin
      FRec := TC4Rec.Create;
      Execute(FRec);
    end);
end;

procedure TDLV169TtReconViewGuiTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV169TtReconViewGuiTest.V169TtReconViewCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V169TtReconViewCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLV169TtReconViewGuiTest);

end.
