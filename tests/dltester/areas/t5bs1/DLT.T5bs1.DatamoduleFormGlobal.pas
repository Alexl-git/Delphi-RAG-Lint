unit DLT.T5bs1.DatamoduleFormGlobal;
// positive-control: datamodule-form-global

/// <summary>Twin of tests\lint-project\datamodule-form-global\run_datamodule_form_global.ps1: the datamodule-form-global project rule fires on exactly the TRIGGER lines of a TDataModule unit (one per unit and variable, at the first reference), ships ON in a plain lint-all, needs the TDataModule ancestry (silent when the class stops descending from it) and needs the library index for a form on a library base class.</summary>
/// <remarks>7 Checks -> 7 tests. Fixtures are copied to scratch folders (src, libsrc); the runner's rewrite of class(TDataModule) happens on the scratch copy and the project is re-indexed. Spawned engine; the library DB is a fixture-built one-unit index (tests\lint-project\datamodule-form-global\lib), never the platform library. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_datamodule_form_global.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1DatamoduleFormGlobalTest = class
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
    procedure T1DatamoduleFormGlobalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'datamodule-form-global';
  ID1 = 'RUN 1 exactly the TRIGGER lines fire in the data module';
  ID2 = 'RUN 1 nothing fires outside the data module (CONTROL-NOTMODULE)';
  ID3 = 'RUN 1 the message counts both references of MainForm';
  ID4 = 'RUN 2 plain lint-all: the rule ships ON (1.52) and fires the RUN 1 lines';
  ID5 = 'RUN 4 with the library: the form on a library base class fires';
  ID6 = 'RUN 1 without the library: that form is unknown and silent';
  ID7 = 'RUN 3 no TDataModule in the unit: the same reads are silent';

procedure TDLT5bs1DatamoduleFormGlobalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1dmfg');
  try
    TT5.Stage(Fx, 'tests\lint-project\datamodule-form-global', 'src');
    var Db: string:= Fx.P('dmfg.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Txt: string:= Fx.Text('src\uDmfModule.pas');
    var Hits: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', RULE]), RULE);
    var InModule: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in Hits do
      if SameText(F.FileName, 'uDmfModule.pas') then
        InModule:= InModule + [F];
    var Lines: TArray<Integer>:= TT5.LinesOf(InModule, RULE);
    var Want: TArray<Integer>:= TT5.Cat([TT5.OneLine(Txt, '// TRIGGER-MAIN')], [TT5.OneLine(Txt, '// TRIGGER-PLAIN')]);
    FRec.Add(ID1, TT5.Same(Lines, Want), 'got [' + TT5.J(Lines) + '] want [' + TT5.J(Want) + ']');
    FRec.Add(ID2, Length(Hits) = Length(InModule), IntToStr(Length(Hits)) + ' total');
    var Two: Integer:= 0;
    for var F: TTwinFind in InModule do
      if F.Msg.Contains('MainForm') and C4Rx(F.Msg, '\b2 time') then
        Inc(Two);
    FRec.Add(ID3, Two = 1);
    var On: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db]), RULE);
    var OnLines: TArray<Integer>:= nil;
    for var F: TTwinFind in On do
      if SameText(F.FileName, 'uDmfModule.pas') then
        OnLines:= OnLines + [F.Line];
    OnLines:= TT5.Cat(OnLines, nil);
    FRec.Add(ID4, (Length(On) = Length(Hits)) and TT5.Same(OnLines, Lines), IntToStr(Length(On)) + ' finding(s) [' + TT5.J(OnLines) + ']');
    TT5.Stage(Fx, 'tests\lint-project\datamodule-form-global\lib', 'libsrc');
    var LibDb: string:= Fx.P('library-dmfg.sqlite');
    TT3.Go(Fx, ['index', Fx.P('libsrc'), '--db', LibDb]);
    var WithLib: TArray<Integer>:= TT5.LinesOf(TT3.Finds(Fx, ['lint-all', '--db', Db, '--db', LibDb, '--rule', RULE]), RULE);
    var LibLine: Integer:= TT5.OneLine(Txt, '// TRIGGER-LIB');
    FRec.Add(ID5, TT5.Has(WithLib, LibLine), 'got [' + TT5.J(WithLib) + '] want ' + IntToStr(LibLine));
    FRec.Add(ID6, not TT5.Has(Lines, LibLine));
    Fx.Put('src\uDmfModule.pas', Txt.Replace('class(TDataModule)', 'class(TObject)'));
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Gone: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', RULE]), RULE);
    FRec.Add(ID7, Length(Gone) = 0, IntToStr(Length(Gone)) + ' finding(s)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1DatamoduleFormGlobalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1DatamoduleFormGlobalTest.T1DatamoduleFormGlobalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DatamoduleFormGlobalCheck', [ID1, ID2, ID3, ID4, ID5, ID6, ID7]);
  TDUnitX.RegisterTestFixture(TDLT5bs1DatamoduleFormGlobalTest);

end.
