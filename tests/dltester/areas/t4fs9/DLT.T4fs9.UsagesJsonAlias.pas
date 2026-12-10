unit DLT.T4fs9.UsagesJsonAlias;

/// <summary>Twin of run_usages_json_alias.ps1: `usages --json` must produce the SAME JSON document as `usages --format json` (the global --json flag was accepted by ParseArgs but ignored by DoUsages, which printed the human summary and exited 0).</summary>
/// <remarks>Twin of run_usages_json_alias.ps1. 13 checks as the runner (1:1, the per-field loops expanded: P1, T1, T2 on 'name' and 'width', T2 count on the 8 list members, T3). The runner reads this repo's own self-index (src\cli\_D-RAG, a real DB) and SKIPs when it is absent; the twin never touches a real database: it indexes a copy of the two real units that declare and call the probe symbol EmitBlock (DRagLint.Convert.DfmReemit.pas and DRagLint.Report.CyclePlan.pas, each declaration plus calls) into a scratch DB, and SKIPs the same way when those sources are absent. Counts follow PowerShell's @(x).Count (a missing member counts 1). Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_usages_json_alias.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9UsagesJsonAliasTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UsagesAliasCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Sym = 'EmitBlock';
  DetailLen = 300;
  SrcA = 'src\report\DRagLint.Convert.DfmReemit.pas';
  SrcB = 'src\report\DRagLint.Report.CyclePlan.pas';
  ScalarFields: array[0..1] of string = ('name', 'width');
  ListFields: array[0..7] of string = ('declarations', 'reads', 'writes', 'calls', 'types', 'attributes', 'events', 'impact');

type
  TUsagesRun = record
    Raw: string;
    ExitCode: Integer;
    J: TJSONValue;
  end;

function Run(pFx: TC4Fx; const pDb: string; const pExtra: array of string): TUsagesRun;
begin
  var A: TArray<string>:= ['usages', '--name', Sym, '--db', pDb];
  for var S: string in pExtra do
    A:= A + [S];
  var R: TDLProcResult:= TT3.Go(pFx, A);
  Result.Raw:= R.StdOut;
  Result.ExitCode:= R.ExitCode;
  Result.J:= nil;
  var Start: Integer:= R.StdOut.IndexOf('{');
  if Start >= 0 then
  begin
    var Body: string:= R.StdOut.Substring(Start);
    var E: Integer:= Body.LastIndexOf('}');
    if E >= 0 then
      Result.J:= TJSONObject.ParseJSONValue(Body.Substring(0, E + 1));
  end;
end;

function Str(pJ: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pKey));
  if (V <> nil) and (V is not TJSONNull) then
    Result:= (if V is TJSONString then TJSONString(V).Value else V.ToString);
end;

function PsCount(pJ: TJSONValue; const pKey: string): Integer;
begin
  Result:= 1;
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pKey));
  if V is TJSONArray then
    Result:= TJSONArray(V).Count;
end;

procedure TDLT4fs9UsagesJsonAliasTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TFile.Exists(TDLPaths.Repo(SrcA)) or not TFile.Exists(TDLPaths.Repo(SrcB)) then
  begin
    FSkip:= 'SKIP: the probe sources are not present';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-usages');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    TFile.Copy(TDLPaths.Repo(SrcA), Fx.P('src\' + TPath.GetFileName(SrcA)));
    TFile.Copy(TDLPaths.Repo(SrcB), Fx.P('src\' + TPath.GetFileName(SrcB)));
    var Db: string:= TT4fDb.Guard(Fx.P('usages.sqlite'));
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db, '--quiet']);
    Assert.AreEqual(0, Ix.ExitCode, 'FATAL: the scratch index did not build: ' + Copy(Ix.Both, 1, DetailLen));
    var Fmt: TUsagesRun:= Run(Fx, Db, ['--format', 'json']);
    var Alias: TUsagesRun:= Run(Fx, Db, ['--json']);
    try
      FRec.Add('P1 POSITIVE CONTROL --format json returns a populated document',
        (Fmt.ExitCode = 0) and (Fmt.J <> nil) and (Str(Fmt.J, 'name') = Sym) and (PsCount(Fmt.J, 'declarations') >= 1) and (PsCount(Fmt.J, 'calls') >= 1),
        'the reference document is not usable, so nothing below proves anything: ' + Fmt.Raw);
      FRec.Add('T1 usages --json emits a JSON document', (Alias.ExitCode = 0) and (Alias.J <> nil), 'exit=' + IntToStr(Alias.ExitCode) + ' ' + Alias.Raw);
      for var F: string in ScalarFields do
        FRec.Add('T2 usages --json matches --format json on ''' + F + '''', (Alias.J <> nil) and (Str(Alias.J, F) = Str(Fmt.J, F)),
          'alias=''' + Str(Alias.J, F) + ''' format=''' + Str(Fmt.J, F) + '''');
      for var F: string in ListFields do
      begin
        var A: Integer:= (if Alias.J <> nil then PsCount(Alias.J, F) else -1);
        var B: Integer:= PsCount(Fmt.J, F);
        FRec.Add('T2 usages --json matches --format json on ''' + F + ''' count', A = B, 'alias=' + IntToStr(A) + ' format=' + IntToStr(B));
      end;
      FRec.Add('T3 DISCRIMINATION the human summary is NOT printed under --json',
        not TRegEx.IsMatch(Alias.Raw, 'usages of "' + TRegEx.Escape(Sym) + '" \(width=', [roIgnoreCase]),
        'the flag was accepted and ignored -- the caller reads this as a real answer: ' + Alias.Raw);
    finally
      Fmt.J.Free;
      Alias.J.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9UsagesJsonAliasTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9UsagesJsonAliasTest.T1UsagesAliasCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsagesAliasCheck', ['P1 POSITIVE CONTROL --format json returns a populated document', 'T1 usages --json emits a JSON document',
    'T2 usages --json matches --format json on ''name''', 'T2 usages --json matches --format json on ''width''',
    'T2 usages --json matches --format json on ''declarations'' count', 'T2 usages --json matches --format json on ''reads'' count',
    'T2 usages --json matches --format json on ''writes'' count', 'T2 usages --json matches --format json on ''calls'' count',
    'T2 usages --json matches --format json on ''types'' count', 'T2 usages --json matches --format json on ''attributes'' count',
    'T2 usages --json matches --format json on ''events'' count', 'T2 usages --json matches --format json on ''impact'' count',
    'T3 DISCRIMINATION the human summary is NOT printed under --json']);
  TDUnitX.RegisterTestFixture(TDLT4fs9UsagesJsonAliasTest);

end.
