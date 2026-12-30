unit DLT.V3131fields.Place;

/// <summary>2.13.1: where `repo gen-calc` and `repo gen-handlers` put the generated calculations among hand-written code, and which
/// handlers they refuse.</summary>
/// <remarks>Spec: docs\wiki\field-repository-calc-gen.md "The place of the region". Fixtures tests\fixtures\fieldrepo\calcplace3131 (NET, TAX
/// and MARGIN stored, AMOUNT and DISC by hand) and flow3131 (the calc cycle forms). Category v3131fields.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>The place of the region.</summary>
  [TestFixture]
  [Category('v3131fields')]
  TDLV3131PlaceTest = class
  strict private
    FKit: TDLGridEventsKit;
    FOld: string;
    procedure PutBody(const pBody: string);
    function Generate(const pVerb: string = 'gen-calc'): TDLRunResult;
    procedure CheckRefused(const pBody: string; const pReasons: array of string);
    procedure CheckRules(const pText: string);
  public
    /// <summary>A copy of the form and a repository with NET := QTY * PRICE, TAX := NET * 0.2 and MARGIN := NET - DISC.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>For every kind of hand code: the region stands before the line that needs it, the hand code is unchanged, neither
    /// calc-field-read-before-calculated nor calc-order reports the result, and a second run writes nothing.</summary>
    [Test] procedure P1_BeforeTheFirstReader;
    /// <summary>The handlers of P1, compiled and run on an in-memory dataset, give the right values.</summary>
    [Test] procedure P2_ValuesAreRight;
    /// <summary>gen-handlers puts its region at the same place.</summary>
    [Test] procedure P3_GenHandlersToo;
    /// <summary>A region behind the line that reads its fields is moved, and the run says so.</summary>
    [Test] procedure P4_WrongRegionMoves;
    /// <summary>A region that stands right stays there although a later place would be right too; code behind it may change its fields.</summary>
    [Test] procedure P5_RightRegionStays;
    /// <summary>Inherited code may read every field: when nothing else is needed from it, the region stands before it. When a field
    /// the region reads is set nowhere in the unit, the region stands behind it and the run names the line to check.</summary>
    [Test] procedure P6_InheritedCode;
    /// <summary>Needed on both sides: refused with both lines, nothing written.</summary>
    [Test] procedure R1_BothSides;
    /// <summary>One statement that reads a generated field and sets one the generated code reads: refused.</summary>
    [Test] procedure R2_OneStatementBoth;
    /// <summary>Hand code and generated code need each other: refused, the cycle is named.</summary>
    [Test] procedure R3_CycleThroughHandCode;
    /// <summary>One handler for two datasets: refused.</summary>
    [Test] procedure R4_SharedHandler;
    /// <summary>Generated code with Exit in front of hand code: refused.</summary>
    [Test] procedure R5_ExitInGeneratedCode;
    /// <summary>A region inside a statement that stands wrong is not moved: refused.</summary>
    [Test] procedure R6_RegionInsideAStatement;
    /// <summary>A stored half of a loop whose other half is by hand in the form: gen-calc refuses it with the cycle.</summary>
    [Test] procedure C1_HalfTheLoopByHand;
    /// <summary>sync-events does not write a whole handler with a loop: blocked with the cycle.</summary>
    [Test] procedure C2_SyncEventsRefusesTheLoop;
    /// <summary>A field read after its first assignment and set again is no loop.</summary>
    [Test] procedure C3_SetAgainIsNoLoop;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc;

const
  NL = #13#10;
  BODY = '{ BODY }';
  REGION_MEM = 'mem.OnCalcFields';
  RULE = 'calc-field-read-before-calculated';
  NS = '-NSSystem;Winapi;System.Win;Data;FireDAC';
  USE_BOTH = 'memAMOUNT.AsFloat := memNET.AsFloat + memTAX.AsFloat;';
  ALL_VALUES = 'net=30 tax=6 amount=36 margin=30';

type
  TPlaceCase = record
    Name: string;
    Body: string;   // | = line break
    Before: string; // the hand line right behind the region; '' = the region is the last of the handler
    Values: string; // of the first dataset
  end;

