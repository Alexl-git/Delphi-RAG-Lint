unit DRagLint.Index.LspEdges;

{ 2.2 LSPS7P (owner decision 2026-12-21, LSP3D slice S7): call edges bound from DelphiLSP type facts.

  The DL resolve pass never sees an lsp edge: `index` drops them all BEFORE its link and calls stages (DropLspEdges)
  and binds them again as its LAST stage (ApplyLspEdges), from the typefacts sidecar. So the DL edge set, and every
  stage derived from it (dispatch, purity), is identical with and without facts, on every machine. A site the DL
  resolver binds keeps its DL edge (the replace rule); a fact whose files changed, or that is gone, binds nothing on
  the next run (the drop rule). Design: C:\TEMP\claude\lanes\v171\LSPS7P\NOTES.md and the LSP3D spec section 4. }

interface

uses
    FireDAC.Comp.Client
  ;

type
  /// <summary>What one lsp-edges stage did; printed by LspEdgeSummary.</summary>
  TLspEdgeCounts = record
    /// <summary>Facts that can bind a call (answered, with a declaration location).</summary>
    Facts   : Integer;
    /// <summary>Facts whose site file and declaration file still have the hashes they were asked with.</summary>
    Used    : Integer;
    /// <summary>Facts whose site or declaration file changed since (or is gone): ignored.</summary>
    Stale   : Integer;
    /// <summary>Sites given an lsp edge.</summary>
    Bound   : Integer;
    /// <summary>Sites the DL resolver bound itself (a call edge, or since 2.4 an external target: a library or intrinsic
    /// binding): its binding stays, no lsp edge.</summary>
    DlBound : Integer;
    /// <summary>Used facts with no call site at their position, or no single routine at their declaration.</summary>
    NoTarget: Integer;
    /// <summary>Used facts refused because the answered routine's owner is neither the receiver's type, one of its
    /// ancestors, nor a helper of one of them (2.4 LSPCHAINS24).</summary>
    OwnerMismatch: Integer;
  end;

/// <summary>Deletes every lsp edge, so the DL stages that follow see their own edges only.</summary>
/// <param name="pConn">A writable index connection.</param>
/// <returns>Rows deleted; 0 when the column does not exist (nothing to drop, nothing written).</returns>
function DropLspEdges(const pConn: TFDCustomConnection): Integer;

/// <summary>Binds the DL-unbound call sites that a fresh DelphiLSP fact answers, as lsp edges.</summary>
/// <param name="pConn">A writable index connection; its DL edges are complete (the calls stage ran or was skipped).</param>
/// <param name="pFactsPath">The typefacts sidecar of this index (TypeFactsPathFor).</param>
/// <param name="pCounts">What the stage did; zero when it did not run.</param>
/// <returns>False when the sidecar does not exist (nothing read, nothing written); True otherwise.</returns>
/// <exception cref="ETypeFactsStore">The sidecar has another schema version.</exception>
/// <remarks>A fact is used while its site file and declaration file still hash as when it was asked. Its site = the
/// call / member-access refs at (path, line, col); skipped when any of them owns an edge or (2.4) an external target, a
/// library or intrinsic binding such as System.@intrinsic.DynArray.Create (DL-bound). Its target = the
/// one routine declared at (decl_path, decl_line) with the ref's name. The edge goes on the site's call ref (else its
/// first member-access ref): confidence certain, resolved_by lsp. DelphiLSP names a method with a separate body by its
/// implementation line (2.3 LSPEDGE23), so the routine matches when its declaration OR its implementation starts at
/// decl_line; two such routines (overload bodies on one line) bind nothing (no-target). Owner screen (2.4 LSPCHAINS24):
/// when the index knows the site's receiver type (refs.receiver_type_text, or ref_types of the receiver ref), the
/// target's owner must be that type, one of its ancestors (type_ancestors by name; a class-of type counts as its class),
/// a helper (type_helpers) of one of them, or a descendant of it (the index typed the receiver too generally, e.g. a
/// function result TObject; every class descends from TObject) -- else the fact binds nothing (owner-mismatch). DelphiLSP 13 answers an
/// array constructor `TBytes.Create(..)` with the ENCLOSING class's constructor; the screen refuses that. A receiver
/// the index cannot type (no type, or an element text such as `string.[]`) is not screened. The column is added (SCHEMA_DDL_V220_LSP_ALTER) only
/// just before the first such edge, so an index whose facts bind nothing keeps today's schema.</remarks>
function ApplyLspEdges(const pConn: TFDCustomConnection; const pFactsPath: string; out pCounts: TLspEdgeCounts): Boolean;

