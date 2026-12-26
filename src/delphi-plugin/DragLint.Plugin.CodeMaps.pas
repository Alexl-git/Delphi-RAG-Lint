unit DragLint.Plugin.CodeMaps;

{ drag-lint 2.9 -- the code maps inside RAD Studio: drag-lint > Reports > Maps of the project lists the maps beside the index of the
  active project; a map opens in the same tab, and each click in it runs one `codemap edit` and shows the page it wrote.

  No ToolsAPI here: DLTester runs all of it in a window of its own (area v290savedmap29). The IDE part is DragLint.Plugin.CodeMapsIde. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.CliAsync;

const
  /// <summary>The caption of the entry under drag-lint > Reports.</summary>
  CODE_MAPS_CAPTION = 'Maps of the project';

type
  /// <summary>Shows a page.</summary>
  /// <param name="pPage">The .html file.</param>
  /// <param name="pTitle">The tab title.</param>
  /// <param name="pMode">A new tab, or the tab on screen.</param>
  TCodeMapShow = reference to procedure(const pPage, pTitle: string; pMode: TChartTabMode);

  /// <summary>What the pages about maps need from the program they run in.</summary>
  TCodeMapHost = record
    /// <summary>Answers the full path of drag-lint.exe; '' = not found.</summary>
    Engine: TFunc<string>;
    /// <summary>Answers the index of the active project; '' = there is none.</summary>
    Index: TFunc<string>;
    /// <summary>Shows a page.</summary>
    Show: TCodeMapShow;
  end;

  /// <summary>The pages about maps of one program: draws them and answers their clicks.</summary>
  /// <remarks>Main thread only. Freeing it abandons a run; its page is then not shown.</remarks>
  TCodeMapPages = class
  strict private
    FHost: TCodeMapHost;
    FRun: TCliRunSlot;
    FDrawn: TDictionary<string, TArray<string>>;  { page in lower case -> the command that draws it }
    procedure Draw(const pArgs: TArray<string>; pMode: TChartTabMode);
    procedure Arrived(const pArgs: TArray<string>; const pPart, pPage: string; pMode: TChartTabMode; pExit: Integer; const pOutput: string);
  public
    /// <summary>Remembers what the program offers; nothing runs yet.</summary>
    /// <param name="pHost">Every member set.</param>
    constructor Create(const pHost: TCodeMapHost);
    destructor Destroy; override;
    /// <summary>Lists the maps of the active project in a new tab.</summary>
    procedure ShowList;
    /// <summary>Does what a click in a page asks for.</summary>
    /// <param name="pPage">The page on screen.</param>
    /// <param name="pEvent">The click. It comes from another process; a click that does not fit the page does nothing.</param>
    /// <remarks>A click while another one is worked on is dropped.</remarks>
    procedure Click(const pPage: string; const pEvent: TChartEvent);
  end;

implementation

uses
  Winapi.Windows,
  System.Hash,
  System.IOUtils,
  DRagLint.CodeMap.Steps,
  DragLint.Plugin.CmdQuote,
  DragLint.Plugin.GraphPages,
  DragLint.Plugin.ThemeHook;

const
  VERB = 'codemap';
  SINCE_VERSION = '2.9';
  OUT_DIR = 'drag-lint-reports';
  PART_EXT = '.tmp';
  MSG_PREFIX = 'drag-lint: ';
  FLAG_DB = '--db';

constructor TCodeMapPages.Create(const pHost: TCodeMapHost);
begin
  inherited Create;
  FHost:= pHost;
  FRun:= TCliRunSlot.Create;
  FDrawn:= TDictionary<string, TArray<string>>.Create;
end;

destructor TCodeMapPages.Destroy;
begin
  FRun.Free;
  FDrawn.Free;
  inherited Destroy;
end;

{ A folder per index, below the temporary folder. pArgs ends with --db and the index. }
function PagePath(const pArgs: TArray<string>): string;
begin
  Result:= TPath.Combine(TPath.Combine(TPath.GetTempPath, OUT_DIR), Format('ide-maps-%.8x', [THashFNV1a32.GetHashValue(pArgs[High(pArgs)].ToLower)]));
  Result:= TPath.Combine(Result, CodeMapPageFile(pArgs));
end;

{ The page is written under another name first: a run that failed must not pass for a page. }
procedure TCodeMapPages.Draw(const pArgs: TArray<string>; pMode: TChartTabMode);
begin
  if FRun.Running then Exit;
  var Exe: string:= FHost.Engine();
  if (Exe = '') or not FileExists(Exe) then
  begin
    IdeShowMessage(MSG_PREFIX + 'drag-lint.exe was not found.');
    Exit;
  end;
  var Args: TArray<string>:= pArgs;
  var Mode: TChartTabMode:= pMode;
  var Page: string:= PagePath(Args);
  var Part: string:= Page + PART_EXT;
  try
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Page));
    if not System.SysUtils.DeleteFile(Part) and FileExists(Part) then RaiseLastOSError; { an old one would pass for the new page }
  except
    on E: Exception do { no right, a file in use: nothing ran }
    begin
      IdeShowMessage(MSG_PREFIX + 'the page cannot be written: ' + E.Message);
      Exit;
    end;
  end;
  var Words: TArray<string>:= Args + ['--output', Part];
  for var I: Integer:= 0 to High(Words) do Words[I]:= QuoteCmdArg(Words[I]);
  FRun.Start(QuoteCmdArgAlways(Exe) + ' ' + string.Join(' ', Words), CLI_ASYNC_STALL_MS,
    procedure(pExit: Integer; const pOutput: string)
    begin
      Arrived(Args, Part, Page, Mode, pExit, pOutput);
    end);
end;

{ A refused step has its page too, which says why. }
procedure TCodeMapPages.Arrived(const pArgs: TArray<string>; const pPart, pPage: string; pMode: TChartTabMode; pExit: Integer; const pOutput: string);
begin
  if not FileExists(pPart) then
    IdeShowMessage(MSG_PREFIX + GraphFailureMessage(VERB, pExit, pOutput, SINCE_VERSION))
  else if not MoveFileEx(PChar(pPart), PChar(pPage), MOVEFILE_REPLACE_EXISTING) then
    IdeShowMessage(MSG_PREFIX + 'the page could not be written to ' + pPage + sLineBreak + SysErrorMessage(GetLastError))
  else
  begin
    FDrawn.AddOrSetValue(pPage.ToLower, CodeMapShown(pArgs, pExit));
    FHost.Show(pPage, CodeMapPageTitle(pArgs), pMode);
  end;
end;

procedure TCodeMapPages.ShowList;
begin
  var Db: string:= FHost.Index();
  if (Db = '') or not FileExists(Db) then
    IdeShowMessage(MSG_PREFIX + CODE_MAPS_CAPTION + ' needs the index of the active project. Open a project, then choose drag-lint > Index & Maintenance > Rebuild Index for This Project.')
  else
    Draw(CODE_MAP_LIST_ARGS + [FLAG_DB, Db], ctmNew);
end;

procedure TCodeMapPages.Click(const pPage: string; const pEvent: TChartEvent);
begin
  var Drawn: TArray<string>;
  if not FDrawn.TryGetValue(pPage.ToLower, Drawn) then Exit;
  var Args: TArray<string>:= CodeMapCommand(Drawn, TCodeMapClick.Create(pEvent.Map, pEvent.Step, pEvent.Node, pEvent.Text));
  if Args <> nil then Draw(Args, ctmCurrent);
end;

end.
