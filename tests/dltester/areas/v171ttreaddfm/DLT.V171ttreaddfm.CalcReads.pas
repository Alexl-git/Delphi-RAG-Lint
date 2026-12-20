unit DLT.V171ttreaddfm.CalcReads;

/// <summary>1.71 lane TTREADDFM: `repo check --dfm` also reports a calculated field that a hand-written OnCalcFields handler
/// reads before it assigns it when the repository holds no CALC_BODY for the reader (repo read-dfm blocks exactly those
/// bodies), with the scan of the lint rule calc-field-read-before-calculated.</summary>
/// <remarks>Spec: docs\wiki\field-repository-calc-gen.md "repo check calc-order". Fixture calcorder170.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>calc-order from the text of the handler.</summary>
  [TestFixture]
  [Category('v171ttreaddfm')]
  TDLV171CalcReadsTest = class
  strict private
    FKit: TDLGridEventsKit;
    function CalcOrderLines: TArray<string>;
    procedure AddRows(const pTable: string);
  public
    /// <summary>A copy of the calcorder170 form and an empty repository.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>E1: no CALC_BODY stored; TOTAL reads NET and TAX before they are assigned: one WARN per field read too early.</summary>
    [Test] procedure E1_ReadBeforeCalculated;
    /// <summary>E2: the same without any repository row of the table: the form was asked for, so it is checked.</summary>
    [Test] procedure E2_TableNotInRepository;
    /// <summary>E3: the handler in dependency order: silent (negative control).</summary>
    [Test] procedure E3_InOrderSilent;
    /// <summary>E4: the early reads stand inside a DLFR region: DL's code, silent.</summary>
    [Test] procedure E4_RegionSilent;
    /// <summary>E5: a stored CALC_BODY already reports the pair: not reported a second time.</summary>
    [Test] procedure E5_NotReportedTwice;
    /// <summary>E6: a method the handler calls before the read assigns NET: NET is silent, TAX is still reported.</summary>
    [Test] procedure E6_AssignedByACalledMethod;
  end;

implementation

uses
  System.SysUtils;

const
  NL = #13#10;
  CODE = 'calc-order';
  TOTAL_LINE = '  memOrdersTOTAL.AsFloat := memOrdersNET.AsFloat + memOrdersTAX.AsFloat;' + NL;
  NET_LINE = '  memOrdersNET.AsFloat := memOrdersQTY.AsInteger * memOrdersPRICE.AsFloat;' + NL;
  TAX_LINE = '  DataSet.FieldByName(''TAX'').AsFloat := memOrdersNET.AsFloat * TAX_RATE;' + NL;
  EARLY_READS = 2;

procedure TDLV171CalcReadsTest.Setup;
begin
  FKit := TDLGridEventsKit.New('calcorder170', 'uCalcOrder170');
end;

procedure TDLV171CalcReadsTest.TearDown;
begin
  FKit.Drop;
end;

procedure TDLV171CalcReadsTest.AddRows(const pTable: string);
const
  INSERT = 'INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISCALCULATED") VALUES (''%s'', ''%s'', 2, 1)';
begin
  FKit.Sql([Format(INSERT, [pTable, 'NET']), Format(INSERT, [pTable, 'TAX']), Format(INSERT, [pTable, 'TOTAL'])]);
end;

function TDLV171CalcReadsTest.CalcOrderLines: TArray<string>;
var
  VLine: string;
