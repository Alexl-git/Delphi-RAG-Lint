unit DRagLint.Project.RequiredPackages;

/// <summary>What a Delphi package project gets from the packages in its `requires` clause: the units they contain
/// and the types those units declare. The project index holds neither -- it is the compile closure, and a unit of a
/// required package reaches the compiler through the .dcp, not through its source. When the source lies on the search path, the
/// closure holds it all the same, and the package must not list it (IsMemberFile).</summary>
/// <remarks>Reads package and unit SOURCE only (.dpk, .pas). A required package whose .dpk is not found beside the
/// project or in its project group (rtl, vcl, a vendor package) contributes nothing: the platform library index
/// answers for those.</remarks>

interface

uses
  System.Generics.Collections
  ;

type
  /// <summary>One class or interface declared in the interface section of a unit of a required package.</summary>
  TRequiredPackageType = record
    /// <summary>The type name as declared, without type parameters.</summary>
    Name: string;
    /// <summary>'class' or 'interface' (a dispinterface counts as interface).</summary>
    Kind: string;
    /// <summary>The text between the heritage parentheses, on one line; '' when the declaration names no ancestor.</summary>
    Heritage: string;
    /// <summary>Full path of the declaring .pas file.</summary>
    UnitFile: string;
  end;

  /// <summary>The units and types one package project reaches through its `requires` clause, followed through the
  /// required packages' own `requires`.</summary>
  /// <remarks>A project that is no package, or whose package source cannot be read, has none. Reads the files on the
  /// first question of each kind and keeps the answer. Not thread-safe.</remarks>
  TRequiredPackages = class
  strict private
    FProjectFile: string;
    FUnits      : TDictionary<string, string>;
    FTypes      : TDictionary<string, TRequiredPackageType>;
    procedure AddContained(const APackageFile, AText: string);
    procedure AddRequired(const APackageFile, AText: string; const ASeen: TDictionary<string, Boolean>);
    procedure LoadUnits;
    procedure LoadTypes;
  public
    /// <summary>Prepares the lookup; reads nothing yet.</summary>
    /// <param name="AProjectFile">The project: its .dproj or .dpk. '' or a file that does not exist gives an
    /// empty lookup.</param>
    constructor Create(const AProjectFile: string);
    /// <summary>Releases the lookup.</summary>
    destructor Destroy; override;
    /// <summary>Finds the source of a unit that a required package contains.</summary>
    /// <param name="AUnitName">The unit name as a uses clause writes it; any letter case, compared whole
    /// (`Foo.Bar` is not `Bar`).</param>
    /// <param name="AUnitFile">The full path the `contains` clause gives for it; '' when the clause gives none.</param>
    /// <returns>True when a required package lists the unit in its `contains` clause.</returns>
    function FindUnit(const AUnitName: string; out AUnitFile: string): Boolean; // dl:ok query-name-with-effect@7761 -- REVIEWED 2026-12-24 FPFIX26-3: the effect is the lazy first read of the package sources, kept for the next question
    /// <summary>Whether a required package contains this very file.</summary>
    /// <param name="AFile">Full path of a .pas file.</param>
    /// <returns>True when a required package lists the unit, with this path or without one. A package that lists such a unit too
    /// does not load beside the other one, so nobody may be told to add it.</returns>
    function IsMemberFile(const AFile: string): Boolean;
    /// <summary>Finds a class or interface declared by a unit of a required package.</summary>
    /// <param name="ATypeName">The bare type name, any letter case.</param>
    /// <param name="AType">The declaration; empty when not found.</param>
    /// <returns>True when exactly one unit file of the required packages declares the name. Two declaring units
    /// answer False: which one a use means is not known here.</returns>
    function FindType(const ATypeName: string; out AType: TRequiredPackageType): Boolean; // dl:ok query-name-with-effect@64f3 -- REVIEWED 2026-12-24 FPFIX26-3: Try-style lookup: the out parameter is the answer
  end;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils
  , System.IOUtils
  , System.RegularExpressions
  , DRagLint.Lint.ProjectChecks.Parse { StripPasCommentsKeepLayout: the shared comment scrubber }
  ;

