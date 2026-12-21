unit DLT.T2i1.Sql;

/// <summary>sql-param-mismatch, query-in-loop (ON by default) and the ParamByName part of field-by-name-in-loop (ON by default since 1.68, threshold 0 switches it off) fire on exactly the "// FIRE rule" lines of tests\fixtures\v154\SQL; a file the index does not know is judged for its local cases only; form datasets need the index.</summary>
/// <remarks>Twin of tests\autotest\run_v154_SQL.ps1. The per-line "fires" checks of the runner are folded into one check per rule, so 3 x 3 + 1 + 2 + 5 = 17 tests stand for the runner's Check lines. The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v154_SQL.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1SqlTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FDb: string;
    procedure CompareRule(const pRule, pCfg: string);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure I1SqlCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2i1.Common;

const
  ParamRule = 'sql-param-mismatch';
  LoopRule = 'query-in-loop';
  FieldRule = 'field-by-name-in-loop';
  LocalCases = 5;
  FormCases = 2;

procedure TDLT2i1SqlTest.CompareRule(const pRule, pCfg: string);
begin
  var Want: TArray<string>:= TT2i.Wanted(FFx.P('src'), pRule);
  var Got: TArray<string>:= TT2i.Found(FFx, ['lint-all', '--db', FDb, '--config', pCfg, '--rule', pRule]);
  FRec.Add(pRule + ':n', Length(Want) > 0, pRule + ' has no firing controls');
  var Missed: TArray<string>:= TT2i.Minus(Want, Got);
  FRec.Add(pRule + ':fires', Length(Missed) = 0, 'does not fire: ' + TT2i.Join(Missed));
  var Extra: TArray<string>:= TT2i.Minus(Got, Want);
  FRec.Add(pRule + ':silent', Length(Extra) = 0, pRule + ' fires elsewhere: ' + TT2i.Join(Extra));
end;

procedure TDLT2i1SqlTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2isql');
  try
    FFx.CopyFixture('tests\fixtures\v154\SQL', 'src');
    var Src: string:= FFx.P('src');
    FDb:= FFx.P('p.sqlite');
    var OffCfg: string:= FFx.P('off.json');
    var OnCfg: string:= FFx.P('on.json');
    FFx.Put('off.json', '{}');
    FFx.Put('on.json', '{"thresholds":{"field-by-name-in-loop.param_by_name":1}}');
    // 1.68 SCAGAPS: the ParamByName part is ON by default; threshold 0 switches it off
    var ZeroCfg: string:= FFx.P('zero.json');
    FFx.Put('zero.json', '{"thresholds":{"field-by-name-in-loop.param_by_name":0}}');
    FFx.Index(Src, FDb);
    CompareRule(ParamRule, OffCfg);
    CompareRule(LoopRule, OffCfg);
    CompareRule(FieldRule, OffCfg)  { 1.68 SCAGAPS: default config = ParamByName part ON };
    var Def: TArray<string>:= TT2i.Found(FFx, ['lint-all', '--db', FDb, '--config', OffCfg]);
    var WantQ: TArray<string>:= TT2i.Wanted(Src, LoopRule);
    var GotQ: TArray<string>:= TT2i.OfRule(Def, LoopRule);
    FRec.Add('default', (Length(WantQ) > 0) and (Length(TT2i.Minus(WantQ, GotQ)) = 0), 'query-in-loop is not ON by default: want ' + IntToStr(Length(WantQ)) + ' got ' + IntToStr(Length(GotQ)));
    var Off: TArray<string>:= TT2i.Found(FFx, ['lint-all', '--db', FDb, '--config', ZeroCfg, '--rule', FieldRule]);
    FRec.Add('opt-off', (Length(Off) = 1) and Off[0].StartsWith('ArrayDml.pas:30 ', True), 'ParamByName part is not off with threshold 0: ' + TT2i.Join(Off));
    var On: TArray<string>:= TT2i.Found(FFx, ['lint-all', '--db', FDb, '--config', OnCfg, '--rule', FieldRule]);
    FRec.Add('opt-once', Length(TT2i.WithPrefix(On, 'ArrayDml.pas:30 ')) = 1, 'a loop with FieldByName is not reported once: ' + TT2i.Join(On));
    var OtherDb: string:= TT2i.LoneDb(FFx, 'other', 'other.sqlite');
    var NoIx: TArray<string>:= TT2i.Found(FFx, ['lint', TPath.Combine(Src, 'ParamCases.pas'), '--db', OtherDb, '--config', OffCfg, '--rule', ParamRule]);
    var WantLocal: TArray<string>:= TT2i.WithPrefix(TT2i.Wanted(Src, ParamRule), 'ParamCases');
    FRec.Add('noix-five', Length(WantLocal) = LocalCases, 'the fixture has ' + IntToStr(Length(WantLocal)) + ' local cases');
    var Missed: TArray<string>:= TT2i.Minus(WantLocal, NoIx);
    FRec.Add('noix-missed', Length(Missed) = 1, 'missed: ' + TT2i.Join(Missed) + ' got: ' + TT2i.Join(NoIx));
    var Extra: TArray<string>:= TT2i.Minus(NoIx, WantLocal);
    FRec.Add('noix-extra', Length(Extra) = 0, 'unexpected without the index: ' + TT2i.Join(Extra));
    var M: TArray<string>:= TT2i.Found(FFx, ['lint', TPath.Combine(Src, 'DataMod.pas'), '--db', OtherDb, '--config', OffCfg, '--rule', ParamRule]);
    FRec.Add('noix-form', Length(M) = 0, 'form datasets are judged without the index: ' + TT2i.Join(M));
    M:= TT2i.Found(FFx, ['lint', TPath.Combine(Src, 'DataMod.pas'), '--db', FDb, '--config', OffCfg, '--rule', ParamRule]);
    FRec.Add('ix-form', Length(M) = FormCases, 'lint with the index does not report them: ' + TT2i.Join(M));
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLT2i1SqlTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1SqlTest.I1SqlCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('I1SqlCheck', [ParamRule + ':n', ParamRule + ':fires', ParamRule + ':silent', LoopRule + ':n', LoopRule + ':fires', LoopRule + ':silent',
    FieldRule + ':n', FieldRule + ':fires', FieldRule + ':silent', 'default', 'opt-off', 'opt-once', 'noix-five', 'noix-missed', 'noix-extra', 'noix-form', 'ix-form']);
  TDUnitX.RegisterTestFixture(TDLT2i1SqlTest);

end.
// positive-control: sql-param-mismatch
// positive-control: query-in-loop
