unit DLT.T4e9.Fixer2b;

/// <summary>Twin of run_v1523_FIXER2B.ps1: local-field-prefix --fix must not strip the field prefix blindly: FIn -> In (a reserved word), FTotal -> Total (a member of the enclosing class), FSize -> Size (an inherited property), FValue -> Value / FLimit -> Limit (a local or parameter of the outer routine) and FRes -> Res (a sibling parameter) are DECLINED with a reason line, a rename with no clash (FTemp -> Temp) still happens, and the fixed unit compiles (dcc32).</summary>
/// <remarks>FIXDCC: the fixture is the runner's here-string (data\FxLfp.pas.fxsrc), written to a TC4Fx scratch folder (also the indexed folder, as in the runner) and compiled with dcc32 through TT4e9.Dcc32Errors (gated). The fixer runs with --no-compile-gate. As in the runner the compile checks pass vacuously when dcc32.exe is missing. 22 checks -> 22 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_FIXER2B.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9Fixer2bTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9Fixer2bCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  System.Math,
  DLT.T4e9.Common;

const
  NAMES: array[0..21] of string = (
    'fixture compiles before the fix',
    'positive control: local-field-prefix reports FIn', 'positive control: local-field-prefix reports FRes',
    'positive control: local-field-prefix reports FTotal', 'positive control: local-field-prefix reports FSize',
    'positive control: local-field-prefix reports FValue', 'positive control: local-field-prefix reports FLimit',
    'positive control: local-field-prefix reports FTemp', 'the fixed unit compiles',
    'FIn -> In (reserved word) is declined: FIn stays', 'FIn decline names the reason',
    'FRes -> Res (a parameter of the same routine) stays declined', 'FRes decline names the reason',
    'FTotal -> Total (a method of the enclosing class) is declined', 'FTotal decline names the class member',
    'FSize -> Size (a property inherited from TBase) is declined', 'FSize decline names the inherited member',
    'FValue -> Value (a local of the outer routine) is declined', 'FValue decline names the outer routine',
    'FLimit -> Limit (a parameter of the outer routine) is declined', 'FLimit decline names the outer routine',
    'positive control: FTemp -> Temp is renamed (decl + both uses)');
  REPORTED: array[0..6] of string = ('FIn', 'FRes', 'FTotal', 'FSize', 'FValue', 'FLimit', 'FTemp');

function Ids: TArray<string>;
begin
  Result:= [];
  for var N: string in NAMES do
    Result:= Result + [N];
end;

procedure TDLT4e9Fixer2bTest.SetupFixture;  // dl:ok duplicate-code@3515 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9fixer2b');
  try
    try
      var Nm: TArray<string>:= Ids;
      var Idx: Integer:= 0;
      var Ck: TProc<Boolean, string>:= procedure(pOk: Boolean; pDetail: string)
        begin
          FRec.Add(Nm[Idx], pOk, pDetail.Substring(0, Min(600, Length(pDetail))));  // dl:ok magic-literal@5094, large-magic-number@5094 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
          Inc(Idx);
        end;
      var P: string:= Fx.P('FxLfp.pas');
      TT4e9.PutText(P, TT4e9.FixSource('FxLfp.pas'));
      Ck(TT4e9.Dcc32Errors(P) = '', 'the fixture does not compile');
      var Db: string:= Fx.P('lfp.sqlite');
      Fx.Run(['index', Fx.Work, '--db', Db]);
      var Ol: string:= Fx.Run(['lint', '--in', P, '--db', Db, '--rule', 'local-field-prefix']).Out;
      for var N: string in REPORTED do
        Ck(C4Rx(Ol, '\b' + N + '\b'), Ol);
      var Of_: string:= Fx.Run(['lint', '--in', P, '--db', Db, '--rule', 'local-field-prefix', '--fix', '--apply', '--no-backup',
        '--no-compile-gate']).Out;
      var T: string:= TT4e9.GetText(P);
      var Err: string:= TT4e9.Dcc32Errors(P);
      Ck(Err = '', Err);
      Ck(T.Contains('  FIn := Length(AText);') and T.Contains('  FIn: Integer;'), T);
      Ck(C4Rx(Of_, 'local-field-prefix: declined .*"FIn" -> "In" -- .*reserved'), Of_);
      Ck(T.Contains('  FRes := Res + ') and T.Contains('  FRes: Integer;'), T);
      Ck(C4Rx(Of_, 'local-field-prefix: declined .*"FRes" -> "Res" -- '), Of_);
      Ck(T.Contains('  FTotal := FRes + 1;'), T);
      Ck(C4Rx(Of_, 'local-field-prefix: declined .*"FTotal" -> "Total" -- .*TBox'), Of_);
      Ck(T.Contains('  FSize := FCount + 1;'), T);
      Ck(C4Rx(Of_, 'local-field-prefix: declined .*"FSize" -> "Size" -- .*TBase'), Of_);
      Ck(T.Contains('    FValue := 1;'), T);
      Ck(C4Rx(Of_, 'local-field-prefix: declined .*"FValue" -> "Value" -- .*Outer'), Of_);
      Ck(T.Contains('    FLimit := 2;'), T);
      Ck(C4Rx(Of_, 'local-field-prefix: declined .*"FLimit" -> "Limit" -- .*Outer'), Of_);
      Ck(T.Contains('  Temp: Integer;') and T.Contains('  Temp := Length(S);') and T.Contains('  Result := Temp * 2;') and not T.Contains('FTemp'), T);
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9Fixer2bTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9Fixer2bTest.TT4e9Fixer2bCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9Fixer2bCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9Fixer2bTest);

end.