const
  EXT_PACKAGE = '.dpk';
  PATTERN_CLAUSE = '\b%s\b([^;]*);';
  PATTERN_UNIT_ITEM = '([A-Za-z_][\w.]*)\s*(?:in\s*''([^'']*)'')?\s*(?:,|\z)';
  PATTERN_GROUP_MEMBER = '<Projects\s+Include="([^"]+)"';
  { Name [<T>] = class / interface [(heritage)]; a forward declaration and `class of` are no declaration. }
  PATTERN_TYPE = '^\s*(\w+)\s*(?:<[^<>=]*>)?\s*=\s*(class|interface|dispinterface)\b(?!\s*(?:;|of\b))' +
    '\s*(?:abstract\b|sealed\b)?\s*(?:\(([^)]*)\))?';
  GROUP_UNIT_PATH = 2; { PATTERN_UNIT_ITEM: the path after `in` }
  GROUP_HERITAGE = 3; { PATTERN_TYPE: the text in the parentheses }
  GROUP_DEPTH = 2; { the project folder and its parent, where a .groupproj normally sits }

{ The text of AFile; '' when it cannot be read. }
function TextOf(const AFile: string): string;
begin
  Result:= '';
  if (AFile = '') or not TFile.Exists(AFile) then Exit;
  try
    Result:= TSourceFile.ReadAllText(AFile);
  except  // dl:ok try-except-swallowed@2bb3 -- REVIEWED 2026-12-24 FPFIX26-3: by contract: an unreadable file contributes no package, no unit and no type
    on E: Exception do Exit;  // dl:ok catch-all-not-handled@ffe9 -- REVIEWED 2026-12-24 FPFIX26-3: same contract: a lint run goes on without the file
  end;
end;

{ The text of a .dpk with its comments blanked; '' when it cannot be read or is no package source. }
function PackageText(const APackageFile: string): string;
begin
  Result:= StripPasCommentsKeepLayout(TextOf(APackageFile));
  if not TRegEx.IsMatch(Result, '\A\s*package\b', [roIgnoreCase]) then Result:= '';
end;

{ The .dpk of package AName: beside ANearFile, or a member of a project group in that folder or its parent. }
function PackageSourceOf(const AName, ANearFile: string): string;
begin
  var Dir: string:= ExtractFileDir(ANearFile);
  Result:= TPath.Combine(Dir, AName + EXT_PACKAGE);
  if TFile.Exists(Result) then Exit;
  var RxMember: TRegEx:= TRegEx.Create(PATTERN_GROUP_MEMBER, [roIgnoreCase]);
  for var Level: Integer:= 1 to GROUP_DEPTH do
  begin
    if not TDirectory.Exists(Dir) then Break;
    for var Group: string in TDirectory.GetFiles(Dir, '*.groupproj') do
      for var M: TMatch in RxMember.Matches(TextOf(Group)) do
      begin
        Result:= ChangeFileExt(TPath.GetFullPath(TPath.Combine(Dir, M.Groups[1].Value)), EXT_PACKAGE);
        if SameText(TPath.GetFileNameWithoutExtension(Result), AName) and TFile.Exists(Result) then Exit;
      end;
    Dir:= ExtractFileDir(Dir);
  end;
  Result:= '';
end;

{ Adds the units the `contains` clause of a required package lists. }
procedure TRequiredPackages.AddContained(const APackageFile, AText: string);
begin
  var Clause: TMatch:= TRegEx.Match(AText, Format(PATTERN_CLAUSE, ['contains']), [roIgnoreCase]);
  if not Clause.Success then Exit;
  for var Item: TMatch in TRegEx.Matches(Clause.Groups[1].Value, PATTERN_UNIT_ITEM, [roIgnoreCase]) do
  begin
    var Path: string:= if Item.Groups.Count > GROUP_UNIT_PATH then Item.Groups[GROUP_UNIT_PATH].Value else '';
    if Path <> '' then Path:= TPath.GetFullPath(TPath.Combine(ExtractFileDir(APackageFile), Path));
    FUnits.TryAdd(LowerCase(Item.Groups[1].Value), Path);
  end;
end;

