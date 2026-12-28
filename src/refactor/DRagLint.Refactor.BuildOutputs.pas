unit DRagLint.Refactor.BuildOutputs;

/// <summary>Where a build that only checks a rewrite writes: into folders of its own, never into the folders of the project. The exe, bpl, dcp,
/// dcu, C++, xml and resource outputs are moved with msbuild properties, the build events are held back, and the files msbuild insists on
/// writing beside the project are put back. What cannot be moved is named, so that the caller refuses instead of overwriting it.</summary>
/// <remarks>The values of the project (conditions, option sets, imports) are read by msbuild itself: a small project that imports the user's one
/// and writes the properties to a file (ProbeText). DRagLint.Refactor.CompileGate.RunMsBuild runs it and is the only user.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>What a project says about its own output.</summary>
  TProjectOutputs = record
    /// <summary>The unit output folder, as the project writes it; '' = beside the source.</summary>
    DcuDir: string;
    /// <summary>The program output folder.</summary>
    ExeDir: string;
    /// <summary>The package output folder; the public folder of RAD Studio when the project names none.</summary>
    BplDir: string;
    /// <summary>The folder of the compiled package files (.dcp).</summary>
    DcpDir: string;
    /// <summary>The unit search path of the project, evaluated.</summary>
    UnitPath: string;
    /// <summary>False when msbuild could not read the project; the search path is then left alone.</summary>
    WasRead: Boolean;
    /// <summary>The build events the project has (PreBuildEvent, PreLinkEvent, PostBuildEvent).</summary>
    Events: TArray<string>;
    /// <summary>What writes to a place no property moves, one text each.</summary>
    Fixed: TArray<string>;
  end;

  /// <summary>The temporary output folders of one or more check builds that belong together.</summary>
  /// <remarks>A project built later in the same folders finds the packages and units of the earlier ones there, before the ones in the user's
  /// folders. Free puts the files beside the projects back and deletes the folders. Not thread-safe.</remarks>
  TCheckFolders = class
  strict private
    FRoot: string;
    FProjects: TList<string>;                 { every project built here; its place is the name of its folder }
    FMoved: TList<TPair<string, string>>;     { the user's folder (full, lower case) -> the one used instead }
    FBeside: TDictionary<string, TBytes>;     { files msbuild writes beside a project; nil = the file did not exist }
    FStamps: TDictionary<string, TDateTime>;
    function FolderOf(const pProject: string): string;
    function SearchPath(const pProject: string; const pOutputs: TProjectOutputs): string;
  public
    /// <summary>Nothing is created before the first build.</summary>
    /// <param name="pRoot">The folder to make; deleted with everything in it by Free.</param>
    constructor Create(const pRoot: string);
    /// <summary>See the class.</summary>
    destructor Destroy; override;
    /// <summary>Makes the folders of a project and gives the msbuild switches that send every output there.</summary>
    /// <param name="pProject">The .dproj, full path.</param>
    /// <param name="pOutputs">ReadOutputs of it.</param>
    /// <returns>One switch for each line of a response file.</returns>
    function Switches(const pProject: string; const pOutputs: TProjectOutputs): TArray<string>;
    /// <summary>Keeps the files msbuild will write beside the project; call before each build.</summary>
    /// <param name="pProject">The .dproj, full path.</param>
    procedure HoldBeside(const pProject: string);
    /// <summary>Puts those files back, content and time; a new one is deleted. Call after each build.</summary>
    procedure PutBack;
  end;

const
  /// <summary>The target of ProbeText.</summary>
  CProbeTarget = 'DragLintOutputs';
  /// <summary>The command line switch that lets a check build write where the project says.</summary>
  CBuildInProjectFlag = '--build-in-project';

var
  /// <summary>--build-in-project: a check build is the project's own build, with its folders and events. Set once by the command line.</summary>
  GBuildInProject: Boolean = False;  // dl:ok mutable-global-variable -- REVIEWED 2026-12-28 CYCLES312: a switch of the process, as GRsVars and GBuildTimeoutMs of the gate

/// <summary>The text of a project that writes the output properties of another one to a file.</summary>
/// <param name="pProject">The .dproj to read, full path.</param>
/// <param name="pOutFile">The file msbuild writes.</param>
/// <returns>The project text. Save it under the file name of pProject, so that $(MSBuildProjectName) stays the same.</returns>
function ProbeText(const pProject, pOutFile: string): string;

/// <summary>Reads what the project of ProbeText wrote, and the build steps in the project file itself.</summary>
/// <param name="pProject">The .dproj, full path.</param>
/// <param name="pProbeDir">The folder the probe project stood in: its name inside a value means the project's folder.</param>
/// <param name="pOutFile">The file; it need not exist (WasRead = False).</param>
/// <returns>The outputs.</returns>
function ReadOutputs(const pProject, pProbeDir, pOutFile: string): TProjectOutputs;

/// <summary>The build steps of a project file that write and belong to its build.</summary>
/// <param name="pText">The text of a .dproj or of a file it imports.</param>
/// <returns>`the build step "X" (Exec)` for each target with a task that writes and that Build runs: it hooks into another target, has the name
/// of a step of the build, or is named by another step.</returns>
function WritingSteps(const pText: string): TArray<string>;

/// <summary>Do compiler switches name an output folder (-E, -LE, -LN, -N0 and its family)?</summary>
/// <param name="pSwitches">The value of DCC_AdditionalSwitches.</param>
/// <returns>The first such switch; '' when there is none. -NS (namespaces) and -NV are no folders.</returns>
function OutputSwitch(const pSwitches: string): string;

/// <summary>Why a project cannot be built by msbuild: it has no .dproj.</summary>
/// <param name="pProject">A .dproj, .dpr, .dpk, .dof or .bdsproj.</param>
/// <returns>The reason and what to do; '' when the .dproj is there.</returns>
function NoProjectFile(const pProject: string): string;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  DRagLint.Core.DelphiName,
  DRagLint.Core.Encoding;

const
  P_EXE = 'DCC_ExeOutput';
  P_DCU = 'DCC_DcuOutput';
  P_BPL = 'DCC_BplOutput';
  P_DCP = 'DCC_DcpOutput';
  P_BPI = 'DCC_BpiOutput';
  P_PATH = 'DCC_UnitSearchPath';
  P_SWITCHES = 'DCC_AdditionalSwitches';
  EVENTS: array[0..2] of string = ('PreBuildEvent', 'PreLinkEvent', 'PostBuildEvent');
  READ_PROPERTIES: array[0..5] of string = (P_EXE, P_DCU, P_BPL, P_DCP, P_PATH, P_SWITCHES);
  { into the folder of the project; the resource compiler writes the version resource and every .rc of the project there }
  MOVED_PROPERTIES: array[0..6] of string = (P_EXE, P_DCU, P_BPL, 'DCC_HppOutput', 'DCC_ObjOutput', 'DCC_XMLOutput', 'BRCC_OutputDir');
  { the resource list, the type library: msbuild has no property for their place }
  BESIDE: array[0..2] of string = ('.dres', 'Resource.rc', '.tlb');
  SHARED_FOLDER = 'dcp';
  BUILD_STEPS: array[0..11] of string = ('BeforeBuild', 'AfterBuild', 'Build', 'CoreBuild', 'Make', 'PreBuildEvent', 'PostBuildEvent', 'CreateDirectories',
    'ResolveFiles', 'BuildVersionResource', 'ResourceBuild', '_PasCoreCompile');

{ A path inside an attribute of a project file: for XML, and for msbuild, which reads %xx as a character. }
function Attribute(const pPath: string): string;
begin
  Result:= pPath.Replace('%', '%25').Replace('&', '&amp;').Replace('<', '&lt;').Replace('"', '&quot;');
end;

function ProbeText(const pProject, pOutFile: string): string;
begin
  { a list is written one entry a line; the name of the property stands in brackets before its value }
  var Xml: string:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'<Import Project="' + Attribute(pProject) + '"/>'#13#10 +
    '<Target Name="' + CProbeTarget + '">'#13#10;
  var Overwrite:= 'true';
  var Names: TArray<string>:= [];
  for var Name in READ_PROPERTIES do Names:= Names + [Name];
  for var Name in EVENTS do Names:= Names + [Name];
  for var Name in Names do
  begin
    Xml:= Xml + Format('<WriteLinesToFile File="%s" Lines="[%s]" Overwrite="%s"/>'#13#10 +
      '<WriteLinesToFile File="%0:s" Lines="$(%1:s)" Condition="''$(%1:s)''!=''''"/>'#13#10, [Attribute(pOutFile), Name, Overwrite]);  // dl:ok concat-in-loop -- nine short pieces
    Overwrite:= 'false';
  end;
  Result:= Xml + '</Target>'#13#10'</Project>'#13#10;
end;

function NoProjectFile(const pProject: string): string;
begin
  if (pProject = '') or TFile.Exists(ChangeFileExt(pProject, '.dproj')) then Exit('');
  Result:= if EndsText('proj', pProject) then ExtractFileName(pProject) + ' does not exist'
    else ExtractFileName(pProject) + ' has no .dproj beside it, and the check build needs one: open the project in RAD Studio once, it writes the file';
end;

function OutputSwitch(const pSwitches: string): string;
begin
  { -E<dir>, -LE<dir>, -LN<dir>, -N<dir>, -N0<dir>, -NU/-NO/-NB/-NH/-NX<dir>; a switch can stand in quotes }
  var Hit:= TNameRegEx.Match(pSwitches, '(?i)(?:^|\s)"?[-/](?:E|LE|LN|N(?![SV]))[^\s-]\S*');
  Result:= if Hit.Success then Trim(Hit.Value) else '';
end;

function WritingSteps(const pText: string): TArray<string>;
begin
  Result:= nil;
  var Text:= TRegEx.Replace(pText, '<!--.*?-->', '', [roSingleLine]);
  for var Step in TRegEx.Matches(Text, '<Target\b([^>]*[^>/])>(.*?)</Target>', [roSingleLine, roIgnoreCase]) do
  begin
    var Head:= Step.Groups[1].Value;
    var Task:= TRegEx.Match(Step.Groups[2].Value, '<(Exec|Copy|Move|Delete|RemoveDir|Touch|WriteLinesToFile|MSBuild)\b', [roIgnoreCase]);
    if not Task.Success then Continue;
    var NameHit:= TRegEx.Match(Head, '\bName\s*=\s*["'']([^"'']*)', [roIgnoreCase]);
    if not NameHit.Success then Continue;
    var Name:= NameHit.Groups[1].Value;
    var Runs:= TRegEx.IsMatch(Head, '\b(Before|After)Targets\s*=', [roIgnoreCase]) or MatchText(Name, BUILD_STEPS) or
      (TRegEx.Matches(Text, '(?<![\w.])' + TRegEx.Escape(Name) + '(?![\w.])', [roIgnoreCase]).Count > 1);
    if Runs then Result:= Result + [Format('the build step "%s" (%s)', [Name, Task.Groups[1].Value])];
  end;
end;

{ The build steps of the project file and of the files it imports from its own folders. RAD Studio's own imports start with a macro. }
function StepsOf(const pProject: string): TArray<string>;
begin
  var Text:= TSourceFile.ReadAllText(pProject);
  Result:= WritingSteps(Text);
  for var Hit in TRegEx.Matches(Text, '<Import\b[^>]*\bProject\s*=\s*"([^"$]+)"', [roIgnoreCase]) do
  begin
    var Imported:= TPath.Combine(ExtractFilePath(pProject), Hit.Groups[1].Value);
    if TFile.Exists(Imported) then Result:= Result + WritingSteps(TSourceFile.ReadAllText(Imported));
  end;
end;

function ReadOutputs(const pProject, pProbeDir, pOutFile: string): TProjectOutputs;
var
  Values: TDictionary<string, string>;

  function Value(const pName: string): string;
  begin
    if not Values.TryGetValue(pName, Result) then Result:= '';
    Result:= ReplaceText(Result, ExcludeTrailingPathDelimiter(pProbeDir), ExcludeTrailingPathDelimiter(ExtractFilePath(pProject)));
  end;

begin
  Result:= Default(TProjectOutputs);
  if TFile.Exists(pProject) then Result.Fixed:= StepsOf(pProject);
  if not TFile.Exists(pOutFile) then Exit;
  Result.WasRead:= True;
  Values:= TDictionary<string, string>.Create;
  try
    var Name:= '';
    for var Line in TFile.ReadAllLines(pOutFile, TEncoding.UTF8) do
      if Line.StartsWith('[') and Line.EndsWith(']') then Name:= Line.Substring(1, Line.Length - 2)
      else if Trim(Line) <> '' then
      begin
        var Old: string;
        Values.AddOrSetValue(Name, if Values.TryGetValue(Name, Old) then Old + ';' + Trim(Line) else Trim(Line));
      end;
    Result.ExeDir  := Value(P_EXE);
    Result.DcuDir  := Value(P_DCU);
    Result.BplDir  := Value(P_BPL);
    Result.DcpDir  := Value(P_DCP);
    Result.UnitPath:= Value(P_PATH);
    for var Event in EVENTS do
      if Value(Event) <> '' then Result.Events:= Result.Events + [Event];
    var Own:= OutputSwitch(Value(P_SWITCHES));
    if Own <> '' then Result.Fixed:= Result.Fixed + ['the compiler switch ' + Own];
  finally
    Values.Free;
  end;
end;

{ --- TCheckFolders --- }

constructor TCheckFolders.Create(const pRoot: string);
begin
  inherited Create;
  FRoot    := ExcludeTrailingPathDelimiter(ExpandFileName(pRoot));
  FProjects:= TList<string>.Create;
  FMoved   := TList<TPair<string, string>>.Create;
  FBeside  := TDictionary<string, TBytes>.Create;
  FStamps  := TDictionary<string, TDateTime>.Create;
end;

destructor TCheckFolders.Destroy;
begin
  if FBeside <> nil then PutBack;
  try
    if TDirectory.Exists(FRoot) then TDirectory.Delete(FRoot, True);
  except
    on EInOutError do Writeln(ErrOutput, 'drag-lint: note: output of a check build not deleted: ', FRoot); // a virus scanner still reads it: no reason to fail the run
  end;
  FStamps.Free;
  FBeside.Free;
  FMoved.Free;
  FProjects.Free;
  inherited;
end;

function TCheckFolders.FolderOf(const pProject: string): string;
begin
  var At:= FProjects.IndexOf(LowerCase(pProject));
  if At < 0 then At:= FProjects.Add(LowerCase(pProject));
  Result:= TPath.Combine(FRoot, IntToStr(At + 1));
end;

function TCheckFolders.SearchPath(const pProject: string; const pOutputs: TProjectOutputs): string;

  function Full(const pDir: string): string;
  begin
    Result:= ExcludeTrailingPathDelimiter(ExpandFileName(TPath.Combine(ExtractFilePath(pProject), pDir)));
  end;

begin
  { packages built here a moment ago come first; the user's own folders last: the compiler looks into its output folders for what it needs }
  var Dirs: TArray<string>:= [TPath.Combine(FRoot, SHARED_FOLDER)];
  for var Entry in pOutputs.UnitPath.Split([';']) do
  begin
    var Dir:= Trim(Entry.Replace('"', ''));
    if Dir = '' then Continue;
    for var Pair in FMoved do
      if SameText(Pair.Key, Full(Dir)) then Dirs:= Dirs + [Pair.Value];
    Dirs:= Dirs + [Dir];
  end;
  for var Own in [pOutputs.DcpDir, pOutputs.DcuDir] do
    if Own <> '' then Dirs:= Dirs + [Full(Own)];
  for var Own in [pOutputs.DcuDir, pOutputs.ExeDir, pOutputs.BplDir] do
    if Own <> '' then FMoved.Add(TPair<string, string>.Create(Full(Own), FolderOf(pProject)));
  Result:= string.Join(';', Dirs);
end;

function TCheckFolders.Switches(const pProject: string; const pOutputs: TProjectOutputs): TArray<string>;

  { msbuild reads %xx as a character; a value that ends in a backslash needs two before the quote }
  function Quoted(const pName, pValue: string): string;
  begin
    var Value:= pValue.Replace('%', '%25');
    if Value.EndsWith('\') then Value:= Value + '\';
    Result:= Format('/p:%s="%s"', [pName, Value]);
  end;

begin
  Result:= nil;
  var Folder:= FolderOf(pProject);
  var Shared:= TPath.Combine(FRoot, SHARED_FOLDER);
  TDirectory.CreateDirectory(Folder);
  TDirectory.CreateDirectory(Shared);
  for var Name in MOVED_PROPERTIES do Result:= Result + [Quoted(Name, IncludeTrailingPathDelimiter(Folder))];
  for var Name in [P_DCP, P_BPI] do Result:= Result + [Quoted(Name, IncludeTrailingPathDelimiter(Shared))];
  for var Name in EVENTS do Result:= Result + [Quoted(Name, '')];
  Result:= Result + ['/p:VerInfo_AutoIncVersion=false']; { else msbuild counts the build number up in the project file itself }
  if pOutputs.WasRead then Result:= Result + [Quoted(P_PATH, SearchPath(pProject, pOutputs))];
end;

procedure TCheckFolders.HoldBeside(const pProject: string);
begin
  for var Tail in BESIDE do
  begin
    var Name:= ChangeFileExt(pProject, '') + Tail;
    if FBeside.ContainsKey(Name) then Continue;
    FBeside.Add(Name, if TFile.Exists(Name) then TFile.ReadAllBytes(Name) else nil);
    if TFile.Exists(Name) then FStamps.Add(Name, TFile.GetLastWriteTimeUtc(Name));
  end;
end;

procedure TCheckFolders.PutBack;
begin
  for var Pair in FBeside do
    try
      var Stamp: TDateTime;
      if FStamps.TryGetValue(Pair.Key, Stamp) then
      begin
        if TFile.Exists(Pair.Key) and (TFile.GetLastWriteTimeUtc(Pair.Key) = Stamp) then Continue;
        TFile.WriteAllBytes(Pair.Key, Pair.Value);
        TFile.SetLastWriteTimeUtc(Pair.Key, Stamp);
      end
      else if TFile.Exists(Pair.Key) then TFile.Delete(Pair.Key);
    except
      on E: Exception do Writeln(ErrOutput, 'drag-lint: WARNING: a file the check build wrote could not be put back: ', Pair.Key, ': ', E.Message);
    end;
  FBeside.Clear;
  FStamps.Clear;
end;

end.