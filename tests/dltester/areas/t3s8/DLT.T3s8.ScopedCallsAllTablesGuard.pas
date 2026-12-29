unit DLT.T3s8.ScopedCallsAllTablesGuard;

/// <summary>Twin of run_scoped_calls_all_tables_guard.ps1 (150-RS2 (5) + (6)): the calls pass, when it is SCOPED, writes exactly what the WHOLE pass writes, compared on EVERY table of the index (not on a hand-picked dump). (5) a no-write run with a library attached leaves the calls pass out (2.12, before: SCOPED) and leaves every table identical to the DB before the run and to a forced whole pass; (6) a 2-file change (uEdit + uOther, no library) is SCOPED and every table equals a forced whole run, including the ON DELETE SET NULL receiver / accessor columns of the never-edited uUser.</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1 (ids = the runner's Check names; N2 / N3 / T2 name no table count because the count is data): N1, N2, N3, T1, T3, T4, T2. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go): the scoped / whole choice is made by the DRAGLINT_NO_SCOPED_RESOLVE environment of the spawned process (set for that call only) and the table dumps compare index files written by separate processes. The dump excludes table schema_meta and column files.parsed_at, as the runner does; the scratch path inside any value is replaced by &lt;S&gt;. The library is a scratch library built from the fixture's lib folder. Category t3s8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_scoped_calls_all_tables_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s8')]
  TDLT3s8ScopedCallsAllTablesGuardTest = class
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
    procedure T1ScopedCallsCheck(const pId: string);
    /// <summary>The files.size comparison ignores the clock-dependent racy sign and nothing else: another byte count still differs.</summary>
    [Test] procedure SizeSignIgnoredRealSizeReported;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  Winapi.Windows,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_N1 = 'N1: no-write run with the library does no calls pass';
  ID_N2 = 'N2: all tables identical (after == before)';
  ID_N3 = 'N3: all tables identical (scoped == whole)';
  ID_T1 = 'T1 CONTROL: the 2-file change takes the SCOPED pass';
  ID_T3 = 'T3 POSITIVE CONTROL: the whole run holds uUser call edges whose receiver type is uEdit.TEditThing';
  ID_T4 = 'T4 POSITIVE CONTROL: the whole run stores the uUser SetIt(Thing.FCount) site as var-arg';
  ID_T2 = 'T2: all tables identical (scoped == whole)';
  ENV_WHOLE = 'DRAGLINT_NO_SCOPED_RESOLVE';
  FILL_COUNT = 6;
  SQL_LIMIT = '1000000';
  MIN_CALL_EDGES = 2;
  SCOPED_NOTE = 'starting SCOPED pass';

  LIB_PAS = 'unit uLib;'#10#10'interface'#10#10'type'#10'  TLibThing = class'#10'  public'#10'    procedure Ping;'#10'  end;'#10#10'implementation'#10#10'procedure TLibThing.Ping;'#10'begin'#10'end;'#10#10'end.'#10;
  BASE_PAS = 'unit uBase;'#10#10'interface'#10#10'type'#10'  TBase = class'#10'  public'#10'    FCount: Integer;'#10'    procedure Run;'#10'    function GetCount: Integer;'#10 +
    '    property Count: Integer read GetCount;'#10'  end;'#10#10'implementation'#10#10'procedure TBase.Run;'#10'begin'#10'end;'#10#10'function TBase.GetCount: Integer;'#10 +
    'begin'#10'  Result := FCount;'#10'end;'#10#10'end.'#10;
  EDIT_PAS = 'unit uEdit;'#10#10'interface'#10#10'uses'#10'  uBase;'#10#10'type'#10'  TEditThing = class(TBase)'#10'  public'#10'    procedure Bump;'#10'  end;'#10#10 +
    'implementation'#10#10'procedure TEditThing.Bump;'#10'begin'#10'end;'#10#10'end.'#10;
  OTHER_PAS = 'unit uOther;'#10#10'interface'#10#10'type'#10'  TOther = class'#10'  public'#10'    procedure Go;'#10'  end;'#10#10'procedure SetIt(var A: Integer);'#10#10 +
    'implementation'#10#10'procedure TOther.Go;'#10'begin'#10'end;'#10#10'procedure SetIt(var A: Integer);'#10'begin'#10'  A := A + 1;'#10'end;'#10#10'end.'#10;
  // uUser is NEVER edited: its sites reach TEditThing's INHERITED members, whose names the 2-file change does not put in the scoped name set.
  USER_PAS = 'unit uUser;'#10#10'interface'#10#10'uses'#10'  uLib, uBase, uEdit, uOther;'#10#10'procedure UseIt;'#10#10'implementation'#10#10'procedure UseIt;'#10'var'#10 +
    '  Thing: TEditThing;'#10'  O    : TOther;'#10'  L    : TLibThing;'#10'  N    : Integer;'#10'begin'#10'  Thing := TEditThing.Create;'#10'  Thing.Run;'#10 +
    '  Thing.Bump;'#10'  N := Thing.Count;'#10'  Thing.FCount := N;'#10'  SetIt(Thing.FCount);'#10'  O := TOther.Create;'#10'  O.Go;'#10'  L := TLibThing.Create;'#10 +
    '  L.Ping;'#10'end;'#10#10'end.'#10;
  FILL_PAS = 'unit uFill%0:d;'#10#10'interface'#10#10'type'#10'  TFill%0:d = class'#10'  public'#10'    procedure Work%0:d;'#10'  end;'#10#10'implementation'#10#10 +
    'procedure TFill%0:d.Work%0:d;'#10'begin'#10'end;'#10#10'procedure Drive%0:d;'#10'var'#10'  F: TFill%0:d;'#10'begin'#10'  F := TFill%0:d.Create;'#10'  F.Work%0:d;'#10'end;'#10#10'end.'#10;

