unit DragLint.Plugin.FontReport;

{ drag-lint 2.9 -- lane FONTIDE29: the font pages inside RAD Studio. drag-lint > Reports > Fonts of the project shows the page of
  `font-report`. "Replace this font..." in that page asks for the new font and shows the page of `font-replace`, with a box per
  place. "Replace selected" there opens the refactoring dialog: preview, check for unsaved editors, question, write.

  A page only says which font and which places. The project and the fonts are those of the command that drew the page, so a page of
  one project never changes another one that was opened since. The engine refuses ids of an old plan.

  No ToolsAPI here: DLTester runs all of it in a window of its own (area v290fontide29). The IDE part is
  DragLint.Plugin.FontReportIde. }

interface

uses
  System.Classes,
  System.SysUtils,
  System.Generics.Collections,
  Vcl.Forms,
  Vcl.StdCtrls,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>The caption of the entry under drag-lint > Reports.</summary>
  FONT_REPORT_CAPTION = 'Fonts of the project';
  /// <summary>The caption of the entry for the components under drag-lint > Reports.</summary>
  COMPONENT_REPORT_CAPTION = 'Components of the project';
  /// <summary>The caption of the entry for what runs before Application.Run under drag-lint > Reports.</summary>
  PROGRAM_START_CAPTION = 'Program start';
  /// <summary>The caption of the entry for what runs after Application.Run under drag-lint > Reports.</summary>
  PROGRAM_END_CAPTION = 'Program end';
  /// <summary>The most characters Windows keeps of a font name.</summary>
  FONT_NAME_MAX = 31;