const
  CASES: array[0..18] of TPlaceCase = (
    (Name: 'plain'; Body: USE_BOTH; Before: USE_BOTH; Values: ALL_VALUES),
    (Name: 'between'; Body: 'memDISC.AsFloat := 5;|memAMOUNT.AsFloat := memMARGIN.AsFloat;'; Before: 'memAMOUNT.AsFloat := memMARGIN.AsFloat;';
      Values: 'net=30 tax=6 amount=25 margin=25'),
    (Name: 'if'; Body: 'Inc(Calls);|if memNET.AsFloat > 20 then|  memAMOUNT.AsFloat := 1|else|  memAMOUNT.AsFloat := 2;'; Before: 'if memNET.AsFloat > 20 then';
      Values: 'net=30 tax=6 amount=1 margin=30'),
    (Name: 'case'; Body: 'case memQTY.AsInteger of|  3: memAMOUNT.AsFloat := memTAX.AsFloat;|end;'; Before: 'case memQTY.AsInteger of';
      Values: 'net=30 tax=6 amount=6 margin=30'),
    (Name: 'with'; Body: 'with memTAX do|  memAMOUNT.AsFloat := AsFloat;'; Before: 'with memTAX do'; Values: 'net=30 tax=6 amount=6 margin=30'),
    (Name: 'try'; Body: 'try|  memAMOUNT.AsFloat := memTAX.AsFloat;|finally|  Inc(Calls);|end;'; Before: 'try'; Values: 'net=30 tax=6 amount=6 margin=30'),
    (Name: 'exitread'; Body: 'if memNET.IsNull then Exit;|memAMOUNT.AsFloat := 7;'; Before: 'if memNET.IsNull then Exit;';
      Values: 'net=30 tax=6 amount=7 margin=30'),
    (Name: 'exitother'; Body: 'if memQTY.IsNull then Exit;|' + USE_BOTH; Before: USE_BOTH; Values: ALL_VALUES),
    (Name: 'byname'; Body: 'DataSet.FieldByName(''AMOUNT'').AsFloat := DataSet[''NET''];'; Before: 'DataSet.FieldByName(''AMOUNT'').AsFloat := DataSet[''NET''];';
      Values: 'net=30 tax=6 amount=30 margin=30'),
    (Name: 'routine'; Body: 'Inc(Calls);|SumUp;'; Before: 'SumUp;'; Values: ALL_VALUES),
    (Name: 'property'; Body: 'memAMOUNT.AsFloat := Total;'; Before: 'memAMOUNT.AsFloat := Total;'; Values: ALL_VALUES),
    (Name: 'setter'; Body: 'SetDiscount;|' + USE_BOTH; Before: USE_BOTH; Values: 'net=30 tax=6 amount=36 margin=25'),
    (Name: 'given'; Body: 'Fill(DataSet);'; Before: 'Fill(DataSet);'; Values: 'net=30 tax=6 amount=30 margin=30'),
    (Name: 'comment'; Body: 'Inc(Calls);|// the sum|{ of both }|' + USE_BOTH; Before: '// the sum'; Values: ALL_VALUES),
    (Name: 'noreader'; Body: 'Inc(Calls);|memAMOUNT.AsFloat := 7'; Before: ''; Values: 'net=30 tax=6 amount=7 margin=30'),
    (Name: 'textonly'; Body: '// memNET.AsFloat|memAMOUNT.AsFloat := Length(''memNET.AsFloat'');'; Before: ''; Values: 'net=30 tax=6 amount=14 margin=30'),
    (Name: 'inherited'; Body: 'inherited;|memAMOUNT.AsFloat := 7;'; Before: ''; Values: 'net=30 tax=6 amount=7 margin=30'), // it may set DISC, which MARGIN reads
    (Name: 'unknown'; Body: 'memDISC.AsFloat := 5;|SetOrdProp(DataSet, ''Tag'', 1);|memAMOUNT.AsFloat := 7;'; Before: 'SetOrdProp(DataSet, ''Tag'', 1);';
      Values: 'net=30 tax=6 amount=7 margin=25'),
    (Name: 'oneline'; Body: 'Inc(Calls); ' + USE_BOTH; Before: USE_BOTH; Values: ALL_VALUES));

