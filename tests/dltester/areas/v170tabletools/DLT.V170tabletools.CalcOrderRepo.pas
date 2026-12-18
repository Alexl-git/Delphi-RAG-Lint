unit DLT.V170tabletools.CalcOrderRepo;

/// <summary>1.70 lane TTSLICE2 (TABLETOOLS PLAN.md slice 3): `repo check --dfm` compares the order of a hand-written
/// OnCalcFields handler with the calc dependencies the repository stores ({{FIELD}} macros of CALC_BODY) and reports each
/// calc field assigned before a field it reads as one calc-order WARN with both unit lines. In order, inside a DLFR region
/// (repo gen-calc's code), in a comment, or without a DFM to read: nothing.</summary>
/// <remarks>Spec: docs\wiki\repo-check.md "calc-order". Fixture tests\fixtures\fieldrepo\calcorder170. Category
/// v170tabletools.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>calc-order of repo check.</summary>
  [TestFixture]
  [Category('v170tabletools')]
  TDLV170CalcOrderRepoTest = class
  strict private
    FKit: TDLGridEventsKit;
    function CalcOrderLines(const pOutput: string): TArray<string>;
  public
    /// <summary>A copy of the calcorder170 form and a repository with the ORDERS calc fields and their dependencies.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>C1: TOTAL is assigned before NET and before TAX: two WARNs naming both lines; exit 1.</summary>
    [Test] procedure C1_OutOfOrderReported;
    /// <summary>C2: the handler in dependency order: no calc-order finding (negative control).</summary>
    [Test] procedure C2_InOrderSilent;
    /// <summary>C3: the same wrong order inside a DLFR region is DL's code: no calc-order finding.</summary>
    [Test] procedure C3_RegionSilent;
    /// <summary>C4: without --dfm (and no dataset home) the handler is not read: no calc-order finding.</summary>
    [Test] procedure C4_NoDfmSilent;
    /// <summary>C5: --json carries the finding with code calc-order and severity WARN.</summary>
    [Test] procedure C5_Json;
    /// <summary>C6: TOTAL first set to a default and assigned again after NET and TAX is in order (only the LAST assignment
    /// of a field is compared with the FIRST of its inputs; dogfood 2026-12-18, M2022 DMREADINGS LastOnOff := Now).</summary>
    [Test] procedure C6_DefaultThenRecomputedSilent;
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine;

const
  NL = #13#10;
  CODE = 'calc-order';
  TOTAL_LINE = 'memOrdersTOTAL.AsFloat := memOrdersNET.AsFloat + memOrdersTAX.AsFloat;';
  NET_LINE = 'memOrdersNET.AsFloat := memOrdersQTY.AsInteger * memOrdersPRICE.AsFloat;';
  TAX_LINE = 'DataSet.FieldByName(''TAX'').AsFloat := memOrdersNET.AsFloat * TAX_RATE;';
  ISSUES = 2;

procedure TDLV170CalcOrderRepoTest.Setup;
const
  INSERT = 'INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISCALCULATED", "CALC_BODY") VALUES ';
begin
  FKit := TDLGridEventsKit.New('calcorder170', 'uCalcOrder170');
  FKit.Sql([INSERT + '(''ORDERS'', ''QTY'', 1, 0, NULL)',
    INSERT + '(''ORDERS'', ''PRICE'', 1, 0, NULL)',
    INSERT + '(''ORDERS'', ''NET'', 2, 1, ''{{NET}}.AsFloat := {{QTY}}.AsInteger * {{PRICE}}.AsFloat;'')',
    INSERT + '(''ORDERS'', ''TAX'', 2, 1, ''{{TAX}}.AsFloat := {{NET}}.AsFloat * 0.2;'')',
    INSERT + '(''ORDERS'', ''TOTAL'', 2, 1, ''{{TOTAL}}.AsFloat := {{NET}}.AsFloat + {{TAX}}.AsFloat;'')',
    INSERT + '(''ORDERS'', ''FLAG'', 2, 1, ''{{FLAG}}.AsBoolean := {{TOTAL}}.AsFloat > 100;'')']);
end;

procedure TDLV170CalcOrderRepoTest.TearDown;
begin
  FKit.Drop;
end;

function TDLV170CalcOrderRepoTest.CalcOrderLines(const pOutput: string): TArray<string>;
var
  VLine: string;
