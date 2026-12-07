unit DLT.T4as4.UbaClassLocalDerefWrite;

/// <summary>Twin of run_uba_class_local_deref_write.ps1: a field write through a never-assigned CLASS local (`Obj.K := 1`) is a use before assignment; a record local, an assigned-first local, fields, Self and an unresolvable type stay silent.</summary>
/// <remarks>Same 11 checks as the runner: one spawned `index` of the fixture folder and one spawned `lint-all --rule used-before-assignment --json`, severities read per start line. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uba_class_local_deref_write.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4UbaClassLocalDerefWriteTest = class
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
    procedure T4DerefWriteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.TwinKit,
  DLT.T4as1.Common,
  DLT.T4as4.Common,
  DLT.T4as4.Fixtures;

procedure TDLT4as4UbaClassLocalDerefWriteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4deref');
  try
    var Src: string:= TT44Fix.UbaClassLocalDerefWrite1;
    Fx.Put('proj\UbaClassCases.pas', Src);
    var Lw: Integer:= TT44.LineEq(Src, 'Obj.K := 1;');
    var Lr: Integer:= TT44.LineEq(Src, 'N := ObjR.K;');
    var Lrec: Integer:= TT44.LineEq(Src, 'R.K := 2;');
    var La: Integer:= TT44.LineEq(Src, 'ObjA.K := 3;');
    var Lf: Integer:= TT44.LineEq(Src, 'K := 4;');
    var Ls: Integer:= TT44.LineEq(Src, 'Self.K := 5;');
    var Lo: Integer:= TT44.LineEq(Src, 'FObj.K := 6;');
    var Lu: Integer:= TT44.LineEq(Src, 'U.K := 7;');
    var Lm: Integer:= TT44.LineEq(Src, 'ObjM.K := 8;');
    FRec.Add('all fixture statements located', (Lw > 0) and (Lr > 0) and (Lrec > 0) and (La > 0) and (Lf > 0) and (Ls > 0) and (Lo > 0) and (Lu > 0) and (Lm > 0), '');  // dl:ok boolean-expression-complexity@4bed -- REVIEWED 2026-12-07 DTEST4A: one expectation transcribed from the runner check; splitting it would hide which clause failed
    var Idx: TDLProcResult:= TT4.Go(Fx, ['index', Fx.P('proj'), '--db', Fx.Db]);
    FRec.Add('index built', TFile.Exists(Fx.Db), Idx.Both);
    var Sev: TDictionary<Integer, string>:= TDictionary<Integer, string>.Create;
    try
      for var F: TTwinFind in TT4.Finds(Fx, ['lint-all', '--db', Fx.Db, '--rule', 'used-before-assignment']) do
        if F.Rule = 'used-before-assignment' then
          Sev.AddOrSetValue(F.Line, F.Severity);
      var Got: string:= '';
      FRec.Add('positive control: rhs read N := ObjR.K fires', Sev.ContainsKey(Lr), '');
      Sev.TryGetValue(Lw, Got);
      FRec.Add('Obj.K := 1 on an unassigned class local fires as error', Got = 'error', 'got ''' + Got + '''');
      Got:= '';
      Sev.TryGetValue(Lm, Got);
      FRec.Add('ObjM.K := 8 assigned on one branch fires as warning', Got = 'warning', 'got ''' + Got + '''');
      FRec.Add('record local R.K := 2 is silent', not Sev.ContainsKey(Lrec), '');
      FRec.Add('assigned-first ObjA.K := 3 is silent', not Sev.ContainsKey(La), '');
      FRec.Add('field K := 4 is silent', not Sev.ContainsKey(Lf), '');
      FRec.Add('Self.K := 5 is silent', not Sev.ContainsKey(Ls), '');
      FRec.Add('field FObj.K := 6 is silent', not Sev.ContainsKey(Lo), '');
      FRec.Add('unresolvable type U.K := 7 is silent -- decision', not Sev.ContainsKey(Lu), '');
    finally
      Sev.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4UbaClassLocalDerefWriteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4UbaClassLocalDerefWriteTest.T4DerefWriteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4DerefWriteCheck', ['all fixture statements located', 'index built', 'positive control: rhs read N := ObjR.K fires',
    'Obj.K := 1 on an unassigned class local fires as error', 'ObjM.K := 8 assigned on one branch fires as warning', 'record local R.K := 2 is silent',
    'assigned-first ObjA.K := 3 is silent', 'field K := 4 is silent', 'Self.K := 5 is silent', 'field FObj.K := 6 is silent',
    'unresolvable type U.K := 7 is silent -- decision']);
  TDUnitX.RegisterTestFixture(TDLT4as4UbaClassLocalDerefWriteTest);

end.
