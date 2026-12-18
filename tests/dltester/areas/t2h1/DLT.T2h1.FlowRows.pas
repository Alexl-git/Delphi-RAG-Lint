unit DLT.T2h1.FlowRows;

/// <summary>SQLite writes the taint twins need on a scratch index copy: the hand-populated data_flows rows of the taint fixtures (the port of tests\lint-project\taint\fixture_rows.ps1), emptying data_flows (the stale-index copy) and renaming tables away (the no-facts copy).</summary>
/// <remarks>Uses FireDAC SQLite, the engine's own driver, on a COPY in a scratch folder; never on a real index. Every call reports a failure as text (an exception never escapes), so a missing database turns the check that reads the text red instead of aborting the fixture set-up. Written for the twins of run_taint_rules.ps1, run_taint_library.ps1 and run_taint_f1.ps1; category t2h1.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>A row, file, anchor or routine of the fixture rows that does not resolve against the index.</summary>
  EFlowRows = class(Exception);

  /// <summary>Scratch-index writer of the taint twins.</summary>
  TT2hFlowRows = class
  public
    /// <summary>Runs SQL statements one after the other on a SQLite file.</summary>
    /// <param name="pDb">Database file.</param>
    /// <param name="pStatements">Statements, one per element.</param>
    /// <returns>'ok', or 'error: ' plus the message of the first statement that failed.</returns>
    class function Exec(const pDb: string; const pStatements: array of string): string;
    /// <summary>Empties data_flows (the stale-index copy of a pre-1.26 index).</summary>
    /// <param name="pDb">Database file.</param>
    /// <returns>The remaining row count as text ('0' when emptied), or 'error: ...'.</returns>
    class function ClearFlows(const pDb: string): string;
    /// <summary>Inserts the hand-populated data_flows rows of one fixture set, keyed by the real ids and ref columns of the index.</summary>
    /// <param name="pDb">The index to write to.</param>
    /// <param name="pFixtureDir">The folder that was indexed (the rows name its units).</param>
    /// <param name="pWhich">'taint', 'minirtl' or 'uselib'.</param>
    /// <returns>The number of rows inserted as text, or 'error: ...' (a missing anchor, routine or file).</returns>
    class function Insert(const pDb, pFixtureDir, pWhich: string): string;
  end;

implementation

uses
  System.IOUtils,
  System.Variants,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.Param,
  FireDAC.Phys.SQLite,
  FireDAC.DApt;

