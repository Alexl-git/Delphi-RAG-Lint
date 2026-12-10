unit DLT.T4fs18.V156ExtB2Exc;

/// <summary>Twin of run_v156_EXTB2_exc.ps1: data flows through raise and except handlers (1.56 lane EXT-B2, B4). The fixture tests\fixtures\v156-extb2 is indexed into a scratch DB and the data_flows rows are read through `sql --json`: raise rows (a constructor argument of `raise T.Create*(..)`, a re-raised handler object, in a handler and in a bare except), handle rows (the exception object of `on E: T do` and of a bare except reaching a call argument, Result through a local, a new raise) and NEGATIVES each beside a positive control (a literal message, a parameter named like a handler variable, a local of that name after the handler, a member of that name, the inner handler of two nested ones).</summary>
/// <remarks>26 checks as the runner (1:1). The runner's -BaseExe arm "O the other rows are untouched" (every row that is neither a raise row nor an except-sourced row is exactly a base-engine row) is the three SKIP-arm checks: they run only when DLTESTER_V156_BASE_EXE names the engine built from the lane base, else the test passes with a SKIP note. PowerShell semantics are kept: string comparisons ignore case, a JSON null is never equal to ''. Every engine call is a spawned process on a scratch DB. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_EXTB2_exc.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18V156ExtB2ExcTest = class
  strict private
    FRec: TC4Rec;
    FSkipBase: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18ExtB2ExcCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs18.H3Common;

type
  TPred = reference to function(pRow: TH3Row): Boolean;

const
  BaseEnv = 'DLTESTER_V156_BASE_EXE';
  BaseIdx = 'base engine indexed the fixture and wrote rows (POSITIVE CONTROL)';
  BaseDiff = 'rows that are neither raise nor except-sourced == the base engine''s rows (set diff 0)';
  BaseAdd = 'B4 rows are additions';
  MarkerCount = 23;
  RowSql = 'SELECT s.name AS routine, d.dst_kind, d.dst_line, d.dst_col, d.dst_index, d.dst_name, d.dst_receiver, ' +
    'd.src_kind, d.src_index, d.src_line, d.src_col, d.src_name, d.via_local, d.cond, d.val_class ' +
    'FROM data_flows d JOIN symbols s ON s.id = d.symbol_id LIMIT 100000';
  KeyCols: array[0..14] of string = ('routine', 'dst_kind', 'dst_line', 'dst_col', 'dst_index', 'dst_name', 'dst_receiver', 'src_kind', 'src_index',
    'src_line', 'src_col', 'src_name', 'via_local', 'cond', 'val_class');

function S(pRow: TH3Row; const pCol, pVal: string): Boolean;
begin
  Result:= TH3.Eq(TH3.Cell(pRow, pCol), pVal);
end;

function N(pRow: TH3Row; const pCol: string; pVal: Integer): Boolean;
begin
  Result:= TH3.Cell(pRow, pCol) = IntToStr(pVal);
end;

function Has(const pRows: TArray<TH3Row>; pPred: TPred): Boolean;
begin
  Result:= False;
  for var R: TH3Row in pRows do
    if pPred(R) then
      Exit(True);
end;

function Where(const pRows: TArray<TH3Row>; pPred: TPred): TArray<TH3Row>;
begin
  Result:= nil;
  for var R: TH3Row in pRows do
    if pPred(R) then
      Result:= Result + [R];
end;

function RowKey(pRow: TH3Row): string;
begin
  Result:= '';
  for var C: string in KeyCols do
  begin
    var V: string:= TH3.Cell(pRow, C);
    Result:= Result + (if V = H3_NULL then '' else V) + '|';
  end;
end;

function SortedKeys(const pRows: TArray<TH3Row>): TArray<string>;
begin
  var L: TStringList:= TStringList.Create;
  try
    for var R: TH3Row in pRows do
      L.Add(RowKey(R));
    L.CaseSensitive:= False;
    L.Sort;
    Result:= L.ToStringArray;
  finally
    L.Free;
  end;
end;

