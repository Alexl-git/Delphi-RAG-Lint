unit DLT.T4fs17.IsTypeUseGuard;

/// <summary>Twin of run_is_type_use_guard.ps1 (149 INT, GA E1): the right of `is` emits type_use refs when grammar v1.4.5 spells it as a TYPE node (typerefDot / typerefTpl). T1 / T2: L59 and L98 `pObj is TList&lt;Integer&gt;` emit Integer; T3: L53 `is System.Classes.TComponent` emits exactly one type_use naming TComponent; T4: L59 emits TList exactly once; P1: the fixture has type_use refs at all (positive control).</summary>
/// <remarks>Twin of run_is_type_use_guard.ps1; 5 checks as the runner (1:1, same labels, same conditions). The runner never starts node; the "node" tag of the slice was a keyword hit. The fixture tests\fixtures\grammar-shape-audit is indexed read-only into a scratch DB (TT4fDb.Guard); the type_use rows come from `sql --json` as in the runner. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_is_type_use_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17IsTypeUseGuardTest = class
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
    procedure T1S17IsTypeUseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  LineGeneric = 59;
  LineGenericTwo = 98;
  LineDotted = 53;

function HasName(const pNames: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var N: string in pNames do
    if SameText(N, pName) then
      Exit(True);
end;

function Joined(const pNames: TArray<string>): string;
begin
  Result:= string.Join(',', pNames);
end;

procedure TDLT4fs17IsTypeUseGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-istypeuse');
  try
    var Db: string:= TT4fDb.Guard(Fx.P('g.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', TDLPaths.Repo('tests\fixtures\grammar-shape-audit'), '--db', Db]);
    Assert.AreEqual(0, Idx.ExitCode, 'FATAL: index exit ' + IntToStr(Idx.ExitCode) + ': ' + Idx.Both);
    var Names: TFunc<Integer, TArray<string>>:= function(pLine: Integer): TArray<string>
      begin
        var Q: string:= 'select r.name_text from refs r join files f on f.id = r.file_id where r.kind = ''type_use'' and f.path like ''%GA_IsType.pas'' and r.start_line = ' + IntToStr(pLine);
        Result:= nil;
        for var Row: TArray<string> in TT3.Sql(Fx, Db, Q).Rows do
          Result:= Result + [Row[0]];
      end;
    var L59: TArray<string>:= Names(LineGeneric);
    var L98: TArray<string>:= Names(LineGenericTwo);
    var L53: TArray<string>:= Names(LineDotted);
    FRec.Add('T1 L59 is TList<Integer> emits Integer', HasName(L59, 'Integer'), Joined(L59));
    FRec.Add('T2 L98 is TList<Integer> emits Integer', HasName(L98, 'Integer'), Joined(L98));
    var Dotted: Integer:= 0;
    for var N: string in L53 do
      if TRegEx.IsMatch(N, 'TComponent$', [roIgnoreCase]) then
        Inc(Dotted);
    FRec.Add('T3 L53 is System.Classes.TComponent emits exactly one type_use (dotted form in, 150 EX3)', Dotted = 1, Joined(L53));
    var Lists: Integer:= 0;
    for var N: string in L59 do
      if SameText(N, 'TList') then
        Inc(Lists);
    FRec.Add('T4 L59 emits TList exactly once', Lists = 1, Joined(L59));
    var Cnt: TTwinRows:= TT3.Sql(Fx, Db, 'select count(*) from refs r join files f on f.id = r.file_id where r.kind = ''type_use'' and f.path like ''%GA_IsType.pas''');
    FRec.Add('P1 GA_IsType.pas has type_use refs at all (positive control)', (Cnt.Count > 0) and (StrToIntDef(Cnt.Rows[0][0], 0) > 0), 'rows=' + IntToStr(Cnt.Count));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17IsTypeUseGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17IsTypeUseGuardTest.T1S17IsTypeUseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17IsTypeUseCheck', ['T1 L59 is TList<Integer> emits Integer', 'T2 L98 is TList<Integer> emits Integer',
    'T3 L53 is System.Classes.TComponent emits exactly one type_use (dotted form in, 150 EX3)', 'T4 L59 emits TList exactly once',
    'P1 GA_IsType.pas has type_use refs at all (positive control)']);
  TDUnitX.RegisterTestFixture(TDLT4fs17IsTypeUseGuardTest);

end.