const
  /// <summary>Fields of one row: unit | routine | dst_kind | dst anchor | dst_name | dst_index | dst_receiver | src_kind | src_index | src anchor | src_name | via_local | cond.</summary>
  ROW_FIELDS = 13;

  /// <summary>Column of a data_flows destination that has no ref of its own name (a result, field, global or out-parameter site): the fallback of fixture_rows.ps1.</summary>
  NON_ARG_COL = 3;
  ROWS_TAINT: TArray<string> = [
    'uInput|uInput.ReadArg|result|Result := Trim|Result|-1||ref|-1|Result := Trim|Trim|0|0',
    'uInput|uInput.ReadArg|arg|Result := Trim|Trim|0||ref|-1|Result := Trim|ParamStr|0|0',
    'uInput|uInput.TfrmInput.btnRunClick|arg|RunQuery(S)|RunQuery|0||ref|-1|S := Edit1.Text|Text|1|0',
    'uDal|uDal.DoExec|arg|GConn.ExecSQL(ASql)|ExecSQL|0|GConn|param|0||ASql|0|0',
    'uDal|uDal.RunQuery|arg|DoExec(''select|DoExec|0||param|0||AName|0|0',
    'uDal|uDal.RunArg|arg|D.Exec(|Exec|0|D|ref|-1|D.Exec(|ReadArg|0|0',
    'uDal2|uDal2.TDal2.Exec|write|Q.SQL.Text := ASql|Text|-1|Q.SQL|param|0||ASql|0|0',
    'uSafe|uSafe.Helper|arg|GConn.ExecSQL(A)|ExecSQL|0|GConn|param|0||A|0|0',
    'uSafe|uSafe.SafeQuoted|arg|QuotedStr(ParamStr|ExecSQL|0|GConn|ref|-1|QuotedStr(ParamStr|QuotedStr|0|0',
    'uSafe|uSafe.SafeQuoted|arg|QuotedStr(ParamStr|QuotedStr|0||ref|-1|QuotedStr(ParamStr|ParamStr|0|0',
    'uSafe|uSafe.SafeParam|write|ParamByName(''N'').AsString|AsString|-1|Q.ParamByName(''N'')|ref|-1|ParamByName(''N'').AsString|ParamStr|0|0',
    'uSafe|uSafe.SafeInt|arg|StrToInt(ParamStr|ExecSQL|0|GConn|ref|-1|StrToInt(ParamStr|Format|0|0',
    'uSafe|uSafe.SafeInt|arg|StrToInt(ParamStr|Format|1||ref|-1|StrToInt(ParamStr|StrToInt|0|0',
    'uSafe|uSafe.SafeInt|arg|StrToInt(ParamStr|StrToInt|0||ref|-1|StrToInt(ParamStr|ParamStr|0|0',
    'uSafe|uSafe.SafeNonSource|arg|Helper(GetConfigName)|Helper|0||ref|-1|Helper(GetConfigName)|GetConfigName|0|0',
    'uCycle|uCycle.CycA|result|Result := S|Result|-1||param|0||S|0|1',
    'uCycle|uCycle.CycA|result|Result := CycB|Result|-1||ref|-1|Result := CycB|CycB|0|1',
    'uCycle|uCycle.CycA|arg|Result := CycB|CycB|0||param|0||S|0|0',
    'uCycle|uCycle.CycB|result|Result := CycA|Result|-1||ref|-1|Result := CycA|CycA|0|0',
    'uCycle|uCycle.CycB|arg|Result := CycA|CycA|0||param|0||S|0|0',
    'uCycle|uCycle.RunCycle|arg|GConn.ExecSQL(CycA|ExecSQL|0|GConn|ref|-1|GConn.ExecSQL(CycA|CycA|0|0',
    'uCycle|uCycle.RunCycle|arg|GConn.ExecSQL(CycA|CycA|0||ref|-1|GConn.ExecSQL(CycA|ParamStr|0|0',
    'uWeak|uWeak.TfrmWeak.Go|arg|edtName.Text|ExecSQL|0|GConn|ref|-1|edtName.Text|Text|0|0',
    'uField|uField.TCfg.Load|field|FSql := ParamStr(2)|FSql|-1||ref|-1|FSql := ParamStr(2)|ParamStr|0|0',
    'uField|uField.TCfg.Run|arg|GConn.ExecSQL(FSql)|ExecSQL|0|GConn|field|-1||FSql|0|0',
    'uField|uField.TCfg2.Run2|arg|''select '' + FSql|ExecSQL|0|GConn|field|-1||FSql|0|0',
    'uFieldUp|uFieldUp.TBase.Exec|arg|GConn.ExecSQL(FCmd)|ExecSQL|0|GConn|field|-1||FCmd|0|0',
    'uFieldUp|uFieldUp.TChild.Load|write|FCmd := ParamStr(4)|FCmd|-1||ref|-1|FCmd := ParamStr(4)|ParamStr|0|0',
    'uGlobal|uGlobal.InitPath|global|GPath := GetEnv|GPath|-1||ref|-1|GPath := GetEnv|GetEnvironmentVariable|0|0',
    'uGlobal|uGlobal.DelPath|arg|DeleteFile(GPath)|DeleteFile|0||global|-1||GPath|0|0',
    'uGlobal|uGlobal.DelPath|arg|Create(ExtractFileName|Create|0|TFileStream|ref|-1|Create(ExtractFileName|ExtractFileName|0|0',
    'uGlobal|uGlobal.DelPath|arg|Create(ExtractFileName|ExtractFileName|0||ref|-1|Create(ExtractFileName|GetEnvironmentVariable|0|0',
    'uGlobal|uGlobal.DelPath|arg|TFileStream.Create(GetEnv|Create|0|TFileStream|ref|-1|TFileStream.Create(GetEnv|GetEnvironmentVariable|0|0',
    'uGlobal|uGlobal.DelPath|arg|TFileStream.Create(ParamStr|Create|0|TFileStream|ref|-1|TFileStream.Create(ParamStr|ParamStr|0|0',
    'uGlobal|uGlobal.DelPath|arg|Create(ExpandFileName|Create|0|TFileStream|ref|-1|Create(ExpandFileName|ExpandFileName|0|0',
    'uGlobal|uGlobal.DelPath|arg|Create(ExpandFileName|ExpandFileName|0||ref|-1|Create(ExpandFileName|ParamStr|0|0',
    'uOut|uOut.GetName|outparam|S := ParamStr(1)|S|0||ref|-1|S := ParamStr(1)|ParamStr|0|0',
    'uOut|uOut.UseOut|arg|WinExec(|WinExec|0||argout|0|GetName(N)|GetName|1|0',
    'uList|uList.UseList|arg|L.Add(ParamStr(1))|Add|0|L|ref|-1|L.Add(ParamStr(1))|ParamStr|0|0',
    'uList|uList.UseList|arg|ExecSQL(L.Text)|ExecSQL|0|GConn|ref|-1|L.Add(ParamStr(1))|ParamStr|1|0',
    'uList|uList.UseList|arg|Q.SQL.Add(ParamStr(2))|Add|0|Q.SQL|ref|-1|Q.SQL.Add(ParamStr(2))|ParamStr|0|0',
    'uShellEx|uShellEx.Launch|arg|ShellExecuteEx(@Info)|ShellExecuteEx|0||ref|-1|PChar(ParamStr(1))|ParamStr|1|0',
    'uLambda|uLambda.RunLambda|arg|GConn.ExecSQL(S)|ExecSQL|0|GConn|ref|-1|S := ParamStr(1)|ParamStr|1|0',
    'uCmd|uCmd.RunCmd|arg|CreateProcess(nil|CreateProcess|1||param|0||ACmd|0|0',
    'uCmd|uCmd.RunCmdFromArg|arg|RunCmd(ParamStr(1))|RunCmd|0||ref|-1|RunCmd(ParamStr(1))|ParamStr|0|0',
    'uSelf|uSelf.SpawnSelf|arg|CreateProcess(nil|CreateProcess|1||param|0||ACmd|0|0',
    'uSelf|uSelf.RunSelf|arg|SpawnSelf(ParamStr(0)|SpawnSelf|0||ref|-1|SpawnSelf(ParamStr(0)|ParamStr|0|0',
    'uSelf|uSelf.RunArgOne|arg|SpawnSelf(ParamStr( 1|SpawnSelf|0||ref|-1|SpawnSelf(ParamStr( 1|ParamStr|0|0',
    'uSelf|uSelf.CacheKnown|arg|(''LocalAppData'')|DeleteFile|0||ref|-1|(''LocalAppData'')|GetEnvironmentVariable|0|0',
    'uSelf|uSelf.CacheCustom|arg|(''MY_CACHE'')|DeleteFile|0||ref|-1|(''MY_CACHE'')|GetEnvironmentVariable|0|0'];

  ROWS_MINIRTL: TArray<string> = [
    'uMiniRtl|uMiniRtl.MyTrim|result|Result := S;|Result|-1||param|0||S|0|0',
    'uMiniRtl|uMiniRtl.MyQuote|result|Result := ''''''''|Result|-1||param|0||S|0|0',
    'uMiniRtl|uMiniRtl.GetLine|outparam|S := ParamStr(1)|S|0||ref|-1|S := ParamStr(1)|ParamStr|0|0'];

  ROWS_USELIB: TArray<string> = [
    'uUseLib|uUseLib.ViaTrim|arg|MyTrim(ParamStr(1))|ExecSQL|0|GDb|ref|-1|MyTrim(ParamStr(1))|MyTrim|0|0',
    'uUseLib|uUseLib.ViaTrim|arg|MyTrim(ParamStr(1))|MyTrim|0||ref|-1|MyTrim(ParamStr(1))|ParamStr|0|0',
    'uUseLib|uUseLib.ViaQuote|arg|MyQuote(ParamStr(1))|ExecSQL|0|GDb|ref|-1|MyQuote(ParamStr(1))|MyQuote|0|0',
    'uUseLib|uUseLib.ViaQuote|arg|MyQuote(ParamStr(1))|MyQuote|0||ref|-1|MyQuote(ParamStr(1))|ParamStr|0|0',
    'uUseLib|uUseLib.ViaLine|arg|GDb.ExecSQL(S)|ExecSQL|0|GDb|argout|0|GetLine(S)|GetLine|1|0'];