type
  /// <summary>The fixture: scratch folder, the sources and the library DB.</summary>
  TScope = record
    Fx: TC4Fx;
    Src: string;
    LibDb: string;
  end;

/// <summary>The runner's Lane-Index: `index SRC --db DB [--library-db LIB]` with DRAGLINT_NO_SCOPED_RESOLVE=1 for the call only when Whole.</summary>
/// <returns>stdout and stderr merged (the runner's 2&gt;&amp;1).</returns>
function LaneIndex(const pS: TScope; const pDb: string; pWithLib, pWhole: Boolean): string;
begin
  var A: TArray<string>:= ['index', pS.Src, '--db', pDb];
  if pWithLib then
    A:= A + ['--library-db', pS.LibDb];
  if pWhole then
    SetEnvironmentVariable(ENV_WHOLE, '1');
  try
    Result:= TT3.Go(pS.Fx, A).Both;
  finally
    if pWhole then
      SetEnvironmentVariable(ENV_WHOLE, nil);
  end;
end;

/// <summary>The `calls starting|... whole` lines of an index output (the runner's CallsLines).</summary>
function CallsLines(const pOut: string): string;
begin
  Result:= '';
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, 'calls +(starting|\.\.\. whole)') then
      Result:= Result + (if Result = '' then '' else ' / ') + Trim(L);
end;

/// <summary>files.size without its racy-stamp sign: -size-1 marks a read in the write's own second (2.1 STAMPHASH), so
/// the sign depends on the clock and the size does not (the same rule as tools\measure\index_db_diff.ps1).</summary>
/// <param name="pText">The stored size as text.</param>
/// <returns>The byte count; any other text (null, not a number) unchanged.</returns>
function StableSize(const pText: string): string;
begin
  var Size: Int64;
  Result:= (if TryStrToInt64(pText, Size) and (Size < 0) then IntToStr(-Size - 1) else pText);
end;

