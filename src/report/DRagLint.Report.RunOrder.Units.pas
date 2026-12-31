unit DRagLint.Report.RunOrder.Units;

{ drag-lint 2.14 -- lane STARTEND314: the units of one program for run-order: where each unit's source is, what it uses in the
  chosen platform and configuration, and its place in the order (DRagLint.Core.UnitOrder). Project and library units are read
  alike; nothing is written and no index is needed. }

interface

uses
  System.SysUtils, System.Generics.Collections, DRagLint.Preprocess.Types, DRagLint.Report.RunOrder.Code;

const
  /// <summary>How many calls deep run-order looks when nobody says otherwise.</summary>
  DEFAULT_CALL_DEPTH = 3;
  /// <summary>The deepest it can be asked for.</summary>
  MAX_CALL_DEPTH = 10;

type
  /// <summary>What is known of a unit.</summary>
  TRunUnitState = (usSource, usNoSource, usMissing);

  /// <summary>Which build of the program is meant.</summary>
  TRunOrderOptions = record
    /// <summary>A .dproj or .dpr that exists.</summary>
    ProjectFile: string;
    /// <summary>Win32 or Win64; '' = the active one of the project.</summary>
    Platform_: string;
    /// <summary>Debug, Release, ...; '' = the active one of the project.</summary>
    Config: string;
    /// <summary>More conditional symbols, as with dcc -D.</summary>
    Defines: TArray<string>;
    /// <summary>How many calls deep the content of a step is followed, 1 to MAX_CALL_DEPTH; 0 = DEFAULT_CALL_DEPTH.</summary>
    Depth: Integer;
  end;

  /// <summary>One unit of the program.</summary>
  /// <remarks>Owned by TRunUnits.</remarks>
  TRunUnit = class
  strict private
    FCode: TRunCode;
    FName: string;
    FFileName: string;
    FState: TRunUnitState;
    FIsOwn: Boolean;
    FUsedKeys: TArray<string>;
    FPlace: Integer;
  public
    destructor Destroy; override;
    /// <summary>The full name, unit scope included.</summary>
    property Name: string read FName write FName;
    /// <summary>The source file; '' without source.</summary>
    property FileName: string read FFileName write FFileName;
    property State: TRunUnitState read FState write FState;
    /// <summary>True for a file that the search path of the project itself finds.</summary>
    property IsOwn: Boolean read FIsOwn write FIsOwn;
    /// <summary>The keys of the units it uses, interface clause first.</summary>
    property UsedKeys: TArray<string> read FUsedKeys write FUsedKeys;
    /// <summary>1 = initialized first; 0 = not placed.</summary>
    property Place: Integer read FPlace write FPlace;
    /// <summary>The scan of the source; nil without source. Owned by this object.</summary>
    property Code: TRunCode read FCode write FCode;
  end;

  /// <summary>Told about one stretch of code that a step reaches.</summary>
  /// <param name="pUnit">Its unit; nil = the program file.</param>
  /// <param name="pBody">The stretch.</param>
  /// <returns>False ends the walk.</returns>
  TReachedCode = reference to function(pUnit: TRunUnit; const pBody: TCodeRange): Boolean;

  /// <summary>All units of one program, in initialization order.</summary>
  /// <remarks>Reads everything in Create; not thread-safe.</remarks>
  TRunUnits = class
  strict private
    FOptions: TRunOrderOptions;
    FProgramFile: string;
    FProgramCode: TRunCode;
    FProfile: TDefineProfile;
    FScopes: TArray<string>;
    FAliases: TDictionary<string, string>;
    FOwnFiles: TDictionary<string, string>;
    FLibraryFiles: TDictionary<string, string>;
    FBoundFiles: TDictionary<string, string>;
    FKeys: TDictionary<string, string>;
    FUnits: TObjectDictionary<string, TRunUnit>;
    FOrder: TList<TRunUnit>;
    FSearch: TArray<string>;
    FBelowVariants: TDictionary<string, Boolean>;
    FNamesVariant: Boolean;
    procedure FindProgram;
    procedure ReadProject;
    procedure ReadProfile;
    class procedure ListFolders(const pFolders: TArray<string>; pFiles: TDictionary<string, string>);
    function ActiveText(const pFile: string): string;
    function FileOf(const pName: string; out pIsOwn: Boolean): string;
    function KeyOf(const pWritten: string): string;
    function NewUnit(const pName, pFile: string; pIsOwn: Boolean): string;
    procedure ReadUnit(const pKey: string);
    procedure ListBelowVariants(const pKey: string);
    procedure AddVariants(const pKey: string);
    procedure PlaceUnits(const pRoots: TArray<string>);
    function UnitAt(const pKey: string): TRunUnit;
  public
    /// <summary>Reads the program and every unit it reaches.</summary>
    /// <param name="pOptions">The build that is meant.</param>
    /// <exception cref="EFileNotFoundException">The project names no program file that exists.</exception>
    /// <exception cref="EArgumentException">The program file is a package or a library.</exception>
    constructor Create(const pOptions: TRunOrderOptions);
    destructor Destroy; override;
    /// <summary>Finds a placed unit by its full or its written name, any case.</summary>
    /// <returns>The unit, or nil.</returns>
    function Find(const pName: string): TRunUnit;
    /// <summary>Finds a routine as a unit sees it: in the unit itself, then in the units it uses, the last one first.</summary>
    /// <param name="pFrom">The unit the call stands in; nil = the program file.</param>
    /// <param name="pName">The name as called.</param>
    /// <param name="pUnit">The unit that has the body; nil = the program file.</param>
    /// <param name="pRoutine">The routine.</param>
    /// <returns>False when no source of the program has it.</returns>
    function FindRoutine(pFrom: TRunUnit; const pName: string; out pUnit: TRunUnit; out pRoutine: TCodeRoutine): Boolean;
    /// <summary>Finds the routine that a call in a routine means: a method of its own class first, then as FindRoutine.</summary>
    /// <param name="pFrom">The unit the call stands in; nil = the program file.</param>
    /// <param name="pCaller">The heading name of the calling routine, TFoo.Bar; '' = a section or the main block.</param>
    /// <param name="pName">The name as called.</param>
    /// <param name="pUnit">The unit that has the body; nil = the program file.</param>
    /// <param name="pRoutine">The routine.</param>
    /// <returns>False when no source has it, and for a method called through an object: its class is not known.</returns>
    function FindCalled(pFrom: TRunUnit; const pCaller, pName: string; out pUnit: TRunUnit; out pRoutine: TCodeRoutine): Boolean;
    /// <summary>Walks a stretch of code and the routines it calls, nearest first, as deep as the options say.</summary>
    /// <param name="pUnit">The unit of the stretch; nil = the program file.</param>
    /// <param name="pRange">Where to begin.</param>
    /// <param name="pCaller">The heading name of the routine pRange is the body of, or ''.</param>
    /// <param name="pTell">Told once about each stretch, pRange first.</param>
    /// <remarks>The calls of a routine of Delphi's own sources are not followed.</remarks>
    procedure Reach(pUnit: TRunUnit; const pRange: TCodeRange; const pCaller: string; const pTell: TReachedCode);
    /// <summary>The build as resolved: no field is empty.</summary>
    property Options: TRunOrderOptions read FOptions;
    property ProgramFile: string read FProgramFile;
    property ProgramCode: TRunCode read FProgramCode;
    /// <summary>First initialized first, System and SysInit included.</summary>
    property Order: TList<TRunUnit> read FOrder;
  end;