/// <summary>The stage's one counts line.</summary>
/// <param name="pCounts">The counts.</param>
/// <returns>`lsp-edges: facts=F used=U stale=S bound=B dl-bound=D no-target=N owner-mismatch=M`.</returns>
function LspEdgeSummary(const pCounts: TLspEdgeCounts): string;

implementation

uses
    System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , FireDAC.Stan.Param
  , DRagLint.Core.Model  // dl:unit DRagLint.Core.Model accepted -- RESOLVED_BY_LSP is the provenance value every reader of call_edges.resolved_by shares
  , DRagLint.Storage.Schema  // dl:unit DRagLint.Storage.Schema accepted -- SCHEMA_DDL_V220_LSP_ALTER is the lazy DDL of the column this stage writes; it travels with the schema
  , DRagLint.LSP.TypeFacts
  , DRagLint.LSP.TypeFactsStore
  ;

const
  SQL_SITE =
    'SELECT r.id, (SELECT COUNT(*) FROM call_edges e WHERE e.ref_id = r.id) AS edges, COALESCE(r.receiver_type_text, '''') AS rtt, ' +
    'COALESCE((SELECT t.type_qname FROM ref_receivers x JOIN ref_types t ON t.ref_id = x.receiver_ref_id WHERE x.ref_id = r.id), '''') AS rtq, ' +
    'COALESCE(r.external_target, '''') AS ext ' +
    'FROM refs r ' +
    'JOIN files f ON f.id = r.file_id WHERE f.path = :p COLLATE NOCASE AND r.start_line = :l AND r.start_col = :c ' +
    'AND r.kind IN (''call'', ''member-access'') ORDER BY CASE r.kind WHEN ''call'' THEN 0 ELSE 1 END, r.id';
  SQL_TARGET =
    'SELECT DISTINCT s.id FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path = :p COLLATE NOCASE ' +
    'AND (s.start_line = :l OR s.impl_start_line = :l) ' +
    'AND s.name = :n COLLATE NOCASE AND s.kind IN (''procedure'', ''function'', ''method'', ''constructor'', ''destructor'') LIMIT 2';
  SQL_INSERT =
    'INSERT INTO call_edges (ref_id, target_symbol_id, confidence, resolved_by) VALUES (:r, :t, ''certain'', :b)';
  { 2.4 LSPCHAINS24 owner screen: the target's owner, the names one type reaches (ancestors; a class-of type's class),
    and the targets of a helper }
  SQL_OWNER =
    'SELECT p.id, p.name, p.kind FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE s.id = :t';
  SQL_UP =
    'SELECT a.ancestor_name AS n FROM type_ancestors a JOIN symbols s ON s.id = a.symbol_id WHERE s.name = :n COLLATE NOCASE ' +
    'UNION SELECT s.heritage FROM symbols s WHERE s.kind = ''classref'' AND s.name = :n COLLATE NOCASE AND s.heritage IS NOT NULL';
  SQL_HELPED =
    'SELECT target_name FROM type_helpers WHERE helper_symbol_id = :h';
  MAX_ANCESTRY = 32;
  IMPLICIT_ROOT = 'tobject';   { the ancestor every class has, written or not }
  { SQL_SITE columns }
  SITE_EDGES = 1;
  SITE_TYPE_TEXT = 2;
  SITE_TYPE_ROW = 3;
  SITE_EXTERNAL = 4;

type
  { One edge to write. }
  TLspEdge = record
    RefId   : Int64;
    TargetId: Int64;
  end;

{ True when call_edges has the resolved_by column, i.e. an lsp edge was ever written to this index. }
function ResolvedByColumnExists(const pConn: TFDCustomConnection): Boolean;
begin
  Result:= pConn.ExecSQLScalar('SELECT COUNT(*) FROM pragma_table_info(''call_edges'') WHERE name = ''resolved_by''') > 0;