/// <summary>The runner's Dump-All: every table but schema_meta, every column, rows sorted, files.parsed_at volatile, files.size without its clock-dependent sign, null shown as a marker, the scratch path as a placeholder.</summary>
/// <returns>Table name -> dump text.</returns>
function DumpAll(const pS: TScope; const pDb: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  var Tables: TTwinRows:= TT3.Sql(pS.Fx, pDb, 'SELECT name FROM sqlite_master WHERE type = ''table'' AND name NOT LIKE ''sqlite_%'' AND name <> ''schema_meta'' ORDER BY name');
  for var Row: TArray<string> in Tables.Rows do
  begin
    var Name: string:= Row[0];
    var Txt: string:= TT3.Go(pS.Fx, ['sql', '--db', pDb, '--query', 'SELECT * FROM [' + Name + ']', '--json', '--limit', SQL_LIMIT]).StdOut;
    var Lines: TList<string>:= TList<string>.Create;
    try
      var B: Integer:= Txt.IndexOf('{');
      var J: TJSONValue:= (if B < 0 then nil else TJSONObject.ParseJSONValue(Txt.Substring(B)));
      try
        var Skip: Integer:= -1;
        var SizeCol: Integer:= -1;
        var Cols: TJSONValue:= (if J = nil then nil else J.FindValue('columns'));
        if (Name = 'files') and (Cols is TJSONArray) then
          for var K: Integer:= 0 to TJSONArray(Cols).Count - 1 do
          begin
            var ColName: string:= C4Str(TJSONArray(Cols).Items[K], 'name');
            if ColName = 'parsed_at' then Skip:= K;
            if ColName = 'size' then SizeCol:= K;
          end;
        var Rs: TJSONValue:= (if J = nil then nil else J.FindValue('rows'));
        if Rs is TJSONArray then
          for var R: TJSONValue in TJSONArray(Rs) do
          begin
            var Cells: TArray<string>:= nil;
            var Idx: Integer:= 0;
            if R is TJSONArray then
              for var V: TJSONValue in TJSONArray(R) do
              begin
                Cells:= Cells + [(if Idx = Skip then '<volatile>' else if V is TJSONNull then '<null>' else if Idx = SizeCol then StableSize(V.Value) else V.Value)];
                Inc(Idx);
              end;
            Lines.Add(string.Join('|', Cells));
          end;
      finally
        J.Free;
      end;
      Lines.Sort(TComparer<string>.Construct(
        function(const pA, pB: string): Integer
        begin
          Result:= CompareStr(pA, pB);
        end));
      Result.Add(Name, string.Join(#10, Lines.ToArray).Replace(pS.Fx.Work, '<S>', [rfReplaceAll, rfIgnoreCase]));
    finally
      Lines.Free;
    end;
  end;
end;

/// <summary>The runner's Compare-All: the tables of A and B are the same set and byte-identical (case-sensitive).</summary>
/// <returns>The differing table names, comma separated; empty = identical.</returns>
function DiffTables(pA, pB: TDictionary<string, string>): string;
begin
  Result:= '';
  for var K: string in pA.Keys do
  begin
    var Other: string;
    if not pB.TryGetValue(K, Other) or (pA[K] <> Other) then
      Result:= Result + (if Result = '' then '' else ', ') + K;
  end;
  for var K: string in pB.Keys do
    if not pA.ContainsKey(K) then
      Result:= Result + (if Result = '' then '' else ', ') + K;
end;

/// <summary>Records one dump comparison as a check.</summary>
procedure CompareAll(pRec: TC4Rec; const pId: string; pA, pB: TDictionary<string, string>);
begin
  var Diff: string:= DiffTables(pA, pB);
  pRec.Add(pId, Diff = '', 'differ: ' + Diff);
end;

/// <summary>Count of a `SELECT count(*)` query.</summary>
function CountOf(const pS: TScope; const pDb, pQuery: string): Integer;
begin
  var R: TTwinRows:= TT3.Sql(pS.Fx, pDb, pQuery);
  Result:= (if (Length(R.Rows) > 0) and (Length(R.Rows[0]) > 0) then StrToIntDef(R.Rows[0][0], 0) else 0);
end;

procedure TDLT3s8ScopedCallsAllTablesGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var S: TScope;
  S.Fx:= TC4Fx.Create('t3s8scoped');
  try
    S.Src:= S.Fx.P('src');
    S.LibDb:= S.Fx.P('lib.sqlite');
    S.Fx.Put('lib\uLib.pas', LIB_PAS);
    S.Fx.Put('src\uBase.pas', BASE_PAS);
    S.Fx.Put('src\uEdit.pas', EDIT_PAS);
    S.Fx.Put('src\uOther.pas', OTHER_PAS);
    S.Fx.Put('src\uUser.pas', USER_PAS);
    for var N: Integer:= 1 to FILL_COUNT do
      S.Fx.Put(Format('src\uFill%d.pas', [N]), Format(FILL_PAS, [N]));
    TT3.Go(S.Fx, ['index', S.Fx.P('lib'), '--db', S.LibDb]);

    // ---- (5) no-write run with the library ----
    var Nb: string:= S.Fx.P('n-base.sqlite');
    LaneIndex(S, Nb, True, False);
    LaneIndex(S, Nb, True, False);   // settle: the second run is the steady state a user sees
    var N1: string:= S.Fx.P('n1.sqlite');
    var Nw: string:= S.Fx.P('nw.sqlite');
    TFile.Copy(Nb, N1);
    TFile.Copy(Nb, Nw);
    var DBefore: TDictionary<string, string>:= DumpAll(S, Nb);
    try
      var ON1: string:= LaneIndex(S, N1, True, False);
      LaneIndex(S, Nw, True, True);
      FRec.Add(ID_N1, not C4Rx(ON1, SCOPED_NOTE) and not C4Rx(ON1, 'starting WHOLE-DB pass'), CallsLines(ON1));
      var DN1: TDictionary<string, string>:= DumpAll(S, N1);
      var DNw: TDictionary<string, string>:= DumpAll(S, Nw);
      try
        CompareAll(FRec, ID_N2, DN1, DBefore);
        CompareAll(FRec, ID_N3, DN1, DNw);
      finally
        DNw.Free;
        DN1.Free;
      end;
    finally
      DBefore.Free;
    end;

    // ---- (6) 2-file change, no library: SET NULL receiver / accessor columns ----
    var Tb: string:= S.Fx.P('t-base.sqlite');
    LaneIndex(S, Tb, False, False);
    var T1: string:= S.Fx.P('t1.sqlite');
    var Tw: string:= S.Fx.P('tw.sqlite');
    TFile.Copy(Tb, T1);
    TFile.Copy(Tb, Tw);
    S.Fx.Put('src\uEdit.pas', EDIT_PAS + '{ t1 }'#10);
    S.Fx.Put('src\uOther.pas', OTHER_PAS + '{ t1 }'#10);
    var OT1: string:= LaneIndex(S, T1, False, False);
    LaneIndex(S, Tw, False, True);
    FRec.Add(ID_T1, C4Rx(OT1, SCOPED_NOTE), CallsLines(OT1));
    var DTw: TDictionary<string, string>:= DumpAll(S, Tw);
    try
      var Pc: Integer:= CountOf(S, Tw, 'SELECT count(*) FROM call_edges ce JOIN refs r ON r.id = ce.ref_id JOIN files f ON f.id = r.file_id ' +
        'JOIN symbols t ON t.id = ce.receiver_type_symbol_id WHERE f.path LIKE ''%uUser.pas'' AND t.qualified_name = ''uEdit.TEditThing''');
      FRec.Add(ID_T3, Pc >= MIN_CALL_EDGES, 'count=' + IntToStr(Pc));
      var Va: Integer:= CountOf(S, Tw, 'SELECT count(*) FROM member_accesses WHERE accessor_kind = ''var-arg''');
      FRec.Add(ID_T4, Va >= 1, 'count=' + IntToStr(Va));
      var DT1: TDictionary<string, string>:= DumpAll(S, T1);
      try
        CompareAll(FRec, ID_T2, DT1, DTw);
      finally
        DT1.Free;
      end;
    finally
      DTw.Free;
    end;
  finally
    S.Fx.Free;
  end;
end;

procedure TDLT3s8ScopedCallsAllTablesGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s8ScopedCallsAllTablesGuardTest.T1ScopedCallsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT3s8ScopedCallsAllTablesGuardTest.SizeSignIgnoredRealSizeReported;
begin
  Assert.AreEqual(StableSize('236'), StableSize('-237'), 'the same 236 bytes, read in the write''s own second');
  Assert.AreNotEqual(StableSize('237'), StableSize('-237'), 'a real size difference');
  Assert.AreEqual('-1', '-' + StableSize('-2'), 'size 1 stored racy');
  Assert.AreEqual('<null>', StableSize('<null>'), 'text stays');
end;

initialization
  TC4Registry.Add('T1ScopedCallsCheck', [ID_N1, ID_N2, ID_N3, ID_T1, ID_T3, ID_T4, ID_T2]);
  TDUnitX.RegisterTestFixture(TDLT3s8ScopedCallsAllTablesGuardTest);

end.