/// <summary>True for a source file that comes with Delphi.</summary>
/// <param name="pFile">Full path.</param>
/// <returns>True below the folder of RAD Studio.</returns>
function IsDelphiSource(const pFile: string): Boolean;

/// <summary>What names one body of the program.</summary>
/// <param name="pUnit">Its unit; nil = the program file.</param>
/// <param name="pBody">The body.</param>
/// <returns>A key for a dictionary.</returns>
function BodyKey(pUnit: TRunUnit; const pBody: TCodeRange): string;

implementation

uses
  System.Classes, System.IOUtils, System.RegularExpressions,
  DRagLint.Core.DelphiName, DRagLint.Core.Encoding, DRagLint.Core.UnitOrder, DRagLint.Index.Closure, DRagLint.Report.RunOrder.Variants, DRagLint.Preprocess, DRagLint.Preprocess.Profile,
  DRagLint.Project.DefineProfile, DRagLint.Project.LegacyOptions, DRagLint.Project.Resolver, DRagLint.Project.TargetStudio;

const
  DEFAULT_SCOPES: array [0..13] of string = ('System', 'Xml', 'Data', 'Datasnap', 'Web', 'Soap', 'Winapi', 'System.Win', 'Vcl',
    'Vcl.Imaging', 'Vcl.Touch', 'Vcl.Samples', 'Vcl.Shell', 'Bde');
  VARIANTS_UNIT = 'System.Variants';
  IMPLIED_UNITS: array [0..1] of string = ('System', 'SysInit');

