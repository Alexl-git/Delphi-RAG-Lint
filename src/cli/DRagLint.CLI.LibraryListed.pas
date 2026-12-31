unit DRagLint.CLI.LibraryListed;

/// <summary>Listed units without a file, looked up in the library index the run reads: a unit that is there is not missing.</summary>
/// <remarks>The library indexes are read only. No state.</remarks>

interface

uses
  System.SysUtils,
  DRagLint.Index.Closure;

/// <summary>Sorts the listed units nothing was found for on disk into "missing" and "in the library with no symbols".</summary>
/// <param name="pUnits">The units without a file (MissingListedUnits).</param>
/// <param name="pLibraryDbs">The library indexes of this run; a file that is not there or cannot be read counts as not holding anything.</param>
/// <param name="pPrefix">Put before each line.</param>
/// <param name="pMissing">Gets a line for each unit that no library has.</param>
/// <param name="pNoSymbols">Gets a line for each unit whose file a library has, but without one symbol. A unit with symbols gets no line.</param>
/// <param name="pUnreadable">The file of a unit in the library that nothing could be read from, '' = none. Such a unit gets the line of
/// MissingUnitLine for it, in pMissing.</param>
procedure AddListedUnitLines(const pUnits: TArray<TListedUnit>; const pLibraryDbs: TArray<string>; const pPrefix: string;
  var pMissing, pNoSymbols: TArray<string>; const pUnreadable: TFunc<string, string>);

/// <summary>Writes the warning for the units in the library with no symbols and forgets them, so a watch says it once.</summary>
/// <param name="pLines">The lines of AddListedUnitLines; nothing is written for nil.</param>
procedure WriteNoSymbolUnits(var pLines: TArray<string>);

implementation

uses
  System.Generics.Collections,
  FireDAC.Comp.Client,
  FireDAC.DApt,
  DRagLint.Index.ListedUnits,
  DRagLint.Storage.FileMembership;

type
  TLibraryHit = record
    HasSymbols: Boolean;
    Text      : string; { the file and the index it is in }
  end;

procedure ReadHits(const pDb: string; const pWanted: TDictionary<string, TLibraryHit>);
const
  SQL_UNITS = 'SELECT f.path, EXISTS(SELECT 1 FROM symbols s WHERE s.file_id = f.id) FROM files f WHERE f.path LIKE ''%.pas''';
begin
  if not FileExists(pDb) then Exit;
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  var Query: TFDQuery:= TFDQuery.Create(nil);
  try
    try
      ConnectReadOnly(Conn, pDb);
      Query.Connection:= Conn;
      Query.FetchOptions.Unidirectional:= True;
      Query.Open(SQL_UNITS);
      while not Query.Eof do
      begin
        var Path: string:= Query.Fields[0].AsString;
        var Name: string:= ChangeFileExt(ExtractFileName(Path.Replace('/', '\')), '').ToLower;
        var Hit: TLibraryHit;
        if pWanted.TryGetValue(Name, Hit) and not Hit.HasSymbols then
        begin
          Hit.HasSymbols:= Query.Fields[1].AsInteger <> 0;
          Hit.Text:= Format('its file %s is in the library index %s', [Path, pDb]);
          pWanted[Name]:= Hit;
        end;
        Query.Next;
      end;
    except
      on E: Exception do
        Writeln(ErrOutput, Format('NOTE: the library index %s could not be read for the listed units (%s: %s)', [pDb, E.ClassName, E.Message]));
    end;
  finally
    Query.Free;
    Conn.Free;
  end;
end;

procedure AddListedUnitLines(const pUnits: TArray<TListedUnit>; const pLibraryDbs: TArray<string>; const pPrefix: string;
  var pMissing, pNoSymbols: TArray<string>; const pUnreadable: TFunc<string, string>);
begin
  if pUnits = nil then Exit;
  var Wanted: TDictionary<string, TLibraryHit>:= TDictionary<string, TLibraryHit>.Create;
  try
    for var Listed: TListedUnit in pUnits do Wanted.AddOrSetValue(Listed.UnitName.ToLower, Default(TLibraryHit));
    for var Db: string in pLibraryDbs do ReadHits(Db, Wanted);
    for var Listed: TListedUnit in pUnits do
    begin
      var Hit: TLibraryHit:= Wanted[Listed.UnitName.ToLower];
      if Hit.HasSymbols then Continue;
      var Unreadable: string:= pUnreadable(Listed.UnitName);
      if (Unreadable <> '') or (Hit.Text = '') then pMissing:= pMissing + [pPrefix + MissingUnitLine(Listed, Unreadable)]
      else
        pNoSymbols:= pNoSymbols + [Format('%sunit %s: %s with 0 symbols, so nothing of it can be looked up', [pPrefix, Listed.UnitName, Hit.Text])];
    end;
  finally
    Wanted.Free;
  end;
end;

procedure WriteNoSymbolUnits(var pLines: TArray<string>);
begin
  if pLines = nil then Exit;
  Writeln(Format('WARNING: %d unit(s) that the program lists are in the library index with 0 symbols:', [Length(pLines)]));
  for var Line: string in pLines do Writeln('  ', Line);
  pLines:= nil;
end;

end.
