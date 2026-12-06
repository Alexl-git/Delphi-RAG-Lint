unit DLT.T4bs2.ParamPrefixOptin;

/// <summary>Twin of run_param_prefix_optin.ps1 (DTEST4B slice 2, 1.68): param-name-prefix is detect-only by default: a blanket lint-all --fix --apply does not rename a parameter, while --rule, --enable and --fix-rule opt the rename in.</summary>
/// <remarks>Spawned engine per case with DRAGLINT_RENAME_TEST_UNGATED=1 set around the whole run (as the runner does); every case has its own scratch unit, DB and config. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_param_prefix_optin.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2ParamPrefixOptinTest = class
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
    procedure T1ParamPrefixOptinCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T4bs2.Common;

const
  Renamed = 'procedure Plain\(pCount: Integer\);[\s\S]*pCount:= pCount \+ 1;';

type
  TCase = record
    File_: string;
    Db: string;
    Cfg: string;
  end;

function NewCase(pFx: TC4Fx; const pName: string): TCase;
begin
  TT4.PutFix(pFx, 'ppoptin.pas', pName + '\src\' + pName + '.pas', pName);
  pFx.Put(pName + '\cfg.json', '{}');
  Result.File_:= pFx.P(pName + '\src\' + pName + '.pas');
  Result.Cfg:= pFx.P(pName + '\cfg.json');
  Result.Db:= pFx.P(pName + '\p.sqlite');
  TT3.Go(pFx, ['index', pFx.P(pName + '\src'), '--db', Result.Db]);
end;

function RunFix(pFx: TC4Fx; const pCase: TCase; const pExtra: array of string): string;
begin
  var A: TArray<string>:= ['lint-all', '--db', pCase.Db, '--config', pCase.Cfg];
  for var X: string in pExtra do
    A:= A + [X];
  A:= A + ['--fix', '--apply', '--no-compile-gate', '--no-backup', '--quiet'];
  TT3.Go(pFx, A);
  Result:= TFile.ReadAllText(pCase.File_, TEncoding.ASCII);
end;

procedure TDLT4bs2ParamPrefixOptinTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2ppoptin');
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    var D: TCase:= NewCase(Fx, 'detect');
    var Raw: string:= TT3.Go(Fx, ['lint-all', '--db', D.Db, '--config', D.Cfg, '--rule', 'param-name-prefix', '--json']).StdOut;
    FRec.Add('DETECT: param-name-prefix reports Count', C4Rx(Raw, 'Count'));
    var A: string:= RunFix(Fx, NewCase(Fx, 'blanket'), []);
    FRec.Add('BLANKET: Count NOT renamed', TRegEx.IsMatch(A, 'procedure Plain\(Count: Integer\);') and not A.Contains('pCount'), A);
    A:= RunFix(Fx, NewCase(Fx, 'byrule'), ['--rule', 'param-name-prefix']);
    FRec.Add('RULE: Count renamed to pCount', TRegEx.IsMatch(A, Renamed), A);
    A:= RunFix(Fx, NewCase(Fx, 'byenable'), ['--enable', 'param-name-prefix']);
    FRec.Add('ENABLE: Count renamed to pCount', TRegEx.IsMatch(A, Renamed), A);
    A:= RunFix(Fx, NewCase(Fx, 'byfixrule'), ['--fix-rule', 'param-name-prefix']);
    FRec.Add('FIXRULE: Count renamed to pCount', TRegEx.IsMatch(A, Renamed), A);
  finally
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
    Fx.Free;
  end;
end;

procedure TDLT4bs2ParamPrefixOptinTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2ParamPrefixOptinTest.T1ParamPrefixOptinCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ParamPrefixOptinCheck', [
    'DETECT: param-name-prefix reports Count', 'BLANKET: Count NOT renamed', 'RULE: Count renamed to pCount', 'ENABLE: Count renamed to pCount',
    'FIXRULE: Count renamed to pCount']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2ParamPrefixOptinTest);

end.