function IsDelphiSource(const pFile: string): Boolean;
begin
  Result:= pFile.ToLower.Contains('\embarcadero\studio\');
end;

function BodyKey(pUnit: TRunUnit; const pBody: TCodeRange): string;
begin
  Result:= Format('%s:%d', [if Assigned(pUnit) then pUnit.Name else '', pBody.From]);
end;

{ TRunUnit }

destructor TRunUnit.Destroy;
begin
  FCode.Free;
  inherited Destroy;
end;

{ TRunUnits }

constructor TRunUnits.Create(const pOptions: TRunOrderOptions);
begin
  inherited Create;
  FOptions:= pOptions;
  FOptions.ProjectFile:= TPath.GetFullPath(pOptions.ProjectFile);
  if FOptions.Depth <= 0 then FOptions.Depth:= DEFAULT_CALL_DEPTH;
  FAliases:= TDictionary<string, string>.Create;
  FOwnFiles:= TDictionary<string, string>.Create;
  FLibraryFiles:= TDictionary<string, string>.Create;
  FBoundFiles:= TDictionary<string, string>.Create;
  FKeys:= TDictionary<string, string>.Create;
  FUnits:= TObjectDictionary<string, TRunUnit>.Create([doOwnsValues]);
  FOrder:= TList<TRunUnit>.Create;
  FBelowVariants:= TDictionary<string, Boolean>.Create;
  FindProgram;
  ReadProject;
  ReadProfile;
  FProgramCode:= TRunCode.Create(ActiveText(FProgramFile));
  if not FProgramCode.IsProgram or FProgramCode.IsWord(0, 'package') or FProgramCode.IsWord(0, 'library') then
    raise EArgumentException.CreateFmt('%s is not a program: a package or a library has no start and end of its own', [FProgramFile]);

  var Roots: TArray<string>:= nil;
  for var Implied: string in IMPLIED_UNITS do Roots:= Roots + [KeyOf(Implied)];
  for var Used: TUsedUnit in FProgramCode.UsedUnits do
    if Used.InFile <> '' then
    begin
      var Listed: string:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(FProgramFile), Used.InFile));
      if FileExists(Listed) then FBoundFiles.TryAdd(LowerCase(Used.Name), Listed);
    end;
  for var Used: TUsedUnit in FProgramCode.UsedUnits do Roots:= Roots + [KeyOf(Used.Name)];

  FNamesVariant:= VariantUseOf(FProgramCode) <> vuNone;
  PlaceUnits(Roots);
  { linked because a source names the type, and no unit needs it before itself: behind all others }
  if FNamesVariant and (UnitAt(KeyOf(VARIANTS_UNIT)).Place = 0) then PlaceUnits(Roots + [KeyOf(VARIANTS_UNIT)]);
end;

procedure TRunUnits.PlaceUnits(const pRoots: TArray<string>);
begin
  FOrder.Clear;
  for var Placed: TPlacedUnit in UnitRunOrder(pRoots,
    function(pKey: string): Boolean
    begin
      Result:= True;
    end,
    function(pKey: string): TArray<string>
    begin
      ReadUnit(pKey);
      Result:= UnitAt(pKey).UsedKeys;
    end) do
  begin
    FOrder.Add(UnitAt(Placed.Key));
    UnitAt(Placed.Key).Place:= FOrder.Count;
  end;
end;

destructor TRunUnits.Destroy;
begin
  FProgramCode.Free;
  FBelowVariants.Free;
  FOrder.Free;
  FUnits.Free;
  FKeys.Free;
  FBoundFiles.Free;
  FLibraryFiles.Free;
  FOwnFiles.Free;
  FAliases.Free;
  inherited Destroy;
end;

