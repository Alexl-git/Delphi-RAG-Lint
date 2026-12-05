unit DLT.CR.PropertyRefsResolve;

/// <summary>Property accesses resolve: a PROPERTY has resolved callers with read/write modes, a
/// METHOD accessor is called by the access, a FIELD accessor is used with no call edge, an
/// overloaded accessor narrows by arity or declines, and lint-tree sees a removed property.</summary>
/// <remarks>Twin of tests\callresolve\run_property_refs_resolve.ps1 (31 checks -> 31 tests, same
/// expectations and fixture). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json,
  DLT.CR.G3Util;

type
  /// <summary>run_property_refs_resolve.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@0781 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('callresolve')]
  TDLCrPropertyRefsResolveTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    FIndexOut: string;
    FAcc: TDLSqlResult;
    FLintJson: string;
    FBaselineExists: Boolean;
    function Of_(const pName, pTarget: string): TArray<TG3Caller>;  // dl:ok method-pascalcase@ca04 -- REVIEWED 2026-12-03 DTEST1a-3: fixture method named after the symbol under test (the trailing underscore is the point)
    function Names(const pRows: TArray<TG3Caller>; const pMode: string; pSort: Boolean): string;
    function CountMode(const pRows: TArray<TG3Caller>; const pMode: string): Integer;
    function CountConf(const pRows: TArray<TG3Caller>; const pConf: string): Integer;
    function HasCaller(const pRows: TArray<TG3Caller>; const pTail, pMode: string): Integer;  // dl:ok is-prefix-not-boolean@7a36 -- REVIEWED 2026-12-03 DTEST1a-3: fixture helper named after the old runner function it mirrors
  public
    /// <summary>Indexes the 2-unit fixture, reads the member accesses and runs lint-tree twice.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>The index reported no parse errors.</summary>
    [Test] procedure IndexNoParseErrors;
    /// <summary>Control: DoWork has 2 resolved callers (ReadIt, ReadCnt).</summary>
    [Test] procedure DoWorkTwoCallers;
    /// <summary>Control: DoWork callers are both certain.</summary>
    [Test] procedure DoWorkBothCertain;
    /// <summary>Flag: 2 resolved accesses (ReadIt, WriteIt).</summary>
    [Test] procedure FlagTwoAccesses;
    /// <summary>Flag: ReadIt is a READ.</summary>
    [Test] procedure FlagReadItIsRead;
    /// <summary>Flag: WriteIt is a WRITE.</summary>
    [Test] procedure FlagWriteItIsWrite;
    /// <summary>Flag: both certain.</summary>
    [Test] procedure FlagBothCertain;
    /// <summary>Count: 3 resolved accesses.</summary>
    [Test] procedure CountThreeAccesses;
    /// <summary>Count: exactly one WRITE, two READs.</summary>
    [Test] procedure CountOneWriteTwoReads;
    /// <summary>Items: 1 resolved access, a WRITE past the [0] indexer.</summary>
    [Test] procedure ItemsOneWrite;
    /// <summary>GetFlag: called by ReadIt.</summary>
    [Test] procedure GetFlagCalledByReadIt;
    /// <summary>SetCount: called by CountIt once.</summary>
    [Test] procedure SetCountCalledByCountIt;
    /// <summary>SetItem: called by IndexIt.</summary>
    [Test] procedure SetItemCalledByIndexIt;
    /// <summary>GetItem: NOT called (Items is only ever written).</summary>
    [Test] procedure GetItemNotCalled;
    /// <summary>FFlag: used by WriteIt as a write.</summary>
    [Test] procedure FFlagWrittenByWriteIt;
    /// <summary>FFlag: read bare by GetFlag as a read.</summary>
    [Test] procedure FFlagReadByGetFlag;
    /// <summary>FFlag: nothing else (2 rows).</summary>
    [Test] procedure FFlagNothingElse;
    /// <summary>FCount: used by CountIt and ReadCnt as reads.</summary>
    [Test] procedure FCountReads;
    /// <summary>FCount: written bare by DoWork and SetCount as writes.</summary>
    [Test] procedure FCountWrites;
    /// <summary>FCount: nothing else (4 rows).</summary>
    [Test] procedure FCountNothingElse;
    /// <summary>R1: both TOverloaded reads recorded as member accesses.</summary>
    [Test] procedure R1BothReadsRecorded;
    /// <summary>R1: Items[I: Integer] binds the 1-param GetItem overload.</summary>
    [Test] procedure R1ItemsNarrowedByArity;
    /// <summary>R1: TOverloaded.GetItem has exactly one resolved caller (OverIt), certain.</summary>
    [Test] procedure R1GetItemOneCaller;
    /// <summary>R1: the GetItem call edge targets the (I: Integer) overload.</summary>
    [Test] procedure R1GetItemEdgeTargetsOverload;
    /// <summary>R1 control: Pairs records NO accessor.</summary>
    [Test] procedure R1PairsNoAccessor;
    /// <summary>R1 control: TOverloaded.GetPair has NO resolved caller.</summary>
    [Test] procedure R1GetPairNoCaller;
    /// <summary>E5: the lint-tree baseline was written.</summary>
    [Test] procedure E5BaselineWritten;
    /// <summary>E5: lint-tree returned JSON.</summary>
    [Test] procedure E5LintTreeReturnedJson;
    /// <summary>E5: removing Flag reports 2 stale references.</summary>
    [Test] procedure E5RemovedFlagTwoStale;
    /// <summary>E5: property is no longer in not_reportable.</summary>
    [Test] procedure E5PropertyReportable;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrPropertyRefsResolveTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('propertyrefs');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'uProv.pas'), '''
      unit uProv;

      interface

      type
        TProvider = class
        private
          FFlag: Boolean;
          FCount: Integer;
          FItems: array[0..3] of Integer;
          function GetFlag: Boolean;
          procedure SetCount(const AValue: Integer);
          function GetItem(I: Integer): Integer;
          procedure SetItem(I: Integer; const AValue: Integer);
        public
          procedure DoWork;
          property Flag: Boolean read GetFlag write FFlag;
          property Count: Integer read FCount write SetCount;
          property Items[I: Integer]: Integer read GetItem write SetItem;
        end;

        { R1 (batch residue): an OVERLOADED accessor set. The wrong overload is
          declared FIRST on purpose -- first-match binds it. GetItem's overloads
          differ in COUNT (2 vs 1): the 1-index property narrows to the Integer one.
          GetPair's overloads have the SAME count and differ only in type: nothing
          narrows them, so the read must record NO accessor rather than a guess. }
        TOverloaded = class
        private
          FByIdx: array[0..3] of Integer;
          function GetItem(const Key: string; ADefault: Integer): Integer; overload;
          function GetItem(I: Integer): Integer; overload;
          function GetPair(const Key: string): Integer; overload;
          function GetPair(A: Integer): Integer; overload;
        public
          property Items[I: Integer]: Integer read GetItem;
          property Pairs[A: Integer]: Integer read GetPair;
        end;

      implementation

      function TProvider.GetFlag: Boolean;
      begin
        Result := FFlag;
      end;

      procedure TProvider.SetCount(const AValue: Integer);
      begin
        FCount := AValue;
      end;

      function TProvider.GetItem(I: Integer): Integer;
      begin
        Result := FItems[I];
      end;

      procedure TProvider.SetItem(I: Integer; const AValue: Integer);
      begin
        FItems[I] := AValue;
      end;

      procedure TProvider.DoWork;
      begin
        FCount := 0;
      end;

      function TOverloaded.GetItem(const Key: string; ADefault: Integer): Integer;
      begin
        Result := Length(Key) + ADefault;
      end;

      function TOverloaded.GetItem(I: Integer): Integer;
      begin
        Result := FByIdx[I];
      end;

      function TOverloaded.GetPair(const Key: string): Integer;
      begin
        Result := Length(Key);
      end;

      function TOverloaded.GetPair(A: Integer): Integer;
      begin
        Result := FByIdx[A];
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'uCons.pas'), '''
      unit uCons;

      interface

      uses
        uProv;

      type
        TConsumer = class
        private
          FProv: TProvider;
          FOver: TOverloaded;
        public
          procedure ReadIt;
          procedure WriteIt;
          procedure CountIt;
          procedure IndexIt;
          procedure ReadCnt;
          procedure OverIt;
        end;

      implementation

      procedure TConsumer.OverIt;
      var
        N: Integer;
      begin
        N := FOver.Items[1];
        N := N + FOver.Pairs[1];
      end;

      procedure TConsumer.ReadIt;
      begin
        if FProv.Flag then FProv.DoWork;
      end;

      procedure TConsumer.WriteIt;
      begin
        FProv.Flag := True;
      end;

      procedure TConsumer.CountIt;
      begin
        FProv.Count := FProv.Count + 1;
      end;

      procedure TConsumer.IndexIt;
      begin
        FProv.Items[0] := 2;
      end;

      procedure TConsumer.ReadCnt;
      begin
        if FProv.Count > 0 then FProv.DoWork;
      end;

      end.
      ''');
  FDb:= TPath.Combine(FWork, 'pr.sqlite');
  var Idx: TDLRunResult:= TDLEngine.Run(['index', Src, '--db', FDb], FWork);
  FIndexExit:= Idx.ExitCode;
  FIndexOut:= Idx.Both;
  FAcc:= TCR.Sql(FDb, FWork,
    'SELECT m.name AS member, ma.mode AS mode, coalesce(a.name, '''') AS accessor, coalesce(a.signature, '''') AS signature ' +
    'FROM member_accesses ma JOIN symbols m ON m.id = ma.member_symbol_id LEFT JOIN symbols a ON a.id = ma.accessor_symbol_id ' +
    'WHERE m.qualified_name IN (''uProv.TOverloaded.Items'', ''uProv.TOverloaded.Pairs'') ORDER BY m.name');
  var UnitPath: string:= TPath.Combine(Src, 'uProv.pas');
  var Base: string:= TPath.Combine(FWork, 'base.json');
  TDLEngine.Run(['lint-tree', '--unit', UnitPath, '--db', FDb, '--write-baseline', Base, '--format', 'json'], FWork);
  FBaselineExists:= TFile.Exists(Base);
  var Buf: string:= TPath.Combine(FWork, 'uProv.buf.pas');
  var Txt: string:= TFile.ReadAllText(UnitPath);
  var Lines: TArray<string>:= Txt.Replace(#13#10, #10).Split([#10]);
  var Kept: string:= '';
  for var L: string in Lines do
    if Trim(L) <> 'property Flag: Boolean read GetFlag write FFlag;' then
      Kept:= Kept + L + #10;
  TDLWorkDir.WriteAsciiCrlf(Buf, Kept);
  FLintJson:= TDLEngine.Run(['lint-tree', '--unit', UnitPath, '--db', FDb, '--buffer', Buf, '--baseline', Base, '--format', 'json'], FWork).StdOut;
end;

procedure TDLCrPropertyRefsResolveTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrPropertyRefsResolveTest.Of_(const pName, pTarget: string): TArray<TG3Caller>;
begin
  Result:= nil;
  for var R: TG3Caller in TG3.FindCallers(FDb, FWork, pName) do
    if R.TargetQName = pTarget then
      Result:= Result + [R];
end;

function TDLCrPropertyRefsResolveTest.Names(const pRows: TArray<TG3Caller>; const pMode: string; pSort: Boolean): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var R: TG3Caller in pRows do
      if R.Mode = pMode then
        L.Add(R.CallerQName.Substring(R.CallerQName.LastIndexOf('.') + 1));
    if pSort then
      L.Sort;
    Result:= string.Join(',', L.ToArray);
  finally
    L.Free;
  end;
end;

function TDLCrPropertyRefsResolveTest.CountMode(const pRows: TArray<TG3Caller>; const pMode: string): Integer;
begin
  Result:= 0;
  for var R: TG3Caller in pRows do
    if R.Mode = pMode then
      Inc(Result);
end;

function TDLCrPropertyRefsResolveTest.CountConf(const pRows: TArray<TG3Caller>; const pConf: string): Integer;
begin
  Result:= 0;
  for var R: TG3Caller in pRows do
    if R.Confidence = pConf then
      Inc(Result);
end;

function TDLCrPropertyRefsResolveTest.HasCaller(const pRows: TArray<TG3Caller>; const pTail, pMode: string): Integer;
begin
  Result:= 0;
  for var R: TG3Caller in pRows do
    if R.CallerQName.EndsWith(pTail) and ((pMode = '') or (R.Mode = pMode)) then
      Inc(Result);
end;

procedure TDLCrPropertyRefsResolveTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrPropertyRefsResolveTest.IndexNoParseErrors;
begin
  Assert.IsTrue(FIndexOut.Contains('0 errors'), FIndexOut);
end;

procedure TDLCrPropertyRefsResolveTest.DoWorkTwoCallers;
begin
  Assert.AreEqual(2, Integer(Length(Of_('DoWork', 'uProv.TProvider.DoWork'))), 'resolved callers');
end;

procedure TDLCrPropertyRefsResolveTest.DoWorkBothCertain;
begin
  Assert.AreEqual(2, CountConf(Of_('DoWork', 'uProv.TProvider.DoWork'), 'certain'), 'certain callers');
end;

procedure TDLCrPropertyRefsResolveTest.FlagTwoAccesses;
begin
  Assert.AreEqual(2, Integer(Length(Of_('Flag', 'uProv.TProvider.Flag'))), 'resolved accesses');
end;

procedure TDLCrPropertyRefsResolveTest.FlagReadItIsRead;
begin
  Assert.AreEqual(1, HasCaller(Of_('Flag', 'uProv.TProvider.Flag'), 'ReadIt', 'read'), 'ReadIt read rows');
end;

procedure TDLCrPropertyRefsResolveTest.FlagWriteItIsWrite;
begin
  Assert.AreEqual(1, HasCaller(Of_('Flag', 'uProv.TProvider.Flag'), 'WriteIt', 'write'), 'WriteIt write rows');
end;

procedure TDLCrPropertyRefsResolveTest.FlagBothCertain;
begin
  Assert.AreEqual(2, CountConf(Of_('Flag', 'uProv.TProvider.Flag'), 'certain'), 'certain rows');
end;

procedure TDLCrPropertyRefsResolveTest.CountThreeAccesses;
begin
  Assert.AreEqual(3, Integer(Length(Of_('Count', 'uProv.TProvider.Count'))), 'resolved accesses');
end;

procedure TDLCrPropertyRefsResolveTest.CountOneWriteTwoReads;
begin
  var Rows: TArray<TG3Caller>:= Of_('Count', 'uProv.TProvider.Count');
  Assert.IsTrue((CountMode(Rows, 'write') = 1) and (CountMode(Rows, 'read') = 2),
    'writes=' + IntToStr(CountMode(Rows, 'write')) + ' reads=' + IntToStr(CountMode(Rows, 'read')));
end;

procedure TDLCrPropertyRefsResolveTest.ItemsOneWrite;
begin
  var Rows: TArray<TG3Caller>:= Of_('Items', 'uProv.TProvider.Items');
  Assert.IsTrue((Length(Rows) = 1) and (Rows[0].Mode = 'write'), 'rows=' + IntToStr(Length(Rows)));
end;

procedure TDLCrPropertyRefsResolveTest.GetFlagCalledByReadIt;
begin
  var Rows: TArray<TG3Caller>:= Of_('GetFlag', 'uProv.TProvider.GetFlag');
  Assert.IsTrue((Length(Rows) = 1) and Rows[0].CallerQName.EndsWith('ReadIt'), 'rows=' + IntToStr(Length(Rows)));
end;

procedure TDLCrPropertyRefsResolveTest.SetCountCalledByCountIt;
begin
  var Rows: TArray<TG3Caller>:= Of_('SetCount', 'uProv.TProvider.SetCount');
  Assert.IsTrue((Length(Rows) = 1) and Rows[0].CallerQName.EndsWith('CountIt'), 'rows=' + IntToStr(Length(Rows)));
end;

procedure TDLCrPropertyRefsResolveTest.SetItemCalledByIndexIt;
begin
  var Rows: TArray<TG3Caller>:= Of_('SetItem', 'uProv.TProvider.SetItem');
  Assert.IsTrue((Length(Rows) = 1) and Rows[0].CallerQName.EndsWith('IndexIt'), 'rows=' + IntToStr(Length(Rows)));
end;

procedure TDLCrPropertyRefsResolveTest.GetItemNotCalled;
begin
  Assert.AreEqual(0, Integer(Length(Of_('GetItem', 'uProv.TProvider.GetItem'))), 'resolved callers');
end;

procedure TDLCrPropertyRefsResolveTest.FFlagWrittenByWriteIt;
begin
  Assert.AreEqual('WriteIt', Names(Of_('FFlag', 'uProv.TProvider.FFlag'), 'write', False), 'writers');
end;

procedure TDLCrPropertyRefsResolveTest.FFlagReadByGetFlag;
begin
  Assert.AreEqual('GetFlag', Names(Of_('FFlag', 'uProv.TProvider.FFlag'), 'read', False), 'readers');
end;

procedure TDLCrPropertyRefsResolveTest.FFlagNothingElse;
begin
  Assert.AreEqual(2, Integer(Length(Of_('FFlag', 'uProv.TProvider.FFlag'))), 'rows');
end;

procedure TDLCrPropertyRefsResolveTest.FCountReads;
begin
  Assert.AreEqual('CountIt,ReadCnt', Names(Of_('FCount', 'uProv.TProvider.FCount'), 'read', True), 'readers');
end;

procedure TDLCrPropertyRefsResolveTest.FCountWrites;
begin
  Assert.AreEqual('DoWork,SetCount', Names(Of_('FCount', 'uProv.TProvider.FCount'), 'write', True), 'writers');
end;

procedure TDLCrPropertyRefsResolveTest.FCountNothingElse;
begin
  Assert.AreEqual(4, Integer(Length(Of_('FCount', 'uProv.TProvider.FCount'))), 'rows');
end;

procedure TDLCrPropertyRefsResolveTest.R1BothReadsRecorded;
begin
  var Reads: Integer:= 0;
  for var I: Integer:= 0 to FAcc.RowCount - 1 do
    if FAcc.Cell(I, 'mode') = 'read' then
      Inc(Reads);
  Assert.IsTrue((FAcc.RowCount = 2) and (Reads = 2), 'rows=' + IntToStr(FAcc.RowCount) + ' reads=' + IntToStr(Reads));
end;

procedure TDLCrPropertyRefsResolveTest.R1ItemsNarrowedByArity;
begin
  var N: Integer:= 0;
  var Acc, Sig: string;
  for var I: Integer:= 0 to FAcc.RowCount - 1 do
    if FAcc.Cell(I, 'member') = 'Items' then
    begin
      Inc(N);
      Acc:= FAcc.Cell(I, 'accessor');
      Sig:= FAcc.Cell(I, 'signature');
    end;
  Assert.IsTrue((N = 1) and (Acc = 'GetItem') and (Sig = '(I: Integer): Integer'), 'rows=' + IntToStr(N) + ' accessor=' + Acc + ' sig=' + Sig);
end;

procedure TDLCrPropertyRefsResolveTest.R1GetItemOneCaller;
begin
  var Rows: TArray<TG3Caller>:= Of_('GetItem', 'uProv.TOverloaded.GetItem');
  Assert.IsTrue((Length(Rows) = 1) and Rows[0].CallerQName.EndsWith('OverIt') and (Rows[0].Confidence = 'certain'), 'rows=' + IntToStr(Length(Rows)));
end;

procedure TDLCrPropertyRefsResolveTest.R1GetItemEdgeTargetsOverload;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT coalesce(s.signature, '''') AS signature FROM call_edges ce JOIN symbols s ON s.id = ce.target_symbol_id ' +
    'WHERE s.qualified_name = ''uProv.TOverloaded.GetItem''');
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'signature') = '(I: Integer): Integer'), 'rows=' + IntToStr(R.RowCount));
end;

