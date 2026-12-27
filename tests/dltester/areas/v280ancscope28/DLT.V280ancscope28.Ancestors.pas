unit DLT.V280ancscope28.Ancestors;

/// <summary>2.8 SILENT28. `class(TForm)` in a unit that uses Vcl.Forms is no child of a TForm in a unit it never names, even
/// when that is the only TForm of the index; and `TButton = class(Vcl.StdCtrls.TButton)` is not its own ancestor.</summary>
/// <remarks>RED on 2.7.0: form, own_name, one_line_base, nested_twice, wrong_unit, one_of_two, hidden, too_early, other_switch, late_form and late_own_name. Category v280ancscope28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One class per way to name an ancestor.</summary>
  [TestFixture]
  [Category('v280ancscope28')]
  TDLTV280ancscope28Test = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FDb: string;
    procedure CheckStored(const pId, pClass, pWant: string);
    procedure CheckLate(const pId, pClass, pMust: string);
  public
    /// <summary>Indexes the units once, without a library, and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280ancscope28Check(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  AREA = 'v280ancscope28';
  FIXTURE = 'tests\dltester\areas\v280ancscope28\fixture';
  OPEN_ENTRY = '-';
  SQL_ANCESTOR = 'SELECT ''<'' || COALESCE(t.qualified_name, ''-'') || ''>'' FROM type_ancestors a JOIN symbols s ON s.id = a.symbol_id ' +
    'LEFT JOIN symbols t ON t.id = a.ancestor_symbol_id WHERE s.qualified_name = ''%s''';

{ What the index holds as the ancestor; '-' = its name only. }
procedure TDLTV280ancscope28Test.CheckStored(const pId, pClass, pWant: string);
begin
  var Text: string:= FFx.Run(['sql', '--query', Format(SQL_ANCESTOR, [pClass]), '--db', FDb]).Out;
  FRec.Add(pId, Text.Contains('<' + pWant + '>'), Text);
end;

{ What a reader finds that asks again for an open entry. }
procedure TDLTV280ancscope28Test.CheckLate(const pId, pClass, pMust: string);
begin
  var Text: string:= FFx.Run(['query', 'ancestors', '--name', pClass, '--db', FDb, '--json']).Out;
  FRec.Add(pId, C4Rx(Text, pMust), Text);
end;

procedure TDLTV280ancscope28Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create(AREA);
  try
    FFx.CopyFixture(FIXTURE, '.');
    FDb:= FFx.P('app.sqlite');
    FFx.Run(['index', FFx.P('.'), '--db', FDb, '--library-db', 'none']);
    CheckStored('form', 'AsMain.TMainForm', OPEN_ENTRY);
    CheckStored('own_name', 'AsMain.TButton', OPEN_ENTRY);
    CheckStored('same_unit', 'AsMain.TFlatButton', 'AsMain.TButton');
    CheckStored('own_base', 'AsMain.TOwn', 'AsMain.TOwnBase');
    CheckStored('one_line_base', 'AsMain.TFromOneLine', 'AsMain.TOneLine');
    CheckStored('short_unit_name', 'AsMain.TShortName', 'Ns.AsBase.TBase');
    CheckStored('qualified', 'AsMain.TQualified', 'Ns.AsBase.TBase');
    CheckStored('wrong_unit', 'AsMain.TWrongUnit', OPEN_ENTRY);
    CheckStored('nested', 'AsMain.TNestedUse', 'Ns.AsBase.TOuter.TInner');
    CheckStored('nested_twice', 'AsMain.TAdapter.TInner', 'Ns.AsBase.TOuter.TInner');
    { TOuter.TRenamed = TBase: the class behind the alias (2.10, open before), not the class of that name in another owner }
    CheckStored('nested_alias', 'AsMain.TThirdAdapter.TRenamedToo', 'Ns.AsBase.TBase');
    CheckStored('nested_passed_on', 'AsMain.TThirdAdapter.TInner', 'Ns.AsBase.TOuter.TInner');
    CheckStored('alias', 'AsMain.TByAlias', 'AsStrange.TWidget');
    CheckStored('one_of_two', 'AsMain.TOneOfTwo', 'Ns.AsBase.TSplit');
    CheckStored('hidden', 'AsMain.THiddenUse', OPEN_ENTRY);
    CheckStored('too_early', 'AsMain.TTooEarly', OPEN_ENTRY);
    CheckStored('private_uses', 'AsMain.TLateEnough', 'AsStrange.TNear');
    { VendorGrids is in no index: it may rename the class, so the entry stays bound as before }
    CheckStored('unknown_unit', 'AsVendor.TVendorChild', 'AsStrange.TWidget');
    { the uses clause names AsStrange in a branch that is off: no proof, so it stays bound }
    CheckStored('switched_off', 'AsSwitched.TSwitchedChild', 'AsStrange.TNear');
    CheckStored('other_switch', 'AsOtherSwitch.TOtherChild', OPEN_ENTRY);
    { IUnknown = IInterface in System: the entry means the interface, not a class of that name elsewhere }
    CheckStored('system_alias', 'AsPlain.IPlain', 'System.IInterface');
    CheckStored('system_alias_qualified', 'AsPlain.IPlainQualified', 'System.IInterface');
    CheckStored('system_qualifier', 'AsPlain.TNoSuchForm', OPEN_ENTRY);
    CheckStored('system_alias_hidden', 'AsNearer.TNearer', 'AsStrange.IUnknown');
    CheckLate('late_form', 'TMainForm', '(?s)"name": *"TForm".*?"resolved": *false');
    CheckLate('late_own_name', 'TButton', '(?s)"ancestors".*?"name": *"TButton".*?"resolved": *false');
    CheckLate('late_own_base', 'TOwn', '(?s)"name": *"TOwnBase".*?"resolved": *true');
  finally
    FFx.Free;
  end;
end;

procedure TDLTV280ancscope28Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV280ancscope28Test.V280ancscope28Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V280ancscope28Check', [
    'form', 'own_name', 'same_unit', 'own_base', 'one_line_base', 'short_unit_name', 'qualified', 'wrong_unit', 'nested', 'nested_twice', 'nested_alias', 'nested_passed_on', 'alias', 'one_of_two', 'hidden',
    'too_early', 'private_uses', 'unknown_unit', 'switched_off', 'other_switch', 'system_alias', 'system_alias_qualified', 'system_qualifier', 'system_alias_hidden', 'late_form', 'late_own_name', 'late_own_base']);
  TDUnitX.RegisterTestFixture(TDLTV280ancscope28Test);

end.