begin
  Result := nil;
  for VLine in FKit.Repo_('check', []).Both.Split([#10]) do
    if VLine.Contains(CODE) then
      Result := Result + [VLine.Trim];
end;

procedure TDLV171CalcReadsTest.E1_ReadBeforeCalculated;
var
  VLines: TArray<string>;
  VAll: string;
begin
  AddRows('ORDERS');
  VLines := CalcOrderLines;
  VAll := string.Join(NL, VLines);
  Assert.AreEqual<Integer>(EARLY_READS, Length(VLines), VAll);
  Assert.Contains(VAll, 'WARN calc-order handler uCalcOrder170.dfm memOrders.OnCalcFields ORDERS.NET: memOrdersCalcFields (uCalcOrder170.pas line 41) reads NET before');
  Assert.Contains(VAll, 'memOrders.OnCalcFields ORDERS.TAX: memOrdersCalcFields (uCalcOrder170.pas line 41) reads TAX before');
end;

procedure TDLV171CalcReadsTest.E2_TableNotInRepository;
var
  VLines: TArray<string>;
begin
  VLines := CalcOrderLines;
  Assert.AreEqual<Integer>(EARLY_READS, Length(VLines), string.Join(NL, VLines));
  Assert.Contains(VLines[0], 'memOrders.OnCalcFields NET: ');
end;

procedure TDLV171CalcReadsTest.E3_InOrderSilent;
var
  VPas: string;
begin
  AddRows('ORDERS');
  VPas := FKit.PasText.Replace(TOTAL_LINE, '').Replace(TAX_LINE, TAX_LINE + TOTAL_LINE);
  Assert.Contains(VPas, TAX_LINE + TOTAL_LINE, 'control: the edit applied');
  FKit.PutPas(VPas);
  Assert.AreEqual<Integer>(0, Length(CalcOrderLines));
end;

procedure TDLV171CalcReadsTest.E4_RegionSilent;
const
  REGION_OPEN = '  {$REGION ''DLFR memOrders.OnCalcFields volatile''}' + NL;
  REGION_CLOSE = '  {$ENDREGION ''DLFR memOrders.OnCalcFields''}' + NL;
var
  VPas: string;
begin
  AddRows('ORDERS');
  VPas := FKit.PasText.Replace(TOTAL_LINE + NET_LINE + TAX_LINE, REGION_OPEN + TOTAL_LINE + NET_LINE + TAX_LINE + REGION_CLOSE);
  Assert.Contains(VPas, REGION_CLOSE, 'control: the edit applied');
  FKit.PutPas(VPas);
  Assert.AreEqual<Integer>(0, Length(CalcOrderLines));
end;

procedure TDLV171CalcReadsTest.E5_NotReportedTwice;
var
  VLines: TArray<string>;
begin
  AddRows('ORDERS');
  FKit.Sql(['UPDATE "DL_FIELDS_INFO" SET "CALC_BODY" = ''{{TOTAL}}.AsFloat := {{NET}}.AsFloat;'' WHERE "FIELD_NAME" = ''TOTAL''']);
  VLines := CalcOrderLines;
  Assert.AreEqual<Integer>(EARLY_READS, Length(VLines), string.Join(NL, VLines));
  Assert.Contains(VLines[0], 'last assigns TOTAL before it first assigns NET');
  Assert.Contains(VLines[1], 'reads TAX before');
end;

procedure TDLV171CalcReadsTest.E6_AssignedByACalledMethod;
const
  HANDLER = 'procedure TfrmCalcOrder170.memOrdersCalcFields(DataSet: TDataSet);' + NL + 'begin' + NL;
var
  VLines: TArray<string>;
  VPas: string;
begin
  AddRows('ORDERS');
  VPas := FKit.PasText.Replace(HANDLER, 'procedure CalcNet(pForm: TfrmCalcOrder170);' + NL + 'begin' + NL + '  with pForm do' + NL +
    '    memOrdersNET.AsFloat := 1;' + NL + 'end;' + NL + NL + HANDLER + '  CalcNet(Self);' + NL);
  Assert.Contains(VPas, '  CalcNet(Self);', 'control: the edit applied');
  FKit.PutPas(VPas);
  VLines := CalcOrderLines;
  Assert.AreEqual<Integer>(1, Length(VLines), string.Join(NL, VLines));
  Assert.Contains(VLines[0], 'reads TAX before');
end;

initialization  TDUnitX.RegisterTestFixture(TDLV171CalcReadsTest);

end.