type
  /// <summary>What a font page was drawn for.</summary>
  TFontPageRequest = record
    /// <summary>The project file.</summary>
    Project: string;
    /// <summary>True for the page that lists the component classes; the font fields are empty then.</summary>
    Components: Boolean;
    /// <summary>'start' or 'end' for the page of what the program runs then; '' for the other pages.</summary>
    ProgramSide: string;
    /// <summary>The font to replace; '' for the page that lists the fonts.</summary>
    FromFont: string;
    /// <summary>The new font.</summary>
    ToFont: string;
    /// <summary>The sizes that change too, '8=9,10=10'; '' = every size stays.</summary>
    SizeMap: string;
  end;

  /// <summary>Shows a page.</summary>
  /// <param name="pPage">The .html file.</param>
  /// <param name="pTitle">The tab title.</param>
  /// <param name="pMode">A new tab, or the tab on screen.</param>
  TFontPageShow = reference to procedure(const pPage, pTitle: string; pMode: TChartTabMode);
  /// <summary>Shows the refactoring dialog until the user closes it.</summary>
  /// <param name="pSpec">The dialog.</param>
  /// <returns>True when an Apply ran, whatever its exit code.</returns>
  TFontPagePreview = reference to function(const pSpec: TRefactorDialogSpec): Boolean;

  /// <summary>What the font pages need from the program they run in.</summary>
  TFontPageHost = record
    /// <summary>Answers the full path of drag-lint.exe; '' = not found.</summary>
    Engine: TFunc<string>;
    /// <summary>Answers the active project file; '' = none is open.</summary>
    Project: TFunc<string>;
    /// <summary>Shows a page.</summary>
    Show: TFontPageShow;
    /// <summary>Shows the refactoring dialog.</summary>
    Preview: TFontPagePreview;
    /// <summary>Answers the files of the forms that are open in the designer, changed or not.</summary>
    OpenForms: TFunc<TArray<string>>;
    /// <summary>Answers the index of a project file; '' = none.</summary>
    Index: TFunc<string, string>;
    /// <summary>Shows the form of a form file in the designer and selects a component; False = it cannot. May be nil.</summary>
    ShowForm: TFunc<string, string, Boolean>;
  end;

  /// <summary>The font pages of one program: draws them and answers their buttons.</summary>
  /// <remarks>Main thread only. It must live as long as a run it started, that is until its program ends.</remarks>
  TFontPages = class
  strict private
    FHost: TFontPageHost;
    FRequests: TDictionary<string, TFontPageRequest>;  { page in lower case -> what it shows }
    FAsking: Boolean;  { a dialog is open; the page in the window below still answers clicks }
    function EngineFound(out pExe: string): Boolean;
    function ProjectFound(const pCaption: string; out pRequest: TFontPageRequest): Boolean;
    procedure Draw(const pVerb, pPage, pTitle: string; const pRequest: TFontPageRequest; pMode: TChartTabMode);
    procedure DrawPlaces(const pRequest: TFontPageRequest; pMode: TChartTabMode);
    function OpenFormsFault(const pExe, pProject: string; const pFiles: TArray<string>): string;
  public
    /// <summary>Remembers what the program offers; nothing runs yet.</summary>
    /// <param name="pHost">Every member set.</param>
    constructor Create(const pHost: TFontPageHost);
    destructor Destroy; override;
    /// <summary>Lists the fonts of the active project in a new tab.</summary>
    procedure ShowReport;
    /// <summary>Lists the component classes on the forms of the active project in a new tab.</summary>
    procedure ShowComponents;
    /// <summary>Lists what the active program runs before Application.Run, or after it returns, in a new tab.</summary>
    /// <param name="pSide">'start' or 'end'.</param>
    /// <remarks>The page of the other side is written beside it; the two link to each other.</remarks>
    procedure ShowRunOrder(const pSide: string);
    /// <summary>Asks for the new font, then shows the places in a new tab.</summary>
    /// <param name="pPage">The font-report page the click came from.</param>
    /// <param name="pFont">The font to replace.</param>
    procedure ChooseFont(const pPage, pFont: string);
    /// <summary>Shows the change of the ticked places; the dialog writes it when the user says so.</summary>
    /// <param name="pPage">The font-replace page the click came from.</param>
    /// <param name="pPlan">The plan it shows.</param>
    /// <param name="pIds">The ids of the ticked places.</param>
    /// <remarks>After an Apply the page is drawn again, with the places that are left.</remarks>
    procedure ReplaceSelected(const pPage, pPlan: string; const pIds: TArray<string>);
    /// <summary>Follows a link to a form file: the form opens in the designer, the component of that line is selected.</summary>
    /// <param name="pPage">The page the click came from.</param>
    /// <param name="pFile">The file of the link.</param>
    /// <param name="pLine">Its line, from 1.</param>
    /// <returns>False when the link is no such one, or the form cannot be shown: the caller opens the file as text.</returns>
    function ShowPlace(const pPage, pFile: string; pLine: Integer): Boolean;
  end;

  /// <summary>Asks for the new font and, if wanted, for other sizes.</summary>
  TFontChoiceForm = class(TForm)
  strict private
    FFrom: string;
    FNewFont: TComboBox;
    FSizes: TEdit;
    FFault: TLabel;
    function AddText(const pText: string; pTop: Integer): TLabel;
    function AddButton(const pCaption: string; pRight, pTop: Integer): TButton;
    procedure ShowPlacesClick(pSender: TObject);
  public
    /// <summary>Builds the window, themed; it is not shown.</summary>
    /// <param name="pProject">The project file.</param>
    /// <param name="pFont">The font to replace.</param>
    /// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
    constructor CreateFor(const pProject, pFont: string; pPPI: Integer = 0);
    /// <summary>The list with the new font; any name can be typed.</summary>
    property NewFont: TComboBox read FNewFont;
    /// <summary>The sizes that change too.</summary>
    property Sizes: TEdit read FSizes;
  end;

