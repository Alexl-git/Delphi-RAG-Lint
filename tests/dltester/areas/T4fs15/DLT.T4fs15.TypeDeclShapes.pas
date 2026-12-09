unit DLT.T4fs15.TypeDeclShapes;

/// <summary>Twin of run_type_decl_shapes.ps1: EVERY named type declaration produces a row -- the plain alias (`TAliasStr = string`), the strong alias (`TStrongStr = type string`), a subrange, an array and a set type all answer `query --name` with match_kind exact and their target text in `signature`; the fixture indexes exactly 13 symbols (9 kind=type, 1 kind=enum).</summary>
/// <remarks>Twin of run_type_decl_shapes.ps1, 26 checks 1:1: `index exits 0`, `* is indexed` x10, `* carries its target text` x9 (every type but TEnum), the plain / strong pair (2) and the three counts. Check ids are the runner labels with the type name in place of the *. Spawned private engine on a scratch DB under the DLT run root; `query --name X --json` reads stdout only (the runner dropped stderr). The runner's -ceq (case-sensitive) comparisons stay case-sensitive. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_type_decl_shapes.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15TypeDeclShapesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15TypeDeclShapesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4ds1.Common;

const
  Fixture = 'unit ShapeKit;'#10#10'interface'#10#10'type'#10'  TAliasIdent   = Integer;'#10'  TAliasStr     = string;'#10'  TAliasBool    = Boolean;'#10 +
    '  TAliasPointer = Pointer;'#10'  TStrongStr    = type string;'#10'  TStrongInt    = type Integer;'#10'  TRange        = 1..10;'#10 +
    '  TEnum         = (eA, eB);'#10'  TArr          = array[0..3] of Byte;'#10'  TSetOf        = set of Byte;'#10#10'implementation'#10#10'end.'#10;
  IdIndex = 'index exits 0';
  IdPair = 'BOTH `= string` and `= type string` index';
  IdSame = 'both resolve to the same target text';
  IdTotal = 'the fixture indexes exactly 13 symbols';
  IdKindType = '9 declarations carry kind=type';
  IdKindEnum = 'TEnum keeps its own kind=enum';
  NullSig = #0'null';
  Names: array[0..9] of string = ('TAliasIdent', 'TAliasStr', 'TAliasBool', 'TAliasPointer', 'TStrongStr', 'TStrongInt', 'TRange', 'TEnum', 'TArr', 'TSetOf');
  Targets: array[0..9] of string = ('Integer', 'string', 'Boolean', 'Pointer', 'string', 'Integer', '1..10', #0'none', 'array[0..3] of Byte', 'set of Byte');

type
  TRow = record
    Found: Boolean;
    Sig: string;
  end;

function RowOf(pFx: TC4Fx; const pDb, pName: string): TRow;
begin
  Result.Found:= False;
  Result.Sig:= NullSig;
  var R: TDLProcResult:= TT3.Go(pFx, ['query', '--name', pName, '--db', pDb, '--json']);
  var Txt: string:= '';
  for var L: string in R.StdOut.Replace(#13#10, #10).Split([#10]) do
    if not TRegEx.IsMatch(L, 'loaded defaults', [roIgnoreCase]) then
      Txt:= Txt + (if Txt = '' then '' else #10) + L;
  Txt:= Txt.Trim;
  if not Txt.StartsWith('[') then Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt);
  try
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
      begin
        var Nm: TJSONValue:= TJSONObject(E).GetValue('name');
        var Mk: TJSONValue:= TJSONObject(E).GetValue('match_kind');
        if (Nm <> nil) and (Nm.Value = pName) and (Mk <> nil) and SameText(Mk.Value, 'exact') then
        begin
          Result.Found:= True;
          var Sg: TJSONValue:= TJSONObject(E).GetValue('signature');
          if (Sg <> nil) and (Sg is not TJSONNull) then Result.Sig:= Sg.Value;
          Exit;
        end;
      end;
  finally
    J.Free;
  end;
end;

procedure TDLT4fs15TypeDeclShapesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-tds');
  try
    Fx.Put('fixture\ShapeKit.pas', Fixture);
    var Db: string:= TT4fDb.Guard(Fx.P('shapes.sqlite'));
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add(IdIndex, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode) + '; ' + Ix.Both);
    for var I: Integer:= 0 to High(Names) do
    begin
      var R: TRow:= RowOf(Fx, Db, Names[I]);
      FRec.Add(Names[I] + ' is indexed', R.Found);
      if R.Found and (Targets[I] <> #0'none') then
        FRec.Add(Names[I] + ' carries its target text', R.Sig = Targets[I], 'signature=''' + R.Sig + ''' expected=''' + Targets[I] + '''');
    end;
    var Plain: TRow:= RowOf(Fx, Db, 'TAliasStr');
    var Strong: TRow:= RowOf(Fx, Db, 'TStrongStr');
    FRec.Add(IdPair, Plain.Found and Strong.Found, 'plain=' + BoolToStr(Plain.Found, True) + ' strong=' + BoolToStr(Strong.Found, True));
    if Plain.Found and Strong.Found then
      FRec.Add(IdSame, Plain.Sig = Strong.Sig, 'plain=''' + Plain.Sig + ''' strong=''' + Strong.Sig + '''');
    var Total: string:= TT4.One(Fx, Db, 'SELECT COUNT(*) FROM symbols');
    FRec.Add(IdTotal, Total = '13', 'got ' + Total);
    var TypeRows: string:= TT4.One(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE kind=''type''');
    FRec.Add(IdKindType, TypeRows = '9', 'got ' + TypeRows);
    var EnumRows: string:= TT4.One(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE kind=''enum''');
    FRec.Add(IdKindEnum, EnumRows = '1', 'got ' + EnumRows);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15TypeDeclShapesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15TypeDeclShapesTest.T1S15TypeDeclShapesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= [IdIndex];
  for var I: Integer:= 0 to High(Names) do
  begin
    Result:= Result + [Names[I] + ' is indexed'];
    if Targets[I] <> #0'none' then Result:= Result + [Names[I] + ' carries its target text'];
  end;
  Result:= Result + [IdPair, IdSame, IdTotal, IdKindType, IdKindEnum];
end;

initialization
  TC4Registry.Add('T1S15TypeDeclShapesCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs15TypeDeclShapesTest);

end.
