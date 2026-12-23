unit DLT.V250godclassvendor25.Vendored;

/// <summary>Lane GODCLASSVENDOR25: god-class (and only it) skips a unit the run classifies as vendored -- a folder named
/// third_party / vendored ..., a folder named by the lint config key vendored_folders -- so a vendor class is not reported
/// as the project's own design debt. The lint config key god_class_include_vendored (true) and lint-all --lint-third-party
/// bring them back. An own god class is always reported; every other rule still reports inside the vendored unit.</summary>
/// <remarks>Fixtures are generated into a scratch folder, indexed into a scratch DB (a folder index: no project, so the
/// ownership filter is inactive and only the god-class rule judges vendoring), then `lint-all --db --config` is spawned.
/// Category v250godclassvendor25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>god-class vendored-unit exemption and its switches.</summary>
  [TestFixture]
  [Category('v250godclassvendor25')]
  TDLTV250GodClassVendoredTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixtures once, lints them four ways and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250GodClassVendoredCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

const
  RULE_GOD = 'god-class';
  RULE_DOC = 'missing-doc';
  F_OWN = 'OwnGod.pas';
  F_VEND = 'VendGod.pas';
  F_EXT = 'ExtGod.pas';
  METHOD_COUNT = 21;  { the rule needs more than 20 methods ... }
  FIELD_COUNT = 16;   { ... and more than 15 fields }

/// <summary>A unit holding one god class.</summary>
/// <param name="pUnit">Unit name.</param>
/// <param name="pClass">Class name.</param>
/// <returns>The source text.</returns>
function GodUnit(const pUnit, pClass: string): string;
begin
  Result:= 'unit ' + pUnit + ';' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak + 'type' + sLineBreak +
    '  ' + pClass + ' = class' + sLineBreak + '  public' + sLineBreak;
  for var I: Integer:= 1 to FIELD_COUNT do
    Result:= Result + '    FField' + IntToStr(I) + ': Integer;' + sLineBreak;
  for var I: Integer:= 1 to METHOD_COUNT do
    Result:= Result + '    procedure Step' + IntToStr(I) + ';' + sLineBreak;
  Result:= Result + '  end;' + sLineBreak + sLineBreak + 'implementation' + sLineBreak + sLineBreak;
  for var I: Integer:= 1 to METHOD_COUNT do
    Result:= Result + 'procedure ' + pClass + '.Step' + IntToStr(I) + ';' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak + sLineBreak;
  Result:= Result + 'end.' + sLineBreak;
end;

/// <summary>Whether a finding list holds one rule in one file.</summary>
/// <param name="pAll">The findings.</param>
/// <param name="pRule">Rule id.</param>
/// <param name="pFile">File name (no folder).</param>
/// <returns>True when present.</returns>
function HasIn(const pAll: TArray<TTwinFind>; const pRule, pFile: string): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pAll do
    if SameStr(F.Rule, pRule) and SameText(F.FileName, pFile) then
      Exit(True);
end;

procedure TDLTV250GodClassVendoredTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250godclassvendor25');
  try
    Fx.Put('own\' + F_OWN, GodUnit('OwnGod', 'TOwnGod'));
    Fx.Put('third_party\vendlib\' + F_VEND, GodUnit('VendGod', 'TVendGod'));
    Fx.Put('extlib\' + F_EXT, GodUnit('ExtGod', 'TExtGod'));
    Fx.Put('off.json', '{ "enabled": ["missing-doc"] }');
    Fx.Put('on.json', '{ "enabled": ["missing-doc"], "god_class_include_vendored": true }');
    Fx.Put('ext.json', '{ "enabled": ["missing-doc"], "vendored_folders": ["extlib"] }');
    var Db: string:= Fx.P('gv.sqlite');
    TT46.IxMust(Fx, Fx.Work, Db);
    var Def: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Fx.P('off.json')]);
    var Switch: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Fx.P('on.json')]);
    var Third: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Fx.P('off.json'), '--lint-third-party']);
    var Ext: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Fx.P('ext.json')]);
    var D: string:= 'default run: ' + IntToStr(Length(Def)) + ' findings';
    FRec.Add('g1 vendored (third_party folder) god class: silent by default', not HasIn(Def, RULE_GOD, F_VEND), D);
    FRec.Add('g2 positive control: own god class is reported by default', HasIn(Def, RULE_GOD, F_OWN), D);
    FRec.Add('g3 positive control: another rule (missing-doc) still reports inside the vendored unit', HasIn(Def, RULE_DOC, F_VEND), D);
    FRec.Add('g4 control: a folder no signal marks vendored is reported by default', HasIn(Def, RULE_GOD, F_EXT), D);
    FRec.Add('g5 god_class_include_vendored=true: the vendored god class is reported', HasIn(Switch, RULE_GOD, F_VEND), 'switch run');
    FRec.Add('g6 god_class_include_vendored=true: the own god class is still reported', HasIn(Switch, RULE_GOD, F_OWN), 'switch run');
    FRec.Add('g7 --lint-third-party: the vendored god class is reported', HasIn(Third, RULE_GOD, F_VEND), 'third-party run');
    FRec.Add('g8 vendored_folders ["extlib"]: that folder is vendored too, so its god class is silent', not HasIn(Ext, RULE_GOD, F_EXT), 'ext run');
    FRec.Add('g9 control: with vendored_folders the built-in third_party is still vendored and the own class is reported',
      not HasIn(Ext, RULE_GOD, F_VEND) and HasIn(Ext, RULE_GOD, F_OWN), 'ext run');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250GodClassVendoredTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250GodClassVendoredTest.V250GodClassVendoredCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250GodClassVendoredCheck', ['g1 vendored (third_party folder) god class: silent by default',
    'g2 positive control: own god class is reported by default',
    'g3 positive control: another rule (missing-doc) still reports inside the vendored unit',
    'g4 control: a folder no signal marks vendored is reported by default',
    'g5 god_class_include_vendored=true: the vendored god class is reported',
    'g6 god_class_include_vendored=true: the own god class is still reported',
    'g7 --lint-third-party: the vendored god class is reported',
    'g8 vendored_folders ["extlib"]: that folder is vendored too, so its god class is silent',
    'g9 control: with vendored_folders the built-in third_party is still vendored and the own class is reported']);
  TDUnitX.RegisterTestFixture(TDLTV250GodClassVendoredTest);

end.
