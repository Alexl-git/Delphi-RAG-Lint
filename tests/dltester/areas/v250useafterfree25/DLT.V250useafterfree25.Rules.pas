unit DLT.V250useafterfree25.Rules;

/// <summary>2.5 USEAFTERFREE25: use-after-free takes the double-free refill rule (FPFIX25-3). A local passed WHOLE to a
/// var / out parameter between `X.Free` and the next use is a new object, so the later `X.Free` is not a use after
/// free.</summary>
/// <remarks>
/// <para>Silent: `LoadPlan(1, P); P.Free; LoadPlan(2, P); P.Free;` (var parameter) and the same with an out parameter
/// of a function call. Controls that must keep firing: a plain use after Free; a const argument and a by-value argument
/// between the Free and the next use (neither re-points the local); System.Assigned (an untyped var that only
/// tests).</para>
/// <para>One index of one unit, one lint-all with use-after-free enabled. Category v250useafterfree25.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One index of the fixture unit, one lint-all.</summary>
  [TestFixture]
  [Category('v250useafterfree25')]
  TDLV250UseAfterFree25Test = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function HitsAt(const pMarker: string): Integer;
  public
    /// <summary>Writes the unit, indexes it and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A local re-filled by a var argument between two Frees is silent.</summary>
    [Test] procedure Uaf_VarArgRefill_Silent;
    /// <summary>A local re-filled by an out argument between two Frees is silent.</summary>
    [Test] procedure Uaf_OutArgRefill_Silent;
    /// <summary>Control: a member access after Free with no refill is reported.</summary>
    [Test] procedure Uaf_NoRefill_Reported;
    /// <summary>Control: a const argument between the Frees does not re-point the local.</summary>
    [Test] procedure Uaf_ConstArg_Reported;
    /// <summary>Control: a by-value argument between the Frees does not re-point the local.</summary>
    [Test] procedure Uaf_ValueArg_Reported;
    /// <summary>Control: System.Assigned only tests the local, so the Free after it is reported.</summary>
    [Test] procedure Uaf_AssignedTest_Reported;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  CR = #13#10;

  UAF_UNIT =
    'unit uUaf;' + CR + 'interface' + CR +
    'type' + CR + '  TPlan = class' + CR + '  end;' + CR +
    'procedure LoadPlan(const AId: Integer; var APlan: TPlan);' + CR +
    'function NextRoot(const AId: Integer; out ARoot: TPlan): Integer;' + CR +
    'procedure ShowPlan(const APlan: TPlan);' + CR +
    'procedure TouchPlan(APlan: TPlan);' + CR +
    'procedure ReloadByVar;' + CR +
    'procedure ReloadByOut;' + CR +
    'procedure FreeThenUse;' + CR +
    'procedure ShowThenFree;' + CR +
    'procedure TouchThenFree;' + CR +
    'procedure AssignedThenFree;' + CR +
    'implementation' + CR +
    'procedure LoadPlan(const AId: Integer; var APlan: TPlan);' + CR +
    'begin' + CR + '  APlan := TPlan.Create;' + CR + '  if AId < 0 then Writeln(AId);' + CR + 'end;' + CR +
    'function NextRoot(const AId: Integer; out ARoot: TPlan): Integer;' + CR +
    'begin' + CR + '  ARoot := TPlan.Create;' + CR + '  Result := AId;' + CR + 'end;' + CR +
    'procedure ShowPlan(const APlan: TPlan);' + CR +
    'begin' + CR + '  Writeln(APlan.ClassName);' + CR + 'end;' + CR +
    'procedure TouchPlan(APlan: TPlan);' + CR +
    'begin' + CR + '  Writeln(APlan.ClassName);' + CR + 'end;' + CR +
    'procedure ReloadByVar;' + CR +
    'var' + CR + '  VarPlan: TPlan;' + CR +
    'begin' + CR +
    '  LoadPlan(1, VarPlan);' + CR + '  VarPlan.Free;' + CR +
    '  LoadPlan(2, VarPlan);' + CR + '  VarPlan.Free; // UAF-VAR' + CR +
    'end;' + CR +
    'procedure ReloadByOut;' + CR +
    'var' + CR + '  OutPlan: TPlan;' + CR + '  N: Integer;' + CR +
    'begin' + CR +
    '  N := NextRoot(1, OutPlan);' + CR + '  OutPlan.Free;' + CR +
    '  N := N + NextRoot(2, OutPlan);' + CR + '  Writeln(OutPlan.ClassName); // UAF-OUT' + CR +
    '  Writeln(N);' + CR +
    'end;' + CR +
    'procedure FreeThenUse;' + CR +
    'var' + CR + '  PlainPlan: TPlan;' + CR +
    'begin' + CR +
    '  PlainPlan := TPlan.Create;' + CR + '  PlainPlan.Free;' + CR + '  Writeln(PlainPlan.ClassName); // UAF-PLAIN' + CR +
    'end;' + CR +
    'procedure ShowThenFree;' + CR +
    'var' + CR + '  ShownPlan: TPlan;' + CR +
    'begin' + CR +
    '  ShownPlan := TPlan.Create;' + CR + '  ShownPlan.Free;' + CR + '  ShowPlan(ShownPlan);' + CR + '  ShownPlan.Free; // UAF-CONST' + CR +
    'end;' + CR +
    'procedure TouchThenFree;' + CR +
    'var' + CR + '  TouchedPlan: TPlan;' + CR +
    'begin' + CR +
    '  TouchedPlan := TPlan.Create;' + CR + '  TouchedPlan.Free;' + CR + '  TouchPlan(TouchedPlan);' + CR + '  TouchedPlan.Free; // UAF-VALUE' + CR +
    'end;' + CR +
    'procedure AssignedThenFree;' + CR +
    'var' + CR + '  TestedPlan: TPlan;' + CR +
    'begin' + CR +
    '  TestedPlan := TPlan.Create;' + CR + '  TestedPlan.Free;' + CR +
    '  if Assigned(TestedPlan) then TestedPlan.Free; // UAF-ASSIGNED' + CR +
    'end;' + CR +
    'end.' + CR;

