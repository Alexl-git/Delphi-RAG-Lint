unit DLT.T4bs2.RaiseHandleRefs;

/// <summary>Twin of run_raise_handle_refs.ps1 (DTEST4B slice 2, 1.68): raise / handle reference rows of the raise-handle fixture: the refs rows equal RaiseHandle.expected.tsv, every kind is present, no row in the try..finally-only routine, the handler variable and finally never become rows, and usages (json and text) counts raises and handles apart from calls and reads.</summary>
/// <remarks>PARTIAL: 17 of the runner 18-check set; the F arm (ask exception-paths charts: needs Graphviz dot, which this lane has not) and the D arm (-BaselineExe, not given by default) are not twinned. Spawned engine on a scratch copy of tests\fixtures\raise-handle. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_raise_handle_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2RaiseHandleRefsTest = class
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
    procedure T1RaiseHandleRefsCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.DotExe,
  DLT.T3s1.Common,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions;

function SameSorted(const pExp, pAct: TArray<string>): Boolean;
begin
  var E: TArray<string>:= Copy(pExp);
  var A: TArray<string>:= Copy(pAct);
  TArray.Sort<string>(E, TStringComparer.Ordinal);
  TArray.Sort<string>(A, TStringComparer.Ordinal);
  Result:= Length(E) = Length(A);
  if Result then
    for var I: Integer:= 0 to High(E) do
      if E[I] <> A[I] then
        Exit(False);
end;

function JsonCount(pJ: TJSONValue; const pKey: string): Integer;
begin
  var V: TJSONValue:= (if pJ <> nil then pJ.FindValue(pKey) else nil);
  Result:= (if V is TJSONArray then TJSONArray(V).Count else -1);
end;

/// <summary>The "emitter" object of the meta.json that `ask exception-paths --target pTarget` wrote under pRoot (the runner's Get-ChartFields); nil when there is none.</summary>
/// <param name="pFx">The scratch fixture.</param>
/// <param name="pDb">The index DB.</param>
/// <param name="pTarget">The routine's qualified name.</param>
/// <param name="pTag">Folder tag under the scratch folder.</param>
/// <returns>A parsed copy the caller owns, or nil.</returns>
function ChartFields(pFx: TC4Fx; const pDb, pTarget, pTag: string): TJSONValue;
begin
  Result:= nil;
  var Root: string:= pFx.P('charts-' + pTag);
  TT3.Go(pFx, ['ask', 'exception-paths', '--target', pTarget, '--db', pDb, '--out-root', Root, '--plain']);
  if not TDirectory.Exists(Root) then
    Exit;
  var Want: string:= pTarget.Replace('.', '_');
  for var M: string in TDirectory.GetFiles(Root, 'meta.json', TSearchOption.soAllDirectories) do
    if EndsText(Want, ExtractFileName(ExtractFileDir(M))) then
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(M, TEncoding.UTF8));
      if J <> nil then
      begin
        var Em: TJSONValue:= J.FindValue('emitter');
        if Em <> nil then
          Result:= TJSONObject.ParseJSONValue(Em.ToJSON);
        J.Free;
      end;
      Exit;
    end;
end;

/// <summary>An integer member of an emitter object; -1 when absent.</summary>
function EmInt(pEm: TJSONValue; const pKey: string): Integer;
begin
  Result:= (if pEm <> nil then pEm.GetValue<Integer>(pKey, -1) else -1);
end;

/// <summary>A string member of an emitter object; empty when absent.</summary>
function EmStr(pEm: TJSONValue; const pKey: string): string;
begin
  Result:= (if pEm <> nil then pEm.GetValue<string>(pKey, '') else '');
end;

