unit DLT.T4ds5.UnusedUnitInlineMethods;

/// <summary>Twin of run_unused_unit_inline_methods.ps1: an inline callee keeps its unit: GridU, reached only through the call I.Gray.At(1) of an inline record method, is not reported by unused-unit-in-uses, while GridU reached only through the non-inline Plain member is still reported (positive control); the index records directives=inline for TByteGrid.At.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner Check names). Spawned engine; stdout only (the runner dropped stderr); fixture written in Delphi. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_unit_inline_methods.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnusedUnitInlineMethodsTest = class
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
    procedure T1UnusedUnitInlineMethodsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.IOUtils,
  DLT.T3s1.Common;

const
  IDS: array[0..3] of string = (
    'fixture indexed',
    'premise: TByteGrid.At carries directives=inline',
    'UseInline: GridU is NOT reported',
    'UsePlain: GridU IS still reported');


procedure TDLT4ds5UnusedUnitInlineMethodsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unusedunitin');
  try
    TT5.Put(Fx, 'src\GridU.pas', TT5.Src(['unit GridU;', '', 'interface', '', 'type', '  TByteGrid = record', '    Data: TArray<Byte>;',
      '    function At(X: Integer): Byte; inline;', '    function Plain(X: Integer): Byte;', '  end;', '', 'implementation', '',
      'function TByteGrid.At(X: Integer): Byte;', 'begin', '  Result:= Data[X];', 'end;', '',
      'function TByteGrid.Plain(X: Integer): Byte;', 'begin', '  Result:= Data[X];', 'end;', '', 'end.']));
    TT5.Put(Fx, 'src\ImgU.pas', TT5.Src(['unit ImgU;', '', 'interface', '', 'uses GridU;', '', 'type', '  TPageImage = record',
      '    Gray: TByteGrid;', '  end;', '', 'implementation', '', 'end.']));
    TT5.Put(Fx, 'src\UseInline.pas', TT5.Src(['unit UseInline;', '', 'interface', '', 'uses ImgU, GridU;', '',
      'function Px(const I: TPageImage): Byte;', '', 'implementation', '', 'function Px(const I: TPageImage): Byte;', 'begin',
      '  Result:= I.Gray.At(1);', 'end;', '', 'end.']));
    TT5.Put(Fx, 'src\UsePlain.pas', TT5.Src(['unit UsePlain;', '', 'interface', '', 'uses ImgU, GridU;', '',
      'function Px2(const I: TPageImage): Byte;', '', 'implementation', '', 'function Px2(const I: TPageImage): Byte;', 'begin',
      '  Result:= I.Gray.Plain(1);', 'end;', '', 'end.']));
    var Db: string:= Fx.P('inl.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add(IDS[0], TFile.Exists(Db), Db);
    var Dir: string:= TT3.Go(Fx, ['sql', '--query', 'select directives from symbols where qualified_name=''GridU.TByteGrid.At''', '--db', Db, '--json']).StdOut;
    FRec.Add(IDS[1], TT5.Rx(Dir, '"inline"'), Dir);
    var Out1: string:= TT3.Go(Fx, ['lint-all', '--output', Fx.P('lintall.txt'), '--db', Db, '--rule', 'unused-unit-in-uses']).StdOut;
    var Inl: TArray<string>:= nil;
    var Pln: TArray<string>:= nil;
    for var L: string in Out1.Replace(#13#10, #10).Split([#10]) do
      if TT5.Rx(L, 'unused-unit-in-uses: Unit ''GridU''') then
      begin
        if TT5.Rx(L, 'UseInline\.pas:') then
          Inl:= Inl + [L];
        if TT5.Rx(L, 'UsePlain\.pas:') then
          Pln:= Pln + [L];
      end;
    FRec.Add(IDS[2], Length(Inl) = 0, TT5.Bar(Inl));
    FRec.Add(IDS[3], Length(Pln) = 1, 'rows=' + IntToStr(Length(Pln)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnusedUnitInlineMethodsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnusedUnitInlineMethodsTest.T1UnusedUnitInlineMethodsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedUnitInlineMethodsCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnusedUnitInlineMethodsTest);

end.