procedure TRunUnits.FindProgram;
begin
  FProgramFile:= FOptions.ProjectFile;
  if SameText(ExtractFileExt(FProgramFile), '.dproj') then
  begin
    var Main: TMatch:= TNameRegEx.Match(TSourceFile.TextOrSkip(FProgramFile), '<MainSource>\s*([^<]+?)\s*</MainSource>', [roIgnoreCase]);
    FProgramFile:= if Main.Success then TPath.GetFullPath(TPath.Combine(ExtractFilePath(FOptions.ProjectFile), Main.Groups[1].Value))
      else ChangeFileExt(FOptions.ProjectFile, '.dpr');
  end;
  if not FileExists(FProgramFile) then raise EFileNotFoundException.CreateFmt('no program file: %s', [FProgramFile]);
end;

procedure TRunUnits.ReadProject;
var
  Dproj, Content: string;
  Own: TArray<string>;
  Aliases: TArray<TPair<string, string>>;
begin
  Dproj:= if SameText(ExtractFileExt(FOptions.ProjectFile), '.dproj') then FOptions.ProjectFile else ChangeFileExt(FProgramFile, '.dproj');
  Own:= [ExtractFileDir(FProgramFile)];
  Aliases:= nil;
  if FileExists(Dproj) then
  begin
    FOptions.ProjectFile:= Dproj;
    Content:= TSourceFile.TextOrSkip(Dproj);
    FScopes:= DprojUnitScopes(Content);
    Aliases:= DprojUnitAliases(Content);
    Own:= Own + TClosureResolver.ProjectSearchPaths(Dproj);
  end
  else
  begin
    var Legacy: TLegacyOptions:= ReadLegacyOptions(FProgramFile);
    Aliases:= Legacy.Aliases;
    Own:= Own + Legacy.UnitPaths;
  end;
  for var DefaultScope: string in DEFAULT_SCOPES do FScopes:= FScopes + [DefaultScope];
  for var Pair: TPair<string, string> in Aliases do FAliases.TryAdd(LowerCase(Pair.Key), Pair.Value);

  var Resolver: TProjectResolver:= ResolveTargetStudio(FOptions.ProjectFile).OpenResolver;
  try
    var Library_: TArray<string>:= Resolver.ResolveLibraryPaths;
    ListFolders(Own, FOwnFiles);
    ListFolders(Library_, FLibraryFiles);
    FSearch:= Own + Library_;
  finally
    Resolver.Free;
  end;
end;

procedure TRunUnits.ReadProfile;
begin
  var Active: TActiveBuild:= ResolveActiveBuild(FOptions.ProjectFile, FOptions.Platform_, FOptions.Config, False);
  FOptions.Platform_:= Active.Platform;
  FOptions.Config:= Active.Config;
  if SameText(ExtractFileExt(FOptions.ProjectFile), '.dproj') then
    FProfile:= ProfileFromDproj(FOptions.ProjectFile, FOptions.Platform_, FOptions.Config)
  else
  begin
    FProfile:= BuiltinsProfile(FOptions.Platform_);
    FProfile.Defines:= FProfile.Defines + LegacyProjectDefines(FProgramFile);
  end;
  FProfile.Defines:= FProfile.Defines + FOptions.Defines;
end;

{ A .pas wins over a .dcu of the same name; the first folder wins among equals. }
class procedure TRunUnits.ListFolders(const pFolders: TArray<string>; pFiles: TDictionary<string, string>);
const
  MASKS: array [0..1] of string = ('*.pas', '*.dcu');
begin
  for var Mask: string in MASKS do
    for var Folder: string in pFolders do
    begin
      if not TDirectory.Exists(Folder) then Continue;
      for var FileName: string in TDirectory.GetFiles(Folder, Mask) do
        pFiles.TryAdd(LowerCase(TPath.GetFileNameWithoutExtension(FileName)), FileName);
    end;
end;

function TRunUnits.ActiveText(const pFile: string): string;
var
  Active: TPPOptions;
begin
  Result:= TSourceFile.TextOrSkip(pFile);
  Active:= TPPOptionsDefault;
  Active.Profile:= FProfile;
  Active.IncludeMode:= 'defines-only';
  Active.BaseDir:= ExtractFileDir(pFile);
  Active.SearchPaths:= FSearch;
  Result:= TEncoding.UTF8.GetString(Preprocess(EnsureUtf8Bytes(TEncoding.UTF8.GetBytes(Result)), Active));
