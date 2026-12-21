unit DLT.CR.InterfaceDispatchConsumers;

/// <summary>Interface-dispatch consumers: `find-callers --resolved` (text and JSON) lists the 8
/// interface-typed call sites of TransferFile under each implementor as "via interface dispatch", the 4
/// class-typed sites stay direct rows; `impact` lists both implementors; `context` has the via section
/// (and keeps the true site count under the default cap); `call-path` reaches the implementor through the
/// interface method and refuses for a class-typed caller.</summary>
/// <remarks>Twin of tests\callresolve\run_interface_dispatch_consumers.ps1. The old runner has 18 Check
/// lines executing 20 times (FC1 per implementor x2 x2 checks, CX1 section checks only when the section
/// exists); this twin makes 20 tests, one per executed check (20 checks -> 20 tests). Fixtures\ifacedispatch.
/// Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_interface_dispatch_consumers.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@4f76 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('callresolve')]
  TDLCrInterfaceDispatchConsumersTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    FUser: TArray<string>;
    FBlocks: TArray<string>;
    FBlockRows: TArray<TArray<string>>;
    function LineOf(const pNeedle: string): Integer;
    function IfaceLines: TArray<Integer>;
    function ClassLines: TArray<Integer>;
    function BlockIndex(const pTarget: string): Integer;
    function Rows(const pTarget: string; pVia: Boolean): TArray<string>;
    function LinesIn(const pRows: TArray<string>): TArray<Integer>;
    function JoinSorted(const pLines: TArray<Integer>): string;
    function Sorted(const pLines: TArray<Integer>): TArray<Integer>;
  public
    /// <summary>Indexes the fixture and reads the text find-callers blocks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>FC1 the implementor block has the "via interface dispatch: 8 site(s)" header.</summary>
    /// <param name="pTarget">Implementor method qualified name.</param>
    [Test]
    [TestCase('TImplCopy', 'uIfaceCopy.TImplCopy.TransferFile')]
    [TestCase('TOtherCopy', 'uIfaceCopy.TOtherCopy.TransferFile')]
    procedure Fc1ViaHeader(const pTarget: string);
    /// <summary>FC1 the implementor via sites are the 8 interface-typed lines.</summary>
    /// <param name="pTarget">Implementor method qualified name.</param>
    [Test]
    [TestCase('TImplCopy', 'uIfaceCopy.TImplCopy.TransferFile')]
    [TestCase('TOtherCopy', 'uIfaceCopy.TOtherCopy.TransferFile')]
    procedure Fc1ViaSites(const pTarget: string);
    /// <summary>FC2 TImplCopy direct rows = the 4 class-typed lines.</summary>
    [Test] procedure Fc2DirectRowsAreClassTyped;
    /// <summary>FC2 control: no class-typed line is in the via block.</summary>
    [Test] procedure Fc2NoClassTypedLineInVia;
    /// <summary>FC2 TOtherCopy direct = the shadowed site only.</summary>
    [Test] procedure Fc2OtherDirectIsShadowSiteOnly;
    /// <summary>FC3 json: 16 via rows (8 per implementor).</summary>
    [Test] procedure Fc3JsonSixteenViaRows;
    /// <summary>FC3 json: every via row names the interface method, kind interface.</summary>
    [Test] procedure Fc3JsonViaNamesInterface;
    /// <summary>FC3 json: no row to the interface itself carries via.</summary>
    [Test] procedure Fc3JsonInterfaceRowHasNoVia;
    /// <summary>IM1 impact on the interface method lists both implementors.</summary>
    [Test] procedure Im1ImpactListsImplementors;
    /// <summary>IM2 impact on an implementor: via interface dispatch, 8 site(s).</summary>
    [Test] procedure Im2ImpactImplementorVia;
    /// <summary>IM1 json carries an implementors array.</summary>
    [Test] procedure Im1JsonHasImplementors;
    /// <summary>CX1 context has the via section.</summary>
    [Test] procedure Cx1ContextHasViaSection;
    /// <summary>CX1 via section = the 8 interface-typed lines.</summary>
    [Test] procedure Cx1ViaSectionIsInterfaceLines;
    /// <summary>CX1 control: no class-typed line in the via section.</summary>
    [Test] procedure Cx1NoClassTypedLineInViaSection;
    /// <summary>CX2 default cap (5): the header still reports the true 8 site(s).</summary>
    [Test] procedure Cx2DefaultCapHeaderTrueCount;
    /// <summary>CP1 an interface-typed caller reaches the implementor.</summary>
    [Test] procedure Cp1CallPathReachesImplementor;
    /// <summary>CP2 control: a class-typed caller does NOT reach the other implementor.</summary>
    [Test] procedure Cp2ClassTypedDoesNotReach;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

