unit DLT.T3s2.T6aRenameElement;

/// <summary>Twin of run_v163_T6a_rename_element.ps1 (1.63 EXT-READERS T6a): rename's proof accepts `A[i].X` once the resolver binds an element receiver of an own generic class's default indexed property (L: TGList&lt;TFoo&gt;); `M[i].X` (TGList&lt;TBar&gt;) is substituted per site and `V[i].X` (Variant) stays refused receiver-untyped.</summary>
/// <remarks>Same 8 checks as the runner (I1, J1, PC, A1 x2, N1, N2, N3 -> 8 tests). Fixture tests\fixtures\v163\t6-rename-element is copied into a scratch folder and indexed with --library-db none; the plans are `rename --kind symbol --plan --json` of a SPAWNED engine. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_T6a_rename_element.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2T6aRenameElementTest = class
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
    procedure T1T6aCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.StrUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

type
  /// <summary>The uT6Use.pas part of one rename plan: edited lines and "line:kind" refusals.</summary>
  TPlan = record
    Ok: Boolean;
    Edits: TArray<Integer>;
    Refused: TArray<string>;
    function Text: string;
    function Refuses(pLine: Integer): Boolean;
  end;

function TPlan.Text: string;
begin
  Result:= 'edits=' + TT3.Show(Edits) + ' refused=' + string.Join(',', Refused);
end;

function TPlan.Refuses(pLine: Integer): Boolean;
begin
  Result:= False;
  for var R: string in Refused do
    if R.StartsWith(IntToStr(pLine) + ':') then
      Exit(True);
end;

/// <summary>Spawns the rename plan of one symbol and keeps what concerns uT6Use.pas.</summary>
function PlanRename(pFx: TC4Fx; const pDb, pQName: string): TPlan;
begin
  Result.Ok:= False;
  var R: TDLProcResult:= TT3.Go(pFx, ['rename', '--kind', 'symbol', '--name', pQName, '--to', 'Renamed', '--db', pDb, '--library-db', 'none', '--plan', '--json']);
  var J: TJSONValue:= TT3s2.Json(R.StdOut);
  try
    if J = nil then
      Exit;
    Result.Ok:= True;
    for var E: TJSONObject in C4Objs(J, 'edits') do
      if EndsText('uT6Use.pas', C4Str(E, 'file')) then
        Result.Edits:= Result.Edits + [C4Int(E, 'line')];
    for var E: TJSONObject in C4Objs(J, 'refusals') do
      if EndsText('uT6Use.pas', C4Str(E, 'file')) then
        Result.Refused:= Result.Refused + [C4Str(E, 'line') + ':' + C4Str(E, 'kind')];
  finally
    J.Free;
  end;
end;

procedure TDLT3s2T6aRenameElementTest.SetupFixture;  // dl:ok duplicate-code@ab67 -- REVIEWED 2026-12-05 DTEST3: each twin unit is one self-contained fixture transcribed check for check from its runner, and a lane edits only its own area folder (tests\dltester\README.md, Slicing); the repeated lines are the runners own scratch / index / lint sequence
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2t6a');
  try
    Fx.CopyFixture('tests\fixtures\v163\t6-rename-element', 'p');
    var Db: string:= Fx.P('p.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('p'), '--db', Db, '--library-db', 'none']);
    FRec.Add('I1 the fixture indexes', Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    var Foo: TPlan:= PlanRename(Fx, Db, 'uT6Types.TFoo.X');
    var Bar: TPlan:= PlanRename(Fx, Db, 'uT6Types.TBar.X');
    FRec.Add('J1 both plans parse as JSON', Foo.Ok and Bar.Ok, '');
    if Foo.Ok and Bar.Ok then
    begin
      FRec.Add('PC 21 F.X is an edit of TFoo.X', TT3.Has(Foo.Edits, 21), Foo.Text);  // dl:ok large-magic-number@387c, magic-literal@387c -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      FRec.Add('A1 17 L[i].X is an edit of TFoo.X', TT3.Has(Foo.Edits, 17), Foo.Text);  // dl:ok large-magic-number@90b2, magic-literal@90b2 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      FRec.Add('A1 17 L[i].X is not refused', not Foo.Refuses(17), Foo.Text);  // dl:ok large-magic-number@1037, magic-literal@1037 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      FRec.Add('N1 18 M[i].X is neither edit nor refusal of TFoo.X', not TT3.Has(Foo.Edits, 18) and not Foo.Refuses(18), Foo.Text);  // dl:ok large-magic-number@3dfd, magic-literal@3dfd -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      FRec.Add('N2 18 M[i].X is an edit of TBar.X, 17 is not', TT3.Has(Bar.Edits, 18) and not TT3.Has(Bar.Edits, 17), Bar.Text);  // dl:ok large-magic-number@f903, magic-literal@f903 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      FRec.Add('N3 19 V[i].X (Variant) stays refused receiver-untyped', MatchText('19:receiver-untyped', Foo.Refused), Foo.Text);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2T6aRenameElementTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2T6aRenameElementTest.T1T6aCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1T6aCheck', ['I1 the fixture indexes', 'J1 both plans parse as JSON', 'PC 21 F.X is an edit of TFoo.X', 'A1 17 L[i].X is an edit of TFoo.X',
    'A1 17 L[i].X is not refused', 'N1 18 M[i].X is neither edit nor refusal of TFoo.X', 'N2 18 M[i].X is an edit of TBar.X, 17 is not',
    'N3 19 V[i].X (Variant) stays refused receiver-untyped']);
  TDUnitX.RegisterTestFixture(TDLT3s2T6aRenameElementTest);

end.
