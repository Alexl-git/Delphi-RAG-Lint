unit DLT.V210lintspeed2.UnresolvedCalls;

/// <summary>2.1 lane LINTSPEED2: ISymbolStore.GetUnresolvedCallsFromSymbol answers from a kept raw statement
/// instead of one TFDQuery per call. Pins that the rows are the ones the TFDQuery path built, field for field
/// and in the same order, for every routine of a fixture with placed and unplaced calls.</summary>
/// <remarks>Fixture tests\fixtures\v210\lintspeed2 (uLs2Calls), indexed once with no library, so every RTL call
/// is unplaced. The reference reads the same SELECT through FireDAC on the store's own connection and maps it as
/// the pre-2.1 method did: file_id from the row, SymbolId 0, the asked enclosing id, '' for a NULL text.
/// Category v210lintspeed2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Raw-statement rows against the FireDAC reference.</summary>
  [TestFixture]
  [Category('v210lintspeed2')]
  TDLV210Lintspeed2UnresolvedTest = class
  strict private
    FDir: string;
    FDb : string;
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every routine: the store's rows equal the reference rows (count, order, every field); and the
    /// fixture is not vacuous -- routines with unplaced calls, a call with a receiver, a placed call left out.</summary>
    [Test] procedure RowsEqualTheFireDacRows;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Comp.Client,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\v210\lintspeed2';
  ROUTINES = 'SELECT id FROM symbols WHERE kind IN (''method'', ''function'', ''procedure'', ''constructor'', ''destructor'') ORDER BY id';
  REFERENCE = 'SELECT r.* FROM refs r WHERE r.enclosing_symbol_id = :x AND r.kind = :k ' +
              'AND NOT EXISTS (SELECT 1 FROM call_edges ce WHERE ce.ref_id = r.id) ORDER BY r.start_line, r.start_col';
  PLACED = 'SELECT COUNT(*) FROM refs r JOIN call_edges ce ON ce.ref_id = r.id WHERE r.kind = ''call''';
  MIN_ROUTINES_WITH_CALLS = 3;
  { the columns ReferenceRows maps, in the order it reads them }
  REF_FIELDS: array[0..11] of string = ('id', 'file_id', 'kind', 'name_text', 'start_line', 'start_col', 'end_line',
    'end_col', 'receiver_text', 'receiver_type_text', 'external_target', 'external_kind');

/// <summary>One row as text: every field the method fills.</summary>
/// <param name="pRef">The row.</param>
/// <returns>The fields joined by '|'.</returns>
function RowText(const pRef: TReference): string;
begin
  Result:= Format('%d|%d|%d|%s|%s|%d|%d|%d|%d|%d|%s|%s|%s|%s', [pRef.Id, pRef.SymbolId, pRef.FileId, pRef.Kind,
    pRef.NameText, pRef.StartLine, pRef.StartCol, pRef.EndLine, pRef.EndCol, pRef.EnclosingSymbolId,
    pRef.ReceiverText, pRef.ReceiverTypeText, pRef.ExternalTarget, pRef.ExternalKind]);
end;

/// <summary>The pre-2.1 TFDQuery mapping of the same SELECT.</summary>
/// <param name="pConn">The store's connection.</param>
/// <param name="pId">The enclosing routine.</param>
/// <returns>The rows as RowText.</returns>
function ReferenceRows(pConn: TFDConnection; pId: Int64): TArray<string>;
begin
  Result:= nil;
  var LQ: TFDQuery:= TFDQuery.Create(nil);
  try
    LQ.Connection:= pConn;
    LQ.SQL.Text:= REFERENCE;
    LQ.ParamByName('x').AsLargeInt:= pId;
    LQ.ParamByName('k').AsWideString:= REF_KIND_CALL;
    LQ.Open;
    var LF: TArray<TField>:= nil;
    for var LName: string in REF_FIELDS do LF:= LF + [LQ.FieldByName(LName)];
    while not LQ.Eof do
    begin
      var LR: TReference:= Default(TReference);
      LR.Id               := LF[0].AsLargeInt;
      LR.FileId           := LF[1].AsLargeInt;
      LR.Kind             := LF[2].AsString;
      LR.NameText         := LF[3].AsString;
      LR.StartLine        := LF[4].AsInteger;
      LR.StartCol         := LF[5].AsInteger;
      LR.EndLine          := LF[6].AsInteger;
      LR.EndCol           := LF[7].AsInteger;
      LR.EnclosingSymbolId:= pId;
      LR.ReceiverText     := LF[8].AsString;
      LR.ReceiverTypeText := LF[9].AsString;
      LR.ExternalTarget   := LF[10].AsString;
      LR.ExternalKind     := LF[11].AsString;
      Result:= Result + [RowText(LR)];
      LQ.Next;
    end;
  finally
    LQ.Free;
  end;
end;

procedure TDLV210Lintspeed2UnresolvedTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v210lintspeed2-unresolved');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FDir, 'fx'));
  FDb:= TPath.Combine(FDir, 'fx.sqlite');
  var LRun: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx'), '--db', FDb, '--library-db', 'none'], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index built no DB: ' + LRun.Both);
end;

procedure TDLV210Lintspeed2UnresolvedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV210Lintspeed2UnresolvedTest.RowsEqualTheFireDacRows;
begin
  var LStore: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  var LConn: TFDConnection:= (LStore as TSQLiteSymbolStore).GetConnection;
  var LIds: TList<Int64>:= TList<Int64>.Create;
  try
    var LQ: TFDQuery:= TFDQuery.Create(nil);
    try
      LQ.Connection:= LConn;
      LQ.Open(ROUTINES);
      while not LQ.Eof do
      begin
        LIds.Add(LQ.Fields[0].AsLargeInt);
        LQ.Next;
      end;
    finally
      LQ.Free;
    end;
    var LWithCalls: Integer:= 0;
    var LWithReceiver: Boolean:= False;
    for var LId: Int64 in LIds do
    begin
      var LWant: TArray<string>:= ReferenceRows(LConn, LId);
      var LGot: TArray<TReference>:= LStore.GetUnresolvedCallsFromSymbol(LId);
      Assert.AreEqual(Length(LWant), Length(LGot), Format('routine %d: row count', [LId]));
      for var I: Integer:= 0 to High(LGot) do
      begin
        Assert.AreEqual(LWant[I], RowText(LGot[I]), Format('routine %d row %d', [LId, I]));
        if LGot[I].ReceiverText <> '' then LWithReceiver:= True;
      end;
      if Length(LGot) > 0 then Inc(LWithCalls);
      { asked twice: the kept statement is reset between calls }
      Assert.AreEqual(Length(LGot), Length(LStore.GetUnresolvedCallsFromSymbol(LId)), Format('routine %d: second ask', [LId]));
    end;
    Assert.IsTrue(LWithCalls >= MIN_ROUTINES_WITH_CALLS, Format('positive control: %d routine(s) with unplaced calls', [LWithCalls]));
    Assert.IsTrue(LWithReceiver, 'positive control: an unplaced call with a receiver');
    Assert.IsTrue(LConn.ExecSQLScalar(PLACED) > 0, 'positive control: a placed call exists and is left out');
  finally
    LIds.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210Lintspeed2UnresolvedTest);

end.
