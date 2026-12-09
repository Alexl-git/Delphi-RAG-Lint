unit DLT.T4fs15.H2Common;

/// <summary>Shared helpers of the h2 twins of DTEST4F slice 15 (run_reftype_refs, run_self_field_refs, run_purity_emit, run_uba_typed_method_modes,
/// run_proptree_ancestry_bridge): the DlSqlite.Query rows as typed records, the "{ M-... }" marker scan of the probe sources, and a scratch copy of a
/// fixture folder.</summary>
/// <remarks>Reads go through the engine's own `sql --json` verb on the scratch database (read-only authorizer), never a real index. Not thread-safe.
/// Category T4fs15.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.T2c4.Common;

type
  /// <summary>One row of the refs table the runners read: start line, kind, name text.</summary>
  TH2Ref = record
    /// <summary>refs.start_line.</summary>
    Line: Integer;
    /// <summary>refs.kind.</summary>
    Kind: string;
    /// <summary>refs.name_text.</summary>
    Name: string;
  end;

  /// <summary>Helpers shared by the h2 twins.</summary>
  TH2 = class
  public
    /// <summary>The "{ M-NAME }" markers of a source text: marker name to its 1-based line (the last one wins, as the runner's hashtable).</summary>
    /// <param name="pText">The source text.</param>
    /// <returns>A new dictionary (case-insensitive keys); the caller frees it.</returns>
    class function Markers(const pText: string): TDictionary<string, Integer>;
    /// <summary>All refs rows of the file whose path ends with pFileName (SQL LIKE, so case-insensitive).</summary>
    /// <param name="pFx">The scratch folder (engine cwd).</param>
    /// <param name="pDb">The scratch database.</param>
    /// <param name="pFileName">The file name suffix.</param>
    /// <returns>The rows.</returns>
    class function RefRows(pFx: TC4Fx; const pDb, pFileName: string): TArray<TH2Ref>;
    /// <summary>Copies every *.pas of a repo-relative folder into a scratch folder.</summary>
    /// <param name="pRepoRel">Folder below the repo root.</param>
    /// <param name="pDest">Destination folder (created).</param>
    class procedure CopyPas(const pRepoRel, pDest: string);
    /// <summary>The 'M-x' style label list of a loop: pMarker + pMid + each name.</summary>
    /// <param name="pMarker">Marker.</param>
    /// <param name="pMid">Text between marker and name, with spaces.</param>
    /// <param name="pNames">Names.</param>
    /// <returns>The labels.</returns>
    class function Labels(const pMarker, pMid: string; const pNames: array of string): TArray<string>;
  end;

implementation

uses
  System.IOUtils,
  System.Types,
  DLT.Paths,
  DLT.TwinKit;

const
  SQL_ROW_LIMIT = '1000000';
  MARK_OPEN = '{ M-';

class function TH2.Markers(const pText: string): TDictionary<string, Integer>;
begin
  Result:= TDictionary<string, Integer>.Create(TEqualityComparer<string>.Construct(function(const A, B: string): Boolean begin Result:= SameText(A, B); end, function(const A: string): Integer begin Result:= A.ToLower.GetHashCode; end));
  var Lines: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
  begin
    var P: Integer:= Lines[I].IndexOf(MARK_OPEN);
    if P >= 0 then
      Result.AddOrSetValue(Lines[I].Substring(P + 2, Lines[I].IndexOf(' }', P) - (P + 2)), I + 1);
  end;
end;

class function TH2.RefRows(pFx: TC4Fx; const pDb, pFileName: string): TArray<TH2Ref>;
begin
  Result:= nil;
  var Q: string:= 'select r.start_line, r.kind, r.name_text from refs r join files f on f.id = r.file_id where f.path like ''%' +
    pFileName.Replace('''', '''''') + '''';
  var Rows: TTwinRows:= TTwinKit.Sql(pFx, pDb, Q, SQL_ROW_LIMIT);
  for var I: Integer:= 0 to Rows.Count - 1 do
  begin
    var R: TH2Ref;
    R.Line:= StrToIntDef(Rows.Rows[I][0], 0);
    R.Kind:= Rows.Rows[I][1];
    R.Name:= Rows.Rows[I][2];
    Result:= Result + [R];
  end;
end;

class procedure TH2.CopyPas(const pRepoRel, pDest: string);
begin
  TDirectory.CreateDirectory(pDest);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(pRepoRel), '*.pas') do
    TFile.Copy(F, TPath.Combine(pDest, ExtractFileName(F)), True);
end;

class function TH2.Labels(const pMarker, pMid: string; const pNames: array of string): TArray<string>;
begin
  Result:= nil;
  for var N: string in pNames do
    Result:= Result + [pMarker + pMid + N];
end;

end.
