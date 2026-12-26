unit DRagLint.CLI.RepoEventGlobals;

{ drag-lint 2.9 -- lane FEV29-B: which names of stored event code are variables of a unit. Such a variable lives as long as the
  program, so all threads of a server share it. The project index knows the declarations; whether a constant can be
  written is read from the source. }

interface

uses
  DRagLint.FieldRepo.FieldEvents;

/// <summary>Finds variables of units in the project index of this command line.</summary>
/// <param name="pDb">The index (--db); '' = none.</param>
/// <returns>The finder; nil when there is no index or it cannot be read.</returns>
/// <remarks>Only the project index is asked, never the platform library. The index is opened read-only and stays open as long as
/// the finder lives.</remarks>
function EventGlobalFinder(const pDb: string): TFevGlobalFinder;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.Model, // dl:unit DRagLint.Core.Model accepted -- the threadvar word is what the extractor stores
  DRagLint.Core.Interfaces,
  DRagLint.Core.Encoding,
  DRagLint.CLI.Common;

const
  SECTION_IMPLEMENTATION = 'implementation';
  PAT_WRITEABLE = '(?i)\{\$(?:J|WRITEABLECONST\s+)(\+|-|ON|OFF)\s*\}';

{ A constant with a type where the directive J+ holds. }
function IsWriteable(const pLines: TArray<string>; pLine: Integer; const pName: string): Boolean;
var
  VI: Integer;
  VMatch: TMatch;
  VDirective: TRegEx;
begin
  Result := False;
  if (pLine > Length(pLines)) or not TRegEx.IsMatch(pLines[pLine - 1], '(?i)\b' + TRegEx.Escape(pName) + '\s*:') then
    Exit;
  VDirective := TRegEx.Create(PAT_WRITEABLE);
  for VI := 0 to pLine - 1 do
    for VMatch in VDirective.Matches(pLines[VI]) do
      Result := (VMatch.Groups[1].Value = '+') or SameText(VMatch.Groups[1].Value, 'ON');
end;

{ What a symbol is, when it is shared by all threads. }
function SharedText(const pStore: ISymbolStore; const pSymbol: TSymbol; const pUnit: string): string;
var
  VFile, VUnit: string;
  VLines: TArray<string>;
begin
  Result := '';
  if pSymbol.Kind not in [skVarDecl, skConstDecl] then
    Exit;
  VFile := pStore.GetFilePath(pSymbol.FileId);
  VUnit := TPath.GetFileNameWithoutExtension(VFile);
  { of the unit itself, not of a class or a routine; another unit does not see the implementation section }
  if not SameText(pSymbol.QualifiedName, VUnit + '.' + pSymbol.Name) or SameText(pSymbol.Section, SECTION_IMPLEMENTATION) or
    ((pUnit <> '') and not SameText(pUnit, VUnit)) then
    Exit;
  VLines := if TFile.Exists(VFile) then TSourceFile.ReadAllLines(VFile) else nil;
  if pSymbol.Kind = skConstDecl then
  begin
    if not IsWriteable(VLines, pSymbol.StartLine, pSymbol.Name) then
      Exit;
    Result := 'a constant that can be written, of unit ';
  end
  else if pSymbol.Directives.Contains(VAR_DIRECTIVE_THREADVAR) then
    Exit
  else
    Result := 'a variable of unit ';
  Result := Result + Format('%s (%s:%d)', [VUnit, VFile, pSymbol.StartLine]);
end;

function EventGlobalFinder(const pDb: string): TFevGlobalFinder;
var
  VStore: ISymbolStore;
  VOk: Boolean;
begin
  if (pDb = '') or not TFile.Exists(pDb) then
    Exit(nil);
  VStore := OpenReadOnlyStore(ExpandFileName(pDb), VOk, True);
  if not VOk or (VStore = nil) then
    Exit(nil);
  Result := function(const pName: string): string
    var
      VSymbol: TSymbol;
      VDot: Integer;
    begin
      Result := '';
      VDot := pName.LastIndexOf('.');
      for VSymbol in VStore.FindSymbolsByExactName(pName.Substring(VDot + 1)) do
        if Result = '' then
          Result := SharedText(VStore, VSymbol, if VDot > 0 then pName.Substring(0, VDot) else '');
    end;
end;

end.