end;

function DropLspEdges(const pConn: TFDCustomConnection): Integer;
begin
  if not ResolvedByColumnExists(pConn) then Exit(0);
  Result:= pConn.ExecSQL('DELETE FROM call_edges WHERE resolved_by = :b', [RESOLVED_BY_LSP]);
end;

{ The bare, lower-case name of a type text ('System.Generics.Collections.TList<X>' -> 'tlist'), or '' for a text that
  names no type the index could know: an element ('string.[]'), an inline 'array of X', a pointer or set. }
function TypeBaseName(const pText: string): string;
begin
  Result:= pText.Trim;
  if (Result = '') or Result.Contains('[') or Result.Contains(' ') or Result.Contains('^') then Exit('');
  var Lt: Integer:= Result.IndexOf('<');
  if Lt >= 0 then
  begin
    Result:= Result.Substring(0, Lt);
  end;
  var Dot: Integer:= Result.LastIndexOf('.');
  if Dot >= 0 then
  begin
    Result:= Result.Substring(Dot + 1);
  end;
  Result:= Result.ToLower;
end;

{ The ref the edge goes on, or 0: no site (0 rows), or a DL-bound site (any row owns an edge or an external target --
  a library or intrinsic binding, 2.4 LSPCHAINS24 -- counted). pTypes = the
  bare names of the receiver types the index records at the site (TypeBaseName; none = the receiver is untyped). }
function SiteRef(pSite: TFDQuery; const pFact: TTypeFact; var pCounts: TLspEdgeCounts; out pTypes: TArray<string>): Int64;
begin
  Result:= 0;
  pTypes:= nil;
  pSite.ParamByName('p').AsString:= pFact.FilePath;
  pSite.ParamByName('l').AsInteger:= pFact.Line;
  pSite.ParamByName('c').AsInteger:= pFact.Col;
  pSite.Open;
  try
    var First: Int64:= 0;
    var Owned: Boolean:= False;
    while not pSite.Eof do
    begin
      if First = 0 then First:= pSite.Fields[0].AsLargeInt;
      Owned:= Owned or (pSite.Fields[SITE_EDGES].AsInteger > 0) or (pSite.Fields[SITE_EXTERNAL].AsString <> '');
      for var i: Integer:= SITE_TYPE_TEXT to SITE_TYPE_ROW do
      begin
        var N: string:= TypeBaseName(pSite.Fields[i].AsString);
        if (N <> '') and (IndexStr(N, pTypes) < 0) then
        begin
          pTypes:= pTypes + [N];
        end;
      end;
      pSite.Next;
    end;
    if Owned then Inc(pCounts.DlBound)
    else Result:= First;
  finally
    pSite.Close;
  end;
end;

{ The one routine declared, or implemented, at the fact's declaration line under the site's name, or 0. }
function TargetOf(pTarget: TFDQuery; const pFact: TTypeFact): Int64;
begin
  Result:= 0;
  pTarget.ParamByName('p').AsString:= pFact.DeclPath;
  pTarget.ParamByName('l').AsInteger:= pFact.DeclLine;
  pTarget.ParamByName('n').AsString:= pFact.Name;
  pTarget.Open;
  try
    var Hits: Integer:= 0;
    while not pTarget.Eof do
    begin
      Inc(Hits);
      Result:= pTarget.Fields[0].AsLargeInt;
      pTarget.Next;
    end;
    if Hits <> 1 then Result:= 0;
  finally
    pTarget.Close;
  end;
end;

{ The queries of the owner screen; one set per stage run. }
type
  TOwnerScreen = record
    Owner : TFDQuery;
    Up    : TFDQuery;
    Helped: TFDQuery;
  end;

{ pTypes widened by every name they reach: ancestors (type_ancestors, by name, so an ancestor the index holds no
  symbol for still counts) and the class of a class-of type; at most MAX_ANCESTRY names are expanded. }
