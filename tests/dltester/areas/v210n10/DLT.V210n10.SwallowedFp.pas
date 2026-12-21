unit DLT.V210n10.SwallowedFp;

/// <summary>FPORM-C verdict fixes for try-except-swallowed (2.1 row N10). B1/B2: a handler that calls
/// FreeAndNil on the function's Result or on a var/out parameter hands a nil status to the caller -- the
/// TryXxx idiom the rule already accepts as `Result := nil` -- so it is not reported. B3: a documented
/// empty on-handler (`on E: Exception do; // why`) runs no code and carries an explanation, the owner-ruled
/// documented swallow, so it is not reported. Controls: FreeAndNil of a field (C1) or of a plain local (C4),
/// an undocumented empty on-handler (C2) and a commented on-handler that runs code (C3) still report.</summary>
/// <remarks>Measured cases: ORM3 CLIENT GAGEFRM2.PAS:241 `except FreeAndNil(Result); end;` and SERVER
/// uDIContainerConfig.pas:429 `on E: Exception do; // swallow duplicate registration errors`. Spawned engine
/// (lint of one file); fixture written in Delphi. Category v210n10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>try-except-swallowed: FreeAndNil of a status target and the documented empty on-handler.</summary>
  [TestFixture]
  [Category('v210n10')]
  TDLTV210n10SwallowedFpTest = class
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
    procedure T1SwallowedFpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.IOUtils,
  System.RegularExpressions;

const
  IDS: array[0..6] of string = (
    'B1: except FreeAndNil(Result) is silent',
    'B2: except FreeAndNil(<out param>) is silent',
    'B3: documented empty on-handler is silent',
    'C1: except FreeAndNil(<field>) still reports',
    'C2: undocumented empty on-handler still reports',
    'C3: commented on-handler that runs code still reports',
    'C4: except FreeAndNil(<plain local>) still reports');
  EXPECTED: array[0..6] of Integer = (0, 0, 0, 1, 1, 1, 1);
  ANCHORS: array[0..6] of string = (
    'function LoadA: TObject;',
    'procedure LoadOut(out AObj: TObject);',
    'procedure DocEmptyOn(const AProc: TProc);',
    'procedure TBox.FieldFree;',
    'procedure BareEmptyOn(const AProc: TProc);',
    'procedure CodeOn(const AProc: TProc);',
    'function FreeOther: TObject;');

/// <summary>Last 1-based line containing the pattern (the implementation header).</summary>
function ImplRow(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pPattern) then
      Result:= I + 1;
end;

/// <summary>Number of hit rows that fall in the routine whose anchor row is pRows[pIdx].</summary>
function HitsIn(const pRows, pHitRows: TArray<Integer>; pIdx: Integer): Integer;
begin
  Result:= 0;
  for var H: Integer in pHitRows do
  begin
    var Best: Integer:= -1;
    for var N: Integer:= 0 to High(pRows) do
      if (pRows[N] > 0) and (H >= pRows[N]) and ((Best < 0) or (pRows[N] > pRows[Best])) then
        Best:= N;
    if Best = pIdx then
      Inc(Result);
  end;
end;

procedure TDLTV210n10SwallowedFpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v210n10swallow');
  try
    var Text: string:= TT5.Src([
      'unit uSwallowN10;', '', 'interface', '', 'uses', '  System.SysUtils;', '', 'type',
      '  TBox = class', '  public', '    FItem: TObject;', '    procedure FieldFree;', '  end;', '',
      'function LoadA: TObject;', 'procedure LoadOut(out AObj: TObject);',
      'procedure DocEmptyOn(const AProc: TProc);', 'procedure BareEmptyOn(const AProc: TProc);',
      'procedure CodeOn(const AProc: TProc);', 'function FreeOther: TObject;', '',
      'implementation', '', 'var', '  GCount: Integer;', '',
      '{ B1 -- the caller sees nil. }',
      'function LoadA: TObject;', 'begin', '  Result := TObject.Create;', '  try', '    Inc(GCount);',
      '  except', '    FreeAndNil(Result);', '  end;', 'end;', '',
      '{ B2 -- the caller sees nil through the out parameter. }',
      'procedure LoadOut(out AObj: TObject);', 'begin', '  AObj := TObject.Create;', '  try', '    Inc(GCount);',
      '  except', '    FreeAndNil(AObj);', '  end;', 'end;', '',
      '{ B3 -- documented, runs no code. }',
      'procedure DocEmptyOn(const AProc: TProc);', 'begin', '  try', '    AProc();', '  except',
      '    on E: Exception do; // a duplicate registration is harmless here', '  end;', 'end;', '',
      '{ C1 -- positive control: a field, not a status the caller inspects. }',
      'procedure TBox.FieldFree;', 'begin', '  try', '    Inc(GCount);', '  except', '    FreeAndNil(FItem);',
      '  end;', 'end;', '',
      '{ C2 -- positive control: empty on-handler, no explanation. }',
      'procedure BareEmptyOn(const AProc: TProc);', 'begin', '  try', '    AProc();', '  except',
      '    on E: Exception do;', '  end;', 'end;', '',
      '{ C3 -- positive control: runs code, a comment does not excuse it. }',
      'procedure CodeOn(const AProc: TProc);', 'begin', '  try', '    AProc();', '  except',
      '    on E: Exception do Inc(GCount); // keeps going', '  end;', 'end;', '',
      '{ C4 -- positive control: a plain local nobody reads afterwards. }',
      'function FreeOther: TObject;', 'var', '  L: TObject;', 'begin', '  Result := nil;', '  L := TObject.Create;',
      '  try', '    Inc(GCount);', '  except', '    FreeAndNil(L);', '  end;', 'end;', '', 'end.']);
    TT5.Put(Fx, 'uSwallowN10.pas', Text);
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('uSwallowN10.pas'));
    var Rows: TArray<Integer>:= nil;
    for var A: string in ANCHORS do
      Rows:= Rows + [ImplRow(Src, A)];
    var Out1: string:= TT5.Both(Fx, ['lint', Fx.P('uSwallowN10.pas')]);
    var HitRows: TArray<Integer>:= nil;
    for var M: TMatch in TRegEx.Matches(Out1, 'uSwallowN10\.pas:(\d+):\d+\s+\[\w+\]\s+try-except-swallowed:', [roIgnoreCase]) do
      HitRows:= HitRows + [StrToInt(M.Groups[1].Value)];
    for var K: Integer:= 0 to High(IDS) do
    begin
      var Got: Integer:= HitsIn(Rows, HitRows, K);
      FRec.Add(IDS[K], Got = EXPECTED[K], 'got=' + IntToStr(Got) + ' want=' + IntToStr(EXPECTED[K]) + ' out=' + Out1);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV210n10SwallowedFpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV210n10SwallowedFpTest.T1SwallowedFpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SwallowedFpCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLTV210n10SwallowedFpTest);

end.
