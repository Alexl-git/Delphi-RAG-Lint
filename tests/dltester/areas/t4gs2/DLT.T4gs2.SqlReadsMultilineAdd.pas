unit DLT.T4gs2.SqlReadsMultilineAdd;

/// <summary>Twin of run_sql_reads_multiline_add.ps1: symbol_facts.sql_reads / sql_writes of the routines of one fixture unit whose SQL is assembled across several Q.SQL.Add(...) statements (D18): multi-statement assembly, with-receivers, line-break constants, dynamic tails, and the over-capture guards (dynamic middle, run broken by ExecSQL, memo lines, partial table names).</summary>
/// <remarks>Same 40 checks as the runner (index, facts read, then sql_reads and sql_writes per routine; one test per Check line). The unit text is the runner's here-string (fixtures\SqlAdd.txt). The engine is SPAWNED (DLT.T3s1.Common). Category t4gs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_sql_reads_multiline_add.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs2')]
  TDLT4gs2SqlReadsMultilineAddTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SqlReadsMultilineAddCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4gs2.Common;

type
  /// <summary>One routine and the facts the runner expects of it.</summary>
  TExpect = record
    Name: string;
    Reads: string;
    Writes: string;
  end;

function Ex(const pName, pReads, pWrites: string): TExpect;
begin
  Result.Name:= pName;
  Result.Reads:= pReads;
  Result.Writes:= pWrites;
end;

function Expectations: TArray<TExpect>;
begin
  Result:= [
    Ex('SingleLine', 'SINGLETAB', ''), Ex('WriterFirstLine', '', 'CAUSLOG'),
    Ex('LoadMulti', 'CAUSFAIL', ''), Ex('JoinMulti', 'ORDERS, ORDLINES', ''),
    Ex('Interleaved', 'LEFTTAB, RIGHTTAB', ''), Ex('InTry', 'TRYTAB', ''),
    Ex('DynamicMiddle', '', ''), Ex('BrokenByExec', 'REALREAD', 'TMPROWS'), Ex('MemoLines', '', ''),
    Ex('WithSql', 'WITHSQLTAB', ''), Ex('TextCrLf', 'CRLFTAB', ''), Ex('TextLineBreak', 'LBTAB', ''),
    Ex('EmbeddedCrLf', 'EMBEDTAB', ''), Ex('DynTail', 'DYNTAILTAB', ''), Ex('DynTailOne', 'ONETAB', ''),
    Ex('TextDynTail', 'TEXTDYNTAB', ''),
    Ex('WithMemo', '', ''), Ex('DynPartialName', '', ''), Ex('DynThenStatic', '', '')];
end;

procedure TDLT4gs2SqlReadsMultilineAddTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4gs2sqladd');
  try
    Fx.Put('uSqlAdd.pas', TT4s.Fix('SqlAdd.txt'));
    var R: TDLProcResult:= TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.Db]);
    FRec.Add('index exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    var Q: string:= 'select s.name, coalesce(f.sql_reads,''''), coalesce(f.sql_writes,'''') from symbol_facts f join symbols s on s.id = f.symbol_id where s.kind in (''method'',''procedure'',''function'')';
    var T:= TT3.Sql(Fx, Fx.Db, Q);
    var Reads: TDictionary<string, string>:= TDictionary<string, string>.Create;
    var Writes: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      for var Row: TArray<string> in T.Rows do
        if Length(Row) >= 3 then  // dl:ok magic-literal@3277 -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
        begin
          Reads.AddOrSetValue(Row[0], Row[1]);
          Writes.AddOrSetValue(Row[0], Row[2]);
        end;
      FRec.Add('facts were read for the fixture routines', Reads.ContainsKey('SingleLine'), 'rows=' + IntToStr(Reads.Count));
      for var E: TExpect in Expectations do
      begin
        var Rd: string:= '';
        var Wr: string:= '';
        Reads.TryGetValue(E.Name, Rd);
        Writes.TryGetValue(E.Name, Wr);
        FRec.Add(E.Name + ' sql_reads = ''' + E.Reads + '''', Rd = E.Reads, 'actual=''' + Rd + '''');
        FRec.Add(E.Name + ' sql_writes = ''' + E.Writes + '''', Wr = E.Writes, 'actual=''' + Wr + '''');
      end;
    finally
      Writes.Free;
      Reads.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4gs2SqlReadsMultilineAddTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs2SqlReadsMultilineAddTest.T1SqlReadsMultilineAddCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= ['index exits 0', 'facts were read for the fixture routines'];
  for var E: TExpect in Expectations do
    Ids:= Ids + [E.Name + ' sql_reads = ''' + E.Reads + '''', E.Name + ' sql_writes = ''' + E.Writes + ''''];
  TC4Registry.Add('T1SqlReadsMultilineAddCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4gs2SqlReadsMultilineAddTest);

end.
