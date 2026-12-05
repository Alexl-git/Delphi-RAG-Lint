unit DLT.T3s1.FpWith2c;

/// <summary>Twin of run_v162_fp_with2c.ps1: noise-audit cuts. magic-literal stays silent for a hex literal, a long-precision coefficient, an INI default, a row-helper call that also passes a string literal and a layout-property assignment (controls still fire); hardcoded-string stays silent for SQL fragments, ReadBoolean / WriteBoolean key calls and DbgLog text.</summary>
/// <remarks>Same 20 checks as the runner (m1-m11, s1-s9 -> 20 tests). Fixtures: the runner's here-strings kept verbatim as tests\dltester\areas\t3s1\fixtures\fpwith2c_1.txt (uMagic.pas) and fpwith2c_2.txt (uText.pas). The engine is SPAWNED with --rules-dir pointing at the repo rules. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_fp_with2c.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1FpWith2cTest = class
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
    procedure T1FpWith2cCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s1.Common;

procedure TDLT3s1FpWith2cTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1fpwith2c');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    TT3.PutFix(Fx, 'fpwith2c_1.txt', 'uMagic.pas');
    var N: TArray<Integer>:= TT3.LinesOf(TT3.Finds(Fx, ['lint', Fx.P('uMagic.pas'), '--rule', 'magic-literal', '--enable', 'magic-literal', '--rules-dir', Rules]), 'magic-literal');
    var S: string:= 'lines=' + TT3.Show(N);
    FRec.Add('m1 hex $00FFFF80 silent', not TT3.Has(N, 11), S);  // dl:ok magic-literal@3a86 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('m2 15.9056225126211695515 (coefficient) silent', not TT3.Has(N, 12), S);  // dl:ok magic-literal@af1e -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('m3 ReadInteger(sec, key, 37) default silent', not TT3.Has(N, 13), S);  // dl:ok magic-literal@ba17 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('m4 AddBtn(66, Set R, ...) row helper silent', not TT3.Has(N, 14), S);  // dl:ok magic-literal@5d7e -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('m5 Lbl.Top := YIn + 13 (layout property) silent', not TT3.Has(N, 15), S);  // dl:ok magic-literal@f5de -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('m6 Width := 900 + 7 (layout property) silent', not TT3.Has(N, 16), S);  // dl:ok magic-literal@3add -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('m7 control: Rect(R, 77) fires', TT3.Has(N, 17), S);  // dl:ok large-magic-number@2c7b, magic-literal@2c7b -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('m8 control: Q * 0.375 fires', TT3.Has(N, 18), S);  // dl:ok large-magic-number@6256, magic-literal@6256 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('m9 control: Pad(R, 91) fires', TT3.Has(N, 19), S);  // dl:ok large-magic-number@d370, magic-literal@d370 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('m10 control: YIn := YIn + 29 fires', TT3.Has(N, 20), S);  // dl:ok magic-literal@b2b6 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('m11 control: short hex $FF still fires (v161 FP-SCOPE)', TT3.Has(N, 21), S);  // dl:ok large-magic-number@2fa4, magic-literal@2fa4 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check

    TT3.PutFix(Fx, 'fpwith2c_2.txt', 'uText.pas');
    var T: TArray<Integer>:= TT3.LinesOf(TT3.Finds(Fx, ['lint', Fx.P('uText.pas'), '--rule', 'hardcoded-string', '--enable', 'hardcoded-string', '--rules-dir', Rules]), 'hardcoded-string');
    S:= 'lines=' + TT3.Show(T);
    FRec.Add('s1 ReadBoolean keys silent', not TT3.Has(T, 11), S);  // dl:ok magic-literal@5c64 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('s2 WriteBoolean keys silent', not TT3.Has(T, 12), S);  // dl:ok magic-literal@64dd -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('s3 DbgLog text silent', not TT3.Has(T, 13), S);  // dl:ok magic-literal@c7c8 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('s4 Q.SQL.Add select-list silent', not TT3.Has(T, 14), S);  // dl:ok magic-literal@2e20 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('s5 select-list "x AS y" outside SQL.Add silent', not TT3.Has(T, 15), S);  // dl:ok magic-literal@ae25 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('s6 bind-parameter list silent', not TT3.Has(T, 16), S);  // dl:ok magic-literal@d96f -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('s7 sTmp := select-list silent', not TT3.Has(T, 17), S);  // dl:ok large-magic-number@2eca, magic-literal@2eca -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('s8 control: Q.Execute text fires', TT3.Has(T, 18), S);  // dl:ok large-magic-number@697d, magic-literal@697d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('s9 control: ShowMessage fires', TT3.Has(T, 19), S);  // dl:ok large-magic-number@ea92, magic-literal@ea92 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1FpWith2cTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1FpWith2cTest.T1FpWith2cCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpWith2cCheck', ['m1 hex $00FFFF80 silent', 'm2 15.9056225126211695515 (coefficient) silent', 'm3 ReadInteger(sec, key, 37) default silent',
    'm4 AddBtn(66, Set R, ...) row helper silent', 'm5 Lbl.Top := YIn + 13 (layout property) silent', 'm6 Width := 900 + 7 (layout property) silent',
    'm7 control: Rect(R, 77) fires', 'm8 control: Q * 0.375 fires', 'm9 control: Pad(R, 91) fires', 'm10 control: YIn := YIn + 29 fires',
    'm11 control: short hex $FF still fires (v161 FP-SCOPE)', 's1 ReadBoolean keys silent', 's2 WriteBoolean keys silent', 's3 DbgLog text silent',
    's4 Q.SQL.Add select-list silent', 's5 select-list "x AS y" outside SQL.Add silent', 's6 bind-parameter list silent', 's7 sTmp := select-list silent',
    's8 control: Q.Execute text fires', 's9 control: ShowMessage fires']);
  TDUnitX.RegisterTestFixture(TDLT3s1FpWith2cTest);

end.