procedure TDLT4bs2RaiseHandleRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2raisehandle');
  try
    var Src: string:= TDLPaths.Repo('tests\fixtures\raise-handle');
    TDirectory.CreateDirectory(Fx.P('fixture'));
    TFile.Copy(TPath.Combine(Src, 'RaiseHandle.pas'), Fx.P('fixture\RaiseHandle.pas'));
    TFile.Copy(TPath.Combine(Src, 'RaiseHandleProj.dpr'), Fx.P('fixture\RaiseHandleProj.dpr'));
    var Db: string:= Fx.P('raise.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT r.kind, r.name_text, r.start_line, r.start_col, COALESCE(r.receiver_text,'''') AS receiver_text, COALESCE(s.qualified_name,'''') AS enclosing FROM refs r LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE r.kind IN (''raise'',''raise-expr'',''reraise'',''handle'',''handle-all'') ORDER BY r.start_line, r.start_col, r.kind');
    var Actual: TArray<string>:= nil;
    for var I: Integer:= 0 to Rows.Count - 1 do
      Actual:= Actual + [Format('%s|%s|%s|%s|%s|%s', [Rows.Cell(I, 'kind'), Rows.Cell(I, 'name_text'), Rows.Cell(I, 'start_line'), Rows.Cell(I, 'start_col'), Rows.Cell(I, 'receiver_text'), Rows.Cell(I, 'enclosing')])];
    var Expected: TArray<string>:= nil;
    var ExpLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Src, 'RaiseHandle.expected.tsv'), TEncoding.ASCII);
    for var I: Integer:= 1 to High(ExpLines) do
      if ExpLines[I] <> '' then
        Expected:= Expected + [ExpLines[I].Replace(#9, '|')];
    FRec.Add('A. rows equal RaiseHandle.expected.tsv', SameSorted(Expected, Actual), Format('%d expected, %d actual', [Length(Expected), Length(Actual)]));
    FRec.Add('B. control: the compare FAILS against the expected set minus one line', (Length(Expected) > 0) and not SameSorted(Copy(Expected, 1, Length(Expected) - 1), Actual));
    for var K: string in ['raise', 'raise-expr', 'reraise', 'handle', 'handle-all'] do
      FRec.Add('B. kind ''' + K + ''' has a non-zero row count', Rows.CountWhere(['kind', K]) > 0);
    FRec.Add('C. no raise/handle row in the try..finally-only routine (incl. Exception.Create not raised)', Rows.CountWhere(['enclosing', 'RaiseHandle.Negatives']) = 0);
    var HandleE: Integer:= 0;
    for var I: Integer:= 0 to Rows.Count - 1 do
      if (Rows.Cell(I, 'name_text') = 'E') and Rows.Cell(I, 'kind').StartsWith('handle') then
        Inc(HandleE);
    FRec.Add('C. the handler variable E is never a handle row', HandleE = 0);
    FRec.Add('C. try..finally emits no handle-all', Rows.CountWhere(['name_text', 'finally']) = 0);
    var Uj: TDLProcResult:= TT3.Go(Fx, ['usages', '--name', 'EFoo', '--db', Db, '--json']);
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Uj.StdOut);
    try
      FRec.Add('E. usages --json parses', J <> nil, Copy(Uj.StdOut, 1, 200));  // dl:ok large-magic-number@5818, magic-literal@5818 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
      FRec.Add('E. usages EFoo: raises = 1 (line 44)', JsonCount(J, 'raises') = 1, IntToStr(JsonCount(J, 'raises')));
      FRec.Add('E. usages EFoo: handles = 3 (lines 73, 109, 134)', JsonCount(J, 'handles') = 3, IntToStr(JsonCount(J, 'handles')));  // dl:ok magic-literal@7f4c -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
      var Leak: Integer:= 0;
      var Calls: TJSONValue:= (if J <> nil then J.FindValue('calls') else nil);
      if Calls is TJSONArray then
        for var C: TJSONValue in TJSONArray(Calls) do
          if (C.GetValue<Integer>('line', 0) = 44) and (C.GetValue<Integer>('col', 0) = 11) then  // dl:ok large-magic-number@6c7d, magic-literal@6c7d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
            Inc(Leak);
      FRec.Add('E. the raise row is not counted as a call', Leak = 0);
      FRec.Add('E. control: the co-located read rows stay in reads (44, 83)', JsonCount(J, 'reads') = 2, IntToStr(JsonCount(J, 'reads')));
    finally
      J.Free;
    end;
    var Ut: string:= TT3.Go(Fx, ['usages', '--name', 'EFoo', '--db', Db]).StdOut;
    FRec.Add('E. text usages prints raises/handles counts', C4Rx(Ut, 'raises: 1\s+handles: 3'), Ut);
    // F. exception-paths reads the facts (spec 5.1); Graphviz dot is found by the engine through DRAGLINT_DOT
    var OldDot: string:= GetEnvironmentVariable('DRAGLINT_DOT');
    if DotExe <> '' then
      SetEnvironmentVariable('DRAGLINT_DOT', PChar(DotExe));
    var Em: TArray<TJSONValue>:= nil;
    try
      for var Tg: string in ['SimpleRaise', 'QualifiedRaise', 'HandlerShapes', 'ReraiseAt'] do
        Em:= Em + [ChartFields(Fx, Db, 'RaiseHandle.' + Tg, 'new-' + Tg)];
    finally
      SetEnvironmentVariable('DRAGLINT_DOT', PChar(OldDot));
    end;
    try
      var Answered: Boolean:= True;
      for var E: TJSONValue in Em do
        if E = nil then
          Answered:= False;
      FRec.Add('F. the chart answered for all four targets', Answered, 'dot=' + DotExe);
      if Answered then
      begin
        var S1: TJSONValue:= Em[0];
        var Q1: TJSONValue:= Em[1];
        var H1: TJSONValue:= Em[2];
        var R1: TJSONValue:= Em[3];
        FRec.Add('F. qualified raise is a raise site (Raises=1, EArgumentException, Dropped=0)', (EmInt(Q1, 'Raises') = 1) and (EmStr(Q1, 'RaiseTypeNames') = 'EArgumentException') and
          (EmInt(Q1, 'Dropped') = 0), Format('Raises=%d names=%s Dropped=%d', [EmInt(Q1, 'Raises'), EmStr(Q1, 'RaiseTypeNames'), EmInt(Q1, 'Dropped')]));
        FRec.Add('F. SimpleRaise: Raises=3 at 44,46,47, Dropped=0', (EmInt(S1, 'Raises') = 3) and (EmStr(S1, 'RaiseLines') = '44,46,47') and (EmInt(S1, 'Dropped') = 0),  // dl:ok magic-literal@5d04 -- REVIEWED 2026-12-18 TESTCONVL: expected fixture counts and line numbers copied from the runner check
          Format('Raises=%d lines=%s Dropped=%d', [EmInt(S1, 'Raises'), EmStr(S1, 'RaiseLines'), EmInt(S1, 'Dropped')]));
        FRec.Add('F. HandlerShapes: Handles=4 at 65,67,68,73, Dropped=0 (handle rows are not dropped candidates)', (EmInt(H1, 'Handles') = 4) and (EmStr(H1, 'HandleLines') = '65,67,68,73') and  // dl:ok magic-literal@aca8 -- REVIEWED 2026-12-18 TESTCONVL: expected fixture counts and line numbers copied from the runner check
          (EmInt(H1, 'Dropped') = 0), Format('Handles=%d lines=%s Dropped=%d', [EmInt(H1, 'Handles'), EmStr(H1, 'HandleLines'), EmInt(H1, 'Dropped')]));
        FRec.Add('F. ReraiseAt: Dropped=2 (E: EFoo, EFoo.Create not raised)', EmInt(R1, 'Dropped') = 2, 'Dropped=' + IntToStr(EmInt(R1, 'Dropped')));
        FRec.Add('F. index stats: Candidates=19 Raise=4 Handle=6 Dropped=9', (EmInt(S1, 'IndexCandidates') = 19) and (EmInt(S1, 'IndexRaise') = 4) and (EmInt(S1, 'IndexHandle') = 6) and  // dl:ok magic-literal@7f03, large-magic-number@7f03 -- REVIEWED 2026-12-18 TESTCONVL: expected fixture counts copied from the runner check
          (EmInt(S1, 'IndexDropped') = 9), Format('C=%d R=%d H=%d D=%d', [EmInt(S1, 'IndexCandidates'), EmInt(S1, 'IndexRaise'), EmInt(S1, 'IndexHandle'), EmInt(S1, 'IndexDropped')]));  // dl:ok magic-literal@33f7 -- REVIEWED 2026-12-18 TESTCONVL: expected fixture count copied from the runner check
      end;
    finally
      for var E: TJSONValue in Em do
        E.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2RaiseHandleRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2RaiseHandleRefsTest.T1RaiseHandleRefsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1RaiseHandleRefsCheck', [
    'index exits 0', 'A. rows equal RaiseHandle.expected.tsv', 'B. control: the compare FAILS against the expected set minus one line',
    'B. kind ''raise'' has a non-zero row count', 'B. kind ''raise-expr'' has a non-zero row count', 'B. kind ''reraise'' has a non-zero row count',
    'B. kind ''handle'' has a non-zero row count', 'B. kind ''handle-all'' has a non-zero row count',
    'C. no raise/handle row in the try..finally-only routine (incl. Exception.Create not raised)', 'C. the handler variable E is never a handle row',
    'C. try..finally emits no handle-all', 'E. usages --json parses', 'E. usages EFoo: raises = 1 (line 44)', 'E. usages EFoo: handles = 3 (lines 73, 109, 134)',
    'E. the raise row is not counted as a call', 'E. control: the co-located read rows stay in reads (44, 83)', 'E. text usages prints raises/handles counts',
    'F. the chart answered for all four targets', 'F. qualified raise is a raise site (Raises=1, EArgumentException, Dropped=0)', 'F. SimpleRaise: Raises=3 at 44,46,47, Dropped=0',
    'F. HandlerShapes: Handles=4 at 65,67,68,73, Dropped=0 (handle rows are not dropped candidates)', 'F. ReraiseAt: Dropped=2 (E: EFoo, EFoo.Create not raised)',
    'F. index stats: Candidates=19 Raise=4 Handle=6 Dropped=9']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2RaiseHandleRefsTest);

end.
