unit DRagLint.V290.UsesReach;

{ Which of the units beside a project are reached through its uses clauses, although the compile closure does not hold their file.
  The closure looks for a unit in the project folder and on the search path of the .dproj. A unit that lies elsewhere (the source
  of the VCL, a library, a folder that only the IDE knows) is named in a uses clause and still has no file there. unit-not-in-dpr
  took "no file in the closure" for "not reached through uses". }

interface

uses
  System.Generics.Collections
  , DRagLint.Preprocess.Types
  ;

type
  /// <summary>The units a set of source files reaches through uses clauses, among a set of named candidates.</summary>
  /// <remarks>Reads the files in the constructor and holds no file open. A clause counts when at least one configuration of the
  /// project compiles it. Not thread-safe while it is being built; read-only afterwards.</remarks>
  TUsesReach = class
  strict private
    FProject   : string;
    FCandidates: TDictionary<string, string>;
    FByShort   : TDictionary<string, TArray<string>>;
    FReached   : TDictionary<string, Boolean>;
    FNamed     : TDictionary<string, Boolean>;
    FLibRoots  : TArray<string>;
    FLibClasses: TDictionary<string, Boolean>;
    FProfiles  : TArray<TDefineProfile>;
    procedure LoadShortNames(const AScopes: TArray<string>);
    procedure LoadProfiles;
    function ActiveNames(const APath: string): TArray<string>;
    function CandidatesOf(const AName: string): TArray<string>;
    function NamesCandidate(const ANames: TArray<string>): Boolean;
    procedure Walk(const ASources: TArray<string>);
    function LibraryFiles: TDictionary<string, string>;
    procedure LoadLibraryClasses;
  public
    /// <summary>Follows the uses clauses of the sources, and of every candidate they reach.</summary>
    /// <param name="AProject">The .dproj, or the .dpr / .dpk of a project without one: names the conditional defines and the
    /// unit scope names.</param>
    /// <param name="ASources">The units of the project and its program file.</param>
    /// <param name="ACandidates">Unit name in lower case -> full path of its file. Copied.</param>
    /// <param name="ALibraryRoots">The library folders, each searched without its subfolders by LibraryDeclares.</param>
    constructor Create(const AProject: string; const ASources: TArray<string>; const ACandidates: TDictionary<string, string>;
      const ALibraryRoots: TArray<string>);
    destructor Destroy; override;
    /// <summary>Whether a uses clause names the unit, directly or through another candidate that is reached.</summary>
    /// <param name="AUnit">Unit name in any letter case.</param>
    /// <returns>False for a unit that only an inactive conditional branch names.</returns>
    function Reaches(const AUnit: string): Boolean;
    /// <summary>Whether a library unit that a uses clause names declares the class.</summary>
    /// <param name="AClass">Class name in any letter case.</param>
    /// <returns>False also when the library folders hold no source of the unit.</returns>
    /// <remarks>The first call reads the source of every library unit the project names.</remarks>
    function LibraryDeclares(const AClass: string): Boolean;
  end;

/// <summary>The files a project can be told to list. Without a .dproj nothing tells an own unit in another folder from the VCL or
/// a library, so for a program only its folder and the folders below it count. A package keeps every file: its sources lie beside
/// its folder as a rule.</summary>
/// <param name="AFiles">Full or relative paths.</param>
/// <param name="AProject">The project file; a .dpr means a program that has no .dproj.</param>
/// <returns>The paths as given, in their order; AFiles itself for every other project file.</returns>
function ListableUnits(const AFiles: TArray<string>; const AProject: string): TArray<string>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.IOUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Core.Encoding
  , DRagLint.Preprocess
  , DRagLint.Preprocess.Profile
  , DRagLint.Lint.ProjectChecks.Parse
  ;

const
  EXT_DPROJ = '.dproj';
  EXT_DPR   = '.dpr';
  { what dcc puts before a short name in a project that keeps the default unit scope names }
  RTL_SCOPES: array[0..11] of string = ('system', 'system.win', 'winapi', 'vcl', 'vcl.imaging', 'vcl.touch', 'vcl.samples',
    'vcl.shell', 'data', 'data.win', 'bde', 'fmx');
  RX_LITERAL     = '''[^''\r\n]*''';
  RX_USES        = '\buses\b([^;]*);';
  RX_UNIT        = '[A-Za-z_]\w*(?:\s*\.\s*\w+)*';
  WORD_IN        = 'in';
  RX_CONDITIONAL = '(?:\{|\(\*)\$(?:IF|ELSE)';
  RX_CLASS       = '\b([A-Za-z_]\w*)\s*=\s*(?:packed\s+)?class\b(?!\s*(?:of\b|;))';
  ANY_UNIT       = '*.pas';

