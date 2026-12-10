unit DLT.T4as5.V166Gh28;

/// <summary>Twin of run_v166_GH28.ps1 (GitHub #28): `query unit-usage` labels a .dpr reference PROJECT FILE (not DEAD IMPORT), counts it apart in the summary and flags it project_file in json, while a dead import in a unit stays DEAD IMPORT and a live reference keeps 1 of 1.</summary>
/// <remarks>Same 8 checks as the runner, in the runner's order; every engine call is spawned. The fixture is the repo folder tests\fixtures\v166\gh28-unit-usage-dpr, copied to a scratch folder. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_GH28.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V166Gh28Test = class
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
    procedure T5Gh28Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T4as5.Common;

// The output lines that match a pattern, concatenated (the runners' `-join ''`).
function LinesMatching(const pOut, pPattern: string): string;
begin
  Result:= '';
  for var L: string in pOut.Replace(#13, '').Split([#10]) do
    if TT45.Rx(L, pPattern) then
      Result:= Result + L;  // dl:ok concat-in-loop@48d4 -- REVIEWED 2026-12-07 DTEST4A: a handful of short strings for a failure message or fixture text, not a hot path
end;

// The rows of a json answer whose file matches a pattern.
function RowsOf(pJ: TJSONValue; const pPattern: string): TArray<TJSONValue>;
begin
  Result:= nil;
  if pJ is TJSONArray then
    for var E: TJSONValue in TJSONArray(pJ) do
    begin
      var F: TJSONValue:= E.FindValue('file');
      if (F <> nil) and TT45.Rx(F.Value, pPattern) then
        Result:= Result + [E];
    end;
end;

procedure TDLT4as5V166Gh28Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5gh28');
  try
    var I: TDLProcResult:= TT45.IndexFixture(Fx, 'tests\fixtures\v166\gh28-unit-usage-dpr', 'gh28');
    FRec.Add('fixture indexed', I.ExitCode = 0, TT45.Summary(I));
    var R: TDLProcResult:= TT45.Go(Fx, ['query', 'unit-usage', '--unit', 'B', '--db', Fx.Db]);
    var Dpr: string:= LinesMatching(R.StdOut, 'P\.dpr');
    var C: string:= LinesMatching(R.StdOut, 'C\.pas');
    FRec.Add('P.dpr is not DEAD IMPORT', (Dpr <> '') and not TT45.Rx(Dpr, 'DEAD IMPORT'), 'line=[' + Dpr + ']');
    FRec.Add('P.dpr is labelled PROJECT FILE', TT45.Rx(Dpr, 'PROJECT FILE'), 'line=[' + Dpr + ']');
    FRec.Add('control: C.pas stays DEAD IMPORT', TT45.Rx(C, 'DEAD IMPORT'), 'line=[' + C + ']');
    FRec.Add('summary counts 0 of 1 importing file(s) + 1 project file', TT45.Rx(R.StdOut, '0 of 1 importing file\(s\)') and TT45.Rx(R.StdOut, '1 project file'), 'out=[' + R.StdOut + ']');
    R:= TT45.Go(Fx, ['query', 'unit-usage', '--unit', 'B', '--json', '--db', Fx.Db]);
    var J: TJSONValue:= TT45.Json(R.StdOut);
    try
      var Jd: TArray<TJSONValue>:= RowsOf(J, 'P\.dpr');
      var Jc: TArray<TJSONValue>:= RowsOf(J, 'C\.pas');
      FRec.Add('json: P.dpr row project_file = true', (Length(Jd) = 1) and (Jd[0].FindValue('project_file') is TJSONTrue), 'out=[' + R.StdOut + ']');
      FRec.Add('control json: C.pas row has no project_file', (Length(Jc) = 1) and ((Jc[0].FindValue('project_file') = nil) or (Jc[0].FindValue('project_file') is TJSONNull)), 'out=[' + R.StdOut + ']');
    finally
      J.Free;
    end;
    R:= TT45.Go(Fx, ['query', 'unit-usage', '--unit', 'A', '--db', Fx.Db]);
    FRec.Add('control: unit A referenced from the .dpr keeps 1 of 1', TT45.Rx(R.StdOut, '1 ref\(s\)') and TT45.Rx(R.StdOut, '1 of 1 importing'), 'out=[' + R.StdOut + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as5V166Gh28Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V166Gh28Test.T5Gh28Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5Gh28Check', ['fixture indexed', 'P.dpr is not DEAD IMPORT', 'P.dpr is labelled PROJECT FILE', 'control: C.pas stays DEAD IMPORT',
    'summary counts 0 of 1 importing file(s) + 1 project file', 'json: P.dpr row project_file = true', 'control json: C.pas row has no project_file',
    'control: unit A referenced from the .dpr keeps 1 of 1']);
  TDUnitX.RegisterTestFixture(TDLT4as5V166Gh28Test);

end.
