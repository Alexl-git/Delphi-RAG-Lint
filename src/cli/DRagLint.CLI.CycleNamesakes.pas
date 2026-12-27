unit DRagLint.CLI.CycleNamesakes;

// ---------------------------------------------------------------------------
// 2.9 W42C: `cycles --fix` knows a unit by its NAME (the planner and the uses graph are keyed by the unit stem, the last
// indexed file wins), so with two indexed files of one unit name it planned, and with --apply wrote, the one that is not
// in the project. The run is refused instead, before anything is planned.
// ---------------------------------------------------------------------------

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Interfaces;

/// <summary>Names the unit names among AStems that several indexed files carry.</summary>
/// <param name="AStore">The open index; must not be nil.</param>
/// <param name="AStems">Lower-case unit stems.</param>
/// <returns>'' when each has at most one file; else "x fits 2 indexed files: a, b", joined with "; ".</returns>
function AmbiguousStems(const AStore: ISymbolStore; const AStems: TArray<string>): string;

/// <summary>Why a circular group cannot be planned: a unit of it has a namesake.</summary>
/// <param name="AStore">The open index of the project; must not be nil.</param>
/// <param name="ASccs">The circular groups (lower-case unit stems).</param>
/// <param name="AOnly">The group asked for, 1-based; 0 (or out of range) = no particular one.</param>
/// <param name="AEveryGroup">With AOnly = 0: True = report any group's namesake (the report prints every group);
/// False = report only when every group has one (a scan can take another group).</param>
/// <returns>'' when there is nothing to refuse, else the ambiguous names with their files. A namesake of a unit that
/// is in no asked group does not count.</returns>
function CycleNamesakeText(const AStore: ISymbolStore; const ASccs: TList<TArray<string>>; AOnly: Integer; AEveryGroup: Boolean): string;

implementation

uses
  System.SysUtils, System.StrUtils, System.Math;

const
  UNIT_EXTENSIONS: array[0..2] of string = ('.pas', '.dpr', '.dpk');

function AmbiguousStems(const AStore: ISymbolStore; const AStems: TArray<string>): string;
begin
  Result:= '';
  var Files: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  try
    for var Fid: Int64 in AStore.GetUnitFileIds do
    begin
      var Path: string:= ReplaceStr(AStore.GetFilePath(Fid), '/', '\');
      if not MatchText(ExtractFileExt(Path), UNIT_EXTENSIONS) then Continue;
      var Stem: string:= LowerCase(ChangeFileExt(ExtractFileName(Path), ''));
      var Known: TArray<string>;
      if not Files.TryGetValue(Stem, Known) then Known:= nil;
      if not MatchText(Path, Known) then Files.AddOrSetValue(Stem, Known + [Path]);
    end;
    var Lines: TArray<string>:= nil;
    for var Wanted: string in AStems do
    begin
      var Known: TArray<string>;
      if Files.TryGetValue(LowerCase(Wanted), Known) and (Length(Known) > 1) then
      begin
        TArray.Sort<string>(Known);
        var Line: string:= Format('%s fits %d indexed files: %s', [LowerCase(Wanted), Length(Known), string.Join(', ', Known)]);
        if not MatchText(Line, Lines) then Lines:= Lines + [Line];
      end;
    end;
    TArray.Sort<string>(Lines);
    Result:= string.Join('; ', Lines);
  finally
    Files.Free;
  end;
end;

function CycleNamesakeText(const AStore: ISymbolStore; const ASccs: TList<TArray<string>>; AOnly: Integer; AEveryGroup: Boolean): string;
begin
  if InRange(AOnly, 1, ASccs.Count) then Exit(AmbiguousStems(AStore, ASccs[AOnly - 1]));
  var All: TArray<string>:= nil;
  var Clean: Boolean:= False;
  for var Group: TArray<string> in ASccs do
  begin
    All:= All + Group;
    if AmbiguousStems(AStore, Group) = '' then Clean:= True;
  end;
  Result:= if Clean and not AEveryGroup then '' else AmbiguousStems(AStore, All);
end;

end.