procedure TDLCrPropertyRefsResolveTest.R1PairsNoAccessor;
begin
  var N: Integer:= 0;
  var Acc: string;
  for var I: Integer:= 0 to FAcc.RowCount - 1 do
    if FAcc.Cell(I, 'member') = 'Pairs' then
    begin
      Inc(N);
      Acc:= FAcc.Cell(I, 'accessor');
    end;
  Assert.IsTrue((N = 1) and (Acc = ''), 'rows=' + IntToStr(N) + ' accessor=' + Acc);
end;

procedure TDLCrPropertyRefsResolveTest.R1GetPairNoCaller;
begin
  Assert.AreEqual(0, Integer(Length(Of_('GetPair', 'uProv.TOverloaded.GetPair'))), 'resolved callers');
end;

procedure TDLCrPropertyRefsResolveTest.E5BaselineWritten;
begin
  Assert.IsTrue(FBaselineExists, 'base.json missing');
end;

procedure TDLCrPropertyRefsResolveTest.E5LintTreeReturnedJson;
begin
  var B: Integer:= FLintJson.IndexOf('{');
  Assert.IsTrue(B >= 0, FLintJson);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FLintJson.Substring(B));
  try
    Assert.IsTrue(V is TJSONObject, FLintJson);
  finally
    V.Free;
  end;