{ TDLV250UseAfterFree25Test }

procedure TDLV250UseAfterFree25Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v250useafterfree25');
  FFx.Put('src\uUaf.pas', UAF_UNIT);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  var R: TDLRunResult:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--no-budget',
    '--library-db', 'none', '--rule', 'use-after-free', '--rules-dir', TDLPaths.Repo('rules'), '--json']);
  Assert.IsFalse(R.StdErr.Contains('FATAL'), R.StdErr);  { a run that dies reports nothing: every _Silent test would pass }
  FAll:= TTwinKit.FindsOf(R.StdOut);
  Assert.IsTrue(Length(FAll) > 0, 'the run reported nothing at all');
end;

procedure TDLV250UseAfterFree25Test.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV250UseAfterFree25Test.HitsAt(const pMarker: string): Integer;
begin
  Result:= 0;
  var Lines: TArray<string>:= UAF_UNIT.Split([CR]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains(pMarker) then
      for var F: TTwinFind in FAll do
      begin
        if F.Line <> I + 1 then Continue;
        if SameText(F.Rule, 'use-after-free') and SameText(F.FileName, 'uUaf.pas') then Inc(Result);
      end;
end;

procedure TDLV250UseAfterFree25Test.Uaf_VarArgRefill_Silent;
begin
  Assert.AreEqual(0, HitsAt('UAF-VAR'));
end;

procedure TDLV250UseAfterFree25Test.Uaf_OutArgRefill_Silent;
begin
  Assert.AreEqual(0, HitsAt('UAF-OUT'));
end;

procedure TDLV250UseAfterFree25Test.Uaf_NoRefill_Reported;
begin
  Assert.AreEqual(1, HitsAt('UAF-PLAIN'));
end;

procedure TDLV250UseAfterFree25Test.Uaf_ConstArg_Reported;
begin
  Assert.AreEqual(1, HitsAt('UAF-CONST'));
end;

procedure TDLV250UseAfterFree25Test.Uaf_ValueArg_Reported;
begin
  Assert.AreEqual(1, HitsAt('UAF-VALUE'));
end;

procedure TDLV250UseAfterFree25Test.Uaf_AssignedTest_Reported;
begin
  Assert.AreEqual(1, HitsAt('UAF-ASSIGNED'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250UseAfterFree25Test);

end.
