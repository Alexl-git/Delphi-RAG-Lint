unit DLT.T4fs14.OverloadImplShape;

/// <summary>Twin of run_overload_impl_shape.ps1: an overload's implementation body is paired with ITS declaration when the two headers' texts differ (defaults only in the declaration, one implementation header wrapped over two lines, implementations in declaration order -- the order the name-order fallback gets wrong). Each of the four overloads must carry its own impl range, and the recursive Save call at line 36 must have an edge whose enclosing routine is the TObject overload.</summary>
/// <remarks>Twin of run_overload_impl_shape.ps1. 7 checks as the runner, same order and conditions; the last check is only reached when the line-36 edge exists in the runner (the twin records it as failed, detail "no edge", when it does not -- the runner has already failed on the check before). The runner's DlSqlite row reads are the engine's `sql --json` (TT3.Sql) on the scratch index. Every engine call is a spawned private engine. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_overload_impl_shape.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14OverloadImplShapeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1OverloadImplCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  RecursiveCallLine = 36;
  TObjectOverloadDecl = 13;
  FixtureBody = '''
unit uOvShape;

interface

type
  TA = class
  public
    function Calc(A, B: Integer; Scale: Integer = 1): Integer; overload;
    function Calc(const S: string; Trim: Boolean = True): Integer; overload;
  end;

procedure Save(aCfg: TA; const P, Q: string; aRep: Boolean = False); overload;
procedure Save(aList: TObject; P, Q: string; aRep: Boolean = False); overload;

implementation

function TA.Calc(A, B: Integer; Scale: Integer): Integer;
begin
  Result := (A + B) * Scale;
end;

function TA.Calc(const S: string;
  Trim: Boolean): Integer;
begin
  Result := Length(S);
end;

procedure Save(aCfg: TA; const P, Q: string; aRep: Boolean);
begin
  aCfg.Free;
end;

procedure Save(aList: TObject; P, Q: string;
  aRep: Boolean);
begin
  Save(aList, Q, P, aRep);
end;

end.
''';

function IsNum(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '^\d+$');
end;

procedure TDLT4fs14OverloadImplShapeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-ovshape');
  try
    Fx.Put('fx\uOvShape.pas', FixtureBody);
    var Dir: string:= Fx.P('fx');
    var Db: string:= TT4fDb.Guard(Fx.P('fx\fx.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', Db]);
    FRec.Add('index exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode) + '; ' + Idx.Both);

    var Impl: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      var D: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT name, start_line, impl_start_line, impl_end_line FROM symbols WHERE name IN (''Calc'', ''Save'') ORDER BY start_line');
      for var I: Integer:= 0 to D.Count - 1 do
        if IsNum(D.Cell(I, 'start_line')) and IsNum(D.Cell(I, 'impl_start_line')) and IsNum(D.Cell(I, 'impl_end_line')) then
          Impl.AddOrSetValue(D.Cell(I, 'name') + '@' + D.Cell(I, 'start_line'), D.Cell(I, 'impl_start_line') + '-' + D.Cell(I, 'impl_end_line'));
      var E: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT r.start_line AS rline, e.confidence AS conf, t.start_line AS tline, s.start_line AS eline FROM call_edges e ' +
        'JOIN refs r ON r.id = e.ref_id JOIN symbols t ON t.id = e.target_symbol_id LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE t.name = ''Save''');
      var Encl: Integer:= -1;
      for var I: Integer:= 0 to E.Count - 1 do
        if IsNum(E.Cell(I, 'rline')) and (E.Cell(I, 'conf') <> '') and IsNum(E.Cell(I, 'tline')) and IsNum(E.Cell(I, 'eline')) and (StrToInt(E.Cell(I, 'rline')) = RecursiveCallLine) then
        begin
          Encl:= StrToInt(E.Cell(I, 'eline'));
          Break;
        end;
      var Got: TFunc<string, string>:= function(pKey: string): string
        begin
          if not Impl.TryGetValue(pKey, Result) then Result:= '';
        end;
      FRec.Add('Calc(A, B: Integer; Scale = 1) gets its own body 17-20', Got('Calc@8') = '17-20', 'got=' + Got('Calc@8'));
      FRec.Add('Calc(const S; Trim = True) gets its own wrapped body 22-26', Got('Calc@9') = '22-26', 'got=' + Got('Calc@9'));
      FRec.Add('Save(aCfg: TA; ...) gets its own body 28-31', Got('Save@12') = '28-31', 'got=' + Got('Save@12'));
      FRec.Add('Save(aList: TObject; ...) gets its own wrapped body 33-37', Got('Save@13') = '33-37', 'got=' + Got('Save@13'));
      FRec.Add('the call at line 36 has an edge', Encl >= 0, 'edges=' + IntToStr(E.Count));
      FRec.Add('its enclosing routine is the TObject overload (decl 13)', Encl = TObjectOverloadDecl, if Encl < 0 then 'no edge' else 'got=' + IntToStr(Encl));
    finally
      Impl.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14OverloadImplShapeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14OverloadImplShapeTest.T1OverloadImplCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OverloadImplCheck', ['index exits 0', 'Calc(A, B: Integer; Scale = 1) gets its own body 17-20', 'Calc(const S; Trim = True) gets its own wrapped body 22-26',
    'Save(aCfg: TA; ...) gets its own body 28-31', 'Save(aList: TObject; ...) gets its own wrapped body 33-37', 'the call at line 36 has an edge',
    'its enclosing routine is the TObject overload (decl 13)']);
  TDUnitX.RegisterTestFixture(TDLT4fs14OverloadImplShapeTest);

end.
