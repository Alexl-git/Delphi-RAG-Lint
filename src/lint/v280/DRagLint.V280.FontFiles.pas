unit DRagLint.V280.FontFiles;

{ font-file-shipped: a font FILE goes out with the program. That is the case the licence is about; naming a font is not.

  Per code file: resource files a compiler directive links ($R, $RESOURCE) and calls of AddFontResource, AddFontResourceEx and
  AddFontMemResourceEx. Per project (lint-all): the setup scripts (.iss .nsi .nsh .wxs .wxi) in the project folder, those elsewhere in the repository
  that name the program file, and RcItem / RcCompile / DeployFile entries of the .dproj.

  What a font is, its own name table decides when the file can be read; else the name of the file (DRagLint.Report.FontOrigin). A font
  that came with Windows is a warning: Microsoft's font FAQ says "you may not redistribute the Windows fonts". One that came with
  Office is a warning too: its licence is that of Office, the FAQ does not cover it. Anything else is an info: read the licence. The rule
  knows no licence and gives no legal advice. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a font file is linked into the program, loaded by it or installed with it.</summary>
  RULE_FONT_FILE = 'font-file-shipped';

type
  /// <summary>The rule about font files.</summary>
  /// <remarks>Called only by DRagLint.V151.Dispatch. Reads files only.</remarks>
  TV280FontFileRules = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List the declaration is added to.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>The resource directives and font loads of one code file.</summary>
    /// <param name="ACtx">The file and its run.</param>
    /// <returns>The findings, on the directive or the call; for a resource script on its line in the .rc.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>The setup scripts and the project file.</summary>
    /// <param name="ACtx">The project. Without a project file only scripts beside the sources are read.</param>
    /// <returns>One finding per line that ships a font.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.IOUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Core.Encoding
  , DRagLint.Report.FontCode // dl:unit DRagLint.Report.FontCode accepted -- the extensions of font files are declared once
  , DRagLint.Report.FontFile
  , DRagLint.Report.FontOrigin
  , DRagLint.V280.FontSettings
  ;

const
  SEV_WARNING = 'warning';
  SEV_INFO = 'info';
  EXT_RC = '.rc';
  EXT_RES = '.res';
  SCRIPT_EXTENSIONS: array[0..4] of string = ('.iss', '.nsi', '.nsh', '.wxs', '.wxi');
  PROGRAM_EXTENSIONS: array[0..2] of string = ('.dpr', '.dpk', '.lpr');
  OUTPUT_EXTENSIONS: array[0..3] of string = ('.exe', '.dll', '.bpl', '.scr');
  REPOSITORY_MARKS: array[0..2] of string = ('.git', '.hg', '.svn');
  { code that loads a font of the Windows folder ships nothing }
  WINDOWS_FOLDER_MARKS: array[0..4] of string = ('CSIDL_FONTS', 'FOLDERID_Fonts', '\Windows\Fonts', 'WINDIR', 'GetWindowsDir');
  MOST_LEVELS_UP = 4;
  MOST_LEVELS_DOWN = 5;
  MOST_NAMES = 4;
  FONT_PATH = '(?i)("[^"<>|]*\.(?:ttf|otf|ttc|fon)"|''[^''<>|]*\.(?:ttf|otf|ttc|fon)''|[^\s"''<>|;,=]+\.(?:ttf|otf|ttc|fon)\b)';
  RESOURCE_DIRECTIVE = '(?i)(?:\{|\(\*)\$R(?:ESOURCE)?\s+([^}*]*(?:\*\.res)?[^}*]*)(?:\}|\*\))';
  MSG_WINDOWS = '%s: ''%s'' is a font that comes with Windows%s. Microsoft''s font FAQ: "you may not redistribute the Windows fonts". ' +
    'Use the font that is installed on the PC, take a free one, or get a licence from its owner. This is not legal advice.';
  MSG_OFFICE = '%s: ''%s'' is a font that comes with Office%s. Whether it may go out with a program is in the licence of Office, which ' +
    'Microsoft''s font FAQ does not cover. Read it, take a free font, or get a licence from its owner. This is not legal advice.';
  MSG_MICROSOFT = '%s: ''%s'' is a font of Microsoft or in its font library%s. Whether it may go out with a program is in the licence of the ' +
    'product it came with. Read it, take a free font, or get a licence from its owner. This is not legal advice.';
  MSG_OPEN = '%s: ''%s'' is a font under an open licence%s. Do what the licence asks for, such as adding its text to your setup. When that ' +
    'is done, add the font to "allowed_fonts".';
  MSG_OTHER = '%s: ''%s''%s goes out with the program. Check that its licence allows that, then add it to "allowed_fonts".';
  MSG_UNKNOWN_LOAD = '%s loads a font whose file is not named here. Check which font it is and that its licence allows it to go out with the ' +
    'program. A font that comes with Windows may not.';
  TEXT_VENDOR = ' (font vendor: %s)';
  TEXT_MORE = ' and %d more';

type
  { What decides the message, the worst first. }
  TVerdict = (fvWindows, fvOffice, fvMicrosoft, fvOther, fvOpen);

  { The fonts of one line or one resource file. }
  TShipped = record
    Any: Boolean;
    Verdict: TVerdict;
    Vendor: string;
    Names: TArray<string>;
    procedure Add(AVerdict: TVerdict; const AName, AVendor: string);
    procedure AddFont(const AFont: TFontNames; const ASettings: TFontSettings);
    procedure AddFile(const APath: string; const ASettings: TFontSettings);
    function Finding(const AWhat, AFile: string; ALine: Integer): TLintFinding;
  end;

class procedure TV280FontFileRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_FONT_FILE, 'policy', SEV_WARNING, 'A font file is linked into the program ($R), loaded by it (AddFontResource) or ' +
    'installed by its setup script: a font that comes with Windows may not be redistributed, any other needs a licence that allows it', False));