function Ancestry(const pScreen: TOwnerScreen; const pTypes: TArray<string>): TArray<string>;
begin
  Result:= Copy(pTypes);
  var Next: Integer:= 0;
  var Name: TFDParam:= pScreen.Up.ParamByName('n');
  while (Next < Length(Result)) and (Next < MAX_ANCESTRY) do
  begin
    Name.AsString:= Result[Next];
    Inc(Next);
    pScreen.Up.Open;  // dl:ok query-in-loop@41c3 -- REVIEWED 2026-12-22 LSPCHAINS24: a breadth-first walk up one type's ancestry, at most MAX_ANCESTRY prepared lookups for the few hundred facts of one stage; the next name depends on this answer
    try
      while not pScreen.Up.Eof do
      begin
        var N: string:= TypeBaseName(pScreen.Up.Fields[0].AsString);
        if (N <> '') and (IndexStr(N, Result) < 0) then
        begin
          Result:= Result + [N];
        end;
        pScreen.Up.Next;
      end;
    finally
      pScreen.Up.Close;
    end;
  end;
end;

{ True when the target routine may answer a site whose receiver types are pTypes: no types (untyped receiver, not
  screened), or the target's owner is one of them, an ancestor of one, a helper of one of those, or a DESCENDANT of one
  (the index typed the receiver too generally, e.g. a function result TObject; every class descends from TObject). }
function OwnerFits(const pScreen: TOwnerScreen; pTargetId: Int64; const pTypes: TArray<string>): Boolean;
begin
  if Length(pTypes) = 0 then Exit(True);
  var OwnerId: Int64:= 0;
  var OwnerName: string:= '';
  var OwnerIsClass: Boolean:= False;
  pScreen.Owner.ParamByName('t').AsLargeInt:= pTargetId;
  pScreen.Owner.Open;
  try
    if not pScreen.Owner.Eof then
    begin
      OwnerId:= pScreen.Owner.Fields[0].AsLargeInt;
      OwnerName:= TypeBaseName(pScreen.Owner.Fields[1].AsString);
      OwnerIsClass:= SameText(pScreen.Owner.Fields[2].AsString, 'class');
    end;
  finally
    pScreen.Owner.Close;
  end;
  if OwnerId = 0 then Exit(False);   { a routine with no owner (a unit routine) does not belong to a typed receiver }
  var Reach: TArray<string>:= Ancestry(pScreen, pTypes);
  if IndexStr(OwnerName, Reach) >= 0 then Exit(True);
  if OwnerName <> '' then
  begin
    var Up: TArray<string>:= Ancestry(pScreen, [OwnerName]);
    if OwnerIsClass then
    begin
      Up:= Up + [IMPLICIT_ROOT];
    end;
    for var N: string in pTypes do
    begin
      if IndexStr(N, Up) >= 0 then Exit(True);
    end;
  end;
  Result:= False;
  pScreen.Helped.ParamByName('h').AsLargeInt:= OwnerId;
  pScreen.Helped.Open;
  try
    while not pScreen.Helped.Eof do
    begin
      if IndexStr(TypeBaseName(pScreen.Helped.Fields[0].AsString), Reach) >= 0 then Exit(True);
      pScreen.Helped.Next;
    end;
  finally
    pScreen.Helped.Close;
  end;
end;

{ The facts, or nil when the sidecar is absent. }
function LoadFacts(const pFactsPath: string; out pFound: Boolean): TArray<TTypeFact>;
begin
  Result:= nil;
  pFound:= FileExists(pFactsPath);
  if not pFound then Exit;
  var Store: TTypeFactsStore:= TTypeFactsStore.Create(pFactsPath);
  try
    Result:= Store.AnsweredWithDecl;
  finally
    Store.Free;
  end;
end;

procedure WriteEdges(const pConn: TFDCustomConnection; const pEdges: TArray<TLspEdge>);
begin
  if Length(pEdges) = 0 then Exit;
  if not ResolvedByColumnExists(pConn) then pConn.ExecSQL(SCHEMA_DDL_V220_LSP_ALTER);
  var Own: Boolean:= not pConn.InTransaction;
  if Own then pConn.StartTransaction;
  try
    for var E: TLspEdge in pEdges do pConn.ExecSQL(SQL_INSERT, [E.RefId, E.TargetId, RESOLVED_BY_LSP]);
    if Own then pConn.Commit;
  except
    if Own then pConn.Rollback;
    raise;
  end;
