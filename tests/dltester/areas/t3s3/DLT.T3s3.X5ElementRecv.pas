unit DLT.T3s3.X5ElementRecv;

/// <summary>Twin of run_v163_X5_element_recv.ps1. 1.63 EXT163-RES row X5: a member access whose receiver is an ELEMENT (`A[i].X`). Array / open array / class with a default indexed property / `B.Items[i]` already bind to uElem.TFoo.X (the pins); the generic default property `L[i].X` with L: TGList<TFoo> now binds too; `V[i].X` with V: Variant stays unbound.</summary>
/// <remarks>Same 7 checks as the runner (positive control 53, pins 46 47 49 50, X5 48, negative 51 -> 7 tests). Fixture tests\fixtures\v163\x5-element-recv is copied into a scratch folder and indexed by a SPAWNED engine; the member-access refs come from `sql --json`. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X5_element_recv.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3X5ElementRecvTest = class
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
    procedure T1X5ElementRecvCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s3.Common,
  DLT.TwinKit;

/// <summary>The runner's At: the qualified name the one member-access ref of a line binds to, or "rows=N".</summary>
function AtLine(const pRows: TTwinRows; pLn: Integer): string;
begin
  Result:= TT3s3.At(pRows, ['ln', IntToStr(pLn)], ['qn']);
end;

procedure TDLT3s3X5ElementRecvTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3x5elementrecv');
  try
    var I: TT3Idx:= TT3s3.Idx(Fx, 'tests\fixtures\v163\x5-element-recv', 'x5');
    var R: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT r.start_line AS ln, s.qualified_name AS qn FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id ' +
      'WHERE r.name_text = ''X'' AND r.kind = ''member-access'' AND r.start_line > 45');
    FRec.Add('positive control 53 F.X', AtLine(R, 53) = 'uElem.TFoo.X', AtLine(R, 53));  // dl:ok large-magic-number@08c1, magic-literal@08c1 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    for var Ln: Integer in [46, 47, 49, 50] do  // dl:ok large-magic-number@cd77, magic-literal@cd77 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      FRec.Add('pin ' + IntToStr(Ln) + ' element receiver binds', AtLine(R, Ln) = 'uElem.TFoo.X', AtLine(R, Ln));
    FRec.Add('X5 48 L[i].X (TGList<TFoo> default property) binds', AtLine(R, 48) = 'uElem.TFoo.X', AtLine(R, 48));  // dl:ok large-magic-number@b584, magic-literal@b584 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('negative 51 V[i].X (Variant) stays unbound', AtLine(R, 51) = '', AtLine(R, 51));  // dl:ok large-magic-number@3fd7, magic-literal@3fd7 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3X5ElementRecvTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3X5ElementRecvTest.T1X5ElementRecvCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X5ElementRecvCheck', ['positive control 53 F.X', 'pin 46 element receiver binds', 'pin 47 element receiver binds',
    'pin 49 element receiver binds', 'pin 50 element receiver binds', 'X5 48 L[i].X (TGList<TFoo> default property) binds',
    'negative 51 V[i].X (Variant) stays unbound']);
  TDUnitX.RegisterTestFixture(TDLT3s3X5ElementRecvTest);

end.