function ListableUnits(const AFiles: TArray<string>; const AProject: string): TArray<string>;
begin
  if not SameText(ExtractFileExt(AProject), EXT_DPR) then Exit(AFiles);
  Result:= nil;
  var Folder: string:= IncludeTrailingPathDelimiter(ExtractFilePath(TPath.GetFullPath(AProject)));
  for var Path: string in AFiles do
    if StartsText(Folder, TPath.GetFullPath(Path)) then Result:= Result + [Path];
end;

function TextOf(const APath: string): string;
begin
  try
    Result:= TSourceFile.ReadAllText(APath);
  except
    on E: Exception do Result:= ''; // an unreadable file reaches nothing; the callers only advise
  end;
end;

{ Every name in a uses clause of the text, comments and literals left out. }
function UsesNames(const AText: string): TArray<string>;
begin
  Result:= nil;
  var Code: string:= TRegEx.Replace(StripPasCommentsKeepLayout(AText), RX_LITERAL, ' ');
  var UnitName: TRegEx:= TRegEx.Create(RX_UNIT);
  var Space: TRegEx:= TRegEx.Create('\s+');
  for var Clause: TMatch in TRegEx.Matches(Code, RX_USES, [roIgnoreCase]) do
    for var Name: TMatch in UnitName.Matches(Clause.Groups[1].Value) do
      if not SameText(Name.Value, WORD_IN) then Result:= Result + [LowerCase(Space.Replace(Name.Value, ''))];
end;

constructor TUsesReach.Create(const AProject: string; const ASources: TArray<string>; const ACandidates: TDictionary<string, string>;
  const ALibraryRoots: TArray<string>);
begin
  inherited Create;
  FLibRoots  := ALibraryRoots;
  FNamed     := TDictionary<string, Boolean>.Create;
  FProject   := AProject;
  FCandidates:= TDictionary<string, string>.Create(ACandidates);
  FByShort   := TDictionary<string, TArray<string>>.Create;
  FReached   := TDictionary<string, Boolean>.Create;
  LoadShortNames(if SameText(ExtractFileExt(AProject), EXT_DPROJ) then DprojUnitScopes(TextOf(AProject)) else nil);
  Walk(ASources);
end;

destructor TUsesReach.Destroy;
begin
  FLibClasses.Free;
  FNamed.Free;
  FReached.Free;
  FByShort.Free;
  FCandidates.Free;
  inherited Destroy;
end;

procedure TUsesReach.LoadShortNames(const AScopes: TArray<string>);
begin
  var Scopes: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Scope: string in RTL_SCOPES do Scopes.AddOrSetValue(Scope, True);
    for var Scope: string in AScopes do Scopes.AddOrSetValue(LowerCase(Scope), True);
    for var Key: string in FCandidates.Keys do
    begin
      var Dot: Integer:= LastDelimiter('.', Key);
      if (Dot = 0) or not Scopes.ContainsKey(Copy(Key, 1, Dot - 1)) then Continue;
      var Short: string:= Copy(Key, Dot + 1, MaxInt);
      var Known: TArray<string>:= nil;
      FByShort.TryGetValue(Short, Known);
      FByShort.AddOrSetValue(Short, Known + [Key]);
    end;
  finally
    Scopes.Free;
  end;
end;

{ One profile for each configuration and platform the project builds; a project without a .dproj has one. }
procedure TUsesReach.LoadProfiles;
begin
  if FProfiles <> nil then Exit;
  if not SameText(ExtractFileExt(FProject), EXT_DPROJ) then
  begin
    var Own: TDefineProfile:= BuiltinsProfile('Win32');
    Own.Defines:= Own.Defines + LegacyProjectDefines(FProject);
    FProfiles:= [Own];
    Exit;
  end;
  var Text: string:= TextOf(FProject);
  var Platforms: TArray<string>:= DprojEnabledPlatforms(Text);
  if Platforms = nil then Platforms:= ['Win32'];
  var Configs: TArray<string>:= DprojConfigNames(Text);
  if Configs = nil then Configs:= [''];
  for var Platform: string in Platforms do
    for var Config: string in Configs do FProfiles:= FProfiles + [ProfileFromDproj(FProject, Platform, Config)];
