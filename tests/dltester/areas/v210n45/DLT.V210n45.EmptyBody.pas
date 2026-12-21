unit DLT.V210n45.EmptyBody;

/// <summary>Row N45 / Q10: unused-parameter stays silent on a routine whose body is empty or holds only comments (a stub: the finding is literally true but not actionable). Option: threshold key "unused-parameter-skip-empty-body", default 1 (ON); 0 restores the old behaviour. Controls: a body with a statement still reports, and so does an empty body with the option at 0.</summary>
/// <remarks>Spawned engine (lint of one file with and without a config); fixture written in Delphi. Category v210n45.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>unused-parameter on stub bodies.</summary>
  [TestFixture]
  [Category('v210n45')]
  TDLTV210n45EmptyBodyTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, lints it twice and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1EmptyBodyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.IOUtils,
  System.Math,
  System.RegularExpressions;

const
  WANT: array[0..7] of string = ('', '', 'C', 'D', 'A', 'B', 'C', 'D');
  IDS: array[0..7] of string = (
    'E1: empty body (begin end) is silent by default',
    'E2: comment-only body ({ } // (* *)) is silent by default',
    'E3: body with a statement still reports its unused parameter',
    'E4: body holding only Exit still reports',
    'O1: option 0 reports the empty body again',
    'O2: option 0 reports the comment-only body again',
    'O3: option 0 leaves the statement body reporting',
    'O4: option 0 leaves the Exit body reporting');
  ANCHORS: array[0..3] of string = (
    'procedure StubEmpty(',
    'procedure StubComments(',
    'procedure Real(',
    'procedure StubExit(');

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

procedure TDLTV210n45EmptyBodyTest.SetupFixture;

  procedure Collect(const pOut: string; out pRows: TArray<Integer>; out pParams: TArray<string>);
  begin
    pRows:= nil;
    pParams:= nil;
    for var M: TMatch in TRegEx.Matches(pOut, 'uEmptyBody\.pas:(\d+):\d+\s+\[\w+\]\s+unused-parameter: Parameter "(\w+)"', [roIgnoreCase]) do
    begin
      pRows:= pRows + [StrToInt(M.Groups[1].Value)];
      pParams:= pParams + [M.Groups[2].Value];
    end;
  end;

begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v210n45empty');
  try
    var Text: string:= TT5.Src([
      'unit uEmptyBody;', '', 'interface', '',
      'procedure StubEmpty(A: Integer);', 'procedure StubComments(B: Integer);',
      'procedure Real(C: Integer);', 'procedure StubExit(D: Integer);', 'procedure Driver;', '',
      'implementation', '',
      'procedure StubEmpty(A: Integer);', 'begin', 'end;', '',
      'procedure StubComments(B: Integer);', 'begin', '  { later }', '  // TODO', '  (* old *)', 'end;', '',
      'procedure Real(C: Integer);', 'begin', '  Writeln(1);', 'end;', '',
      'procedure StubExit(D: Integer);', 'begin', '  Exit;', 'end;', '',
      'procedure Driver;', 'begin', '  StubEmpty(1);', '  StubComments(1);', '  Real(1);', '  StubExit(1);', 'end;', '',
      'end.']);
    TT5.Put(Fx, 'uEmptyBody.pas', Text);
    TT5.Put(Fx, 'optoff.json', '{"thresholds": {"unused-parameter-skip-empty-body": 0}}');
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('uEmptyBody.pas'));
    var Rows: TArray<Integer>:= nil;
    for var A: string in ANCHORS do
      Rows:= Rows + [ImplRow(Src, A)];
    var HitRows, HitRows0: TArray<Integer>;
    var HitParams, HitParams0: TArray<string>;
    Collect(TT5.Both(Fx, ['lint', Fx.P('uEmptyBody.pas')]), HitRows, HitParams);
    Collect(TT5.Both(Fx, ['lint', Fx.P('uEmptyBody.pas'), '--config', Fx.P('optoff.json')]), HitRows0, HitParams0);
    // anchor index: 0 StubEmpty, 1 StubComments, 2 Real, 3 StubExit
    var Got: array[0..7] of string;
    for var K: Integer:= 0 to High(ANCHORS) do
    begin
      Got[K]:= ParamsIn(Rows, HitRows, HitParams, K);
      Got[K + Length(ANCHORS)]:= ParamsIn(Rows, HitRows0, HitParams0, K);
    end;
    for var K: Integer:= 0 to High(IDS) do
      FRec.Add(IDS[K], Got[K] = WANT[K], 'got=[' + Got[K] + '] want=[' + WANT[K] + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV210n45EmptyBodyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV210n45EmptyBodyTest.T1EmptyBodyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EmptyBodyCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLTV210n45EmptyBodyTest);

end.