function Lines(const pBody: string): string;
begin
  Result := pBody.Replace('|', NL + '  ');
end;

{ The text without the region of the first dataset, blanks left out. }
function HandCode(const pText: string): string;
begin
  Result := TRegEx.Replace(pText.Replace(RegionOf(pText, REGION_MEM), ''), '\s+', '');
end;

function BehindRegion(const pText: string): string;
var
  VRegion: string;
begin
  VRegion := RegionOf(pText, REGION_MEM);
  Result := if VRegion = '' then 'NO REGION' else pText.Substring(pText.IndexOf(VRegion) + Length(VRegion)).TrimLeft;
end;

procedure TDLV3131PlaceTest.Setup;
const
  INSERT = 'INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISCALCULATED", "CALC_BODY") VALUES (''LINES'', ';
begin
  FKit := TDLGridEventsKit.New('calcplace3131', 'uPlace');
  FKit.Sql([INSERT + '''QTY'', 1, 0, NULL)', INSERT + '''PRICE'', 1, 0, NULL)',
    INSERT + '''NET'', 2, 1, ''{{NET}}.AsFloat := {{QTY}}.AsInteger * {{PRICE}}.AsFloat;'')',
    INSERT + '''TAX'', 2, 1, ''{{TAX}}.AsFloat := {{NET}}.AsFloat * 0.2;'')',
    INSERT + '''MARGIN'', 2, 1, ''{{MARGIN}}.AsFloat := {{NET}}.AsFloat - {{DISC}}.AsFloat;'')']);
  FOld := FKit.PasText;
end;

procedure TDLV3131PlaceTest.TearDown;
begin
  FKit.Drop;
end;

procedure TDLV3131PlaceTest.PutBody(const pBody: string);
begin
  Assert.Contains(FOld, BODY, 'control: the fixture has the place for the body');
  FKit.PutPas(FOld.Replace(BODY, Lines(pBody)));
end;

function TDLV3131PlaceTest.Generate(const pVerb: string): TDLRunResult;
begin
  Result := FKit.Repo_(pVerb, ['--apply']);
end;

procedure TDLV3131PlaceTest.CheckRules(const pText: string);
var
  VR: TDLRunResult;
begin
  VR := TDLEngine.Run(['lint', FKit.Pas, '--rule', RULE], FKit.Dir);
  Assert.Contains(VR.Both, '0 finding(s)', pText);
  VR := FKit.Repo_('check', []);
  Assert.DoesNotContain(VR.Both, 'calc-order', pText);
end;

procedure TDLV3131PlaceTest.CheckRefused(const pBody: string; const pReasons: array of string);
var
  VR: TDLRunResult;
  VOld, VReason: string;
begin
  PutBody(pBody);
  VOld := FKit.PasText;
  VR := FKit.Repo_('gen-calc', ['--dataset', 'mem', '--apply']);
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'REFUSED ' + REGION_MEM);
  for VReason in pReasons do
    Assert.Contains(VR.Both, VReason);
  Assert.AreEqual(VOld, FKit.PasText, 'nothing is written');
end;

procedure TDLV3131PlaceTest.P1_BeforeTheFirstReader;
var
  VCase: TPlaceCase;
  VR: TDLRunResult;
  VText, VHand: string;
begin
  for VCase in CASES do
  begin
    PutBody(VCase.Body);
    VHand := HandCode(FKit.PasText);
    VR := FKit.Repo_('gen-calc', ['--dataset', 'mem', '--apply']);
    Assert.AreEqual<Integer>(0, VR.ExitCode, VCase.Name + ': ' + VR.Both);
    VText := FKit.PasText;
    Assert.StartsWith(if VCase.Before = '' then 'end;' else VCase.Before, BehindRegion(VText), VCase.Name + ': ' + VR.Both);
    Assert.AreEqual(VHand, HandCode(VText).Replace(';;', ';'), VCase.Name + ': hand code');
    if VCase.Before <> '' then
      Assert.Contains(VR.Both, 'the generated code stands before line', VCase.Name);
    CheckRules(VCase.Name);
    VR := FKit.Repo_('gen-calc', ['--dataset', 'mem', '--apply']);
    Assert.Contains(VR.Both, 'written 0', VCase.Name + ': second run');
  end;
end;

procedure TDLV3131PlaceTest.P2_ValuesAreRight;
var
  VCase: TPlaceCase;
  VUnits, VCalls, VDir, VName, VExe: string;
  VBuild, VRun: TDLProcResult;
  VUnit, VForm: string;
begin
  VDir := TPath.GetDirectoryName(FKit.Pas);
  VForm := FKit.DfmText;
  VUnits := '';
  VCalls := '';
  for VCase in CASES do
  begin
    PutBody(VCase.Body);
    Assert.AreEqual<Integer>(0, Generate.ExitCode, VCase.Name);
    VName := 'uPlace_' + VCase.Name;
    VUnit := FKit.PasText.Replace('unit uPlace;', 'unit ' + VName + ';').Replace('TdmPlace', 'TdmPlace_' + VCase.Name);
    TFile.WriteAllText(TPath.Combine(VDir, VName + '.pas'), VUnit, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(VDir, VName + '.dfm'), VForm.Replace('dmPlace: TdmPlace', 'dmPlace_' + VCase.Name + ': TdmPlace_' + VCase.Name),
      TEncoding.ASCII);
    VUnits := VUnits + (if VUnits = '' then '' else ', ') + VName;
    VCalls := VCalls + Format('with TdmPlace_%s.Create(nil) do try Show(''%0:s'', mem, memB) finally Free end;', [VCase.Name]) + NL;
  end;
  TFile.WriteAllText(TPath.Combine(VDir, 'PlaceProbe.dpr'), TFile.ReadAllText(TPath.Combine(VDir, 'PlaceProbe.dpr.txt'))
    .Replace('{ UNITS }', VUnits).Replace('{ CALLS }', VCalls), TEncoding.ASCII);
  VBuild := TT4eDcc.Dcc64(VDir, 'PlaceProbe.dpr', NS);
  VExe := TPath.Combine(VDir, 'bin\PlaceProbe.exe');
  Assert.IsTrue(TFile.Exists(VExe), 'compiled: ' + VBuild.StdOut);
  VRun := TDLProcess.Run(VExe, [], VDir);
  for VCase in CASES do
    Assert.Contains(VRun.StdOut, VCase.Name + ' ' + VCase.Values + ' other=31', VRun.StdOut);
end;

procedure TDLV3131PlaceTest.P3_GenHandlersToo;
var
  VR: TDLRunResult;
begin
  PutBody(USE_BOTH);
  VR := Generate('gen-handlers');
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.StartsWith(USE_BOTH, BehindRegion(FKit.PasText));
  Assert.Contains(FKit.PasText, '''DLFR mem.OnCalcFields hash=', 'control: the region of gen-handlers');
  CheckRules('gen-handlers');
  VR := Generate('gen-handlers');
  Assert.StartsWith(USE_BOTH, BehindRegion(FKit.PasText), VR.Both);
