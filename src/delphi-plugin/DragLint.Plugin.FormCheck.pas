unit DragLint.Plugin.FormCheck;

{ drag-lint 2.10 -- Form Check, lane FORM-V16: the pages of `form-check` and `form-realign` inside RAD Studio. A place in a page opens the
  form in the designer with the control selected, or the .dfm as text. "Write these changes..." in the page of form-realign opens the
  refactoring dialog: preview, check for unsaved editors and open heirs, question, write, load the module again.

  A page only says that it wants to write. The form and the project are those of the command that drew it, so a page never changes a
  project that was opened since.

  Every window comes from the message loop (RunInMessageLoop): one that opens inside the call that ends a background run stops RAD Studio.

  No ToolsAPI here: DLTester runs all of it in a window of its own (area v300formv16). The IDE part is DragLint.Plugin.FormCheckIde. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.FontReport,
  DragLint.Plugin.FormDeps,
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>The submenu under drag-lint.</summary>
  FORM_CHECK_MENU = 'Form Check';
  /// <summary>Its entry for one form.</summary>
  FORM_CHECK_THIS_CAPTION = 'This form';
  /// <summary>Its entry for the project.</summary>
  FORM_CHECK_ALL_CAPTION = 'All forms of the project';
  /// <summary>Its entry for the repair.</summary>
  FORM_REALIGN_CAPTION = 'Realign preview';

type
  /// <summary>What a page was drawn for.</summary>
  TFormPageRequest = record
    /// <summary>The project file.</summary>
    Project: string;
    /// <summary>The form file; '' = every form of the project.</summary>
    Form: string;
    /// <summary>True for the page of form-realign, False for the one of form-check.</summary>
    Realign: Boolean;
  end;

  /// <summary>The run that brings an index up to date.</summary>
  TIndexRefresh = record
    /// <summary>The index database.</summary>
    Db: string;
    /// <summary>The command line; '' = the project has no index of its own, and nothing runs.</summary>
    CmdLine: string;
  end;

  /// <summary>What the pages need from the program they run in.</summary>
  TFormCheckHost = record
    /// <summary>Answers the full path of drag-lint.exe; '' = not found.</summary>
    Engine: TFunc<string>;
    /// <summary>Answers the form file of the form or unit in front; '' = none, or it was never saved.</summary>
    CurrentForm: TFunc<string>;
    /// <summary>Answers the project of a form file, or the active project for ''; '' = none is open.</summary>
    Project: TFunc<string, string>;
    /// <summary>Asks to save a form with unsaved changes, because the command reads the file; False = do not go on.</summary>
    SaveFirst: TFunc<string, Boolean>;
    /// <summary>Shows a page.</summary>
    Show: TFontPageShow;
    /// <summary>Shows the refactoring dialog. It refuses a file with unsaved changes and loads the written modules again.</summary>
    Preview: TFontPagePreview;
    /// <summary>Answers the files of the forms that are open in the designer, changed or not.</summary>
    OpenForms: TFunc<TArray<string>>;
    /// <summary>Answers the index of a project file; '' = none.</summary>
    Index: TFunc<string, string>;
    /// <summary>Answers how the index of a project file is brought up to date. The engine
    /// changes no form whose unit is newer than the index, and that is every form that was just saved.</summary>
    Refresh: TFunc<string, TIndexRefresh>;
    /// <summary>Shows the form of a form file in the designer and selects a component; False = it cannot.</summary>
    ShowForm: TFunc<string, string, Boolean>;
    /// <summary>Shows a line of a form file as text.</summary>
    ShowText: TProc<string, Integer>;
  end;

  /// <summary>The Form Check pages of one program: draws them and answers their clicks.</summary>
  /// <remarks>Main thread only. It must live as long as a run it started, that is until its program ends.</remarks>
  TFormCheckPages = class
  strict private
    type
      { a command that goes on when no other run writes the index }
      TIndexWait = record
        Request: TFormPageRequest;
        Refresh: TIndexRefresh;
        Next: TProc;
        Deadline: UInt64;
      end;
    var
    FHost: TFormCheckHost;
    FRequests: TDictionary<string, TFormPageRequest>;  { page in lower case -> what it shows }
    FWaits: TList<TIndexWait>;
    FWaitTimer: TTimer;
    FWriting: Boolean;  { the dialog is open; the page in the window below still answers clicks }
    procedure Start(const pWait: TIndexWait);
    procedure WaitTick(pSender: TObject);
    procedure Refreshed(const pRequest: TFormPageRequest; const pNext: TProc);
    procedure Draw(const pRequest: TFormPageRequest; pMode: TChartTabMode);
    procedure Shown(const pRequest: TFormPageRequest; const pPart: string; pMode: TChartTabMode; pExit: Integer; const pOutput: string);
    procedure DrawForms(const pForm: string; pRealign: Boolean);
    function OpenFormsFault(const pExe, pProject: string; const pFiles: TArray<string>): string;
    procedure WriteForms(const pRequest: TFormPageRequest);
  public
    /// <summary>Remembers what the program offers; nothing runs yet.</summary>
    /// <param name="pHost">Every member set.</param>
    constructor Create(const pHost: TFormCheckHost);
    destructor Destroy; override;
    /// <summary>Checks the form in front and shows its page in a new tab.</summary>
    procedure CheckForm;
    /// <summary>Checks every form of the active project and shows the page in a new tab.</summary>
    procedure CheckProject;
    /// <summary>Shows how cut texts can get room: in the form in front, or in every form of the project when no form is in front.
    /// Nothing is written.</summary>
    procedure PreviewRealign;
    /// <summary>"Write these changes...": the refactoring dialog for the form or the project of the page.</summary>
    /// <param name="pPage">The page the click came from; any other than a form-realign page of this object does nothing.</param>
    /// <remarks>Returns at once; the dialog opens from the message loop, after the index is up to date. After an Apply the page is drawn again.</remarks>
    procedure WriteRealign(const pPage: string);
    /// <summary>Follows a link to a form file.</summary>
    /// <param name="pPage">The page the click came from.</param>
    /// <param name="pFile">The file of the link.</param>
    /// <param name="pLine">Its line, from 1.</param>
    /// <returns>False when it is no link of a Form Check page to a form file. True = it opens from the message loop: the form in the
    /// designer with the control of that line selected, else the line of the file.</returns>
    function ShowPlace(const pPage, pFile: string; pLine: Integer): Boolean;
  end;

/// <summary>Where a page is written: below the temporary folder, one folder per project file, one page per form and command.</summary>
/// <param name="pRequest">What the page shows.</param>
/// <returns>The full path; the folder may not exist yet. Never inside the project.</returns>
function FormPagePath(const pRequest: TFormPageRequest): string;  // dl:ok unused-public-symbol@8e69 -- REVIEWED 2026-12-27 FORM-V16: public for the tests (area v300formv16), which this index does not hold

/// <summary>The command line that writes a page.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pRequest">What the page shows.</param>
/// <param name="pOutput">The file to write.</param>
/// <returns>form-check or form-realign, every argument quoted where it needs it. It never holds --apply.</returns>
function FormPageCmdLine(const pExe: string; const pRequest: TFormPageRequest; const pOutput: string): string;  // dl:ok unused-public-symbol@cd7d -- REVIEWED 2026-12-27 FORM-V16: public for the tests (area v300formv16), which this index does not hold

/// <summary>The refactoring dialog that writes a realign plan.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pRequest">The project and the form.</param>
/// <returns>A dialog without fields that starts its preview itself and asks before it writes.</returns>
function FormRealignSpec(const pExe: string; const pRequest: TFormPageRequest): TRefactorDialogSpec;  // dl:ok unused-public-symbol@313e -- REVIEWED 2026-12-27 FORM-V16: public for the tests (area v300formv16), which this index does not hold

/// <summary>Why the forms cannot be written while others are open.</summary>
/// <param name="pChanged">The form files the run changes. One of them that is open is no reason: it is loaded again, and the dialog
/// itself refuses it while it has unsaved changes.</param>
/// <param name="pOpen">The files of the open forms.</param>
/// <param name="pLinks">The links between the forms.</param>
/// <returns>One text that names every open form that inherits from a changed one or carries a changed frame; '' = there is none.</returns>
function OpenHeirsFault(const pChanged, pOpen: TArray<string>; const pLinks: TFormLinks): string;  // dl:ok unused-public-symbol@3ef5 -- REVIEWED 2026-12-27 FORM-V16: public for the tests (area v300formv16), which this index does not hold


implementation

uses
  Winapi.Windows,
  System.Hash,
  System.IOUtils,
  Vcl.Forms,
  DRagLint.Core.Encoding,
  DragLint.Plugin.CmdQuote,
  DragLint.Plugin.GhostDfm,
  DragLint.Plugin.GraphPages,
  DragLint.Plugin.MessageLoop,
  DragLint.Plugin.OpenSourcePath,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.ReportProgress,
  DragLint.Plugin.ThemeHook;

const
  VERB_CHECK = 'form-check';
  VERB_REALIGN = 'form-realign';
  WHAT_REALIGN = 'Realign Forms';
  { the first version with both verbs }
  SINCE_VERSION = '2.10';
  OUT_DIR = 'drag-lint-reports';
  PAGE_EXT = '.html';
  PART_EXT = '.tmp';
  DFM_EXT = '.dfm';
  { form-check says nothing until its lint run over the whole project has ended }
  STALL_MS = 600000;
  LINKS_MS = 30000;
  { how long a command waits for another run that writes the index, and how often it looks }
  INDEX_WAIT_MS = 60000;
  WAIT_STEP_MS = 300;
  { the engine's lock of one index, and what it says when it finds it held }
  LOCK_EXT = '.indexing.lock';
  MSG_LOCKED = 'another index run is writing';
  MSG_PREFIX = 'drag-lint: ';
  RESOURCE_BYTE = $FF;
  BINARY_START: array[0..3] of Byte = (Ord('T'), Ord('P'), Ord('F'), Ord('0'));

function VerbOf(const pRequest: TFormPageRequest): string;
begin
  Result:= if pRequest.Realign then VERB_REALIGN else VERB_CHECK;
end;

{ What the page is about, for a title or a question. }
function SubjectOf(const pRequest: TFormPageRequest): string;
begin
  Result:= if pRequest.Form <> '' then ChangeFileExt(ExtractFileName(pRequest.Form), '') else ExtractFileName(pRequest.Project);
end;

function FormPagePath(const pRequest: TFormPageRequest): string;
begin
  Result:= TPath.Combine(TPath.Combine(TPath.GetTempPath, OUT_DIR), Format('ide-%s-%.8x',
    [TPath.GetFileNameWithoutExtension(pRequest.Project), THashFNV1a32.GetHashValue(pRequest.Project.ToLower)]));
  Result:= TPath.Combine(Result, VerbOf(pRequest) + (if pRequest.Form = '' then '' else Format('-%.8x', [THashFNV1a32.GetHashValue(pRequest.Form.ToLower)])) + PAGE_EXT);
end;

{ The project and the form as form-realign takes them. }
function RealignArgs(const pRequest: TFormPageRequest): TArray<string>;
begin
  Result:= ['--project', pRequest.Project];
  if pRequest.Form <> '' then Result:= Result + ['--form', pRequest.Form];
end;

function FormPageCmdLine(const pExe: string; const pRequest: TFormPageRequest; const pOutput: string): string;
begin
  var Args: TArray<string>:= [VerbOf(pRequest)];
  if pRequest.Realign then Args:= Args + RealignArgs(pRequest) + ['--html', '--output', pOutput]
  else
  begin
    if pRequest.Form <> '' then Args:= Args + [pRequest.Form];
    Args:= Args + ['--project', pRequest.Project, '--html', pOutput];
  end;
  for var I:= 0 to High(Args) do Args[I]:= QuoteCmdArg(Args[I]);
  Result:= QuoteCmdArgAlways(pExe) + ' ' + string.Join(' ', Args);
end;

function FormRealignSpec(const pExe: string; const pRequest: TFormPageRequest): TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.What:= WHAT_REALIGN;
  Result.Title:= 'drag-lint: Realign ' + SubjectOf(pRequest);
  Result.ExePath:= pExe;
  Result.Verb:= VERB_REALIGN;
  Result.FixedArgs:= RealignArgs(pRequest);
  Result.Notice:= 'Planning the changes ...';
  Result.PreviewOnShow:= True;
  Result.PreviewStallMs:= STALL_MS;
  Result.ApplyStallMs:= STALL_MS;
  Result.ApplyQuestion:= Format('Write the new places and sizes into %s?', [if pRequest.Form <> '' then ExtractFileName(pRequest.Form) else 'the forms of ' + SubjectOf(pRequest)]) +
    sLineBreak + sLineBreak + 'Each changed form gets a backup beside it. The command drag-lint form-realign with --undo takes the whole run back.';
end;

function IsOneOf(const pPath: string; const pPaths: TArray<string>): Boolean;
begin
  Result:= False;
  for var Path in pPaths do
    if SameText(ChangeFileExt(Path, ''), ChangeFileExt(pPath, '')) then Exit(True);
end;

function OpenHeirsFault(const pChanged, pOpen: TArray<string>; const pLinks: TFormLinks): string;
begin
  var Others: TArray<string>:= nil;
  for var Path in pOpen do
    if not IsOneOf(Path, pChanged) then Others:= Others + [Path];
  var Names: TArray<string>:= FormsToClose(pChanged, Others, pLinks);
  if Names = nil then Exit('');
  for var I:= 0 to High(Names) do Names[I]:= ChangeFileExt(ExtractFileName(Names[I]), '');
  Result:= Format('%s not run -- close these forms first: %s. ', [WHAT_REALIGN, string.Join(', ', Names)]) +
    (if pLinks.Known then 'They inherit from a changed form or carry a changed frame, and the designer could write the old places back.'
     else 'The project index is missing or older than the files, so every other open form counts; index the project to keep them open.');
end;

{ The lines as the engine counts them: those of the text form for a binary file. }
function FormFileLines(const pFile: string): TArray<string>;
begin
  var Bytes: TBytes:= TSourceFile.ReadAllBytes(pFile);
  var Binary: Boolean:= (Length(Bytes) > Length(BINARY_START)) and ((Bytes[0] = RESOURCE_BYTE) or CompareMem(@Bytes[0], @BINARY_START, Length(BINARY_START)));
  Result:= if Binary then BinaryDfmToText(Bytes).Replace(#13, '').Split([#10]) else TSourceFile.ReadUserLines(pFile);
end;

{ ---- the pages ---- }

constructor TFormCheckPages.Create(const pHost: TFormCheckHost);
begin
  inherited Create;
  FHost:= pHost;
  FRequests:= TDictionary<string, TFormPageRequest>.Create;
  FWaits:= TList<TIndexWait>.Create;
  FWaitTimer:= TTimer.Create(nil);
  FWaitTimer.Enabled:= False;
  FWaitTimer.Interval:= WAIT_STEP_MS;
  FWaitTimer.OnTimer:= WaitTick;
end;

destructor TFormCheckPages.Destroy;
begin
  FWaitTimer.Free;
  FWaits.Free;
  FRequests.Free;
  inherited Destroy;
end;

function EngineFound(const pExe: string): Boolean;
begin
  Result:= (pExe <> '') and FileExists(pExe);
  if not Result then IdeShowMessage(MSG_PREFIX + 'drag-lint.exe was not found.');
end;

{ Runs one command behind the window with the elapsed seconds. pDone comes from the message loop, and never after Cancel. }
procedure RunBehindWindow(const pRequest: TFormPageRequest; const pCmdLine: string; const pDone: TProc<Integer, string>);
begin
  var Done: TProc<Integer, string>:= pDone;
  var Form: TDragLintReportProgressForm:= TDragLintReportProgressForm.CreateRun(Application, FORM_CHECK_MENU + ': ' + SubjectOf(pRequest), pCmdLine, STALL_MS,
    procedure(pExit: Integer; const pOutput: string)
    begin
      var ExitCode: Integer:= pExit;
      var Output: string:= pOutput;
      RunInMessageLoop(procedure begin Done(ExitCode, Output); end);
    end, nil);
  ThemeForm(Form, TDragLintReportProgressForm);
  Form.Show;
end;

{ Goes on when the index is up to date. When that run fails too: the engine then names what it could not use. }
procedure TFormCheckPages.Refreshed(const pRequest: TFormPageRequest; const pNext: TProc);
var
  Wait: TIndexWait;
begin
  Wait.Request:= pRequest;
  Wait.Refresh:= FHost.Refresh(pRequest.Project);
  Wait.Next:= pNext;
  Wait.Deadline:= GetTickCount64 + INDEX_WAIT_MS;
  if Wait.Refresh.CmdLine = '' then Wait.Next() else Start(Wait);
end;

{ RAD Studio indexes after a save too, and the engine lets one run at a time write an index: the second one ends at once. }
procedure TFormCheckPages.Start(const pWait: TIndexWait);
begin
  var Wait: TIndexWait:= pWait;
  if (GetTickCount64 < Wait.Deadline) and FileExists(Wait.Refresh.Db + LOCK_EXT) then
  begin
    FWaits.Add(Wait);
    FWaitTimer.Enabled:= True;
  end
  else
    RunBehindWindow(Wait.Request, Wait.Refresh.CmdLine,
      procedure(pExit: Integer; pOutput: string)
      begin
        { another run was quicker }
        if (pExit <> 0) and pOutput.Contains(MSG_LOCKED) and (GetTickCount64 < Wait.Deadline) then Start(Wait) else Wait.Next();
      end);
end;

procedure TFormCheckPages.WaitTick(pSender: TObject);
begin
  FWaitTimer.Enabled:= False;
  var Waits: TArray<TIndexWait>:= FWaits.ToArray;
  FWaits.Clear;
  for var Wait in Waits do Start(Wait);
end;

{ The page is written under another name first: a cancelled run must not leave half a page. }
procedure TFormCheckPages.Draw(const pRequest: TFormPageRequest; pMode: TChartTabMode);
begin
  var Exe: string:= FHost.Engine();
  if not EngineFound(Exe) then Exit;
  var Request: TFormPageRequest:= pRequest;
  var Part: string:= FormPagePath(Request) + PART_EXT;
  try
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Part));
    if not System.SysUtils.DeleteFile(Part) and FileExists(Part) then RaiseLastOSError; { an old one would pass for the new page }
  except
    on E: Exception do  { no right, a file in use: nothing ran }
    begin
      IdeShowMessage(MSG_PREFIX + 'the page cannot be written: ' + E.Message);
      Exit;
    end;
  end;
  Refreshed(Request,
    procedure
    begin
      RunBehindWindow(Request, FormPageCmdLine(Exe, Request, Part), procedure(pExit: Integer; pOutput: string) begin Shown(Request, Part, pMode, pExit, pOutput); end);
    end);
end;

{ The run of Draw has ended. }
procedure TFormCheckPages.Shown(const pRequest: TFormPageRequest; const pPart: string; pMode: TChartTabMode; pExit: Integer; const pOutput: string);
begin
  var Page: string:= FormPagePath(pRequest);
  if not FileExists(pPart) then
    IdeShowMessage(MSG_PREFIX + GraphFailureMessage(VerbOf(pRequest), pExit, pOutput, SINCE_VERSION))
  else if not MoveFileEx(PChar(pPart), PChar(Page), MOVEFILE_REPLACE_EXISTING) then
    IdeShowMessage(MSG_PREFIX + 'the page could not be written to ' + Page + sLineBreak + SysErrorMessage(GetLastError))
  else
  begin
    FRequests.AddOrSetValue(Page.ToLower, pRequest);
    FHost.Show(Page, (if pRequest.Realign then 'Realign ' else FORM_CHECK_MENU + ' ') + SubjectOf(pRequest), pMode);
  end;
end;

{ One form, or all of the active project for ''. }
procedure TFormCheckPages.DrawForms(const pForm: string; pRealign: Boolean);
begin
  var Request: TFormPageRequest;
  Request.Form:= pForm;
  Request.Realign:= pRealign;
  Request.Project:= FHost.Project(pForm);
  if Request.Project = '' then
    IdeShowMessage(MSG_PREFIX + FORM_CHECK_MENU + ' reads the forms of a project. Open the project first.')
  else if (pForm = '') or FHost.SaveFirst(pForm) then Draw(Request, ctmNew);
end;

procedure TFormCheckPages.CheckForm;
begin
  var Form: string:= FHost.CurrentForm();
  if Form = '' then
    IdeShowMessage(MSG_PREFIX + 'Select a form or its unit in the editor first. A new form must have been saved once.')
  else DrawForms(Form, False);
end;

procedure TFormCheckPages.CheckProject;
begin
  DrawForms('', False);
end;

procedure TFormCheckPages.PreviewRealign;
begin
  DrawForms(FHost.CurrentForm(), True);
end;

function TFormCheckPages.ShowPlace(const pPage, pFile: string; pLine: Integer): Boolean;
var
  Reason: string;
begin
  Result:= FRequests.ContainsKey(pPage.ToLower) and SameText(ExtractFileExt(pFile), DFM_EXT) and IsOpenableSourcePath(pFile, Reason) and FileExists(pFile);
  if not Result then Exit;
  var FileName: string:= pFile;
  var Line: Integer:= pLine;
  RunInMessageLoop(
    procedure
    begin
      if not FHost.ShowForm(FileName, ComponentAtLine(FormFileLines(FileName), Line)) then FHost.ShowText(FileName, Line);
    end);
end;

{ '' when no open form stands in the way. The index is read only when another form is open. }
function TFormCheckPages.OpenFormsFault(const pExe, pProject: string; const pFiles: TArray<string>): string;
var
  Output: string;
begin
  var Open: TArray<string>:= FHost.OpenForms();
  if OpenHeirsFault(pFiles, Open, Default(TFormLinks)) = '' then Exit('');
  var Links: TFormLinks:= Default(TFormLinks);
  var Db: string:= FHost.Index(pProject);
  if (Db <> '') and FileExists(Db) then
  begin
    var ExitCode: Integer:= RunCaptureStdout(FormLinksCmdLine(pExe, Db), Output, LINKS_MS);
    Links:= ParseFormLinks(ExitCode, Output);
  end;
  Result:= OpenHeirsFault(pFiles, Open, Links);
end;

procedure TFormCheckPages.WriteRealign(const pPage: string);
var
  Request: TFormPageRequest;
begin
  if not FRequests.TryGetValue(pPage.ToLower, Request) or not Request.Realign then Exit;
  RunInMessageLoop(procedure begin Refreshed(Request, procedure begin WriteForms(Request); end); end);
end;

procedure TFormCheckPages.WriteForms(const pRequest: TFormPageRequest);
begin
  var Exe: string:= FHost.Engine();
  if FWriting or not EngineFound(Exe) then Exit;
  var Applied: Boolean;
  var Project: string:= pRequest.Project;
  FWriting:= True;
  try
    var Spec: TRefactorDialogSpec:= FormRealignSpec(Exe, pRequest);
    Spec.ApplyRefusal:=
      function(const pFiles: TArray<string>): string
      begin
        Result:= OpenFormsFault(Exe, Project, pFiles);
      end;
    Applied:= FHost.Preview(Spec);
  finally
    FWriting:= False;
  end;
  if Applied then Draw(pRequest, ctmCurrent);
end;

end.