end;

function TRunUnits.FileOf(const pName: string; out pIsOwn: Boolean): string;
begin
  var Lower: string:= LowerCase(pName);
  pIsOwn:= FBoundFiles.TryGetValue(Lower, Result) or FOwnFiles.TryGetValue(Lower, Result);
  if not pIsOwn and not FLibraryFiles.TryGetValue(Lower, Result) then Result:= '';
end;

function TRunUnits.NewUnit(const pName, pFile: string; pIsOwn: Boolean): string;
var
  Unit_: TRunUnit;
begin
  Result:= LowerCase(pName);
  if FUnits.ContainsKey(Result) then Exit;
  Unit_:= TRunUnit.Create;
  FUnits.Add(Result, Unit_);
  Unit_.IsOwn:= pIsOwn;
  Unit_.State:= if pFile = '' then usMissing else if SameText(ExtractFileExt(pFile), '.pas') then usSource else usNoSource;
  Unit_.Name:= if pFile = '' then pName else TPath.GetFileNameWithoutExtension(pFile);
  if Unit_.State = usSource then Unit_.FileName:= pFile;
end;

{ The unit a written name means, as dcc finds it: the alias, the name itself, then the name behind each unit scope. }
function TRunUnits.KeyOf(const pWritten: string): string;
var
  Name, Found: string;
  Own: Boolean;
begin
  if FKeys.TryGetValue(LowerCase(pWritten), Result) then Exit;
  if not FAliases.TryGetValue(LowerCase(pWritten), Name) then Name:= pWritten;
  Found:= FileOf(Name, Own);
  if Found = '' then
    for var UnitScope: string in FScopes do
    begin
      Found:= FileOf(UnitScope + '.' + Name, Own);
      if Found = '' then Continue;
      Name:= UnitScope + '.' + Name;
      Break;
    end;
  Result:= NewUnit(Name, Found, Own);
  FKeys.Add(LowerCase(pWritten), Result);
end;

{ KeyOf makes the unit with the key it returns. }
function TRunUnits.UnitAt(const pKey: string): TRunUnit;
begin
  Result:= FUnits[pKey];
end;

{ System.Variants and every unit it uses itself. The compiler makes none of them use System.Variants, whatever their source names. }
procedure TRunUnits.ListBelowVariants(const pKey: string);
begin
  if not FBelowVariants.TryAdd(pKey, True) then Exit;
  ReadUnit(pKey);
  for var Used: string in UnitAt(pKey).UsedKeys do ListBelowVariants(Used);
end;

{ The use of System.Variants that no uses clause names. }
procedure TRunUnits.AddVariants(const pKey: string);
begin
  if FBelowVariants.ContainsKey(pKey) then Exit;
  var Use: TVariantUse:= VariantUseOf(UnitAt(pKey).Code);
  if Use = vuNone then Exit;
  if FBelowVariants.Count = 0 then
  begin
    for var Implied: string in IMPLIED_UNITS do FBelowVariants.AddOrSetValue(KeyOf(Implied), True);
    ListBelowVariants(KeyOf(VARIANTS_UNIT));
  end;
  if FBelowVariants.ContainsKey(pKey) then Exit;
  FNamesVariant:= True;
  if Use = vuWorks then UnitAt(pKey).UsedKeys:= UnitAt(pKey).UsedKeys + [KeyOf(VARIANTS_UNIT)];
end;

procedure TRunUnits.ReadUnit(const pKey: string);
begin
  var Unit_: TRunUnit:= UnitAt(pKey);
  if (Unit_.State <> usSource) or Assigned(Unit_.Code) then Exit;
  Unit_.Code:= TRunCode.Create(ActiveText(Unit_.FileName));
  for var Used: TUsedUnit in Unit_.Code.UsedUnits do Unit_.UsedKeys:= Unit_.UsedKeys + [KeyOf(Used.Name)];
  AddVariants(pKey);
end;

function TRunUnits.Find(const pName: string): TRunUnit;
var
  Key: string;
begin
  if not FKeys.TryGetValue(LowerCase(pName), Key) then Key:= LowerCase(pName);
  if not FUnits.TryGetValue(Key, Result) or (Result.Place = 0) then Result:= nil;
end;