const
  IFACE = 'uIfaceCopy.ICopy.TransferFile';
  IMPL = 'uIfaceCopy.TImplCopy.TransferFile';
  OTHER = 'uIfaceCopy.TOtherCopy.TransferFile';
  VIA = 'via interface dispatch (' + IFACE + ')';
  CALLERS_CAP = '20';

function TDLCrInterfaceDispatchConsumersTest.LineOf(const pNeedle: string): Integer;
begin
  for var I: Integer:= 0 to High(FUser) do
    if FUser[I].Trim = pNeedle then
      Exit(I + 1);
  raise EInvalidOpException.Create('fixture line not found: ' + pNeedle);
end;

function TDLCrInterfaceDispatchConsumersTest.IfaceLines: TArray<Integer>;
begin
  Result:= [];
  for var N: string in ['M.TransferFile(''local'');', 'P.TransferFile(''param'');', 'D.TransferFile(''derived'');',
    'MakeCopy.TransferFile(''free'');', 'MakeCopy().TransferFile(''parens'');', 'FCopy.TransferFile(''field'');',
    'Copy.TransferFile(''prop'');', 'GetCopy.TransferFile(''method'');'] do
    Result:= Result + [LineOf(N)];
end;

function TDLCrInterfaceDispatchConsumersTest.ClassLines: TArray<Integer>;
begin
  Result:= [];
  for var N: string in ['C.TransferFile(''class'');', 'S.TransferFile(''subclass'');', 'MakeImpl.TransferFile(''implresult'');',
    'GetImpl.TransferFile(''implmethod'');'] do
    Result:= Result + [LineOf(N)];
end;

function TDLCrInterfaceDispatchConsumersTest.Sorted(const pLines: TArray<Integer>): TArray<Integer>;
begin
  Result:= Copy(pLines);
  TArray.Sort<Integer>(Result);
end;