end;

procedure TDLV3131PlaceTest.P4_WrongRegionMoves;
var
  VR: TDLRunResult;
  VRegion, VText: string;
begin
  PutBody('Inc(Calls);');
  Generate;
  VText := FKit.PasText;
  VRegion := RegionOf(VText, REGION_MEM);
  Assert.IsTrue(VRegion <> '', 'control: there is a region');
  FKit.PutPas(VText.Replace('  Inc(Calls);' + NL, '  Inc(Calls);' + NL + '  ' + USE_BOTH + NL));
  VR := TDLEngine.Run(['lint', FKit.Pas, '--rule', RULE], FKit.Dir);
  Assert.DoesNotContain(VR.Both, #10'0 finding(s)', 'control: the rule sees the wrong order');
  VR := Generate;
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'update ' + REGION_MEM);
  Assert.Contains(VR.Both, 'moved:');
  Assert.StartsWith(USE_BOTH, BehindRegion(FKit.PasText));
  Assert.AreEqual(VText.Replace(VRegion, VRegion + NL + '  ' + USE_BOTH), FKit.PasText, 'only the region has moved');
  CheckRules('moved');
end;

procedure TDLV3131PlaceTest.P5_RightRegionStays;
const
  CAP = 'if memTAX.AsFloat > 5 then';