end;

function VerdictOf(const AFact: TFontFact): TVerdict;
begin
  if AFact.OpenLicence then Exit(fvOpen);
  case AFact.Origin of
    foWindows10, foWindows11, foOptional, foSystem: Result:= fvWindows;
    foOffice: Result:= fvOffice;
    foMicrosoft: Result:= fvMicrosoft;
  else
    Result:= fvOther;
  end;
end;

procedure TShipped.Add(AVerdict: TVerdict; const AName, AVendor: string);
begin
  if not Any or (AVerdict < Verdict) then
  begin
    { the name that decides comes first }
    Verdict:= AVerdict;
    Vendor:= AVendor;
    Names:= [AName] + Names;
  end
  else if not MatchText(AName, Names) then
    Names:= Names + [AName];
  Any:= True;
end;

{ A font whose name table was read. What the file says about its licence counts more than the list. }
procedure TShipped.AddFont(const AFont: TFontNames; const ASettings: TFontSettings);
begin
  if ASettings.Allows(AFont.Family) then Exit;
  var LFact: TFontFact;
  FindFont(AFont.Family, LFact);
  var LVerdict: TVerdict:= if AFont.IsOpen then fvOpen else VerdictOf(LFact);
  if (LVerdict = fvOther) and ContainsText(AFont.Copyright, 'Microsoft Corp') then LVerdict:= fvMicrosoft;
  Add(LVerdict, AFont.Family, LFact.Vendor);
end;

procedure TShipped.AddFile(const APath: string; const ASettings: TFontSettings);
begin
  if ASettings.Allows(ExtractFileName(APath)) then Exit;
  if FileExists(APath) then
  begin
    var LFonts: TArray<TFontNames>:= ReadFontNames(TSourceFile.ReadAllBytes(APath));
    for var LFont: TFontNames in LFonts do AddFont(LFont, ASettings);
    if LFonts <> nil then Exit;
  end;
  var LFact: TFontFact;
  if not FindFontFile(APath, LFact) then
    Add(fvOther, ExtractFileName(APath), '')
  else if not ASettings.Allows(LFact.Name) then
    Add(VerdictOf(LFact), LFact.Name, LFact.Vendor);
end;

function TShipped.Finding(const AWhat, AFile: string; ALine: Integer): TLintFinding;
const
  MESSAGES: array[TVerdict] of string = (MSG_WINDOWS, MSG_OFFICE, MSG_MICROSOFT, MSG_OTHER, MSG_OPEN);
begin
  var LShown: string:= string.Join(''', ''', Copy(Names, 0, MOST_NAMES));
  var LTail: string:= if Length(Names) > MOST_NAMES then Format(TEXT_MORE, [Length(Names) - MOST_NAMES]) else '';
  if Vendor <> '' then LTail:= LTail + Format(TEXT_VENDOR, [Vendor]);
  Result:= Default(TLintFinding);
  Result.RuleId:= RULE_FONT_FILE;
  Result.Severity:= if Verdict in [fvOther, fvOpen] then SEV_INFO else SEV_WARNING;
  Result.FilePath:= AFile;
  Result.StartLine:= ALine;
  Result.StartCol:= 1;
  Result.EndLine:= ALine;
  Result.EndCol:= 1;
  Result.Message:= Format(MESSAGES[Verdict], [AWhat, LShown, LTail]);