procedure TDLT4fs18V156ExtB2ExcTest.SetupFixture;  // dl:ok cyclomatic-complexity@291d, cognitive-complexity@434d -- REVIEWED 2026-12-09 DTEST4F: one setup routine = the runner script top to bottom (check-for-check parity)
begin
  FRec:= TC4Rec.Create;
  var Base: string:= GetEnvironmentVariable(BaseEnv);
  FSkipBase:= (Base = '') or not TFile.Exists(Base);
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-extb2');
  try
    var Exe: string:= TT3.Exe;
    Fx.CopyFixture('tests\fixtures\v156-extb2', 'src');
    var Src: string:= Fx.P('src');

    // marker lines of the probe unit: { M-NAME }
    var Marks: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
    var Tab: TH3Table:= nil;
    try
      var Ln: Integer:= 0;
      for var Line: string in TFile.ReadAllLines(TPath.Combine(Src, 'uExtB2.pas')) do
      begin
        Inc(Ln);
        var Hit: TMatch:= TRegEx.Match(Line, '\{ (M-[A-Z-]+) \}');
        if Hit.Success then
          Marks.AddOrSetValue(Hit.Groups[1].Value, Ln);
      end;
      FRec.Add('fixture markers found (fixture input)', Marks.Count = MarkerCount, 'markers=' + IntToStr(Marks.Count));
      var M: TFunc<string, Integer>:= function(pName: string): Integer
        begin
          if not Marks.TryGetValue(pName, Result) then
            Result:= -1;
        end;

      var Db: string:= Fx.P('a.sqlite');
      var Ix: TDLProcResult:= TH3.Index(Fx, Exe, Src, Db);
      FRec.Add('index exits 0', Ix.ExitCode = 0, 'rc=' + IntToStr(Ix.ExitCode));
      Tab:= TH3.Table(Fx, Exe, Db, RowSql, '');
      begin
        var All: TArray<TH3Row>:= Tab.All;
        FRec.Add('data_flows has rows at all (POSITIVE CONTROL for every negative below)', Length(All) > 0, 'rows=' + IntToStr(Length(All)));
        var Rz: TArray<TH3Row>:= Where(All, function(R: TH3Row): Boolean begin Result:= S(R, 'dst_kind', 'raise'); end);
        var Ex: TArray<TH3Row>:= Where(All, function(R: TH3Row): Boolean begin Result:= S(R, 'src_kind', 'except'); end);
        var Of_: TFunc<string, TArray<TH3Row>>:= function(pRoutine: string): TArray<TH3Row>
          begin
            Result:= Where(All, function(R: TH3Row): Boolean
              begin
                var Name: string:= TH3.Cell(R, 'routine');
                Result:= TH3.Eq(Name, pRoutine) or Name.EndsWith('.' + pRoutine, True);
              end);
          end;

        // R raise rows
        FRec.Add('RaiseArg: Msg -> raise EProbe.Create(Msg): dst raise, class EProbe, argument 0, direct', Has(Of_('RaiseArg'), function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'dst_kind', 'raise') and N(R, 'dst_line', M('M-RAISE')) and S(R, 'dst_name', 'EProbe') and N(R, 'dst_index', 0) and S(R, 'dst_receiver', '')  // dl:ok boolean-expression-complexity@e2e2 -- REVIEWED 2026-12-09 DTEST4F: one runner check condition ported 1:1
              and S(R, 'src_kind', 'param') and N(R, 'src_index', 0) and S(R, 'val_class', '') and N(R, 'via_local', 0);
          end));
        var T: TArray<TH3Row>:= Where(Of_('RaiseFmt'), function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'dst_kind', 'raise') and N(R, 'dst_line', M('M-FMT')) and S(R, 'dst_name', 'EProbe') and N(R, 'dst_index', 1);
          end);
        FRec.Add('RaiseFmt: the string param reaches CreateFmt argument 1 (the open array)', Has(T, function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'src_kind', 'param') and N(R, 'src_index', 0) and S(R, 'val_class', '');
          end));
        FRec.Add('RaiseFmt: the Integer param reaches it as a value row (int)', Has(T, function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'src_kind', 'param') and N(R, 'src_index', 1) and S(R, 'val_class', 'int');
          end));
        FRec.Add('RaiseQualified: raise uExtB2.EProbe.Create(Msg): class EProbe, receiver uExtB2', Has(Of_('RaiseQualified'), function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'dst_kind', 'raise') and N(R, 'dst_line', M('M-QUAL')) and S(R, 'dst_name', 'EProbe') and S(R, 'dst_receiver', 'uExtB2') and N(R, 'dst_index', 0)  // dl:ok boolean-expression-complexity@fda4 -- REVIEWED 2026-12-09 DTEST4F: one runner check condition ported 1:1
              and S(R, 'src_kind', 'param');
          end));
        FRec.Add('Reraise: `raise;` in on E: EProbe: dst raise, class empty, index -1, source = the handler object', Has(Of_('Reraise'), function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'dst_kind', 'raise') and N(R, 'dst_line', M('M-RERAISE')) and S(R, 'dst_name', '') and N(R, 'dst_index', -1) and S(R, 'src_kind', 'except')  // dl:ok boolean-expression-complexity@94ab -- REVIEWED 2026-12-09 DTEST4F: one runner check condition ported 1:1
              and S(R, 'src_name', 'EProbe') and N(R, 'src_line', M('M-RE-ON'));
          end));
        FRec.Add('Wrap: E.Message -> raise EOther.Create(..): class EOther, argument 0, source except EProbe', Has(Of_('Wrap'), function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'dst_kind', 'raise') and N(R, 'dst_line', M('M-WRAP')) and S(R, 'dst_name', 'EOther') and N(R, 'dst_index', 0) and S(R, 'src_kind', 'except')  // dl:ok boolean-expression-complexity@e9e2 -- REVIEWED 2026-12-09 DTEST4F: one runner check condition ported 1:1
              and S(R, 'src_name', 'EProbe') and N(R, 'src_line', M('M-WRAP-ON'));
          end));
        FRec.Add('RaiseVar: `raise E`: the object itself (index -1), class = the handled class', Has(Of_('RaiseVar'), function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'dst_kind', 'raise') and N(R, 'dst_line', M('M-VAR')) and S(R, 'dst_name', 'EProbe') and N(R, 'dst_index', -1) and S(R, 'src_kind', 'except')  // dl:ok boolean-expression-complexity@3bd9 -- REVIEWED 2026-12-09 DTEST4F: one runner check condition ported 1:1
              and S(R, 'src_name', 'EProbe') and N(R, 'src_line', M('M-VAR-ON'));
          end));
        FRec.Add('BareExcept: `raise;` in a bare except: source except, class empty, at the except keyword', Has(Of_('BareExcept'), function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'dst_kind', 'raise') and N(R, 'dst_line', M('M-BARE-RAISE')) and N(R, 'dst_index', -1) and S(R, 'src_kind', 'except') and S(R, 'src_name', '')  // dl:ok boolean-expression-complexity@7285 -- REVIEWED 2026-12-09 DTEST4F: one runner check condition ported 1:1
              and N(R, 'src_line', M('M-BARE'));
          end));

        // H handle rows
        FRec.Add('HandleLog: Sink(E.Message): arg row, source except EProbe at the on clause, direct', Has(Of_('HandleLog'), function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'dst_kind', 'arg') and S(R, 'dst_name', 'Sink') and N(R, 'dst_line', M('M-ON-SINK')) and N(R, 'dst_index', 0) and S(R, 'src_kind', 'except')  // dl:ok boolean-expression-complexity@208b -- REVIEWED 2026-12-09 DTEST4F: one runner check condition ported 1:1
              and S(R, 'src_name', 'EProbe') and N(R, 'src_line', M('M-ON')) and N(R, 'src_index', -1) and S(R, 'val_class', '') and N(R, 'via_local', 0);
          end));
        FRec.Add('HandleResult: S := E.Message; Result := S: result row, source except EOther, via local', Has(Of_('HandleResult'), function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'dst_kind', 'result') and S(R, 'src_kind', 'except') and S(R, 'src_name', 'EOther') and N(R, 'src_line', M('M-RES-ON')) and N(R, 'via_local', 1);
          end));
        FRec.Add('BareExcept: Sink(Exception(ExceptObject).Message): arg row, source except, class empty', Has(Of_('BareExcept'), function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'dst_kind', 'arg') and S(R, 'dst_name', 'Sink') and N(R, 'dst_line', M('M-BARE-SINK')) and S(R, 'src_kind', 'except') and S(R, 'src_name', '')  // dl:ok boolean-expression-complexity@01ff -- REVIEWED 2026-12-09 DTEST4F: one runner check condition ported 1:1
              and N(R, 'src_line', M('M-BARE'));
          end));
        var Nested: TArray<TH3Row>:= Where(Of_('Nested'), function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'dst_kind', 'arg') and S(R, 'src_kind', 'except');
          end);
        FRec.Add('Nested: the outer sink reads the outer handler object (EProbe)', Has(Nested, function(R: TH3Row): Boolean
          begin
            Result:= N(R, 'dst_line', M('M-OUTER-SINK')) and S(R, 'src_name', 'EProbe') and N(R, 'src_line', M('M-OUTER-ON'));
          end));
        FRec.Add('Nested: the inner sink reads the inner handler object (EOther)', Has(Nested, function(R: TH3Row): Boolean
          begin
            Result:= N(R, 'dst_line', M('M-INNER-SINK')) and S(R, 'src_name', 'EOther') and N(R, 'src_line', M('M-INNER-ON'));
          end));

        // N negatives, each beside a positive control
        FRec.Add('NEGATIVE: Nested: the inner sink does not read the outer (shadowed) object', not Has(Nested, function(R: TH3Row): Boolean
          begin
            Result:= N(R, 'dst_line', M('M-INNER-SINK')) and S(R, 'src_name', 'EProbe');
          end));
        FRec.Add('NEGATIVE: Nested: the outer sink does not read the inner object', not Has(Nested, function(R: TH3Row): Boolean
          begin
            Result:= N(R, 'dst_line', M('M-OUTER-SINK')) and S(R, 'src_name', 'EOther');
          end));
        FRec.Add('NEGATIVE: RaiseLiteral: a literal message makes no raise row', not Has(Rz, function(R: TH3Row): Boolean
          begin
            Result:= N(R, 'dst_line', M('M-LIT'));
          end));
        T:= Where(Of_('Outside'), function(R: TH3Row): Boolean
          begin
            Result:= N(R, 'dst_line', M('M-OUT'));
          end);
        FRec.Add('Outside: POSITIVE CONTROL -- the parameter E reaches the sink', Has(T, function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'src_kind', 'param') and N(R, 'src_index', 0);
          end));
        FRec.Add('NEGATIVE: Outside: a parameter named E outside any handler is no except source', not Has(T, function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'src_kind', 'except');
          end));
        T:= Where(Of_('AfterHandler'), function(R: TH3Row): Boolean
          begin
            Result:= N(R, 'dst_line', M('M-AFTER'));
          end);
        FRec.Add('AfterHandler: POSITIVE CONTROL -- P reaches the sink through the local E', Has(T, function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'src_kind', 'param') and N(R, 'src_index', 0) and N(R, 'via_local', 1);
          end));
        FRec.Add('NEGATIVE: AfterHandler: the local E after the handler is no except source', not Has(T, function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'src_kind', 'except');
          end));
        T:= Where(Of_('MemberNamedE'), function(R: TH3Row): Boolean
          begin
            Result:= N(R, 'dst_line', M('M-MEMBER'));
          end);
        FRec.Add('MemberNamedE: POSITIVE CONTROL -- P reaches the sink', Has(T, function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'src_kind', 'param') and N(R, 'src_index', 0);
          end));
        FRec.Add('NEGATIVE: MemberNamedE: `P.E` in a handler is a member, not the handler object', not Has(T, function(R: TH3Row): Boolean
          begin
            Result:= S(R, 'src_kind', 'except');
          end));
        var RaiseLines: TArray<Integer>:= [M('M-RAISE'), M('M-FMT'), M('M-QUAL'), M('M-RERAISE'), M('M-WRAP'), M('M-VAR'), M('M-BARE-RAISE')];
        var ExceptLines: TArray<Integer>:= [M('M-ON'), M('M-RES-ON'), M('M-RE-ON'), M('M-WRAP-ON'), M('M-VAR-ON'), M('M-BARE'), M('M-OUTER-ON'), M('M-INNER-ON')];
        var OnList: TFunc<TArray<Integer>, string, TPred>:= function(pLines: TArray<Integer>; pCol: string): TPred
          begin
            Result:= function(R: TH3Row): Boolean
              begin
                Result:= True;
                for var L: Integer in pLines do
                  if N(R, pCol, L) then
                    Exit(False);
              end;
          end;
        FRec.Add('every raise row sits on a raise marker line; every except source on an on / except marker line',
          (Length(Where(Rz, OnList(RaiseLines, 'dst_line'))) = 0) and (Length(Where(Ex, OnList(ExceptLines, 'src_line'))) = 0) and (Length(Rz) > 0) and (Length(Ex) > 0),
          'raise=' + IntToStr(Length(Rz)) + ' except=' + IntToStr(Length(Ex)));

        // O the other rows are untouched (the runner's -BaseExe arm; SKIP arm without a base engine)
        if not FSkipBase then
        begin
          var DbB: string:= Fx.P('base.sqlite');
          var IxB: TDLProcResult:= TH3.Index(Fx, Base, Src, DbB);
          var BTab: TH3Table:= TH3.Table(Fx, Base, DbB, RowSql, '');
          try
            var BaseRows: TArray<TH3Row>:= BTab.All;
            FRec.Add(BaseIdx, (IxB.ExitCode = 0) and (Length(BaseRows) > 0), 'rc=' + IntToStr(IxB.ExitCode) + ' rows=' + IntToStr(Length(BaseRows)));
            var Kb: TArray<string>:= SortedKeys(BaseRows);
            var Kn: TArray<string>:= SortedKeys(Where(All, function(R: TH3Row): Boolean
              begin
                Result:= not S(R, 'dst_kind', 'raise') and not S(R, 'src_kind', 'except');
              end));
            var Same: Boolean:= Length(Kb) = Length(Kn);
            for var K: Integer:= 0 to Min(High(Kb), High(Kn)) do
              if not SameText(Kb[K], Kn[K]) then
                Same:= False;
            FRec.Add(BaseDiff, Same, 'base=' + IntToStr(Length(Kb)) + ' rest=' + IntToStr(Length(Kn)));
            FRec.Add(BaseAdd, Length(All) > Length(Kb), 'all=' + IntToStr(Length(All)) + ' base=' + IntToStr(Length(Kb)));
          finally
            BTab.Free;
          end;
        end;
      end;
    finally
      Tab.Free;
      Marks.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18V156ExtB2ExcTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18V156ExtB2ExcTest.T1S18ExtB2ExcCheck(const pId: string);