end;

function TUsesReach.CandidatesOf(const AName: string): TArray<string>;
begin
  if FCandidates.ContainsKey(AName) then Result:= [AName]
  else if not FByShort.TryGetValue(AName, Result) then Result:= nil;
end;

function TUsesReach.NamesCandidate(const ANames: TArray<string>): Boolean;
begin
  Result:= False;
  for var Name: string in ANames do
    if CandidatesOf(Name) <> nil then Exit(True);
end;

{ The conditional branches are judged only in a file that names a candidate. }
function TUsesReach.ActiveNames(const APath: string): TArray<string>;
begin
  var Text: string:= TextOf(APath);
  Result:= UsesNames(Text);
  if not NamesCandidate(Result) or not TRegEx.IsMatch(Text, RX_CONDITIONAL, [roIgnoreCase]) then Exit;
  LoadProfiles;
  var Options: TPPOptions:= TPPOptionsDefault;
  Options.IncludeMode:= 'defines-only';
  Options.BaseDir:= ExtractFileDir(APath);
  var Every: TArray<string>:= Result;
  Result:= nil;
  try
    for var Profile: TDefineProfile in FProfiles do
    begin
      Options.Profile:= Profile;
      Result:= Result + UsesNames(TEncoding.UTF8.GetString(Preprocess(EnsureUtf8Bytes(TEncoding.UTF8.GetBytes(Text)), Options)));
    end;
  except
    on E: Exception do Result:= Every; // a file the preprocessor cannot follow: every branch counts, as in the closure
  end;
end;

procedure TUsesReach.Walk(const ASources: TArray<string>);
begin
  var Queue: TQueue<string>:= TQueue<string>.Create;
  try
    for var Source: string in ASources do Queue.Enqueue(Source);
    while Queue.Count > 0 do
      for var Name: string in ActiveNames(Queue.Dequeue) do
      begin
        FNamed.AddOrSetValue(Name, True);
        for var Key: string in CandidatesOf(Name) do
        begin
          var Path: string;
          if FCandidates.TryGetValue(Key, Path) and FReached.TryAdd(Key, True) then Queue.Enqueue(Path);
        end;
      end;
  finally
    Queue.Free;
  end;
end;

function TUsesReach.Reaches(const AUnit: string): Boolean;
begin
  Result:= FReached.ContainsKey(LowerCase(AUnit));
end;

{ Unit name in lower case -> its file; the first folder wins, as on a search path. The caller frees it. }
function TUsesReach.LibraryFiles: TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  for var Root: string in FLibRoots do
    if TDirectory.Exists(Root) then
      for var Path: string in TDirectory.GetFiles(Root, ANY_UNIT) do
        Result.TryAdd(LowerCase(TPath.GetFileNameWithoutExtension(Path)), Path);
end;

procedure TUsesReach.LoadLibraryClasses;
begin
  FLibClasses:= TDictionary<string, Boolean>.Create;
  var ClassDecl: TRegEx:= TRegEx.Create(RX_CLASS, [roIgnoreCase]);
  var Files: TDictionary<string, string>:= LibraryFiles;
  try
    for var Name: string in FNamed.Keys do
    begin
      var Path: string:= '';
      if not Files.TryGetValue(Name, Path) and not Name.Contains('.') then
        for var Scope: string in RTL_SCOPES do
          if Files.TryGetValue(Scope + '.' + Name, Path) then Break;
      if Path = '' then Continue;
      for var Match: TMatch in ClassDecl.Matches(StripPasCommentsKeepLayout(TextOf(Path))) do
        FLibClasses.AddOrSetValue(LowerCase(Match.Groups[1].Value), True);
    end;
  finally
    Files.Free;
  end;
end;

function TUsesReach.LibraryDeclares(const AClass: string): Boolean;
begin
  if FLibClasses = nil then LoadLibraryClasses;
  Result:= FLibClasses.ContainsKey(LowerCase(AClass));
end;

end.
