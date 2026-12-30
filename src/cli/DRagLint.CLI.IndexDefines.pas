unit DRagLint.CLI.IndexDefines;

/// <summary>2.15: the conditional defines of an index that has no project file: `index <folder> --define NAME`, and "defines" of a library
/// or folder section in the manifest.</summary>
/// <remarks>A library is compiled with symbols its sources do not set (EUREKALOG, USE_X). Without them the index holds the branches that
/// nobody compiles. A project names its symbols in its project file, so none of this is for a project. The names become a part of the
/// fingerprint of the index: with others every file is read again. No state.</remarks>

interface

uses
  DRagLint.Index.Manifest,
  DRagLint.Project.DefineProfile;

/// <summary>Reads what the user or the manifest gave.</summary>
/// <param name="pTokens">NAME or NAME=number; one token may hold several, separated by a semicolon or a comma.</param>
/// <param name="pBad">Receives the first token that is neither; '' when all are good.</param>
/// <returns>Lowercased, each once, sorted: the same set always gives the same text.</returns>
function ReadDefines(const pTokens: TArray<string>; out pBad: string): TArray<string>;

/// <summary>Adds defines to a build.</summary>
/// <param name="pBuild">Changed: its profile. A name that is there already gets the new number.</param>
/// <param name="pDefines">The answer of ReadDefines.</param>
procedure AddDefines(var pBuild: TActiveBuild; const pDefines: TArray<string>);

/// <summary>The part of the fingerprint.</summary>
/// <param name="pDefines">The answer of ReadDefines.</param>
/// <returns>';adef=a,b=3'; '' without defines, so that the fingerprint of every other index stays as it was.</returns>
function DefinesLimb(const pDefines: TArray<string>): string;

/// <summary>The defines a finished index was built with.</summary>
/// <param name="pFingerprint">Its stored fingerprint.</param>
/// <returns>As ReadDefines gives them; nil when it was built with none.</returns>
function StoredDefines(const pFingerprint: string): TArray<string>;

/// <summary>The defines the manifest names for an index file.</summary>
/// <param name="pManifest">The manifest.</param>
/// <param name="pDb">The index file. A library section whose index is built by hand ("targetCompiler") is found by it too.</param>
/// <returns>The "defines" of the section, unread; nil when no library or folder section with defines writes to that file.</returns>
function ManifestDefines(const pManifest: TIndexManifest; const pDb: string): TArray<string>;

/// <summary>Why this index run cannot take --define.</summary>
/// <param name="pTokens">What was typed behind --define.</param>
/// <param name="pAll">The run is index --all.</param>
/// <param name="pTarget">What the run indexes: a folder, a file or a project file.</param>
/// <returns>A sentence for the user; '' when it can, and without --define.</returns>
function DefineRefusal(const pTokens: TArray<string>; pAll: Boolean; const pTarget: string): string;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  System.SysUtils,
  DRagLint.CLI.LibraryReady,
  DRagLint.Index.Plan,
  DRagLint.Preprocess.Profile,
  DRagLint.Project.Resolver;

const
  LIMB = 'adef=';

{ NAME, or NAME=number, in one spelling; '' = it is neither. The preprocessor counts with whole numbers only. }
function PlainDefine(const pToken: string): string;
begin
  var Name  : string;
  var Value : string;
  var Number: Integer;
  var Valued: Boolean:= SplitDefineToken(LowerCase(Trim(pToken)), Name, Value);
  Result:= '';
  if not IsValidIdent(Name) or (Valued <> pToken.Contains('=')) then Exit;
  if not Valued then Exit(Name);
  if TryStrToInt(Value, Number) then Result:= Name + '=' + IntToStr(Number);
end;

function ReadDefines(const pTokens: TArray<string>; out pBad: string): TArray<string>;
begin
  pBad  := '';
  Result:= nil;
  for var Token: string in string.Join(';', pTokens).Split([';', ',']) do
  begin
    if Trim(Token) = '' then Continue;
    var Name: string:= PlainDefine(Token);
    if Name = '' then
    begin
      pBad:= Trim(Token);
      Exit(nil);
    end;
    if not MatchStr(Name, Result) then Result:= Result + [Name];
  end;
  TArray.Sort<string>(Result);
end;

procedure AddDefines(var pBuild: TActiveBuild; const pDefines: TArray<string>);
begin
  for var Token: string in pDefines do
  begin
    var Name : string;
    var Value: string;
    var Valued: Boolean:= SplitDefineToken(Token, Name, Value);
    if IndexText(Name, pBuild.Profile.Defines) < 0 then pBuild.Profile.Defines:= pBuild.Profile.Defines + [Name];
    if Valued then pBuild.Profile.NumericDefines:= pBuild.Profile.NumericDefines + [TPair<string, Integer>.Create(Name, StrToInt(Value))];
  end;
end;

function DefinesLimb(const pDefines: TArray<string>): string;
begin
  Result:= if Length(pDefines) = 0 then '' else ';' + LIMB + string.Join(',', pDefines);
end;

function StoredDefines(const pFingerprint: string): TArray<string>;
begin
  var Bad: string;
  Result:= ReadDefines([FingerprintLimbValue(pFingerprint, LIMB)], Bad);
end;

function ManifestDefines(const pManifest: TIndexManifest; const pDb: string): TArray<string>;
begin
  Result:= nil;
  var Any: Boolean:= False;
  for var Section: TIndexSection in pManifest.Sections do Any:= Any or (Length(Section.Defines) > 0);
  if not Any then Exit; { the usual case costs no plan }
  var Resolver: TProjectResolver:= TProjectResolver.Create;
  try
    for var Item: TPlanSection in ResolvePlan(pManifest, nil, Resolver).Items do
      if (Item.Mode <> smClosure) and SameFileName(ExpandFileName(Item.DbPath), ExpandFileName(pDb)) then Exit(Item.Defines);
  finally
    Resolver.Free;
  end;
end;

function DefineRefusal(const pTokens: TArray<string>; pAll: Boolean; const pTarget: string): string;
begin
  Result:= '';
  if Length(pTokens) = 0 then Exit;
  if pAll then Exit('--define is for index <folder>; index --all takes the symbols of a section from "defines" in the manifest.');
  if MatchText(ExtractFileExt(pTarget), ['.dproj', '.dpr', '.dpk']) then Exit('--define is for index <folder>; the symbols of a project stand in its project file.');
  var Bad: string;
  ReadDefines(pTokens, Bad);
  if Bad <> '' then Result:= Format('--define takes a name, or NAME=number (got "%s").', [Bad]);
end;

end.