begin
  Result := nil;
  for VLine in pOutput.Split([#10]) do
    if VLine.Contains(CODE) and not VLine.Contains('"code"') then
      Result := Result + [VLine.Trim];
end;

procedure TDLV170CalcOrderRepoTest.C1_OutOfOrderReported;
var
  VR: TDLRunResult;
  VLines: TArray<string>;
  VAll: string;
begin
  VR := FKit.Repo_('check', []);
  VLines := CalcOrderLines(VR.Both);
  VAll := string.Join(NL, VLines);
  Assert.AreEqual<Integer>(ISSUES, Length(VLines), VR.Both);
  Assert.AreEqual<Integer>(1, VR.ExitCode, 'findings exit 1');
  Assert.Contains(VAll, 'WARN');
  Assert.Contains(VAll, 'handler uCalcOrder170.dfm memOrders.OnCalcFields ORDERS.TOTAL');
  Assert.Contains(VAll, 'memOrdersCalcFields (uCalcOrder170.pas line 41) last assigns TOTAL before it first assigns NET (line 42)');
  Assert.Contains(VAll, 'last assigns TOTAL before it first assigns TAX (line 43)');
  Assert.DoesNotContain(VAll, 'ORDERS.FLAG', 'FLAG comes after TOTAL');
  Assert.DoesNotContain(VAll, 'ORDERS.TAX', 'TAX comes after NET');
  Assert.DoesNotContain(VAll, 'before QTY', 'QTY is never assigned');
end;

procedure TDLV170CalcOrderRepoTest.C2_InOrderSilent;
var
  VPas: string;
  VR: TDLRunResult;
begin
  VPas := FKit.PasText;
  Assert.Contains(VPas, TOTAL_LINE + NL);
  VPas := VPas.Replace('  ' + TOTAL_LINE + NL, '').Replace(TAX_LINE + NL, TAX_LINE + NL + '  ' + TOTAL_LINE + NL);
  FKit.PutPas(VPas);
  VR := FKit.Repo_('check', []);
  Assert.AreEqual<Integer>(0, Length(CalcOrderLines(VR.Both)), VR.Both);
end;

procedure TDLV170CalcOrderRepoTest.C3_RegionSilent;
var
  VPas: string;
  VR: TDLRunResult;
begin
  VPas := FKit.PasText.Replace('  ' + TOTAL_LINE + NL,
    '  {$REGION ''DLFR memOrders.OnCalcFields volatile''}' + NL + '  ' + TOTAL_LINE + NL + '  ' + NET_LINE + NL + '  ' + TAX_LINE + NL
    + '  {$ENDREGION ''DLFR memOrders.OnCalcFields''}' + NL);
  VPas := VPas.Replace(NL + '  ' + NET_LINE + NL + '  ' + TAX_LINE + NL + '  memOrdersFLAG', NL + '  memOrdersFLAG');
  Assert.Contains(VPas, '{$ENDREGION ''DLFR memOrders.OnCalcFields''}' + NL + '  memOrdersFLAG', 'control: the edit applied');
  FKit.PutPas(VPas);
  VR := FKit.Repo_('check', []);
  Assert.AreEqual<Integer>(0, Length(CalcOrderLines(VR.Both)), VR.Both);
end;

procedure TDLV170CalcOrderRepoTest.C4_NoDfmSilent;
var
  VR: TDLRunResult;
begin
  VR := TDLEngine.Run(['repo', 'check', '--repo', FKit.Repo], FKit.Dir);
  Assert.AreEqual<Integer>(0, Length(CalcOrderLines(VR.Both)), VR.Both);
end;

procedure TDLV170CalcOrderRepoTest.C5_Json;
var
  VR: TDLRunResult;
begin
  VR := FKit.Repo_('check', ['--json']);
  Assert.Contains(VR.Both, '"code":"' + CODE + '"');
  Assert.Contains(VR.Both, 'ORDERS.TOTAL');
end;

procedure TDLV170CalcOrderRepoTest.C6_DefaultThenRecomputedSilent;
var
  VPas: string;
  VR: TDLRunResult;
begin
  VPas := FKit.PasText;
  VPas := VPas.Replace('  ' + TOTAL_LINE + NL, '  memOrdersTOTAL.AsFloat := 0;' + NL).Replace(TAX_LINE + NL, TAX_LINE + NL + '  ' + TOTAL_LINE + NL);
  Assert.Contains(VPas, 'memOrdersTOTAL.AsFloat := 0;', 'control: the edit applied');
  FKit.PutPas(VPas);
  VR := FKit.Repo_('check', []);
  Assert.AreEqual<Integer>(0, Length(CalcOrderLines(VR.Both)), VR.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170CalcOrderRepoTest);

end.