begin
  if FSkipBase and ((pId = BaseIdx) or (pId = BaseDiff) or (pId = BaseAdd)) then
  begin
    Assert.Pass('SKIP ' + pId + ' (' + BaseEnv + ' names no base engine: the runner''s -BaseExe arm)');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18ExtB2ExcCheck', ['fixture markers found (fixture input)', 'index exits 0', 'data_flows has rows at all (POSITIVE CONTROL for every negative below)',
    'RaiseArg: Msg -> raise EProbe.Create(Msg): dst raise, class EProbe, argument 0, direct', 'RaiseFmt: the string param reaches CreateFmt argument 1 (the open array)',
    'RaiseFmt: the Integer param reaches it as a value row (int)', 'RaiseQualified: raise uExtB2.EProbe.Create(Msg): class EProbe, receiver uExtB2',
    'Reraise: `raise;` in on E: EProbe: dst raise, class empty, index -1, source = the handler object',
    'Wrap: E.Message -> raise EOther.Create(..): class EOther, argument 0, source except EProbe', 'RaiseVar: `raise E`: the object itself (index -1), class = the handled class',
    'BareExcept: `raise;` in a bare except: source except, class empty, at the except keyword', 'HandleLog: Sink(E.Message): arg row, source except EProbe at the on clause, direct',
    'HandleResult: S := E.Message; Result := S: result row, source except EOther, via local', 'BareExcept: Sink(Exception(ExceptObject).Message): arg row, source except, class empty',
    'Nested: the outer sink reads the outer handler object (EProbe)', 'Nested: the inner sink reads the inner handler object (EOther)',
    'NEGATIVE: Nested: the inner sink does not read the outer (shadowed) object', 'NEGATIVE: Nested: the outer sink does not read the inner object',
    'NEGATIVE: RaiseLiteral: a literal message makes no raise row', 'Outside: POSITIVE CONTROL -- the parameter E reaches the sink',
    'NEGATIVE: Outside: a parameter named E outside any handler is no except source', 'AfterHandler: POSITIVE CONTROL -- P reaches the sink through the local E',
    'NEGATIVE: AfterHandler: the local E after the handler is no except source', 'MemberNamedE: POSITIVE CONTROL -- P reaches the sink',
    'NEGATIVE: MemberNamedE: `P.E` in a handler is a member, not the handler object',
    'every raise row sits on a raise marker line; every except source on an on / except marker line', BaseIdx, BaseDiff, BaseAdd]);
  TDUnitX.RegisterTestFixture(TDLT4fs18V156ExtB2ExcTest);

end.