/// <summary>Where a page is written: below the temporary folder, one folder per project file, one page per pair of fonts and sizes.</summary>
/// <param name="pRequest">What the page shows.</param>
/// <returns>The full path; the folder may not exist yet. Never inside the project.</returns>
function FontPagePath(const pRequest: TFontPageRequest): string;  // dl:ok unused-public-symbol@821f -- REVIEWED 2026-12-25 FONTIDE29: public for the tests (area v290fontide29), which this index does not hold

/// <summary>The command line that writes a page.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pRequest">component-report for the components, font-report when it names no font, else font-replace.</param>
/// <param name="pOutput">The file to write.</param>
/// <returns>Every argument quoted where it needs it.</returns>
function FontPageCmdLine(const pExe: string; const pRequest: TFontPageRequest; const pOutput: string): string;  // dl:ok unused-public-symbol@e1b0 -- REVIEWED 2026-12-25 FONTIDE29: public for the tests (area v290fontide29), which this index does not hold

/// <summary>The refactoring dialog for chosen places.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pRequest">Project, fonts and sizes.</param>
/// <param name="pSelectFile">The file with the plan and the ids (FontSelectionText).</param>
/// <param name="pPlaces">The number of places, for the question.</param>
/// <returns>A dialog without fields that starts its preview itself and asks before it writes.</returns>
function FontReplaceSpec(const pExe: string; const pRequest: TFontPageRequest; const pSelectFile: string; pPlaces: Integer): TRefactorDialogSpec;  // dl:ok unused-public-symbol@c43f -- REVIEWED 2026-12-25 FONTIDE29: public for the tests (area v290fontide29), which this index does not hold

/// <summary>The component a line of a form file belongs to.</summary>
/// <param name="pLines">The lines of the file as text.</param>
/// <param name="pLine">The line, from 1.</param>
/// <returns>Its name; '' for a line outside and for a component without a name.</returns>
function ComponentAtLine(const pLines: TArray<string>; pLine: Integer): string;  // dl:ok unused-public-symbol@37cd -- REVIEWED 2026-12-26 W4-1: public for the tests (area v290w41), which this index does not hold

/// <summary>What is wrong with the answer of the font question.</summary>
/// <param name="pFrom">The font to replace.</param>
/// <param name="pTo">The new font.</param>
/// <param name="pSizes">The sizes as typed.</param>
/// <returns>One sentence; '' = it can be used.</returns>
function FontChoiceFault(const pFrom, pTo, pSizes: string): string;  // dl:ok unused-public-symbol@68b8 -- REVIEWED 2026-12-25 FONTIDE29: public for the tests (area v290fontide29), which this index does not hold

implementation

uses
  DragLint.Plugin.HintText,
  Winapi.Windows,
  System.Hash,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.UITypes,
  Vcl.Controls,
  Vcl.Graphics,
  DRagLint.Core.Encoding,
  DragLint.Plugin.CmdQuote,
  DragLint.Plugin.FormDeps,
  DragLint.Plugin.GraphPages,
  DragLint.Plugin.OpenSourcePath,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.ReportProgress,
  DragLint.Plugin.ThemeHook,
  DragLint.Plugin.WindowFit;

const
  VERB_REPORT = 'font-report';
  VERB_REPLACE = 'font-replace';
  VERB_COMPONENTS = 'component-report';
  WHAT_REPLACE = 'Replace Font';
  { the first version with both verbs }
  SINCE_VERSION = '2.8';
  SINCE_COMPONENTS = '2.11';
  SINCE_RUN_ORDER = '2.14';
  VERB_RUN_ORDER = 'run-order';
  SIDE_START = 'start';
  SIDE_END = 'end';
  PART_DIR = 'part';
  OUT_DIR = 'drag-lint-reports';
  PAGE_EXT = '.html';
  PART_EXT = '.tmp';
  SELECT_EXT = '.selected.txt';
  STALL_MS = 180000;
  LINKS_MS = 30000;
  MSG_PREFIX = 'drag-lint: ';
  SIZES_PATTERN = '^\s*\d+\s*=\s*\d+\s*(,\s*\d+\s*=\s*\d+\s*)*$';
  { the font question, in pixels at 96 dpi }
  FORM_WIDTH = 440;
  MARGIN = 12;
  GAP = 6;
  BUTTON_MIN = 90;
  BUTTON_HEIGHT = 25;
  LINE_EXTRA = 4;

