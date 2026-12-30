unit DRagLint.Index.ListedUnits;

/// <summary>The units a program or package lists whose file is missing.</summary>
/// <remarks>dcc32 takes the file of "in", and where that is missing any unit of the name on its search path (measured with dcc32 37.0 on
/// 28 December 2026), a .dcu as well. So a unit is missing only when neither is there. The units of Delphi itself are left out by name:
/// without its sources on this PC nobody can look them up. No state.</remarks>

interface

uses
  DRagLint.Index.Closure;

/// <summary>The listed units nothing was found for.</summary>
/// <param name="pClosure">The answer of TClosureResolver.Resolve for the program.</param>
/// <param name="pLibraryFolders">The library path of Delphi: a unit there may have a .dcu and no source.</param>
/// <returns>In the order of the program; nil when every unit is there.</returns>
function MissingListedUnits(const pClosure: TClosureResult; const pLibraryFolders: TArray<string>): TArray<TListedUnit>;

/// <summary>One such unit as a line for a reader.</summary>
/// <param name="pUnit">The unit.</param>
/// <param name="pUnreadable">2.15: the file of that unit in the library, when the library could read nothing from it
/// (ISymbolStore.UnreadableUnitFile); '' = there is none.</param>
/// <returns>For example: unit uMain: file not found: sub\uMain.pas. A file that is there and was not readable is not called missing.</returns>
function MissingUnitLine(const pUnit: TListedUnit; const pUnreadable: string = ''): string;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DRagLint.Lint.ProjectChecks.Parse;

function HasCompiledUnit(const pName: string; const pFolders: TArray<string>): Boolean;
begin
  Result:= False;
  for var Folder: string in pFolders do
    if TFile.Exists(TPath.Combine(Folder, pName + '.dcu')) or TFile.Exists(TPath.Combine(Folder, pName + '.pas')) then Exit(True);
end;

function MissingListedUnits(const pClosure: TClosureResult; const pLibraryFolders: TArray<string>): TArray<TListedUnit>;
begin
  Result:= nil;
  for var Listed: TListedUnit in pClosure.Unresolved do
  begin
    if (Listed.InFile = '') and (IsStandardUnitAlias(Listed.UnitName) or IsRtlNamespaceUnit(Listed.UnitName)) then Continue;
    if not HasCompiledUnit(Listed.UnitName, pClosure.SearchPaths + pLibraryFolders) then Result:= Result + [Listed];
  end;
end;

function MissingUnitLine(const pUnit: TListedUnit; const pUnreadable: string): string;
begin
  if pUnreadable <> '' then Exit(Format('unit %s: found in the library, but nothing could be read from it: %s', [pUnit.UnitName, pUnreadable]));
  Result:= Format(if pUnit.InFile <> '' then 'unit %s: file not found: %s' else 'unit %s: not found in the project, on its search path or in the library',
    [pUnit.UnitName, pUnit.InFile]);
end;

end.
