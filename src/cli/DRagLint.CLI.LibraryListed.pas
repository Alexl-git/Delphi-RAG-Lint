unit DRagLint.CLI.LibraryListed;

/// <summary>Listed units without a file, looked up in the library index the run reads: a unit that is there is not missing.</summary>
/// <remarks>The library indexes are read only. No state.</remarks>

interface

uses
  System.SysUtils,
  DRagLint.Index.Closure;

/// <summary>The lines for the listed units nothing was found for on disk, without those a library of the run knows.</summary>
/// <param name="pUnits">The units without a file (MissingListedUnits).</param>
/// <param name="pLibraryDbs">The library indexes of this run; a file that is not there or cannot be read counts as not holding anything.</param>
/// <param name="pPrefix">Put before each line.</param>
/// <param name="pLines">Gets MissingUnitLine of each such unit. A unit a library has with symbols gets no line; one whose file a library
/// has without a symbol is named as found and not readable.</param>
/// <param name="pUnreadable">Asked when pLibraryDbs do not have the file: the file of that unit in the library that nothing could be
/// read from, '' = none.</param>
procedure AddListedUnitLines(const pUnits: TArray<TListedUnit>; const pLibraryDbs: TArray<string>; const pPrefix: string;
  var pLines: TArray<string>; const pUnreadable: TFunc<string, string>);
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
    Path      : string; { the file; '' = no library has it }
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
          Hit.Path:= Path;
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
  var pLines: TArray<string>; const pUnreadable: TFunc<string, string>);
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
      var Unreadable: string:= Hit.Path;
      if Unreadable = '' then Unreadable:= pUnreadable(Listed.UnitName);
      pLines:= pLines + [pPrefix + MissingUnitLine(Listed, Unreadable)];
    end;
  finally
    Wanted.Free;
  end;
end;

end.
