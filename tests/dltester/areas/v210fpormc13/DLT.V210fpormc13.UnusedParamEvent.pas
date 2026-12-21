unit DLT.V210fpormc13.UnusedParamEvent;

/// <summary>FPORM-C verdict fix for unused-parameter (2.1 row N13): a method assigned to an event property through a QUALIFIED reference (`Mem.OnUpdateRecord := Ctx.HandleUpd;`, `M.FOnDone := Ctx.HandleDone;`) has its parameter list fixed by the event type, so its unused parameters are not reported. Controls: a qualified rhs on a non-event lhs (`N := Ctx.Probe;`) still reports Probe's unused parameter, and Plain(A, B) still reports B.</summary>
/// <remarks>Measured case: ORM3 SERVER uGenericTableRoute.pas:286 TGenericApplyContext.HandleUpdateRecord(..., AOptions), wired at :582 `Mem.OnUpdateRecord:= Ctx.HandleUpdateRecord;`. Spawned engine (lint of one file); fixture written in Delphi. Category v210fpormc13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>unused-parameter on event handlers assigned through a qualified reference.</summary>
  [TestFixture]
  [Category('v210fpormc13')]
  TDLTV210fpormc13UnusedParamEventTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, lints it once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UnusedParamEventCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.IOUtils,
  System.Math,
  System.RegularExpressions;

const
  IDS: array[0..4] of string = (
    'B1: OnUpdateRecord := Ctx.HandleUpd keeps HandleUpd silent',
    'B2: FOnDone := Ctx.HandleDone keeps HandleDone silent',
    'C1: N := Ctx.Probe (not an event) still reports AUnused',
    'C2: Plain(A, B) still reports exactly B',
    'Driver has no parameters');
  EXPECTED: array[0..4] of string = ('', '', 'AUnused', 'B', '');
  ANCHORS: array[0..4] of string = (
    'procedure TCtx.HandleUpd(',
    'procedure TCtx.HandleDone(',
    'function TCtx.Probe(',
    'procedure Plain(A, B: Integer);',
    'procedure Driver;');

/// <summary>Last 1-based line containing the pattern (the implementation header).</summary>
function ImplRow(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pPattern) then
      Result:= I + 1;
end;

/// <summary>Comma list of the parameters reported inside the routine whose anchor row is pRows[pIdx].</summary>
function ParamsIn(const pRows, pHitRows: TArray<Integer>; const pHitParams: TArray<string>; pIdx: Integer): string;
begin
  Result:= '';
  for var H: Integer:= 0 to Min(High(pHitRows), High(pHitParams)) do
  begin
    var Best: Integer:= -1;
    for var N: Integer:= 0 to High(pRows) do
      if pHitRows[H] >= pRows[N] then
        Best:= N;
    if Best = pIdx then
      Result:= Result + (if Result = '' then '' else ',') + pHitParams[H];
  end;
end;

procedure TDLTV210fpormc13UnusedParamEventTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v210fpormc13evt');
  try
    var Text: string:= TT5.Src([
      'unit uUnusedParamEvt;', '', 'interface', '', 'type',
      '  TUpdEvent = procedure(ASender: TObject; ACode: Integer) of object;', '',
      '  TMem = class', '  public', '    OnUpdateRecord: TUpdEvent;', '    FOnDone: TUpdEvent;', '  end;', '',
      '  TCtx = class', '  public',
      '    procedure HandleUpd(ASender: TObject; ACode: Integer);',
      '    procedure HandleDone(ASender: TObject; ACode: Integer);',
      '    function Probe(AUnused: Integer = 0): Integer;', '  end;', '',
      'procedure Plain(A, B: Integer);', 'procedure Driver;', '', 'implementation', '',
      '{ B1 -- ASender unused; wired to an event through a qualified reference. }',
      'procedure TCtx.HandleUpd(ASender: TObject; ACode: Integer);', 'begin', '  Writeln(ACode);', 'end;', '',
      '{ B2 -- ASender unused; wired to an FOn field through a qualified reference. }',
      'procedure TCtx.HandleDone(ASender: TObject; ACode: Integer);', 'begin', '  Writeln(ACode);', 'end;', '',
      '{ C1 -- positive control: AUnused is unused, Probe is only read as a value. }',
      'function TCtx.Probe(AUnused: Integer = 0): Integer;', 'begin', '  Result := 1;', 'end;', '',
      '{ C2 -- positive control. }',
      'procedure Plain(A, B: Integer);', 'begin', '  Writeln(A);', 'end;', '',
      'procedure Driver;', 'var', '  M  : TMem;', '  Ctx: TCtx;', '  N  : Integer;', 'begin',
      '  M := TMem.Create;', '  Ctx := TCtx.Create;',
      '  M.OnUpdateRecord := Ctx.HandleUpd;', '  M.FOnDone := Ctx.HandleDone;',
      '  N := Ctx.Probe;', '  Plain(N, 2);', 'end;', '', 'end.']);
    TT5.Put(Fx, 'uUnusedParamEvt.pas', Text);
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('uUnusedParamEvt.pas'));
    var Rows: TArray<Integer>:= nil;
    for var A: string in ANCHORS do
      Rows:= Rows + [ImplRow(Src, A)];
    var Out1: string:= TT5.Both(Fx, ['lint', Fx.P('uUnusedParamEvt.pas')]);
    var HitRows: TArray<Integer>:= nil;
    var HitParams: TArray<string>:= nil;
    for var M: TMatch in TRegEx.Matches(Out1, 'uUnusedParamEvt\.pas:(\d+):\d+\s+\[\w+\]\s+unused-parameter: Parameter "(\w+)"', [roIgnoreCase]) do
    begin
      HitRows:= HitRows + [StrToInt(M.Groups[1].Value)];
      HitParams:= HitParams + [M.Groups[2].Value];
    end;
    for var K: Integer:= 0 to High(IDS) do
    begin
      var Got: string:= ParamsIn(Rows, HitRows, HitParams, K);
      FRec.Add(IDS[K], Got = EXPECTED[K], 'got=[' + Got + '] want=[' + EXPECTED[K] + '] out=' + Out1);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV210fpormc13UnusedParamEventTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV210fpormc13UnusedParamEventTest.T1UnusedParamEventCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedParamEventCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLTV210fpormc13UnusedParamEventTest);

end.
