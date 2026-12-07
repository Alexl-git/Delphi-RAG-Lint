unit DLT.T4gs2.UsesFixIncludeSkip;

/// <summary>Twin of run_uses_fix_include_skip.ps1 (N-06 T7): the uses editors never edit an entry that lives in a {$I} include -- uses-fix skips it with a `skipped:` line and JSON skipped_include[] and leaves the host and the include byte-identical under --apply (control: the inlined clause MOVES), find-unit refuses with uses-in-include (control: HostN computes an edit), create-enum-helper --tostring rtti reports uses_in_include (control: --tostring case builds).</summary>
/// <remarks>Same 11 checks as the runner (one test per Check line). Fixture tests\fixtures\includeuses is copied into the scratch folder; indexing passes --library-db none exactly as the runner does (the real library DB is never opened). The engine is SPAWNED (DLT.T3s1.Common). Category t4gs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_fix_include_skip.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs2')]
  TDLT4gs2UsesFixIncludeSkipTest = class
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
    procedure T1UsesFixIncludeSkipCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4gs1.Common;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

/// <summary>stdout and stderr merged (the runner's 2&gt;&amp;1 | Out-String).</summary>
function Both(pFx: TC4Fx; const pArgs: array of string; out pCode: Integer): string;
begin
  var R: TDLProcResult:= TT3.Go(pFx, pArgs);
  pCode:= R.ExitCode;
  Result:= R.Both;
end;

procedure TDLT4gs2UsesFixIncludeSkipTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4gs2incskip');
  try
    Fx.CopyFixture('tests\fixtures\includeuses', 'includeuses');
    var Iu: string:= Fx.P('includeuses');
    var Proj: string:= TPath.Combine(Iu, 'IncUsesX.dproj');
    var Rc: Integer;
    Both(Fx, ['index', '--project', Proj, '--db', Fx.Db, '--library-db', 'none'], Rc);

    var Hm: string:= TPath.Combine(Iu, 'HostM.pas');
    var Hmi: string:= TPath.Combine(Iu, 'HostM.Intf.inc');
    var T: string:= Both(Fx, ['uses-fix', Hm, '--project', Proj, '--db', Fx.Db, '--platform', 'win64'], Rc);
    FRec.Add('a: skipped: line names Leaf, the include line 2 and the {$I} at HostM.pas:9',
      T.Contains('skipped: Leaf -- used from include HostM.Intf.inc:2 ({$I} at HostM.pas:9); uses-fix edits only the unit''s own uses clause.'), T.Trim);
    FRec.Add('a: no MOVED line', not TT4g.Rx(T, 'MOVED'), '');
    var J: string:= Both(Fx, ['uses-fix', Hm, '--project', Proj, '--db', Fx.Db, '--platform', 'win64', '--format', 'json'], Rc);
    var Doc: TJSONValue:= nil;
    var B: Integer:= J.IndexOf('{');
    if B >= 0 then
      Doc:= TJSONObject.ParseJSONValue(J.Substring(B));
    try
      var Leaf: Integer:= 0;
      var Cnt: Integer:= -1;
      if Doc <> nil then
      begin
        Cnt:= Doc.GetValue<Integer>('skipped_include_count', -1);
        var Arr: TJSONValue:= Doc.FindValue('skipped_include');
        if Arr is TJSONArray then
          for var E: TJSONValue in TJSONArray(Arr) do
            if (E.GetValue<string>('unit', '') = 'Leaf') and (E.GetValue<Integer>('include_line', -1) = 2) and (E.GetValue<Integer>('host_line', -1) = 9) then  // dl:ok magic-literal@4689 -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
              Inc(Leaf);
      end;
      FRec.Add('a: JSON skipped_include has Leaf', (Doc <> nil) and (Leaf = 1), '');
      FRec.Add('a: JSON skipped_include_count 2 (Leaf and System.SysUtils, both in the include)', (Doc <> nil) and (Cnt = 2), 'got ' + IntToStr(Cnt));
    finally
      Doc.Free;
    end;
    var B1: TBytes:= TFile.ReadAllBytes(Hm);
    var B2: TBytes:= TFile.ReadAllBytes(Hmi);
    Both(Fx, ['uses-fix', Hm, '--project', Proj, '--db', Fx.Db, '--platform', 'win64', '--apply'], Rc);
    FRec.Add('a: --apply leaves HostM.pas and HostM.Intf.inc byte-identical',
      SameBytes(TFile.ReadAllBytes(Hm), B1) and SameBytes(TFile.ReadAllBytes(Hmi), B2), '');

    T:= Both(Fx, ['uses-fix', TPath.Combine(Iu, 'HostN.pas'), '--project', Proj, '--db', Fx.Db, '--platform', 'win64'], Rc);
    FRec.Add('b: CONTROL: uses-fix HostN.pas MOVES Leaf', TT4g.Rx(T, 'MOVED\s+Leaf'), T.Trim);

    T:= Both(Fx, ['find-unit', '--name', 'ValueI', '--in', TPath.Combine(Iu, 'HostL.pas'), '--db', Fx.Db], Rc);
    FRec.Add('c: find-unit into an include-only section refuses uses-in-include (exit 1)',
      (Rc = 1) and TT4g.Rx(T, 'No edit computed: refused: uses-in-include'), T.Trim);
    Both(Fx, ['find-unit', '--name', 'ValueI', '--in', TPath.Combine(Iu, 'HostN.pas'), '--db', Fx.Db], Rc);
    FRec.Add('c: CONTROL: find-unit --in HostN.pas computes an edit (exit 0)', Rc = 0, 'exit=' + IntToStr(Rc));

    T:= Both(Fx, ['create-enum-helper', '--qname', 'HostE.TColorE', '--tostring', 'rtti', '--json', '--db', Fx.Db], Rc);
    FRec.Add('d: create-enum-helper rtti -> uses_in_include', TT4g.Rx(T, 'uses_in_include'), T.Trim);
    T:= Both(Fx, ['create-enum-helper', '--qname', 'HostE.TColorE', '--tostring', 'case', '--json', '--db', Fx.Db], Rc);
    FRec.Add('d: CONTROL: --tostring case builds', TT4g.Rx(T, '"built"'), T.Substring(0, Min(300, T.Length)));  // dl:ok large-magic-number@7809, magic-literal@7809 -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
    FRec.Add('d: CONTROL: no edit lands on or before the {$I} line 13 in the implementation', not TT4g.Rx(T, '"line"\s*:\s*1[0-3]\b'), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4gs2UsesFixIncludeSkipTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs2UsesFixIncludeSkipTest.T1UsesFixIncludeSkipCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsesFixIncludeSkipCheck', [
    'a: skipped: line names Leaf, the include line 2 and the {$I} at HostM.pas:9',
    'a: no MOVED line', 'a: JSON skipped_include has Leaf',
    'a: JSON skipped_include_count 2 (Leaf and System.SysUtils, both in the include)',
    'a: --apply leaves HostM.pas and HostM.Intf.inc byte-identical',
    'b: CONTROL: uses-fix HostN.pas MOVES Leaf',
    'c: find-unit into an include-only section refuses uses-in-include (exit 1)',
    'c: CONTROL: find-unit --in HostN.pas computes an edit (exit 0)',
    'd: create-enum-helper rtti -> uses_in_include',
    'd: CONTROL: --tostring case builds',
    'd: CONTROL: no edit lands on or before the {$I} line 13 in the implementation']);
  TDUnitX.RegisterTestFixture(TDLT4gs2UsesFixIncludeSkipTest);

end.