function TRunUnits.FindRoutine(pFrom: TRunUnit; const pName: string; out pUnit: TRunUnit; out pRoutine: TCodeRoutine): Boolean;
var
  Code: TRunCode;
  Keys: TArray<string>;
  Name: string;
begin
  pUnit:= pFrom;
  Code:= if Assigned(pFrom) then pFrom.Code else FProgramCode;
  Name:= pName;
  if Code.FindRoutine(Name, pRoutine) then Exit(True);
  { Unit.Routine: the longest unit name in front }
  var Dot: Integer:= Name.LastIndexOf('.');
  while Dot > 0 do
  begin
    var Named: TRunUnit:= Find(Name.Substring(0, Dot));
    if Assigned(Named) then
    begin
      pUnit:= Named;
      Exit(Assigned(Named.Code) and Named.Code.FindRoutine(Name.Substring(Dot + 1), pRoutine));
    end;
    Dot:= Name.Substring(0, Dot).LastIndexOf('.');
  end;
  if Assigned(pFrom) then
    Keys:= pFrom.UsedKeys
  else
    for var Used: TUsedUnit in FProgramCode.UsedUnits do Keys:= Keys + [KeyOf(Used.Name)];
  for var I: Integer:= Length(Keys) - 1 downto 0 do
  begin
    pUnit:= UnitAt(Keys[I]);
    if Assigned(pUnit.Code) and pUnit.Code.FindRoutine(Name, pRoutine) then Exit(True);
  end;
  pUnit:= nil;
  Result:= False;
end;

function TRunUnits.FindCalled(pFrom: TRunUnit; const pCaller, pName: string; out pUnit: TRunUnit; out pRoutine: TCodeRoutine): Boolean;
const
  OWN_PREFIX = 'Self.';
var
  Name: string;
begin
  Name:= if pName.StartsWith(OWN_PREFIX, True) then pName.Substring(Length(OWN_PREFIX)) else pName;
  var Dot: Integer:= pCaller.LastIndexOf('.');
  if (Dot > 0) and not Name.Contains('.') then
  begin
    pUnit:= pFrom;
    var Code: TRunCode:= if Assigned(pFrom) then pFrom.Code else FProgramCode;
    if Code.FindRoutine(pCaller.Substring(0, Dot + 1) + Name, pRoutine) then Exit(True);
  end;
  Result:= FindRoutine(pFrom, Name, pUnit, pRoutine);
end;

procedure TRunUnits.Reach(pUnit: TRunUnit; const pRange: TCodeRange; const pCaller: string; const pTell: TReachedCode);
type
  TStop = record
    Unit_: TRunUnit;
    Body: TCodeRange;
    Name: string;
    Level: Integer;
  end;
var
  Waiting: TQueue<TStop>;
  Seen: TDictionary<string, Boolean>;
  Stop, Next: TStop;
  Routine: TCodeRoutine;
begin
  if not pRange.Exists then Exit;
  Waiting:= TQueue<TStop>.Create;
  Seen:= TDictionary<string, Boolean>.Create;
  try
    Stop.Unit_:= pUnit;
    Stop.Body:= pRange;
    Stop.Name:= pCaller;
    Stop.Level:= 0;
    Seen.Add(BodyKey(pUnit, pRange), True);
    Waiting.Enqueue(Stop);
    while Waiting.Count > 0 do
    begin
      Stop:= Waiting.Dequeue;
      if not pTell(Stop.Unit_, Stop.Body) then Exit;
      if Stop.Level = FOptions.Depth then Continue;
      if (Stop.Level > 0) and Assigned(Stop.Unit_) and IsDelphiSource(Stop.Unit_.FileName) then Continue;
      for var Action: TCodeAction in (if Assigned(Stop.Unit_) then Stop.Unit_.Code else FProgramCode).Actions(Stop.Body) do
      begin
        if (Action.Kind <> caCall) or not FindCalled(Stop.Unit_, Stop.Name, Action.Target, Next.Unit_, Routine) then Continue;
        Next.Body:= Routine.Body;
        Next.Name:= Routine.Name;
        Next.Level:= Stop.Level + 1;
        if Seen.TryAdd(BodyKey(Next.Unit_, Next.Body), True) then Waiting.Enqueue(Next);
      end;
    end;
  finally
    Seen.Free;
    Waiting.Free;
  end;
end;
end.