end;

procedure TDLCrPropertyRefsResolveTest.E5RemovedFlagTwoStale;
begin
  var B: Integer:= FLintJson.IndexOf('{');
  Assert.IsTrue(B >= 0, 'no JSON: ' + FLintJson);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FLintJson.Substring(B));
  try
    var Stale: Integer:= 0;
    var Arr: TJSONArray:= V.GetValue<TJSONArray>('findings');
    if Arr <> nil then
      for var F: TJSONValue in Arr do
        if (F.GetValue<string>('rule', '') = 'stale-interface-reference') or F.GetValue<string>('message', '').Contains('no longer declares') then
          Inc(Stale);
    Assert.AreEqual(2, Stale, 'stale findings: ' + FLintJson);
  finally
    V.Free;
  end;
end;

procedure TDLCrPropertyRefsResolveTest.E5PropertyReportable;
begin
  var B: Integer:= FLintJson.IndexOf('{');
  Assert.IsTrue(B >= 0, 'no JSON: ' + FLintJson);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FLintJson.Substring(B));
  try
    var Arr: TJSONArray:= V.GetValue<TJSONArray>('not_reportable');
    var Listed: Boolean:= False;
    if Arr <> nil then
      for var S: TJSONValue in Arr do
        if S.Value = 'property' then
          Listed:= True;
    Assert.IsFalse(Listed, 'property still in not_reportable: ' + FLintJson);
  finally
    V.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrPropertyRefsResolveTest);

end.
