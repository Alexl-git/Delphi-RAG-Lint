unit DLT.V314flow.ConstantSizes;

/// <summary>2.14 FLOW314. font-too-small-to-read follows a font size in code that is a constant or a sum of constants, also from
/// a unit that sets no font itself, and a form whose own font code sets is no longer judged by its form file.</summary>
/// <remarks>RED on the base: the rows Hit.. in code and the two forms. Silent: a variable, member or property of that name, two
/// units that disagree, a constant that code changes, a size with a variable in it. Category v314flow.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Font sizes from constants.</summary>
  [TestFixture]
  [Category('v314flow')]
  TDLTV314flowConstantSizesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V314flowSizeCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Paths;

const
  FIXTURE = 'tests\dltester\areas\v314flow\fixture\sizes';
  RULE = 'font-too-small-to-read';
  HITS: array[0..5] of string = ('HitConst', 'HitSum', 'HitUnit', 'HitHeight', 'HitWith', 'HitLocal');
  SILENT: array[0..8] of string = ('OkBig', 'OkForeign', 'OkTwice', 'OkTyped', 'OkScaled', 'OkReal', 'OkInline', 'OkMember', 'OkProperty');

procedure TDLTV314flowConstantSizesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v314sizes');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do TFile.Copy(F, Fx.P('src\' + ExtractFileName(F)));
    var Db: string:= Fx.P('sizes.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--library-db', 'none']);
    FRec.Add('keep_index', R.Code = 0, R.Out);
    R:= Fx.Run(['lint-all', '--quiet', '--db', Db, '--rule', RULE, '--enable', RULE, '--library-db', 'none']);
    var Text: string:= R.Out;
    for var Name: string in HITS do FRec.Add(Name, C4Rx(Text, 'uForm\.pas.*The code gives ' + Name + ' the font Calibri in 7 pt: its small letters are 4 pixels'), Text);
    for var Name: string in SILENT do FRec.Add('keep_' + Name, not C4Rx(Text, 'gives ' + Name + ' '), Text);
    FRec.Add('keep_plain', C4Rx(Text, 'uPlain\.dfm.*HitPlain'), Text);
    FRec.Add('whole_form', not C4Rx(Text, 'OkWhole'), Text);
    FRec.Add('scaled_form', not C4Rx(Text, 'OkScaledToo'), Text);
    FRec.Add('origin', C4Rx(Text, 'gives HitConst .*The size is SMALL_SIZE = 7 \(uSizeConsts\.pas, line 9\)\.'), Text);
    FRec.Add('origin_sum', C4Rx(Text, 'gives HitSum .*The size is BASE_SIZE - 2, with BASE_SIZE = 9 \(uSizeConsts\.pas, line 10\)\.'), Text);
    { Form Check runs the rule by itself }
    R:= Fx.Run(['form-check', '--db', Db, '--library-db', 'none']);
    FRec.Add('form_check', C4Rx(R.Out, 'gives HitConst the font Calibri in 7 pt'), R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV314flowConstantSizesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV314flowConstantSizesTest.V314flowSizeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['keep_index', 'keep_plain', 'whole_form', 'scaled_form', 'origin', 'origin_sum', 'form_check'];
  for var Name: string in HITS do Result:= Result + [Name];
  for var Name: string in SILENT do Result:= Result + ['keep_' + Name];
end;

initialization
  TC4Registry.Add('V314flowSizeCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV314flowConstantSizesTest);

end.