var
  VR: TDLRunResult;
  VText: string;
begin
  PutBody('');
  Generate;
  VText := FKit.PasText;
  VText := VText.Replace(RegionOf(VText, REGION_MEM), RegionOf(VText, REGION_MEM) + NL + '  Inc(Calls);' + NL + '  ' + CAP + NL + '    memTAX.AsFloat := 5;');
  FKit.PutPas(VText);
  VR := Generate;
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual(VText, FKit.PasText, VR.Both);
end;

procedure TDLV3131PlaceTest.P6_InheritedCode;
const
  BODY_TEXT = 'inherited;|memAMOUNT.AsFloat := 7;';
var
  VR: TDLRunResult;
begin
  PutBody(BODY_TEXT);
  VR := FKit.Repo_('gen-calc', ['--dataset', 'mem', '--apply']);
  Assert.Contains(VR.Both, 'check line 68, it runs before the generated code: inherited code may read or set every field');
  Assert.Contains(VR.Both, 'reads memDISC, and nothing in this unit calculates it');
  FKit.Sql(['UPDATE "DL_FIELDS_INFO" SET "CALC_BODY" = NULL WHERE "FIELD_NAME" = ''MARGIN''']);
  PutBody(BODY_TEXT);
  VR := FKit.Repo_('gen-calc', ['--dataset', 'mem', '--apply']);
  Assert.StartsWith('inherited;', BehindRegion(FKit.PasText), VR.Both);
end;

procedure TDLV3131PlaceTest.R1_BothSides;
begin
  CheckRefused('memAMOUNT.AsFloat := memNET.AsFloat;|memDISC.AsFloat := 5;', ['line 68 reads memNET', 'line 69 sets memDISC', 'no one place is right']);
end;

procedure TDLV3131PlaceTest.R2_OneStatementBoth;
begin
  CheckRefused('if memNET.AsFloat > 5 then|  memDISC.AsFloat := 5;', ['line 68 reads memNET', 'line 68 sets memDISC']);
end;

procedure TDLV3131PlaceTest.R3_CycleThroughHandCode;
begin
  CheckRefused('memDISC.AsFloat := memMARGIN.AsFloat * 0.1;', ['calc cycle MARGIN -> DISC -> MARGIN']);
end;

procedure TDLV3131PlaceTest.R4_SharedHandler;
var
  VR: TDLRunResult;
  VOld: string;
begin
  PutBody(USE_BOTH);
  TFile.WriteAllText(FKit.Dfm, FKit.DfmText.Replace('memBCalcFields', 'memCalcFields'), TEncoding.ASCII);
  VOld := FKit.PasText;
  VR := Generate;
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'more than one event');
  Assert.AreEqual(VOld, FKit.PasText);
end;

procedure TDLV3131PlaceTest.R5_ExitInGeneratedCode;
begin
  FKit.Sql(['UPDATE "DL_FIELDS_INFO" SET "CALC_BODY" = NULL WHERE "FIELD_NAME" IN (''TAX'', ''MARGIN'')',
    'UPDATE "DL_FIELDS_INFO" SET "CALC_BODY" = ''if {{QTY}}.IsNull then Exit; {{NET}}.AsFloat := 1;'' WHERE "FIELD_NAME" = ''NET''']);
  CheckRefused('memAMOUNT.AsFloat := memNET.AsFloat;', ['calls Exit', 'line 68']);
  PutBody('Inc(Calls);');
  Assert.AreEqual<Integer>(0, FKit.Repo_('gen-calc', ['--dataset', 'mem', '--apply']).ExitCode, 'control: at the end an Exit is allowed');