function FontPagePath(const pRequest: TFontPageRequest): string;
begin
  Result:= TPath.Combine(TPath.Combine(TPath.GetTempPath, OUT_DIR), Format('ide-%s-%.8x',
    [TPath.GetFileNameWithoutExtension(pRequest.Project), THashFNV1a32.GetHashValue(pRequest.Project.ToLower)]));
  if pRequest.ProgramSide <> '' then Exit(TPath.Combine(Result, 'program-' + pRequest.ProgramSide + PAGE_EXT));
  Result:= TPath.Combine(Result, (if pRequest.Components then 'components' else if pRequest.FromFont = '' then 'fonts' else Format('font-replace-%.8x',
    [THashFNV1a32.GetHashValue(pRequest.FromFont + #10 + pRequest.ToFont + #10 + pRequest.SizeMap)])) + PAGE_EXT);
end;

{ The arguments that say what is replaced where, as every font-replace command of one page has them. }
function ReplaceArgs(const pRequest: TFontPageRequest): TArray<string>;
begin
  Result:= ['--project', pRequest.Project, '--from', pRequest.FromFont, '--to', pRequest.ToFont];
  if pRequest.SizeMap <> '' then Result:= Result + ['--size-map', pRequest.SizeMap];
end;

{ The page that run-order writes beside the page it was asked for. }
function OtherSidePage(const pPage, pSide: string): string;
begin
  Result:= ChangeFileExt(pPage, '') + '-' + (if pSide = SIDE_START then SIDE_END else SIDE_START) + PAGE_EXT;
end;

{ Where the engine writes. The two pages of run-order name each other, so they get their names at once, in a folder of their own. }
function PartOf(const pPage: string; const pRequest: TFontPageRequest): string;
begin
  Result:= if pRequest.ProgramSide = '' then pPage + PART_EXT
    else TPath.Combine(TPath.Combine(TPath.GetDirectoryName(pPage), PART_DIR), TPath.GetFileName(pPage));
end;

function FontPageCmdLine(const pExe: string; const pRequest: TFontPageRequest; const pOutput: string): string;
begin
  { no conditional expression here: with array constructors in it dcc64 37.0 ends with F2084 }
  var Args: TArray<string>:= [VERB_REPORT, '--project', pRequest.Project];
  if pRequest.Components then Args[0]:= VERB_COMPONENTS
  else if pRequest.ProgramSide <> '' then Args:= [VERB_RUN_ORDER, pRequest.ProgramSide, '--project', pRequest.Project]
  else if pRequest.FromFont <> '' then Args:= [VERB_REPLACE] + ReplaceArgs(pRequest);
  Args:= Args + ['--html', '--output', pOutput];
  for var I:= 0 to High(Args) do Args[I]:= QuoteCmdArg(Args[I]);
  Result:= QuoteCmdArgAlways(pExe) + ' ' + string.Join(' ', Args);
end;

function FontReplaceSpec(const pExe: string; const pRequest: TFontPageRequest; const pSelectFile: string; pPlaces: Integer): TRefactorDialogSpec;
begin
  var Places: string:= if pPlaces = 1 then '1 place' else Format('%d places', [pPlaces]);
  Result:= Default(TRefactorDialogSpec);
  Result.What:= WHAT_REPLACE;
  Result.Title:= Format('drag-lint: Replace Font %s by %s', [pRequest.FromFont, pRequest.ToFont]);
  Result.ExePath:= pExe;
  Result.Verb:= VERB_REPLACE;
  Result.FixedArgs:= ReplaceArgs(pRequest) + ['--select', pSelectFile];
  Result.Notice:= 'Reading the places ...';
  Result.PreviewOnShow:= True;
  Result.ApplyQuestion:= Format('Replace the font %s by %s at %s of %s?', [pRequest.FromFont, pRequest.ToFont, Places, ExtractFileName(pRequest.Project)]) +
    sLineBreak + sLineBreak + (if pRequest.SizeMap = '' then 'Every size stays.' else 'Sizes that change: ' + pRequest.SizeMap + '.') +
    ' Each changed file gets a backup beside it.';
end;

function FontChoiceFault(const pFrom, pTo, pSizes: string): string;
begin
  if pTo.Trim = '' then Result:= 'Name the new font.'
  else if pTo.Trim = pFrom then Result:= 'The new font is the same as the old one.'
  else if pTo.Trim.Length > FONT_NAME_MAX then Result:= Format('A font name has at most %d characters.', [FONT_NAME_MAX])
  else if (pSizes.Trim <> '') and not TRegEx.IsMatch(pSizes, SIZES_PATTERN) then Result:= 'Write sizes as old=new, for example 8=9,10=10.'
  else Result:= '';
end;

{ ---- the pages ---- }

constructor TFontPages.Create(const pHost: TFontPageHost);
begin
  inherited Create;
  FHost:= pHost;
  FRequests:= TDictionary<string, TFontPageRequest>.Create;
end;

destructor TFontPages.Destroy;
begin
  FRequests.Free;
  inherited Destroy;
end;

function TFontPages.EngineFound(out pExe: string): Boolean;
begin
  pExe:= FHost.Engine();
  Result:= (pExe <> '') and FileExists(pExe);
  if not Result then IdeShowMessage(MSG_PREFIX + 'drag-lint.exe was not found.');
end;

function SinceOf(const pRequest: TFontPageRequest): string;
begin
  Result:= if pRequest.Components then SINCE_COMPONENTS else if pRequest.ProgramSide <> '' then SINCE_RUN_ORDER else SINCE_VERSION;
end;

{ The other page of run-order goes first: the page that is shown then has a link that works. False = GetLastError says why. }
function PageMoved(const pPart, pPage: string; const pRequest: TFontPageRequest): Boolean;
begin
  Result:= (pRequest.ProgramSide = '') or MoveFileEx(PChar(OtherSidePage(pPart, pRequest.ProgramSide)), PChar(OtherSidePage(pPage, pRequest.ProgramSide)),
    MOVEFILE_REPLACE_EXISTING);
  if Result then Result:= MoveFileEx(PChar(pPart), PChar(pPage), MOVEFILE_REPLACE_EXISTING);
end;

{ The page is written under another name first: a cancelled run must not leave half a page. A plan that cannot be applied ends with
  exit 2 and still has its page, which says why; so the file is asked, not the exit code. }
procedure TFontPages.Draw(const pVerb, pPage, pTitle: string; const pRequest: TFontPageRequest; pMode: TChartTabMode);
var
  Exe: string;
begin
  if not EngineFound(Exe) then Exit;
  var Request: TFontPageRequest:= pRequest;
  var Page: string:= pPage;
  var Title: string:= pTitle;
  var Verb: string:= pVerb;
  var Part: string:= PartOf(Page, Request);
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
  var Form: TDragLintReportProgressForm:= TDragLintReportProgressForm.CreateRun(Application, Title, FontPageCmdLine(Exe, Request, Part), STALL_MS,
    procedure(pExit: Integer; const pOutput: string)
    begin
      if not FileExists(Part) then
        IdeShowMessage(MSG_PREFIX + GraphFailureMessage(Verb, pExit, pOutput, SinceOf(Request)))
      else if not PageMoved(Part, Page, Request) then
        IdeShowMessage(MSG_PREFIX + 'the page could not be written to ' + Page + sLineBreak + SysErrorMessage(GetLastError))
      else
      begin
        FRequests.AddOrSetValue(Page.ToLower, Request);
        FHost.Show(Page, Title, pMode);
      end;
    end, nil);
  ThemeForm(Form, TDragLintReportProgressForm);
  Form.Show;
end;

function ComponentAtLine(const pLines: TArray<string>; pLine: Integer): string;
begin
  Result:= '';
  if (pLine < 1) or (pLine > Length(pLines)) then Exit;
  var Header: TRegEx:= TRegEx.Create('^(?:object|inherited|inline)\s+(?:(\w+)\s*:\s*)?\w');
  var Limit: Integer:= MaxInt; { the header stands further left than its properties }
  for var I: Integer:= pLine - 1 downto 0 do
  begin
    var Text: string:= pLines[I].TrimLeft;
    var Indent: Integer:= pLines[I].Length - Text.Length;
    if (Text = '') or (Indent >= Limit) then Continue;
    var Found: TMatch:= Header.Match(Text);
    if Found.Success then Exit(if Found.Groups.Count > 1 then Found.Groups[1].Value else '');
    if I = pLine - 1 then Limit:= Indent;
  end;
end;

function TFontPages.ShowPlace(const pPage, pFile: string; pLine: Integer): Boolean;
var
  Reason: string;
begin
  Result:= Assigned(FHost.ShowForm) and FRequests.ContainsKey(pPage.ToLower) and MatchText(ExtractFileExt(pFile), ['.dfm', '.fmx'])
    and IsOpenableSourcePath(pFile, Reason) and FileExists(pFile);
  if Result then Result:= FHost.ShowForm(pFile, ComponentAtLine(TSourceFile.ReadUserLines(pFile), pLine));
end;

procedure TFontPages.DrawPlaces(const pRequest: TFontPageRequest; pMode: TChartTabMode);
begin
  Draw(VERB_REPLACE, FontPagePath(pRequest), Format('%s to %s', [pRequest.FromFont, pRequest.ToFont]), pRequest, pMode);
end;

{ False without a project; the user is told. }
function TFontPages.ProjectFound(const pCaption: string; out pRequest: TFontPageRequest): Boolean;
begin
  pRequest:= Default(TFontPageRequest);
  pRequest.Project:= FHost.Project();
  Result:= pRequest.Project <> '';
  if not Result then IdeShowMessage(MSG_PREFIX + pCaption + ' reads the files of the active project. Open a project first.');
end;

procedure TFontPages.ShowReport;
var
  Request: TFontPageRequest;
begin
  if ProjectFound(FONT_REPORT_CAPTION, Request) then
    Draw(VERB_REPORT, FontPagePath(Request), 'Fonts of ' + ExtractFileName(Request.Project), Request, ctmNew);
end;

procedure TFontPages.ShowComponents;
var
  Request: TFontPageRequest;
begin
  if not ProjectFound(COMPONENT_REPORT_CAPTION, Request) then Exit;
  Request.Components:= True;
  Draw(VERB_COMPONENTS, FontPagePath(Request), 'Components of ' + ExtractFileName(Request.Project), Request, ctmNew);
end;

procedure TFontPages.ShowRunOrder(const pSide: string);
var
  Request: TFontPageRequest;
begin
  var Caption: string:= if pSide = SIDE_START then PROGRAM_START_CAPTION else PROGRAM_END_CAPTION;
  if not ProjectFound(Caption, Request) then Exit;
  Request.ProgramSide:= pSide;
  Draw(VERB_RUN_ORDER, FontPagePath(Request), Caption + ' of ' + ExtractFileName(Request.Project), Request, ctmNew);
end;

procedure TFontPages.ChooseFont(const pPage, pFont: string);
var
  Request: TFontPageRequest;
begin
  if FAsking or not FRequests.TryGetValue(pPage.ToLower, Request) then Exit;
  FAsking:= True;
  try
    var Dialog: TFontChoiceForm:= TFontChoiceForm.CreateFor(Request.Project, pFont);
    try
      if Dialog.ShowModal <> mrOk then Exit;
      Request.FromFont:= pFont;
      Request.ToFont:= string(Dialog.NewFont.Text).Trim;
      Request.SizeMap:= string(Dialog.Sizes.Text).Replace(' ', '');
    finally
      Dialog.Free;
    end;
  finally
    FAsking:= False;
  end;
  DrawPlaces(Request, ctmNew);
end;

{ '' when no open form stands in the way. The index is read only when a form is open. }
function TFontPages.OpenFormsFault(const pExe, pProject: string; const pFiles: TArray<string>): string;
var
  Output: string;
begin
  var Open: TArray<string>:= FHost.OpenForms();
  if Length(Open) = 0 then Exit('');
  var Links: TFormLinks:= Default(TFormLinks);
  var Db: string:= FHost.Index(pProject);
  if (Db <> '') and FileExists(Db) then
  begin
    var ExitCode: Integer:= RunCaptureStdout(FormLinksCmdLine(pExe, Db), Output, LINKS_MS);
    Links:= ParseFormLinks(ExitCode, Output);
  end;
  Result:= OpenFormsRefusal(WHAT_REPLACE, FormsToClose(pFiles, Open, Links), Links.Known);
end;

procedure TFontPages.ReplaceSelected(const pPage, pPlan: string; const pIds: TArray<string>);
var
  Request: TFontPageRequest;
  Exe: string;
  Applied: Boolean;
begin
  if FAsking or not FRequests.TryGetValue(pPage.ToLower, Request) or (Request.FromFont = '') or not EngineFound(Exe) then Exit;
  var SelectFile: string:= ChangeFileExt(pPage, SELECT_EXT);
  try
    TFile.WriteAllBytes(SelectFile, TEncoding.UTF8.GetBytes('# plan ' + pPlan + sLineBreak + string.Join(sLineBreak, pIds) + sLineBreak));
  except
    on E: Exception do  { disk full, no right: nothing ran }
    begin
      IdeShowMessage(MSG_PREFIX + 'nothing replaced, the selection could not be written: ' + E.Message);
      Exit;
    end;
  end;
  FAsking:= True;
  try
    var Spec: TRefactorDialogSpec:= FontReplaceSpec(Exe, Request, SelectFile, Length(pIds));
    Spec.ApplyRefusal:=
      function(const pFiles: TArray<string>): string
      begin
        Result:= OpenFormsFault(Exe, Request.Project, pFiles);
      end;
    Applied:= FHost.Preview(Spec);
  finally
    FAsking:= False;
  end;
  if Applied then DrawPlaces(Request, ctmCurrent);
end;

{ ---- the question for the new font ---- }

constructor TFontChoiceForm.CreateFor(const pProject, pFont: string; pPPI: Integer);
begin
  inherited CreateScaledNew(nil, pPPI);
  FFrom:= pFont;
  Caption:= 'drag-lint: Replace Font';
  BorderStyle:= bsDialog;
  Position:= poScreenCenter;
  ThemeUiFont(Font, if pPPI > 0 then pPPI else CurrentPPI); { before the layout: the rows follow the font }
  ClientWidth:= ScaleValue(FORM_WIDTH);
  var Left: Integer:= ScaleValue(MARGIN);
  var Inner: Integer:= ClientWidth - 2 * Left;
  var Lbl: TLabel:= AddText(Format('Replace the font %s in the forms and the code of %s. The next page shows every place; nothing is written yet.',
    [pFont, ExtractFileName(pProject)]), Left);
  Lbl:= AddText('&New font', Lbl.Top + Lbl.Height + Left);
  FNewFont:= TComboBox.Create(Self);
  FNewFont.Name:= 'cboNewFont';
  FNewFont.Parent:= Self;
  FNewFont.SetBounds(Left, Lbl.Top + Lbl.Height + ScaleValue(LINE_EXTRA), Inner, FNewFont.Height);
  FNewFont.Text:= '';
  FNewFont.HandleNeeded; { a combo box gets its height from its window }
  for var Known in Screen.Fonts do
    if not Known.StartsWith('@') then FNewFont.Items.Add(Known); { '@' = the same font for vertical text }
  Lbl.FocusControl:= FNewFont;
  Lbl:= AddText('&Sizes that change, in points (empty: every size stays)', FNewFont.Top + FNewFont.Height + Left);
  FSizes:= TEdit.Create(Self);
  FSizes.Name:= 'edtSizes';
  FSizes.Text:= '';
  SetReadableHint(FSizes, 'old=new, for example 8=9,10=10');
  FSizes.Parent:= Self;
  FSizes.SetBounds(Left, Lbl.Top + Lbl.Height + ScaleValue(LINE_EXTRA), Inner, FitHeight(FSizes, BUTTON_HEIGHT - LINE_EXTRA, LINE_EXTRA * 2));
  Lbl.FocusControl:= FSizes;
  FFault:= AddText('Wg', FSizes.Top + FSizes.Height + ScaleValue(GAP)); { keeps the room of one line }
  var Top: Integer:= FFault.Top + FFault.Height + ScaleValue(GAP);
  FFault.Caption:= '';
  var Cancel: TButton:= AddButton('Cancel', ClientWidth - Left, Top);
  Cancel.Name:= 'btnFontCancel';
  Cancel.Caption:= 'Cancel';
  Cancel.ModalResult:= mrCancel;
  Cancel.Cancel:= True;
  var Ok: TButton:= AddButton('Show places', Cancel.Left - ScaleValue(GAP), Top);
  Ok.Name:= 'btnFontShow';
  Ok.Caption:= 'Show places';
  Ok.Default:= True;
  Ok.OnClick:= ShowPlacesClick;
  Ok.TabOrder:= Cancel.TabOrder;
  ClientHeight:= Top + Ok.Height + Left;
  ActiveControl:= FNewFont;
  ThemeForm(Self, TFontChoiceForm);
  { after the theme, which gives every label its own text colour }
  FFault.StyleElements:= FFault.StyleElements - [seFont];
  FFault.Font.Color:= ThemeStatusColor(clMaroon);
end;

{ A text over the whole width; long ones wrap. The size stays when the text changes later: an empty label that sizes itself has no width. }
function TFontChoiceForm.AddText(const pText: string; pTop: Integer): TLabel;
begin
  Result:= TLabel.Create(Self);
  Result.Parent:= Self;
  Result.Caption:= pText;
  Result.SetBounds(ScaleValue(MARGIN), pTop, ClientWidth - 2 * ScaleValue(MARGIN), Result.Height);
  { stays AutoSize: the lines of a font grow more than the scale when the window goes to another monitor }
  Result.Constraints.MinWidth:= ClientWidth - 2 * ScaleValue(MARGIN);
  Result.WordWrap:= True;
end;

function TFontChoiceForm.AddButton(const pCaption: string; pRight, pTop: Integer): TButton;
begin
  Result:= TButton.Create(Self);
  Result.Parent:= Self;
  Result.Width:= FitWidth(Result, [pCaption], BUTTON_MIN, BUTTON_EXTRA);
  Result.Height:= FitHeight(Result, BUTTON_HEIGHT, GAP);
  Result.Left:= pRight - Result.Width;
  Result.Top:= pTop;
end;

procedure TFontChoiceForm.ShowPlacesClick(pSender: TObject);
begin
  FFault.Caption:= FontChoiceFault(FFrom, FNewFont.Text, FSizes.Text);
  if FFault.Caption = '' then ModalResult:= mrOk;
end;

end.