end;

{ A path in a script: relative to the script; unreadable parts (macros) leave the name of the file. }
function ScriptPath(const AFile, AWritten: string): string;
begin
  Result:= AWritten.DeQuotedString('"').DeQuotedString('''').Trim.Replace('\\', '\').Replace('/', '\');
  { no TPath here: it refuses a wildcard }
  if (ExtractFileDrive(Result) = '') and not Result.StartsWith('\') then Result:= ExpandFileName(IncludeTrailingPathDelimiter(ExtractFileDir(AFile)) + Result);
end;

{ A name with * or ? stands for the font files that are there now. }
procedure AddWritten(var AShipped: TShipped; const AFile, AWritten: string; const ASettings: TFontSettings);
begin
  var LPath: string:= ScriptPath(AFile, AWritten);
  var LMask: string:= ExtractFileName(LPath);
  if not LMask.Contains('*') and not LMask.Contains('?') then
  begin
    AShipped.AddFile(LPath, ASettings);
    Exit;
  end;
  var LFound: Boolean:= False;
  if DirectoryExists(ExtractFileDir(LPath)) then
    for var LMatch: string in TDirectory.GetFiles(ExtractFileDir(LPath), LMask) do
      if MatchText(ExtractFileExt(LMatch), FONT_FILE_EXTENSIONS) then
      begin
        AShipped.AddFile(LMatch, ASettings);
        LFound:= True;
      end;
  if not LFound and MatchText(ExtractFileExt(LMask), FONT_FILE_EXTENSIONS) then AShipped.Add(fvOther, LMask, '');
end;

{ The font files one line names. }
function ShippedIn(const AFile, ALine: string; const ASettings: TFontSettings): TShipped;
begin
  Result:= Default(TShipped);
  for var LMatch: TMatch in TRegEx.Matches(ALine, FONT_PATH) do AddWritten(Result, AFile, LMatch.Value, ASettings);
end;

{ The findings of a resource script. }
function CheckScriptOfResources(const AFile: string; const ASettings: TFontSettings): TArray<TLintFinding>;
begin
  Result:= nil;
  var LLines: TArray<string>:= ReadSourceFileText(AFile).Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(LLines) do
  begin
    if LLines[I].TrimLeft.StartsWith('//') then Continue;
    var LShipped: TShipped:= ShippedIn(AFile, LLines[I], ASettings);
    if LShipped.Any then Result:= Result + [LShipped.Finding('Resource ' + ExtractFileName(AFile), AFile, I + 1)];
  end;
end;

{ `$R 'Fonts.res' 'Fonts.rc'`, `$R Fonts.res`, `$R *.res`: the script when it is there, else what is in the compiled file. }
function CheckDirective(const APath, AArguments: string; ALine: Integer; const ASettings: TFontSettings): TArray<TLintFinding>;
begin
  Result:= nil;
  var LCompiled: string:= '';
  var LScript: string:= '';
  for var LMatch: TMatch in TRegEx.Matches(AArguments, '''[^'']+''|[^\s'']+') do
  begin
    var LName: string:= ScriptPath(APath, LMatch.Value).Replace('*', ChangeFileExt(ExtractFileName(APath), ''));
    if SameText(ExtractFileExt(LName), EXT_RC) then LScript:= LName
    else if LCompiled = '' then LCompiled:= if ExtractFileExt(LName) = '' then LName + EXT_RES else LName;
  end;
  if (LScript = '') and (LCompiled <> '') then LScript:= ChangeFileExt(LCompiled, EXT_RC);
  if FileExists(LScript) then Exit(CheckScriptOfResources(LScript, ASettings));
  if not SameText(ExtractFileExt(LCompiled), EXT_RES) or not FileExists(LCompiled) then Exit;
  var LShipped: TShipped:= Default(TShipped);
  for var LFont: TFontNames in ReadResourceFonts(TSourceFile.ReadAllBytes(LCompiled)) do LShipped.AddFont(LFont, ASettings);
  if LShipped.Any then Result:= [LShipped.Finding('Resource ' + ExtractFileName(LCompiled), APath, ALine)];
end;

{ The calls that load a font file. }
function CheckLoads(const APath, AText: string; const ASettings: TFontSettings): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ContainsText(AText, 'AddFont') then Exit;
  var LUnits: TObjectList<TFontCodeUnit>:= TObjectList<TFontCodeUnit>.Create;
  var LConstants: TFontConstants:= TFontConstants.Create(LUnits);
  try
    LUnits.Add(TFontCodeUnit.Create(APath, AText));
    for var LLoad: TFontLoad in LUnits[0].FontLoads(LConstants) do
    begin
      var LWindows: Boolean:= False;
      for var LMark: string in WINDOWS_FOLDER_MARKS do LWindows:= LWindows or ContainsText(LLoad.Argument, LMark);
      if LWindows then Continue;
      var LShipped: TShipped:= Default(TShipped);
      if LLoad.FileName <> '' then AddWritten(LShipped, APath, LLoad.FileName, ASettings)
      else LShipped.Add(fvOther, LLoad.Argument, '');
      if not LShipped.Any then Continue;
      var LFinding: TLintFinding:= LShipped.Finding(LLoad.Routine, APath, LLoad.Line);
      if LLoad.FileName = '' then LFinding.Message:= Format(MSG_UNKNOWN_LOAD, [LLoad.Routine]);
      Result:= Result + [LFinding];
    end;
  finally
    LConstants.Free;
    LUnits.Free;
  end;
end;

class function TV280FontFileRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ((SameText(ACtx.NarrowRule, RULE_FONT_FILE) or ACtx.Cfg.IsEnabled(RULE_FONT_FILE)) and ACtx.Wants(RULE_FONT_FILE)) or
    SameText(ExtractFileExt(ACtx.Path), '.dfm') then Exit;
  var LSettings: TFontSettings:= TFontSettings.Read(ACtx.Cfg);
  var LText: string:= ReadSourceFileText(ACtx.Path);
  if ContainsText(LText, '$R') then
  begin
    var LLines: TArray<string>:= LText.Replace(#13#10, #10).Split([#10]);
    var LDirective: TRegEx:= TRegEx.Create(RESOURCE_DIRECTIVE);
    for var I: Integer:= 0 to High(LLines) do
      for var LMatch: TMatch in LDirective.Matches(LLines[I]) do
        if not LLines[I].Substring(0, LMatch.Index - 1).Contains('//') then
          Result:= Result + CheckDirective(ACtx.Path, LMatch.Groups[1].Value, I + 1, LSettings);
  end;
  Result:= Result + CheckLoads(ACtx.Path, LText, LSettings);
end;

{ ---------- the project ---------- }

{ Does this line of a setup script or project file put a file into the setup? Comments, registry entries and uninstall lines do not. }
function PutsAFile(const AExtension, ALine: string): Boolean;
begin
  var LLine: string:= ALine.TrimLeft;
  if SameText(AExtension, '.iss') then
    Result:= not LLine.StartsWith(';') and not LLine.StartsWith('//') and TRegEx.IsMatch(LLine, '(?i)^\s*Source\s*:')
  else if MatchText(AExtension, ['.nsi', '.nsh']) then
    Result:= TRegEx.IsMatch(LLine, '(?i)^(File|ReserveFile)\s') or TRegEx.IsMatch(LLine, '(?i)^!insertmacro\s+Install\w*(TTF|Font)')
  else if MatchText(AExtension, ['.wxs', '.wxi']) then
    Result:= not LLine.StartsWith('<!--') and TRegEx.IsMatch(LLine, '(?i)\b(Source|SourceFile|Name)\s*=')
  else
    Result:= TRegEx.IsMatch(LLine, '(?i)<(RcItem|DeployFile)\b');
end;

{ `Source: "fonts\*"`: no extension is written, so the folder is looked at. }
procedure AddOpenMask(var AShipped: TShipped; const AFile, ALine: string; const ASettings: TFontSettings);
begin
  var LMatch: TMatch:= TRegEx.Match(ALine, '(?i)^\s*(?:Source\s*:|File\s+(?:/\w+\s+)*)\s*"?([^";]*\\\*(?:\.\*)?)"?');
  if LMatch.Success then AddWritten(AShipped, AFile, LMatch.Groups[1].Value, ASettings);
end;

function CheckLines(const AFile: string; const ALines: TArray<string>; const ASettings: TFontSettings): TArray<TLintFinding>;
begin
  Result:= nil;
  var LExtension: string:= ExtractFileExt(AFile);
  for var I: Integer:= 0 to High(ALines) do
  begin
    if not PutsAFile(LExtension, ALines[I]) then Continue;
    var LShipped: TShipped:= ShippedIn(AFile, ALines[I], ASettings);
    if not LShipped.Any then AddOpenMask(LShipped, AFile, ALines[I], ASettings);
    if LShipped.Any then
      Result:= Result + [LShipped.Finding((if SameText(LExtension, '.dproj') then 'Project file ' else 'Setup script ') + ExtractFileName(AFile), AFile, I + 1)];
  end;
end;

{ The folder of the repository the project lies in, a few levels up; else the project folder. }
function RepositoryOf(const AFolder: string): string;
begin
  Result:= AFolder;
  var LFolder: string:= AFolder;
  for var I: Integer:= 0 to MOST_LEVELS_UP do
  begin
    for var LMark: string in REPOSITORY_MARKS do
      if DirectoryExists(TPath.Combine(LFolder, LMark)) or FileExists(TPath.Combine(LFolder, LMark)) then Exit(LFolder);
    LFolder:= ExtractFileDir(LFolder);
  end;
end;

procedure CollectScripts(const AFolder: string; ALevel: Integer; const AFiles: TList<string>);
begin
  for var LFile: string in TDirectory.GetFiles(AFolder) do
    if MatchText(ExtractFileExt(LFile), SCRIPT_EXTENSIONS) then AFiles.Add(LFile);
  if ALevel = MOST_LEVELS_DOWN then Exit;
  for var LFolder: string in TDirectory.GetDirectories(AFolder) do
  begin
    var LName: string:= ExtractFileName(LFolder);
    if not LName.StartsWith('.') and not LName.StartsWith('__') and not SameText(LName, 'node_modules') then CollectScripts(LFolder, ALevel + 1, AFiles);
  end;
end;

{ A script in the project folder is the project's. One elsewhere in the repository is, when it names the program file. }
function IsOurs(const AFile, AText, AProject: string): Boolean;
begin
  Result:= StartsText(IncludeTrailingPathDelimiter(ExtractFileDir(AProject)), AFile);
  var LName: string:= TPath.GetFileNameWithoutExtension(AProject);
  for var LExtension: string in OUTPUT_EXTENSIONS do
    Result:= Result or TRegEx.IsMatch(AText, '(?i)(?<![\w.-])' + TRegEx.Escape(LName + LExtension));
end;

{ Resource scripts only the project file names. One the program file links with $R is read there. }
function CheckCompiledScripts(const AProject: string; const AText: string; const ASettings: TFontSettings): TArray<TLintFinding>;
begin
  Result:= nil;
  var LProgram: string:= '';
  for var LExtension: string in PROGRAM_EXTENSIONS do
    if FileExists(ChangeFileExt(AProject, LExtension)) then LProgram:= LProgram + ReadSourceFileText(ChangeFileExt(AProject, LExtension));
  for var LMatch: TMatch in TRegEx.Matches(AText, '(?i)<RcCompile\s+Include="([^"]+\.rc)"') do
  begin
    var LScript: string:= ScriptPath(AProject, LMatch.Groups[1].Value);
    if FileExists(LScript) and not ContainsText(LProgram, TPath.GetFileNameWithoutExtension(LScript) + '.r') then
      Result:= Result + CheckScriptOfResources(LScript, ASettings);
  end;
end;

class function TV280FontFileRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ACtx.Wants(RULE_FONT_FILE) then Exit;
  var LSettings: TFontSettings:= TFontSettings.Read(ACtx.Cfg);
  var LProject: string:= if ACtx.ProjectPath <> '' then TPath.GetFullPath(ACtx.ProjectPath) else '';
  var LFiles: TList<string>:= TList<string>.Create;
  try
    if LProject <> '' then
      CollectScripts(RepositoryOf(ExtractFileDir(LProject)), 0, LFiles)
    else
    begin
      var LFolders: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      try
        for var LPath: string in ACtx.FilePaths do
          if LFolders.TryAdd(LowerCase(ExtractFileDir(LPath)), True) and DirectoryExists(ExtractFileDir(LPath)) then
            CollectScripts(ExtractFileDir(LPath), MOST_LEVELS_DOWN, LFiles);
      finally
        LFolders.Free;
      end;
    end;
    LFiles.Sort;
    for var LFile: string in LFiles do
    begin
      var LText: string:= ReadSourceFileText(LFile);
      if (LProject = '') or IsOurs(LFile, LText, LProject) then Result:= Result + CheckLines(LFile, LText.Replace(#13#10, #10).Split([#10]), LSettings);
    end;
  finally
    LFiles.Free;
  end;
  var LProjectFile: string:= ChangeFileExt(LProject, '.dproj');
  if (LProject = '') or not FileExists(LProjectFile) then Exit;
  var LText: string:= ReadSourceFileText(LProjectFile);
  Result:= Result + CheckLines(LProjectFile, LText.Replace(#13#10, #10).Split([#10]), LSettings) + CheckCompiledScripts(LProjectFile, LText, LSettings);
end;

end.
