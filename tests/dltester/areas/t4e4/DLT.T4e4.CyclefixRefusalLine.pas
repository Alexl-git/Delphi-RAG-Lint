unit DLT.T4e4.CyclefixRefusalLine;

/// <summary>Twin of run_cyclefix_refusal_line.ps1: `cycles --fix` names a refused symbol at its DECLARATION line (Orders.pas, the `TOrder = class` header), in the text refusal and in the --format json refusal, the same line `cycles --plan` and the source show.</summary>
/// <remarks>10 runner checks -> 10 tests, 1:1 (ctl0..ctl3, a0..a2, b0, b1, plus the index check); the runner's ids carry the declaration line read from the source, the twin's ids do not (the value goes into the failure message). A check the runner skips because an earlier one failed (a1/a2 after a0, b1 after b0) is simply never recorded, so the test fails with "never ran". The copy of docs\examples\circular-uses-demo and its --fix run live in a TDLWorkDir folder; `cycles --fix --no-compile` never starts a compiler. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_refusal_line.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4CyclefixRefusalLineTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclefixRefusalLineCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4e4.Common;

const
  KEYS: array[0..9] of string = (
  'ctl0',
  'ctl1',
  'ctl2',
  'idx',
  'ctl3',
  'a0',
  'a1',
  'a2',
  'b0',
  'b1');
  CHECKS: array[0..9] of string = (
  'ctl0 the copy can be edited to keep the refusal',
  'ctl1 TOrder header found in Orders.pas',
  'ctl2 TOrder has a doc-comment that starts on another line',
  'demo indexed',
  'ctl3 cycles --plan names TOrder at Orders.pas at the declaration line',
  'a0 text output has the TOrder base-class refusal line',
  'a1 refusal line names Orders.pas:<declaration line> (the declaration)',
  'a2 refusal line does not name the doc-comment line',
  'b0 json has one TOrder refusal',
  'b1 json refusal line = declaration line');

/// <summary>The `line` of every refusal of a symbol in a `cycles --fix --format json` document (cycles[].refusals[]).</summary>
function RefusalLines(pJ: TJSONValue; const pSymbol: string): TArray<Integer>;
begin
  Result:= nil;
  var Cycles: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('cycles'));
  if Cycles is TJSONArray then
    for var C: TJSONValue in TJSONArray(Cycles) do
    begin
      var Refs: TJSONValue:= C.FindValue('refusals');
      if Refs is TJSONArray then
        for var R: TJSONValue in TJSONArray(Refs) do
          if SameText(C4Str(R, 'symbol'), pSymbol) then
            Result:= Result + [C4Int(R, 'line')];
    end;
end;

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4CyclefixRefusalLineTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4CyclefixRefusalLineTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4cyclefixrefusalline');
  try
    var Root: string:= Fx.P('demo');
    TT4.CopyMasks('docs\examples\circular-uses-demo', Root, ['*.pas']);
    var Cu: string:= TPath.Combine(Root, 'Customers.pas');
    var CuText: string:= TFile.ReadAllText(Cu, TEncoding.ASCII);
    Chk('ctl0', ContainsStr(CuText, 'Result := Length(FOrders);'), 'Customers.pas no longer has the line the edit replaces');
    Fx.Put('demo\Customers.pas', CuText.Replace('Result := Length(FOrders);', 'Result := Length(Copy(FOrders));'));
    Fx.Put('demo\Demo.dpr', TT4.L(['program Demo;', '', 'uses', '  Customers in ''Customers.pas'',', '  Orders in ''Orders.pas'';', '', 'begin', 'end.']));
    Fx.Put('demo\Demo.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
      '  <PropertyGroup><MainSource>Demo.dpr</MainSource></PropertyGroup>'#10 +
      '  <ItemGroup>'#10'    <DelphiCompile Include="Demo.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
      '    <DCCReference Include="Customers.pas"/>'#10'    <DCCReference Include="Orders.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10);
    var Proj: string:= Fx.P('demo\Demo.dproj');
    var Db: string:= Fx.P('demo.sqlite');

    // Positive control: the declaration line comes from the source, not from the engine.
    var Src: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Root, 'Orders.pas'), TEncoding.ASCII);
    var Decl: Integer:= 0;
    var Doc: Integer:= 0;
    for var K: Integer:= 0 to High(Src) do
      if (Decl = 0) and TRegEx.IsMatch(Src[K], '^\s*TOrder\s*=\s*class\b') then
        Decl:= K + 1;
    var K2: Integer:= Decl - 2;
    while (K2 >= 0) and TRegEx.IsMatch(Src[K2], '^\s*///') do
    begin
      Doc:= K2 + 1;
      Dec(K2);
    end;
    Chk('ctl1', Decl > 0, 'decl=' + IntToStr(Decl));
    Chk('ctl2', (Doc > 0) and (Doc <> Decl), 'doc=' + IntToStr(Doc));

    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Proj, '--db', Db]);
    Chk('idx', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));

    var Pl: TDLProcResult:= TT3.Go(Fx, ['cycles', '--db', Db, '--plan', '--format', 'text']);
    Chk('ctl3', ContainsStr(Pl.StdOut, '`TOrder` (class, `Orders.pas` line ' + IntToStr(Decl) + ')'), 'decl=' + IntToStr(Decl));

    var Tx: TDLProcResult:= TT3.Go(Fx, ['cycles', '--fix', '--project', Proj, '--db', Db, '--no-compile']);
    var Lines: TArray<string>:= nil;
    for var Ln: string in Tx.StdOut.Replace(#13, '').Split([#10]) do
      if TRegEx.IsMatch(Ln, '^\s+- base-class: TOrder ', [roIgnoreCase]) then
        Lines:= Lines + [Ln];
    Chk('a0', Length(Lines) = 1, Tx.StdOut);
    if Length(Lines) = 1 then
    begin
      Chk('a1', C4Rx(Lines[0], 'Orders\.pas:' + IntToStr(Decl) + ' -- '), Lines[0]);
      Chk('a2', not C4Rx(Lines[0], 'Orders\.pas:' + IntToStr(Doc) + ' -- '), Lines[0]);
    end;

    var Js: TDLProcResult:= TT3.Go(Fx, ['cycles', '--fix', '--project', Proj, '--db', Db, '--no-compile', '--format', 'json']);
    var J: TJSONValue:= TT4.Json(Js.StdOut);
    try
      var Refs: TArray<Integer>:= RefusalLines(J, 'TOrder');
      Chk('b0', Length(Refs) = 1, 'refusals: ' + IntToStr(Length(Refs)));
      if Length(Refs) = 1 then
        Chk('b1', Refs[0] = Decl, 'line=' + IntToStr(Refs[0]) + ', decl=' + IntToStr(Decl));
    finally
      J.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4CyclefixRefusalLineTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4CyclefixRefusalLineTest.T1CyclefixRefusalLineCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1CyclefixRefusalLineCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4CyclefixRefusalLineTest);

end.