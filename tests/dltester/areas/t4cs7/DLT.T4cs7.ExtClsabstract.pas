unit DLT.T4cs7.ExtClsabstract;

/// <summary>Twin of run_v168_EXT_CLSABSTRACT.ps1 (EXT168-CLSABSTRACT): `class abstract(...)` stores 'abstract' in symbols.directives the way `class sealed(...)` stores 'sealed'. Fixture tests\fixtures\v168\clsabstract (TAbs abstract, TSeal sealed, TPlain plain); P = positive controls, X = the extraction contract.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1. Spawned engine: index, then `sql --json`. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_EXT_CLSABSTRACT.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7ExtClsabstractTest = class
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
    procedure T4cs7ClsabstractCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T4cs7.Common;

const
  ID_IX = 'index built';
  ID_INS = 'instrument: 3 class rows read back';
  ID_P1 = 'P1 TSeal directives contain sealed';
  ID_P2 = 'P2 TPlain has no class directive';
  ID_P3 = 'P3 TAbs is not sealed';
  ID_X1 = 'X1 TAbs directives contain abstract';

procedure TDLT4cs7ExtClsabstractTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7clsabs');
  try
    var Log: string;
    FRec.Add(ID_IX, S7IndexFixture(Fx, 'tests\fixtures\v168\clsabstract', Log), Log);
    var Cls: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      var Rows: TTwinRows:= S7Sql(Fx, 'SELECT qualified_name AS q, COALESCE(directives, '''') AS dir FROM symbols WHERE kind = ''class''');
      for var I: Integer:= 0 to Rows.Count - 1 do
        Cls.AddOrSetValue(Rows.Cell(I, 'q'), Rows.Cell(I, 'dir'));
      FRec.Add(ID_INS, Cls.Count = 3, 'got ' + IntToStr(Cls.Count));  // dl:ok magic-literal@75d0 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      var Dirs: TFunc<string, TArray<string>>:=
        function(pQ: string): TArray<string>
        begin
          var Dir: string;
          Result:= ['<no row>'];
          if Cls.TryGetValue(pQ, Dir) then
            Result:= S7Words(Dir);
        end;
      var Show: TFunc<string, string>:=
        function(pQ: string): string
        begin
          Result:= pQ + '=' + string.Join(' ', Dirs(pQ));
        end;
      FRec.Add(ID_P1, S7HasWord(Dirs('uAbs.TSeal'), 'sealed'), Show('uAbs.TSeal'));
      FRec.Add(ID_P2, Length(Dirs('uAbs.TPlain')) = 0, Show('uAbs.TPlain'));
      FRec.Add(ID_P3, not S7HasWord(Dirs('uAbs.TAbs'), 'sealed'), Show('uAbs.TAbs'));
      FRec.Add(ID_X1, S7HasWord(Dirs('uAbs.TAbs'), 'abstract'), Show('uAbs.TAbs'));
    finally
      Cls.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7ExtClsabstractTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7ExtClsabstractTest.T4cs7ClsabstractCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7ClsabstractCheck', [ID_IX, ID_INS, ID_P1, ID_P2, ID_P3, ID_X1]);
  TDUnitX.RegisterTestFixture(TDLT4cs7ExtClsabstractTest);

end.