end;

procedure TDLV3131PlaceTest.R6_RegionInsideAStatement;
var
  VText, VRegion: string;
  VR: TDLRunResult;
begin
  PutBody('');
  Generate;
  VText := FKit.PasText;
  VRegion := RegionOf(VText, REGION_MEM);
  VText := VText.Replace(VRegion, 'if Calls >= 0 then' + NL + '  begin' + NL + '    ' + USE_BOTH + NL + '    ' + VRegion + NL + '  end;');
  FKit.PutPas(VText);
  VR := FKit.Repo_('gen-calc', ['--dataset', 'mem', '--apply']);
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'inside a statement');
  Assert.AreEqual(VText, FKit.PasText);
end;

procedure RunFlow(const pKit: TDLGridEventsKit; const pArgs: array of string; out pResult: TDLRunResult);
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['repo'];
  for VArg in pArgs do
    VArgs := VArgs + [VArg];
  pResult := TDLEngine.Run(VArgs + ['--repo', pKit.Repo], TPath.GetDirectoryName(pKit.Dfm));
end;

procedure TDLV3131PlaceTest.C1_HalfTheLoopByHand;
var
  VKit: TDLGridEventsKit;
  VR: TDLRunResult;
  VOld: string;
begin
  VKit := TDLGridEventsKit.New('flow3131', 'uOne');
  try
    RunFlow(VKit, ['seed-fb', '--ddl', 'orders.sql', '--apply'], VR);
    RunFlow(VKit, ['read-dfm', '--dfm', 'uOne.dfm', '--direction', 'dfm-to-repo', '--apply'], VR);
    RunFlow(VKit, ['read-dfm', '--dfm', 'uTwo.dfm', '--direction', 'dfm-to-repo', '--apply'], VR);
    VOld := VKit.PasText;
    VR := VKit.Repo_('gen-calc', ['--apply']);
    Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
    Assert.Contains(VR.Both, 'calc cycle B -> A -> B');
    Assert.AreEqual(VOld, VKit.PasText);
  finally
    VKit.Drop;
  end;
end;

procedure TDLV3131PlaceTest.C2_SyncEventsRefusesTheLoop;
var
  VKit: TDLGridEventsKit;
  VR: TDLRunResult;
  VOld: string;
begin
  VKit := TDLGridEventsKit.New('flow3131', 'uEmpty');
  try
    RunFlow(VKit, ['seed-fb', '--ddl', 'orders.sql', '--apply'], VR);
    VOld := VKit.PasText;
    RunFlow(VKit, ['sync-events', '--from', 'uHand.dfm', '--to', 'uEmpty.dfm', '--apply'], VR);
    Assert.Contains(VR.Both, 'BLOCKED: calc cycle A -> B -> A');
    Assert.AreEqual(VOld, VKit.PasText, 'the loop is not written');
  finally
    VKit.Drop;
  end;
end;

procedure TDLV3131PlaceTest.C3_SetAgainIsNoLoop;
var
  VKit: TDLGridEventsKit;
  VR: TDLRunResult;
  VHand: string;
begin
  VKit := TDLGridEventsKit.New('flow3131', 'uEmpty');
  try
    RunFlow(VKit, ['seed-fb', '--ddl', 'orders.sql', '--apply'], VR);
    VHand := TPath.Combine(TPath.GetDirectoryName(VKit.Pas), 'uHand.pas');
    TFile.WriteAllText(VHand, TFile.ReadAllText(VHand).Replace('  qryHandA.AsCurrency := qryHandB', '  qryHandB.AsCurrency := 2;' + NL + '  qryHandA.AsCurrency := qryHandB'), TEncoding.ASCII);
    RunFlow(VKit, ['sync-events', '--from', 'uHand.dfm', '--to', 'uEmpty.dfm', '--apply'], VR);
    Assert.DoesNotContain(VR.Both, 'calc cycle', 'B has a value when A reads it');
    Assert.Contains(VR.Both, 'the stored code in a new region', 'it is offered');
  finally
    VKit.Drop;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV3131PlaceTest);

end.
