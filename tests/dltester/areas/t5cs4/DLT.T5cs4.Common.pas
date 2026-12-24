unit DLT.T5cs4.Common;

/// <summary>Shared helpers of area t5cs4's menu twins (HBIDE, PLUGFRAME, TTIDE): the headless programs' AddItem menu factory and
/// the registry-entry surface reader the runners do with ConvertFrom-Json.</summary>
/// <remarks>The command table (DragLint.Plugin.Cmd152) is process-global: DLTester1.dpr links the same headless command units the
/// PLUGFRAME program links (Cmd152, Cmd.CheckInit, Cmd.IdxRange, Cmd.FieldRepo with Cmd.GridCopy), so Cmd152Table holds the same
/// rows. Not thread-safe; fixture thread only.</remarks>

interface

uses
  Vcl.Menus,
  DragLint.Plugin.Cmd152;

/// <summary>The programs' AddItem: a menu item with the caption, appended to pParent (the click is not wired).</summary>
/// <param name="pParent">Parent item; owns the new item.</param>
/// <param name="pCaption">Caption.</param>
/// <param name="pClick">Ignored, as in the programs.</param>
/// <returns>The new item.</returns>
function S4AddItem(pParent: TMenuItem; const pCaption: string; pClick: TCmd152Click): TMenuItem;

/// <summary>The values of one field of the surfaces of a features\entries registry entry, filtered by surface type (and host).</summary>
/// <param name="pEntry">Repo-relative entry file, e.g. features\entries\check-init.json.</param>
/// <param name="pType">Surface type, e.g. ide-menu.</param>
/// <param name="pField">Field to read, e.g. path or caption.</param>
/// <param name="pHost">When not empty, only surfaces whose host equals it.</param>
/// <returns>The values in entry order.</returns>
function S4EntrySurfaces(const pEntry, pType, pField: string; const pHost: string): TArray<string>;

/// <summary>PowerShell's -contains: True when pList holds pValue (case-insensitive, as -contains).</summary>
/// <param name="pList">Values.</param>
/// <param name="pValue">Value looked for.</param>
/// <returns>True when found.</returns>
function S4Has(const pList: array of string; const pValue: string): Boolean;

/// <summary>The runner's own way of testing a headless program: dcc64 -B -$Q+ -$R+ (the design-time BPL's overflow and range checks, which the DLTester build does not have), then run the exe.</summary>
/// <param name="pDprRel">Repo-relative program, e.g. tests\SurfaceSplitTests.dpr.</param>
/// <param name="pWorkTag">Fixture tag for the build folder.</param>
/// <param name="pCode">Exit code of the program; -1 when it did not build.</param>
/// <param name="pLast">Last non-empty output line ('' when it did not build); on a build failure the compiler's error lines.</param>
/// <remarks>Spawns dcc64 and the exe through TDLProcess; the build folder is deleted before returning. Fixture thread only.</remarks>
procedure S4BuildRunChecked(const pDprRel, pWorkTag: string; out pCode: Integer; out pLast: string);  // dl:ok primitive-obsession@3ea3 -- REVIEWED 2026-12-23 PS25-10: two inputs and the child's exit code plus last output line; a record would only rename them

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

function S4AddItem(pParent: TMenuItem; const pCaption: string; pClick: TCmd152Click): TMenuItem;  // dl:ok unused-parameter@9b69 -- REVIEWED 2026-12-07 DTEST5C: signature fixed by TCmd152AddItem; the programs ignore the click too
begin
  Result:= TMenuItem.Create(pParent);
  Result.Caption:= pCaption;
  pParent.Add(Result);
end;

function S4EntrySurfaces(const pEntry, pType, pField: string; const pHost: string): TArray<string>;
begin
  Result:= [];
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo(pEntry), TEncoding.UTF8));
  try
    var Surfaces: TJSONArray;
    if not ((Doc is TJSONObject) and TJSONObject(Doc).TryGetValue<TJSONArray>('surfaces', Surfaces)) then
      Exit;
    for var S: TJSONValue in Surfaces do
    begin
      var V: string;
      if (S.GetValue<string>('type', '') = pType) and ((pHost = '') or (S.GetValue<string>('host', '') = pHost)) and
        S.TryGetValue<string>(pField, V) then
        Result:= Result + [V];
    end;
  finally
    Doc.Free;
  end;
end;

function S4Has(const pList: array of string; const pValue: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pValue) then
      Exit(True);
end;


const
  DCC64_EXE = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc64.exe';  // dl:ok hardcoded-absolute-path@0a19 -- REVIEWED 2026-12-23 PS25-10: the installed Delphi compiler, as the runners' rsvars call; the callers' check fails (not skips) without it
  CHILD_TIMEOUT_MS = 300000;
  TAIL_CHARS = 300;  { how much of the compiler output a failed build reports }

procedure S4BuildRunChecked(const pDprRel, pWorkTag: string; out pCode: Integer; out pLast: string);
begin
  pCode:= -1;
  pLast:= '';
  var Work: string:= TDLTemp.NewTestDir(pWorkTag, 'qr');
  try
    TDirectory.CreateDirectory(TPath.Combine(Work, 'dcu'));
    var Dpr: string:= TDLPaths.Repo(pDprRel);
    var B: TDLProcResult:= TDLProcess.Run(DCC64_EXE, ['-B', '-Q', '-$Q+', '-$R+', '-NSSystem;Winapi;System.Win;Vcl', '-E' + Work,
      '-N0' + TPath.Combine(Work, 'dcu'), ExtractFileName(Dpr)], ExtractFilePath(Dpr), CHILD_TIMEOUT_MS);
    var Exe: string:= TPath.Combine(Work, ChangeFileExt(ExtractFileName(Dpr), '.exe'));
    if (B.ExitCode <> 0) or not TFile.Exists(Exe) then
    begin
      pLast:= 'build failed: ' + B.Both.Substring(System.Math.Max(0, B.Both.Length - TAIL_CHARS));  // dl:ok hardcoded-string@8ca3 -- REVIEWED 2026-12-23 PS25-10: a test diagnostic line for the failing assertion, never shown to a user
      Exit;
    end;
    var R: TDLProcResult:= TDLProcess.Run(Exe, [], Work, CHILD_TIMEOUT_MS);
    pCode:= R.ExitCode;
    var Lines: TArray<string>:= R.Both.Replace(#13#10, #10).TrimRight([#10]).Split([#10]);
    pLast:= Lines[High(Lines)];
  finally
    TDLTemp.DeleteTree(Work);
  end;
end;
end.