{ Adds the units of every package that APackageFile requires, and of the packages those require. ASeen holds the
  packages already followed and stops a circular `requires`. }
procedure TRequiredPackages.AddRequired(const APackageFile, AText: string; const ASeen: TDictionary<string, Boolean>);
begin
  var Clause: TMatch:= TRegEx.Match(AText, Format(PATTERN_CLAUSE, ['requires']), [roIgnoreCase]);
  if not Clause.Success then Exit;
  for var Name: string in Clause.Groups[1].Value.Split([',']) do
  begin
    var Source: string:= PackageSourceOf(Trim(Name), APackageFile);
    if (Source = '') or not ASeen.TryAdd(LowerCase(Source), True) then Continue;
    var Text: string:= PackageText(Source);
    AddContained(Source, Text);
    AddRequired(Source, Text, ASeen);
  end;
end;

procedure TRequiredPackages.LoadUnits;
begin
  if Assigned(FUnits) then Exit;
  FUnits:= TDictionary<string, string>.Create;
  if FProjectFile = '' then Exit;
  var Own : string:= ChangeFileExt(ExpandFileName(FProjectFile), EXT_PACKAGE);
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    Seen.Add(LowerCase(Own), True);
    AddRequired(Own, PackageText(Own), Seen);
  finally
    Seen.Free;
  end;
end;

procedure TRequiredPackages.LoadTypes;
begin
  if Assigned(FTypes) then Exit;
  LoadUnits;
  FTypes:= TDictionary<string, TRequiredPackageType>.Create;
  var RxImplementation: TRegEx:= TRegEx.Create('^\s*implementation\b', [roIgnoreCase, roMultiLine]);
  var RxType          : TRegEx:= TRegEx.Create(PATTERN_TYPE, [roIgnoreCase, roMultiLine]);
  var RxBlanks        : TRegEx:= TRegEx.Create('\s+');
  for var UnitFile: string in FUnits.Values do
  begin
    var Text: string:= StripPasCommentsKeepLayout(TextOf(UnitFile));
    var Impl: TMatch:= RxImplementation.Match(Text);
    if Impl.Success then Text:= Copy(Text, 1, Impl.Index - 1);
    for var M: TMatch in RxType.Matches(Text) do
    begin
      var T: TRequiredPackageType;
      T.Name    := M.Groups[1].Value;
      T.Kind    := if SameText(M.Groups[2].Value, 'class') then 'class' else 'interface';
      T.Heritage:= if M.Groups.Count > GROUP_HERITAGE then Trim(RxBlanks.Replace(M.Groups[GROUP_HERITAGE].Value, ' ')) else '';
      T.UnitFile:= UnitFile;
      var Have: TRequiredPackageType;
      { a name two units declare is kept with no file: ambiguous, FindType answers False }
      if FTypes.TryGetValue(LowerCase(T.Name), Have) and not SameText(Have.UnitFile, UnitFile) then T.UnitFile:= '';
      FTypes.AddOrSetValue(LowerCase(T.Name), T);
    end;
  end;
end;
constructor TRequiredPackages.Create(const AProjectFile: string);
begin
  inherited Create;
  FProjectFile:= AProjectFile;
end;

destructor TRequiredPackages.Destroy;
begin
  FTypes.Free;
  FUnits.Free;
  inherited Destroy;
end;

function TRequiredPackages.FindUnit(const AUnitName: string; out AUnitFile: string): Boolean;
begin
  LoadUnits;
  Result:= FUnits.TryGetValue(LowerCase(AUnitName), AUnitFile);
end;

function TRequiredPackages.IsMemberFile(const AFile: string): Boolean;
begin
  var Listed: string;
  Result:= FindUnit(TPath.GetFileNameWithoutExtension(AFile), Listed) and ((Listed = '') or SameText(Listed, TPath.GetFullPath(AFile)));
end;

function TRequiredPackages.FindType(const ATypeName: string; out AType: TRequiredPackageType): Boolean;
begin
  LoadTypes;
  Result:= FTypes.TryGetValue(LowerCase(ATypeName), AType) and (AType.UnitFile <> '');
  if not Result then AType:= Default(TRequiredPackageType);
end;

end.