function RowsOf(const pWhich: string): TArray<string>;
begin
  if pWhich = 'minirtl' then
    Result:= ROWS_MINIRTL
  else if pWhich = 'uselib' then
    Result:= ROWS_USELIB
  else
    Result:= ROWS_TAINT;
end;

function Connect(const pDb: string): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  Result.DriverName:= 'SQLite';
  Result.Params.Values['Database']:= pDb;
  Result.LoginPrompt:= False;
  Result.Open;  // dl:ok dataset-open-without-close@f8d5 -- REVIEWED 2026-12-18 TESTCONVBL: TFDConnection.Open (a connection, no dataset cursor); the callers free the connection in a finally
end;

function AnchorLine(const pLines: TArray<string>; const pAnchor, pUnit: string): Integer;
begin
  Result:= 0;
  var Hits: Integer:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pAnchor) then
    begin
      Inc(Hits);
      Result:= I + 1;
    end;
  if Hits <> 1 then
    raise EFlowRows.Create('anchor ''' + pAnchor + ''' in ' + pUnit + ' matches ' + IntToStr(Hits) + ' lines');
end;

function RefCol(pConn: TFDConnection; pFileId: Int64; pLine: Integer; const pName: string; pFallback: Integer): Integer;
begin
  var V: Variant:= pConn.ExecSQLScalar('SELECT MIN(start_col) FROM refs WHERE file_id = :F AND start_line = :L AND name_text = :N COLLATE NOCASE', [pFileId, pLine, pName]);
  if VarIsNull(V) or VarIsEmpty(V) then
  begin
    if pFallback < 0 then
      raise EFlowRows.Create('no ref ''' + pName + ''' at ' + IntToStr(pLine));
    Exit(pFallback);
  end;
  Result:= V;
end;

/// <summary>Writes the data_flows row of one fixture row line, resolving file id, routine id and ref columns against the index.</summary>
procedure InsertRow(pConn: TFDConnection; const pFixtureDir, pRaw: string);
begin
  var F: TArray<string>:= pRaw.Split(['|']);
  if Length(F) <> ROW_FIELDS then
    raise EFlowRows.Create('bad row: ' + pRaw);
  var UnitName: string:= F[0];
  var Routine: string:= F[1];
  var Path: string:= TPath.Combine(pFixtureDir, UnitName + '.pas');
  var Lines: TArray<string>:= TFile.ReadAllLines(Path);
  var FileV: Variant:= pConn.ExecSQLScalar('SELECT id FROM files WHERE path = :P COLLATE NOCASE', [Path]);
  if VarIsNull(FileV) or VarIsEmpty(FileV) then
    raise EFlowRows.Create('file not indexed: ' + Path);
  var Fid: Int64:= FileV;
  var Sid: Int64;
  var Owner: Variant:= 0;
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.Open('SELECT id, parent_id FROM symbols WHERE qualified_name = :R AND impl_start_line > 0', [Routine]);
    if Q.IsEmpty then
      raise EFlowRows.Create('routine not indexed: ' + Routine);
    Sid:= Q.Fields[0].AsLargeInt;
    if Routine.Substring(Length(UnitName) + 1).Contains('.') then
      Owner:= Q.Fields[1].AsVariant;
  finally
    Q.Close;
    Q.Free;
  end;
  var DstKind: string:= F[2];
  var DstName: string:= F[4];
  var DstLine: Integer:= AnchorLine(Lines, F[3], UnitName);
  var DstCol: Integer:= RefCol(pConn, Fid, DstLine, DstName, (if DstKind = 'arg' then -1 else NON_ARG_COL));
  var SrcLine: Integer:= 0;
  var SrcCol: Integer:= 0;
  if (F[7] = 'ref') or (F[7] = 'argout') then
  begin
    SrcLine:= AnchorLine(Lines, F[9], UnitName);
    SrcCol:= RefCol(pConn, Fid, SrcLine, F[10], -1);
  end;
  if DstKind = 'result' then
    DstName:= '';
  pConn.ExecSQL('INSERT INTO data_flows(file_id, symbol_id, owner_id, dst_kind, dst_line, dst_col, dst_index, dst_name, dst_receiver, src_kind, src_index, src_line, src_col, src_name, via_local, cond) '
    + 'VALUES (:A, :B, :C, :D, :E, :F, :G, :H, :I, :J, :K, :L, :M, :N, :O, :P)',
    [Fid, Sid, Owner, DstKind, DstLine, DstCol, StrToInt(F[5]), DstName, F[6], F[7], StrToInt(F[8]), SrcLine, SrcCol, F[10], StrToInt(F[11]), StrToInt(F[12])]);
end;
class function TT2hFlowRows.Exec(const pDb: string; const pStatements: array of string): string;
begin
  Result:= 'ok';
  try
    var C: TFDConnection:= Connect(pDb);
    try
      for var S: string in pStatements do
        C.ExecSQL(S);
    finally
      C.Free;
    end;
  except
    on E: Exception do
      Result:= 'error: ' + E.Message;
  end;
end;

class function TT2hFlowRows.ClearFlows(const pDb: string): string;
begin
  Result:= Exec(pDb, ['DELETE FROM data_flows']);
  if Result <> 'ok' then
    Exit;
  try
    var C: TFDConnection:= Connect(pDb);
    try
      Result:= VarToStr(C.ExecSQLScalar('SELECT COUNT(*) FROM data_flows'));
    finally
      C.Free;
    end;
  except
    on E: Exception do
      Result:= 'error: ' + E.Message;
  end;
end;

class function TT2hFlowRows.Insert(const pDb, pFixtureDir, pWhich: string): string;
begin
  var N: Integer:= 0;
  try
    var C: TFDConnection:= Connect(pDb);
    try
      C.StartTransaction;
      try
        for var Raw: string in RowsOf(pWhich) do
        begin
          InsertRow(C, pFixtureDir, Raw);  // dl:ok query-in-loop@4682 -- REVIEWED 2026-12-18 TESTCONVBL: one keyed lookup and one insert per fixture row, the row text names its own routine and anchor; at most 50 rows on a scratch index
          Inc(N);
        end;
        C.Commit;
      finally
        if C.InTransaction then
          C.Rollback;
      end;
    finally
      C.Free;
    end;
    Result:= IntToStr(N);
  except
    on E: Exception do
      Result:= 'error: ' + E.Message;
  end;
end;

end.