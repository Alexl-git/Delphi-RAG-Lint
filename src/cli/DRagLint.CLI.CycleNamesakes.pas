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

/// <summary>Refuses a `cycles --fix` run over a unit name that several indexed files carry.</summary>
/// <param name="AStore">The open index of the project; must not be nil.</param>
/// <param name="ASccs">The circular groups (lower-case unit stems).</param>
/// <param name="AOnly">The group the run is for, 1-based; 0 (or out of range) = every group.</param>
/// <returns>'' when every file the run could edit has a unit name of its own; else the complete message, naming the
/// files. Looked at: the units of the group(s) and every indexed unit that uses one of them (the plan edits those
/// too). A namesake of any other unit does not matter.</returns>
function CycleNamesakeRefusal(const AStore: ISymbolStore; const ASccs: TList<TArray<string>>; AOnly: Integer): string;

implementation

uses
  System.SysUtils, System.StrUtils;

const
  UNIT_EXTENSIONS: array[0..2] of string = ('.pas', '.dpr', '.dpk');

{ A used unit name without its unit scope: 'Vcl.Forms' -> 'forms'. }
function LeafName(const AName: string): string;
begin
  Result:= LowerCase(Copy(AName, LastDelimiter('.', AName) + 1, MaxInt));
end;

function CycleNamesakeRefusal(const AStore: ISymbolStore; const ASccs: TList<TArray<string>>; AOnly: Integer): string;
begin
  Result:= '';
  var Members: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Files: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  var Edited: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var I:= 0 to ASccs.Count - 1 do
      if (AOnly < 1) or (AOnly > ASccs.Count) or (AOnly = I + 1) then
        for var Stem: string in ASccs[I] do
        begin
          Members.AddOrSetValue(LowerCase(Stem), True);
          Members.AddOrSetValue(LeafName(Stem), True); { a user may leave the unit scope out }
          Edited.AddOrSetValue(LowerCase(Stem), True);
        end;
    for var Fid: Int64 in AStore.GetUnitFileIds do
    begin
      var Path: string:= ReplaceStr(AStore.GetFilePath(Fid), '/', '\');
      if not MatchText(ExtractFileExt(Path), UNIT_EXTENSIONS) then Continue;
      var Stem: string:= LowerCase(ChangeFileExt(ExtractFileName(Path), ''));
      var Known: TArray<string>;
      if not Files.TryGetValue(Stem, Known) then Known:= nil;
      if not MatchText(Path, Known) then Files.AddOrSetValue(Stem, Known + [Path]);
      for var Used in AStore.GetUnitUsesForFile(Fid) do
        if Members.ContainsKey(LowerCase(Used.UnitName)) or Members.ContainsKey(LeafName(Used.UnitName)) then
        begin
          Edited.AddOrSetValue(Stem, True);
          Break;
        end;
    end;
    var Lines: TArray<string>:= nil;
    for var Stem: string in Edited.Keys do
    begin
      var Known: TArray<string>;
      if Files.TryGetValue(Stem, Known) and (Length(Known) > 1) then
      begin
        TArray.Sort<string>(Known);
        Lines:= Lines + [Format('%s fits %d indexed files: %s', [Stem, Length(Known), string.Join(', ', Known)])];
      end;
    end;
    if Lines = nil then Exit;
    TArray.Sort<string>(Lines);
    Result:= 'cycles --fix: ' + string.Join('; ', Lines) + ' -- nothing written; index the project alone (index --project <x.dproj> --db <db> --rebuild)';
  finally
    Edited.Free;
    Files.Free;
    Members.Free;
  end;
end;

end.
