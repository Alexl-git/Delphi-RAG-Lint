unit DLT.V260atassign26.StoreThroughAt;

/// <summary>2.6 ATASSIGN26: `@G := @X` and `@FMethod := GetProcAddress(..)` store into the procedural variable on the left.
/// That variable's ref is a write, as for `G := X`, so the routine is not stored as effect free; it used to be a read, and
/// such a routine was reported to change nothing.</summary>
/// <remarks>Controls: `P := @G` and `Foo(@G)` only take an address and keep their read; `@L := @X` on a local, on a
/// parameter and on Result, and a nested routine storing into the outer routine's local, keep theirs, and a local store
/// leaves the routine effect free. RED on the base: the four write_ and the three effect_store_ rows. Category v260atassign26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Stores through `@X :=`: the stored ref kinds and the effect flags.</summary>
  [TestFixture]
  [Category('v260atassign26')]
  TDLTV260atassign26StoreThroughAtTest = class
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
    procedure V260atassign26Check(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  OUT_HEAD = 1500; { characters of an engine output shown in a failure message }
  SRC: array[0..75] of string = (
    'unit uAt;',
    '',
    'interface',
    '',
    'type',
    '  TPlain = procedure;',
    '  THolder = class',
    '  private',
    '    FMethod: TPlain;',
    '  public',
    '    procedure StoreField;',
    '    procedure StoreSelf;',
    '    procedure StoreLibrary;',
    '  end;',
    '',
    'var',
    '  G: TPlain;',
    '',
    'procedure StoreGlobal;',
    'procedure PlainStore;',
    'procedure TakeAddress;',
    'procedure PassAddress;',
    'procedure StoreLocal;',
    'procedure StoreParam(pQ: TPlain);',
    'function StoreResult: TPlain;',
    'procedure StoreOuter;',
    '',
    'implementation',
    '',
    'function GetProcAddress(pLib: NativeInt; pName: PChar): Pointer; stdcall; external ''kernel32.dll'' name ''GetProcAddress'';',
    '',
    'procedure X;',
    'begin',
    'end;',
    'procedure Foo(pP: Pointer);',
    'begin',
    'end;',
    'procedure StoreGlobal;',
    'begin',
    '  @G:= @X;                    { 40 }',
    'end;',
    'procedure PlainStore;',
    'begin',
    '  G:= X;                      { 44 }',
    'end;',
    'procedure TakeAddress;',
    'var P: Pointer;',
    'begin P:= @G; end;            { 48 }',
    'procedure PassAddress;',
    'begin Foo(@G); end;           { 50 }',
    'procedure StoreLocal;',
    'var L: TPlain;',
    'begin @L:= @X; end;           { 53 }',
    'procedure StoreParam(pQ: TPlain);',
    'begin @pQ:= @X; end;          { 55 }',
    'function StoreResult: TPlain;',
    'begin @Result:= @X; end;      { 57 }',
    'procedure StoreOuter;',
    'var LOuter: TPlain;',
    '  procedure Inner;',
    '  begin @LOuter:= @X; end;    { 61 }',
    'begin Inner; end;',
    'procedure THolder.StoreField;',
    'begin',
    '  @FMethod:= @X;              { 65 }',
    'end;',
    'procedure THolder.StoreSelf;',
    'begin',
    '  @Self.FMethod:= @X;         { 69 }',
    'end;',
    'procedure THolder.StoreLibrary;',
    'begin',
    '  @FMethod:= GetProcAddress(0, ''Beep''); { 73 }',
    'end;',
    '',
    'end.');

procedure TDLTV260atassign26StoreThroughAtTest.SetupFixture;
var
  Refs   : string;
  Effects: string;

  procedure Kind(const pId, pLineAndName, pKind: string);
  begin
    FRec.Add(pId, Refs.Contains('<' + pLineAndName + '=' + pKind + '>'), pLineAndName + ' expected ' + pKind + ' in ' + Copy(Refs, 1, OUT_HEAD));
  end;

  procedure Effect(const pId, pRoutineAndFlags: string);
  begin
    FRec.Add(pId, Effects.Contains('<' + pRoutineAndFlags + '>'), 'expected ' + pRoutineAndFlags + ' in ' + Copy(Effects, 1, OUT_HEAD));
  end;

begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260atassign26');
  try
    Fx.Put('src\uAt.pas', string.Join(#10, SRC) + #10);
    var Db: string:= Fx.P('a.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--library-db', 'none']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    { every kind stored at one line for one name, so a second row of another kind is seen too }
    Refs:= Fx.Run(['sql', '--db', Db, '--query', 'SELECT ''<'' || start_line || '' '' || name_text || ''='' || group_concat(kind, ''+'') || ''>'' AS row ' +
      'FROM (SELECT DISTINCT start_line, name_text, kind FROM refs WHERE kind IN (''read'', ''write'') ORDER BY start_line, name_text, kind) ' +
      'GROUP BY start_line, name_text']).Out;
    Effects:= Fx.Run(['sql', '--db', Db, '--query', 'SELECT ''<'' || s.name || '' free='' || f.effect_free || '' '' || COALESCE(f.effect_summary, '''') || ''>'' AS row ' +
      'FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id WHERE f.effect_free IS NOT NULL']).Out;
    Kind('write_store_global', '40 G', 'write');
    Kind('write_store_field', '65 FMethod', 'write');
    Kind('write_store_self', '69 FMethod', 'write');
    Kind('write_store_library', '73 FMethod', 'write');
    Kind('read_address_taken', '40 X', 'read');
    Kind('control_plain_store', '44 G', 'write');
    Kind('control_take_address', '48 G', 'read');
    Kind('control_pass_address', '50 G', 'read');
    Kind('control_store_local', '53 L', 'read');
    Kind('control_store_param', '55 pQ', 'read');
    Kind('control_store_result', '57 Result', 'read');
    Kind('control_store_outer_local', '61 LOuter', 'read');
    Effect('effect_store_global', 'StoreGlobal free=0 g');
    Effect('effect_store_field', 'StoreField free=0 s');
    Effect('effect_store_self', 'StoreSelf free=0 s');
    Effect('effect_control_plain_store', 'PlainStore free=0 g');
    Effect('effect_control_take_address', 'TakeAddress free=1 ');
    Effect('effect_control_store_local', 'StoreLocal free=1 ');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260atassign26StoreThroughAtTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260atassign26StoreThroughAtTest.V260atassign26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260atassign26Check', ['index', 'write_store_global', 'write_store_field', 'write_store_self', 'write_store_library',
    'read_address_taken', 'control_plain_store', 'control_take_address', 'control_pass_address', 'control_store_local', 'control_store_param',
    'control_store_result', 'control_store_outer_local', 'effect_store_global', 'effect_store_field', 'effect_store_self',
    'effect_control_plain_store', 'effect_control_take_address', 'effect_control_store_local']);
  TDUnitX.RegisterTestFixture(TDLTV260atassign26StoreThroughAtTest);

end.
