unit DLT.T4ds5.UnusedParamAddrTaken;

/// <summary>Twin of run_unused_param_addr_taken.ps1: unused-parameter must not report the parameters of a routine whose address is taken (@Handler1), that is passed by bare name (Pred1), or that is registered only inside an inactive IFDEF (Handler2); the control Plain(A, B) still reports exactly B; a method sharing a bare name with an addr-taken free routine stays silent (accepted imprecision, pinned); nothing else fires.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner Check names). Spawned engine (lint of one file, stdout+stderr merged); fixture written in Delphi; the nine anchors are the runner's implementation-header rows. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_param_addr_taken.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnusedParamAddrTakenTest = class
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
    procedure T1UnusedParamAddrTakenCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.IOUtils,
  System.Math,
  System.RegularExpressions;

const
  IDS: array[0..8] of string = (
    'A1: Plain(A, B) reports exactly B',
    'A2: passed by bare name',
    'A3: registered via @Handler1',
    'A4: registered only in an inactive IFDEF',
    'A5: method sharing a name with an addr-taken free routine',
    'free Shared uses its parameter',
    'Register1 uses P',
    'Register2 uses H',
    'Driver has no parameters');
  ANCHORS: array[0..8] of string = (
    'procedure Plain(A, B: Integer);',
    'function Pred1(const APath: string; const ARec: Integer): Boolean;',
    'procedure Handler1(const AMsg: string);',
    'procedure Handler2(const AMsg: string);',
    'function Shared(const AKey: string): Boolean;',
    'function TThing.Shared(const AKey: string; const AExtra: Integer): Boolean;',
    'procedure Register1(P: TFilterPred);',
    'procedure Register2(H: THandlerProc);',
    'procedure Driver;');

/// <summary>The runner's Impl-Row: the last line containing the pattern (every routine is named twice, interface and implementation).</summary>
function ImplRow(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pPattern) then
      Result:= I + 1;
end;

/// <summary>Parameter names reported for the routine whose anchor owns the row (the runner's Params-In).</summary>
function ParamsIn(const pRows: TArray<Integer>; const pHitRows: TArray<Integer>; const pHitParams: TArray<string>; pIdx: Integer): string;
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

procedure TDLT4ds5UnusedParamAddrTakenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unusedparama');
  try
    var Text: string:= TT5.Src([
      'unit uUnusedParamAddr;', '', 'interface', '', 'type',
      '  TFilterPred  = function(const APath: string; const ARec: Integer): Boolean;',
      '  THandlerProc = procedure(const AMsg: string);', '', '  TThing = class', '  public',
      '    function Shared(const AKey: string; const AExtra: Integer): Boolean;', '  end;', '',
      'procedure Plain(A, B: Integer);', 'function  Pred1(const APath: string; const ARec: Integer): Boolean;',
      'procedure Handler1(const AMsg: string);', 'procedure Handler2(const AMsg: string);',
      'function  Shared(const AKey: string): Boolean;', 'procedure Driver;', '', 'implementation', '', 'var',
      '  GPred: TFilterPred ;', '  GHand: THandlerProc;', '  GAddr: Pointer     ;', '',
      '{ A1 -- THE POSITIVE CONTROL. B is genuinely unused, and Plain is called', '  normally and never handed to anybody. This one MUST still be reported. }',
      'procedure Plain(A, B: Integer);', 'begin', '  Writeln(A);', 'end;', '',
      '{ A2 -- ARec unused, but Pred1 is passed by BARE NAME to Register1, so its', '  signature belongs to TFilterPred. Silent. }',
      'function Pred1(const APath: string; const ARec: Integer): Boolean;', 'begin', '  Result := APath <> '''';', 'end;', '',
      '{ A3 -- AMsg unused, but Handler1 is registered via @Handler1. Silent. }',
      'procedure Handler1(const AMsg: string);', 'begin', '  Writeln(''h1'');', 'end;', '',
      '{ A4 -- AMsg unused; the ONLY registration sits in an inactive $IFDEF, which', '  no symbol store can see but the raw parse can. Silent.',
      '  NOTE: do not write a brace-directive inside a brace comment here -- the first',
      '  closing brace ends the comment and the rest of the line becomes garbage code,',
      '  which silently corrupts the parse and makes the cases below pass vacuously. }',
      'procedure Handler2(const AMsg: string);', 'begin', '  Writeln(''h2'');', 'end;', '',
      '{ Free routine, uses its parameter, and its address is taken below. Not itself',
      '  a finding -- it exists so A5 has something to collide with. }',
      'function Shared(const AKey: string): Boolean;', 'begin', '  Result := AKey <> '''';', 'end;', '',
      '{ A5 -- AExtra is unused and TThing.Shared is passed to nobody. It is silent',
      '  ONLY because its bare name collides with the addr-taken free Shared above.',
      '  This documents the accepted imprecision; it is not a correctness claim. }',
      'function TThing.Shared(const AKey: string; const AExtra: Integer): Boolean;', 'begin', '  Result := AKey <> '''';', 'end;', '',
      'procedure Register1(P: TFilterPred);', 'begin', '  GPred := P;', 'end;', '',
      'procedure Register2(H: THandlerProc);', 'begin', '  GHand := H;', 'end;', '',
      'procedure Driver;', 'begin', '  Plain(1, 2);', '  Register1(Pred1);', '  Register2(@Handler1);',
      '{$IFDEF NEVER_DEFINED_XYZ}', '  Register2(@Handler2);', '{$ENDIF}', '  GAddr := @Shared;', 'end;', '', 'end.']);
    TT5.Put(Fx, 'uUnusedParamAddr.pas', Text);
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('uUnusedParamAddr.pas'));
    var Rows: TArray<Integer>:= nil;
    for var A: string in ANCHORS do
      Rows:= Rows + [ImplRow(Src, A)];
    var Out1: string:= TT5.Both(Fx, ['lint', Fx.P('uUnusedParamAddr.pas')]);
    var HitRows: TArray<Integer>:= nil;
    var HitParams: TArray<string>:= nil;
    for var M: TMatch in TRegEx.Matches(Out1, 'uUnusedParamAddr\.pas:(\d+):\d+\s+\[\w+\]\s+unused-parameter: Parameter "(\w+)"', [roIgnoreCase]) do
    begin
      HitRows:= HitRows + [StrToInt(M.Groups[1].Value)];
      HitParams:= HitParams + [M.Groups[2].Value];
    end;
    for var K: Integer:= 0 to High(IDS) do
    begin
      var Got: string:= ParamsIn(Rows, HitRows, HitParams, K);
      FRec.Add(IDS[K], (if K = 0 then Got = 'B' else Got = ''), 'got=[' + Got + '] anchors=' + IntToStr(Length(Rows)) + ' out=' + Out1);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnusedParamAddrTakenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnusedParamAddrTakenTest.T1UnusedParamAddrTakenCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedParamAddrTakenCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnusedParamAddrTakenTest);

end.