end;

function ApplyLspEdges(const pConn: TFDCustomConnection; const pFactsPath: string; out pCounts: TLspEdgeCounts): Boolean;
var
  Found : Boolean;
  Edges : TArray<TLspEdge>;
  Hashes: TDictionary<string, string>;
  Site  : TFDQuery;
  Target: TFDQuery;
  Screen: TOwnerScreen;
begin
  pCounts:= Default(TLspEdgeCounts);
  var Facts: TArray<TTypeFact>:= LoadFacts(pFactsPath, Found);
  if not Found then Exit(False);
  Result:= True;
  Edges:= nil;
  Screen:= Default(TOwnerScreen);
  Hashes:= TDictionary<string, string>.Create;
  Site:= TFDQuery.Create(nil);
  Target:= TFDQuery.Create(nil);
  try
    Site.Connection:= pConn;
    Site.SQL.Text:= SQL_SITE;
    Target.Connection:= pConn;
    Target.SQL.Text:= SQL_TARGET;
    Screen.Owner:= TFDQuery.Create(nil);
    Screen.Owner.Connection:= pConn;
    Screen.Owner.SQL.Text:= SQL_OWNER;
    Screen.Up:= TFDQuery.Create(nil);
    Screen.Up.Connection:= pConn;
    Screen.Up.SQL.Text:= SQL_UP;
    Screen.Helped:= TFDQuery.Create(nil);
    Screen.Helped.Connection:= pConn;
    Screen.Helped.SQL.Text:= SQL_HELPED;
    for var F: TTypeFact in Facts do
    begin
      Inc(pCounts.Facts);
      var SiteHash, DeclHash: string;
      if not Hashes.TryGetValue(F.FilePath.ToLower, SiteHash) then
      begin
        SiteHash:= FileContentHash(F.FilePath);
        Hashes.Add(F.FilePath.ToLower, SiteHash);
      end;
      if not Hashes.TryGetValue(F.DeclPath.ToLower, DeclHash) then
      begin
        DeclHash:= FileContentHash(F.DeclPath);
        Hashes.Add(F.DeclPath.ToLower, DeclHash);
      end;
      if (SiteHash = '') or (SiteHash <> F.FileHash) or (DeclHash <> F.DeclHash) then
      begin
        Inc(pCounts.Stale);
        Continue;
      end;
      Inc(pCounts.Used);
      var Before: Integer:= pCounts.DlBound;
      var Types: TArray<string>;
      var RefId: Int64:= SiteRef(Site, F, pCounts, Types);
      if pCounts.DlBound > Before then Continue;
      var TargetId: Int64:= if RefId = 0 then 0 else TargetOf(Target, F);
      if TargetId = 0 then
      begin
        Inc(pCounts.NoTarget);
        Continue;
      end;
      if not OwnerFits(Screen, TargetId, Types) then
      begin
        Inc(pCounts.OwnerMismatch);
        Continue;
      end;
      var E: TLspEdge;
      E.RefId:= RefId;
      E.TargetId:= TargetId;
      Edges:= Edges + [E];
    end;
  finally
    Screen.Helped.Free;
    Screen.Up.Free;
    Screen.Owner.Free;
    Target.Free;
    Site.Free;
    Hashes.Free;
  end;
  WriteEdges(pConn, Edges);
  pCounts.Bound:= Length(Edges);
end;

function LspEdgeSummary(const pCounts: TLspEdgeCounts): string;
begin
  Result:= Format('lsp-edges: facts=%d used=%d stale=%d bound=%d dl-bound=%d no-target=%d owner-mismatch=%d',
    [pCounts.Facts, pCounts.Used, pCounts.Stale, pCounts.Bound, pCounts.DlBound, pCounts.NoTarget, pCounts.OwnerMismatch]);
end;

end.