function TDLCrInterfaceDispatchConsumersTest.JoinSorted(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var N: Integer in Sorted(pLines) do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
end;

function TDLCrInterfaceDispatchConsumersTest.BlockIndex(const pTarget: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(FBlocks) do
    if FBlocks[I] = pTarget then
      Exit(I);
end;

function TDLCrInterfaceDispatchConsumersTest.Rows(const pTarget: string; pVia: Boolean): TArray<string>;
begin
  Result:= [];
  var B: Integer:= BlockIndex(pTarget);
  if B < 0 then
    Exit;
  var InVia: Boolean:= False;
  for var R: string in FBlockRows[B] do
    if pVia then
    begin
      if R.StartsWith('    via ') then
        InVia:= R.Contains(VIA)
      else if InVia then
        Result:= Result + [R];
    end
    else
    begin
      if R.StartsWith('    via ') then
        Break;
      Result:= Result + [R];
    end;
end;

function TDLCrInterfaceDispatchConsumersTest.LinesIn(const pRows: TArray<string>): TArray<Integer>;
begin
  Result:= [];
  for var R: string in pRows do
  begin
    var M: TMatch:= TRegEx.Match(R, 'uIfaceUser\.pas:(\d+)\)');
    if M.Success then
      Result:= Result + [StrToInt(M.Groups[1].Value)];
  end;
end;

procedure TDLCrInterfaceDispatchConsumersTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('ifacedispatch', ['ifacedispatch\uIfaceCopy.pas', 'ifacedispatch\uIfaceUser.pas'], Src);
  FDb:= TPath.Combine(FWork, 'ifacedispatch.sqlite');
  FIndexExit:= TCR.Index(Src, FDb, FWork).ExitCode;
  FUser:= TFile.ReadAllLines(TPath.Combine(Src, 'uIfaceUser.pas'));
  var Txt: string:= TDLEngine.Run(['query', 'find-callers', '--name', 'TransferFile', '--resolved', '--db', FDb], FWork).StdOut;
  var Cur: Integer:= -1;
  for var L: string in Txt.Replace(#13#10, #10).Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^  (\S+):\s*$');
    if M.Success then
    begin
      FBlocks:= FBlocks + [M.Groups[1].Value];
      SetLength(FBlockRows, Length(FBlockRows) + 1);  // dl:ok setlength-in-loop@7ba6 -- REVIEWED 2026-12-03 DTEST1a-3: short test-side array, a handful of iterations
      Cur:= High(FBlocks);
    end
    else if Cur >= 0 then
      FBlockRows[Cur]:= FBlockRows[Cur] + [L];
  end;
end;

procedure TDLCrInterfaceDispatchConsumersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrInterfaceDispatchConsumersTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrInterfaceDispatchConsumersTest.Fc1ViaHeader(const pTarget: string);
begin
  var N: Integer:= 0;
  var B: Integer:= BlockIndex(pTarget);  // dl:ok index-possibly-out-of-range@c4b4 -- REVIEWED 2026-12-03 DTEST1a-3: index comes from a fixture table of known size; a miss fails the test
  Assert.IsTrue(B >= 0, 'no block for ' + pTarget);
  for var R: string in FBlockRows[B] do
    if R = '    ' + VIA + ': 8 site(s)' then
      Inc(N);
  Assert.AreEqual(1, N, pTarget + ' via header');
end;

procedure TDLCrInterfaceDispatchConsumersTest.Fc1ViaSites(const pTarget: string);
begin
  var Got: string:= JoinSorted(LinesIn(Rows(pTarget, True)));
  Assert.IsTrue(Got = JoinSorted(IfaceLines), 'got=' + Got);
end;

procedure TDLCrInterfaceDispatchConsumersTest.Fc2DirectRowsAreClassTyped;
begin
  var Got: string:= JoinSorted(LinesIn(Rows(IMPL, False)));
  Assert.IsTrue(Got = JoinSorted(ClassLines), 'got=' + Got);
end;

procedure TDLCrInterfaceDispatchConsumersTest.Fc2NoClassTypedLineInVia;
begin
  var Via: TArray<Integer>:= LinesIn(Rows(IMPL, True));
  Assert.IsTrue(Length(Via) > 0, 'positive control: the via block has sites');
  for var N: Integer in Via do
    Assert.IsFalse(TArray.IndexOf<Integer>(ClassLines, N) >= 0, 'class-typed line in via: ' + IntToStr(N));
end;

procedure TDLCrInterfaceDispatchConsumersTest.Fc2OtherDirectIsShadowSiteOnly;
begin
  var Got: string:= JoinSorted(LinesIn(Rows(OTHER, False)));
  Assert.IsTrue(Got = IntToStr(LineOf('MakeCopy.TransferFile(''shadow'');')), 'got=' + Got);
end;

procedure TDLCrInterfaceDispatchConsumersTest.Fc3JsonSixteenViaRows;
begin
  var Raw: string:= TDLEngine.Run(['query', 'find-callers', '--name', 'TransferFile', '--resolved', '--json', '--db', FDb], FWork).StdOut;
  var Arr: TJSONArray:= TDLJson.RequireArray(Raw.Substring(Max(0, Raw.IndexOf('['))), 'find-callers --json');
  try
    var N: Integer:= 0;
    for var Item: TJSONValue in Arr do
      if Item.FindValue('via') <> nil then
        Inc(N);
    Assert.AreEqual(16, N, 'n');
  finally
    Arr.Free;
  end;
end;

procedure TDLCrInterfaceDispatchConsumersTest.Fc3JsonViaNamesInterface;
begin
  var Raw: string:= TDLEngine.Run(['query', 'find-callers', '--name', 'TransferFile', '--resolved', '--json', '--db', FDb], FWork).StdOut;
  var Arr: TJSONArray:= TDLJson.RequireArray(Raw.Substring(Max(0, Raw.IndexOf('['))), 'find-callers --json');
  try
    var N: Integer:= 0;
    var Bad: Integer:= 0;
    for var Item: TJSONValue in Arr do
      if Item.FindValue('via') <> nil then
      begin
        Inc(N);
        if (Item.GetValue<string>('via') <> IFACE) or (Item.GetValue<string>('via_kind', '') <> 'interface') then
          Inc(Bad);
      end;
    Assert.IsTrue((N > 0) and (Bad = 0), 'via rows=' + IntToStr(N) + ' bad=' + IntToStr(Bad));
  finally
    Arr.Free;
  end;
end;

procedure TDLCrInterfaceDispatchConsumersTest.Fc3JsonInterfaceRowHasNoVia;  // dl:ok duplicate-code@ea7c -- REVIEWED 2026-12-03 DTEST1a-3: fixture/test scaffolding repeated per twin on purpose; each twin stays standalone like its old runner
begin
  var Raw: string:= TDLEngine.Run(['query', 'find-callers', '--name', 'TransferFile', '--resolved', '--json', '--db', FDb], FWork).StdOut;
  var Arr: TJSONArray:= TDLJson.RequireArray(Raw.Substring(Max(0, Raw.IndexOf('['))), 'find-callers --json');
  try
    var N: Integer:= 0;
    var Rows: Integer:= 0;
    for var Item: TJSONValue in Arr do
      if Item.GetValue<string>('target_qname', '') = IFACE then
      begin
        Inc(Rows);
        if Item.FindValue('via') <> nil then
          Inc(N);
      end;
    Assert.AreEqual(0, N, 'interface rows with via (of ' + IntToStr(Rows) + ')');
  finally
    Arr.Free;
  end;
end;

procedure TDLCrInterfaceDispatchConsumersTest.Im1ImpactListsImplementors;
begin
  var Out_: string:= TDLEngine.Run(['impact', '--qname', IFACE, '--db', FDb], FWork).Both;
  Assert.IsTrue(Out_.Contains(IMPL) and Out_.Contains(OTHER) and Out_.Contains('implementor'), Out_.Trim);
end;

procedure TDLCrInterfaceDispatchConsumersTest.Im2ImpactImplementorVia;
begin
  var Out_: string:= TDLEngine.Run(['impact', '--qname', IMPL, '--db', FDb], FWork).Both;
  Assert.IsTrue(Out_.Contains(VIA + ': 8 site(s)'), Out_.Trim);
end;

procedure TDLCrInterfaceDispatchConsumersTest.Im1JsonHasImplementors;
begin
  var Out_: string:= TDLEngine.Run(['impact', '--qname', IFACE, '--format', 'json', '--db', FDb], FWork).Both;
  Assert.IsTrue(Out_.Contains('"implementors"'), Out_.Trim);
end;

procedure TDLCrInterfaceDispatchConsumersTest.Cx1ContextHasViaSection;
begin
  var Cx: string:= TDLEngine.Run(['context', '--task', 'modify TImplCopy.TransferFile', '--db', FDb, '--format', 'markdown',
    '--max-callers', CALLERS_CAP], FWork).StdOut;
  Assert.IsTrue(Cx.IndexOf('Callers via interface dispatch (' + IFACE + ')') >= 0, 'via section missing');
end;

procedure TDLCrInterfaceDispatchConsumersTest.Cx1ViaSectionIsInterfaceLines;
begin
  var Cx: string:= TDLEngine.Run(['context', '--task', 'modify TImplCopy.TransferFile', '--db', FDb, '--format', 'markdown',
    '--max-callers', CALLERS_CAP], FWork).StdOut;
  var Ix: Integer:= Cx.IndexOf('Callers via interface dispatch (' + IFACE + ')');
  Assert.IsTrue(Ix >= 0, 'via section missing');
  var Sec: string:= Cx.Substring(Ix);
  var Nx: Integer:= Sec.IndexOf(#10'## ', 5);
  if Nx > 0 then
    Sec:= Sec.Substring(0, Nx);
  var Got: TList<Integer>:= TList<Integer>.Create;
  try
    for var M: TMatch in TRegEx.Matches(Sec, 'uIfaceUser\.pas:(\d+)') do
      if not Got.Contains(StrToInt(M.Groups[1].Value)) then
        Got.Add(StrToInt(M.Groups[1].Value));
    Assert.IsTrue(JoinSorted(Got.ToArray) = JoinSorted(IfaceLines), 'got=' + JoinSorted(Got.ToArray));
  finally
    Got.Free;
  end;
end;

procedure TDLCrInterfaceDispatchConsumersTest.Cx1NoClassTypedLineInViaSection;  // dl:ok duplicate-code@07eb -- REVIEWED 2026-12-03 DTEST1a-3: fixture/test scaffolding repeated per twin on purpose; each twin stays standalone like its old runner
begin
  var Cx: string:= TDLEngine.Run(['context', '--task', 'modify TImplCopy.TransferFile', '--db', FDb, '--format', 'markdown',
    '--max-callers', CALLERS_CAP], FWork).StdOut;
  var Ix: Integer:= Cx.IndexOf('Callers via interface dispatch (' + IFACE + ')');
  Assert.IsTrue(Ix >= 0, 'via section missing');
  var Sec: string:= Cx.Substring(Ix);
  var Nx: Integer:= Sec.IndexOf(#10'## ', 5);
  if Nx > 0 then
    Sec:= Sec.Substring(0, Nx);
  var Cls: TArray<Integer>:= ClassLines;
  var Seen: Integer:= 0;
  for var M: TMatch in TRegEx.Matches(Sec, 'uIfaceUser\.pas:(\d+)') do
  begin
    Inc(Seen);
    Assert.IsFalse(TArray.IndexOf<Integer>(Cls, StrToInt(M.Groups[1].Value)) >= 0, 'class-typed line in via section: ' + M.Groups[1].Value);
  end;
  Assert.IsTrue(Seen > 0, 'positive control: the section lists sites');
end;

procedure TDLCrInterfaceDispatchConsumersTest.Cx2DefaultCapHeaderTrueCount;
begin
  var Cx: string:= TDLEngine.Run(['context', '--task', 'modify TImplCopy.TransferFile', '--db', FDb, '--format', 'markdown'], FWork).StdOut;
  Assert.IsTrue(Cx.Contains('Callers via interface dispatch (' + IFACE + '): 8 site(s)'), 'header');
end;

procedure TDLCrInterfaceDispatchConsumersTest.Cp1CallPathReachesImplementor;
begin
  var R: TDLRunResult:= TDLEngine.Run(['call-path', '--from', 'uIfaceUser.ViaLocal', '--to', IMPL, '--db', FDb], FWork);
  var Cp: string:= R.StdOut.Trim;
  Assert.IsTrue((R.ExitCode = 0) and (Cp = 'uIfaceUser.ViaLocal -> ' + IFACE + ' -> ' + IMPL), 'exit=' + IntToStr(R.ExitCode) + ' ' + Cp);
end;

procedure TDLCrInterfaceDispatchConsumersTest.Cp2ClassTypedDoesNotReach;
begin
  var R: TDLRunResult:= TDLEngine.Run(['call-path', '--from', 'uIfaceUser.ViaClass', '--to', OTHER, '--db', FDb], FWork);
  Assert.IsTrue(R.ExitCode = 1, R.StdOut.Trim);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrInterfaceDispatchConsumersTest);

end.
