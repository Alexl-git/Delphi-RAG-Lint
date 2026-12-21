unit DRagLint.Storage.ProtocolCommands;

{ The ONE definition of "a protocol command this project sends and the other side never handles" (G-71), read from two
  indexes. Both readers call it, so they cannot disagree: the lint rule sent-not-handled
  (DRagLint.V169.Sonar4, lint-all --counterpart-db) and the chart question `ask sent-not-handled`
  (DRagLint.Charts.Q.SentNotHandled).

  command = an enum value, known by its constant name (case-blind);
  sent    = the near index names the command on a line of a routine that, on that same line, calls a routine of a
            transport unit (unit name Pipes.* / uPipe* / uBroadcast*); the transport units' own lines do not count;
  handled = the far index names the same command anywhere, its transport units included (a dispatcher often lives
            there: Pipes.Commands.DispatchCommand). }

interface

uses
  DRagLint.Storage.SQLite;

const
  /// <summary>LIKE patterns of a transport unit's name, '|'-separated (for a message that states the definition).</summary>
  TRANSPORT_UNIT_PATTERNS = 'Pipes.%|uPipe%|uBroadcast%';

type
  /// <summary>One protocol command the near index sends.</summary>
  TSentCommand = record
    /// <summary>The constant's name, as declared.</summary>
    Name: string;
    /// <summary>File of the first send site (by path, line, column).</summary>
    Path: string;
    /// <summary>Line of the first send site.</summary>
    Line: Integer;
    /// <summary>Column of the first send site.</summary>
    Col: Integer;
    /// <summary>How many routines send it.</summary>
    Senders: Integer;
    /// <summary>True when the far index names it.</summary>
    Handled: Boolean;
  end;

/// <summary>Every protocol command the near index sends, with whether the far index handles it (the definitions above).</summary>
/// <param name="ANear">The index whose sends are read; must not be nil.</param>
/// <param name="AFar">The counterpart index; must not be nil.</param>
/// <returns>One record per command name, in name order (case-blind); empty when nothing is sent.</returns>
/// <remarks>
/// Read-only on both stores; the caller owns them. An index without the call_edges.edge_kind column counts every edge as a call.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.SentNotHandled.CommandsOf (DRagLint.Charts.Q.SentNotHandled.pas), DRagLint.V169.Sonar4.TSonar4Checks.SentNotHandled (DRagLint.V169.Sonar4.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Model.CallsOnlyEdgeSql, DRagLint.Storage.ProtocolCommands.ForRows, DRagLint.Storage.ProtocolCommands.TransportFileSql, DRagLint.Storage.SQLite.TSQLiteSymbolStore.HasCallEdgeKind, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryAdd, System.Generics.Collections.TList.Add (+6 more)</para>
/// <para>Returns: nil; LFound.ToArray</para>
/// <para>SQL: reads FILES, REFS, SYMBOLS</para>
/// <seealso cref="DRagLint.Core.Model.CallsOnlyEdgeSql"/>
/// <seealso cref="DRagLint.Storage.ProtocolCommands.ForRows"/>
/// <seealso cref="DRagLint.Storage.ProtocolCommands.TransportFileSql"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.HasCallEdgeKind"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SentCommands(const ANear, AFar: TSQLiteSymbolStore): TArray<TSentCommand>;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.Core.Model
  ;

{ The SQL predicate "file AFileCol belongs to a transport unit". }
function TransportFileSql(const AFileCol: string): string;
begin
  var LLikes: TArray<string>:= nil;
  for var P: string in TRANSPORT_UNIT_PATTERNS.Split(['|']) do
    LLikes:= LLikes + ['u.qualified_name LIKE ''' + P + ''''];
  Result:= AFileCol + ' IN (SELECT u.file_id FROM symbols u WHERE u.kind = ''unit'' AND (' + string.Join(' OR ', LLikes) + '))';
end;

{ Runs ASql on AStore and hands every row to AOnRow. }
procedure ForRows(const AStore: TSQLiteSymbolStore; const ASql: string; const AOnRow: TProc<TFDQuery>);
begin
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    Q.SQL.Text:= ASql;
    Q.Open;
    while not Q.Eof do
    begin
      AOnRow(Q);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function SentCommands(const ANear, AFar: TSQLiteSymbolStore): TArray<TSentCommand>;
begin
  Result:= nil;
  var LFound: TList<TSentCommand>:= TList<TSentCommand>.Create;
  var LHandled: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var LSeen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    ForRows(AFar,
      'SELECT DISTINCT LOWER(tgt.name) FROM refs r' +
      ' JOIN symbols tgt ON tgt.id = r.symbol_id AND tgt.kind = ''enum_value''',
      procedure(Q: TFDQuery) begin LHandled.AddOrSetValue(Q.Fields[0].AsString, True); end);
    ForRows(ANear,
      'SELECT tgt.name, f.path, r.start_line, r.start_col, r.enclosing_symbol_id FROM refs r' +
      ' JOIN symbols tgt ON tgt.id = r.symbol_id AND tgt.kind = ''enum_value''' +
      ' JOIN files f ON f.id = r.file_id' +
      ' WHERE NOT (' + TransportFileSql('r.file_id') + ')' +
      '   AND EXISTS (SELECT 1 FROM call_edges ce' +
      '        JOIN refs r2 ON r2.id = ce.ref_id JOIN symbols s ON s.id = ce.target_symbol_id' +
      '       WHERE r2.enclosing_symbol_id = r.enclosing_symbol_id AND r2.start_line = r.start_line' +
      '         AND ' + TransportFileSql('s.file_id') + ' AND ' + CallsOnlyEdgeSql('ce', ANear.HasCallEdgeKind) + ')' +
      ' ORDER BY LOWER(tgt.name), f.path, r.start_line, r.start_col',
      procedure(Q: TFDQuery)
      begin
        var LName: string:= Q.Fields[0].AsString;
        var LKey: string:= LowerCase(LName);
        if (LFound.Count = 0) or not SameText(LFound.Last.Name, LName) then
        begin
          var LNew: TSentCommand:= Default(TSentCommand);
          LNew.Name:= LName;
          LNew.Path:= Q.Fields[1].AsString;
          LNew.Line:= Q.Fields[2].AsInteger;
          LNew.Col:= Q.Fields[3].AsInteger;
          LNew.Handled:= LHandled.ContainsKey(LKey);
          LFound.Add(LNew);
        end;
        if LSeen.TryAdd(LKey + #0 + Q.Fields[4].AsString, True) then
        begin
          var LCmd: TSentCommand:= LFound.Last;
          Inc(LCmd.Senders);
          LFound[LFound.Count - 1]:= LCmd;
        end;
      end);
    Result:= LFound.ToArray;
  finally
    LSeen.Free;
    LHandled.Free;
    LFound.Free;
  end;
end;

end.