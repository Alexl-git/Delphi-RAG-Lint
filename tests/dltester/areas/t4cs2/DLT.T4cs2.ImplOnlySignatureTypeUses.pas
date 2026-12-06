unit DLT.T4cs2.ImplOnlySignatureTypeUses;

/// <summary>Twin of run_impl_only_signature_type_uses.ps1 (Ref-gap F, extractor 1.21.0 + 1.21.1): a routine whose HEADER is the only place its signature exists (an implementation-only free routine, or a routine NESTED in a free routine / a method impl / an interface routine) must emit type_use refs for its parameter and return types. Checked on the fixture's exact type_use rows per line, on "no symbol is emitted twice", on the param symbol count, and end to end with lint-all unused-unit-in-uses (positive control: the genuinely unused import IS reported, and nothing else is).</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner's Check names; the three per-line checks keep the line number in the id). Every engine call is a SPAWNED engine; the fixture units are copied from tests\autotest\fixtures and the three one-shape units are written into the scratch folder. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_impl_only_signature_type_uses.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2ImplOnlySignatureTypeUsesTest = class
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
    procedure T1ImplOnlyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_SET = 'fixture type_use refs are exactly the expected set';
  ID_NODUP = 'no symbol is emitted twice';
  ID_PARAMS = 'fixture param symbols unchanged (6: Param1-3, Callback, P, Q)';
  ID_CONTROL = 'POSITIVE CONTROL: the genuinely unused import IS reported';
  ID_NOTREP = 'a unit used only in impl-only / nested signatures is NOT reported';
  ID_EXACT = 'the rule reported exactly the control finding and nothing else';
  LINES_ONE: array[0..2] of Integer = (49, 59, 69);
  WANT_SET = '22:TObject 29:TImportedType 36:TImportedType 36:TImportedType 36:TImportedType ' +
    '42:TImportedType 42:TImportedType 49:TImportedType 58:TLocalType 59:TImportedType 69:TImportedType';
  TYPES_UNIT = 'impl_only_routine_type_uses_types';
  UNUSED_UNIT = 'impl_only_routine_type_uses_unused';
  HOST_UNIT = 'impl_only_routine_type_uses';
  NESTED_IN_FREE = 'unit uNestedInFree;'#10'interface'#10'implementation'#10'uses'#10'  impl_only_routine_type_uses_types;'#10'procedure Outer;'#10 +
    '  procedure Inner(P: TImportedType);'#10'  begin'#10'  end;'#10'begin'#10'end;'#10'end.'#10;
  NESTED_IN_METHOD = 'unit uNestedInMethod;'#10'interface'#10'type'#10'  TThing = class(TObject)'#10'    procedure Run;'#10'  end;'#10 +
    'implementation'#10'uses'#10'  impl_only_routine_type_uses_types;'#10'procedure TThing.Run;'#10'  procedure Inner(P: TImportedType);'#10 +
    '  begin'#10'  end;'#10'begin'#10'end;'#10'end.'#10;
  NESTED_IN_IFACE = 'unit uNestedInIface;'#10'interface'#10'procedure Outer;'#10'implementation'#10'uses'#10'  impl_only_routine_type_uses_types;'#10 +
    'procedure Outer;'#10'  function Inner: TImportedType;'#10'  begin'#10'    Result := nil;'#10'  end;'#10'begin'#10'end;'#10'end.'#10;

function IdOne(pLine: Integer): string;
begin
  Result:= 'nested routine signature at line ' + IntToStr(pLine) + ' emits ONE type_use TImportedType';
end;

procedure TDLT4cs2ImplOnlySignatureTypeUsesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2implonly');
  try
    TTwinKit.CopyOne(Fx, 'tests\autotest\fixtures\' + TYPES_UNIT + '.pas', 'lib');
    TTwinKit.CopyOne(Fx, 'tests\autotest\fixtures\' + UNUSED_UNIT + '.pas', 'lib');
    TTwinKit.CopyOne(Fx, 'tests\autotest\fixtures\' + HOST_UNIT + '.pas', 'prj');
    // One unit per nested shape, each using TImportedType ONLY in that signature.
    Fx.Put('prj\uNestedInFree.pas', NESTED_IN_FREE);
    Fx.Put('prj\uNestedInMethod.pas', NESTED_IN_METHOD);
    Fx.Put('prj\uNestedInIface.pas', NESTED_IN_IFACE);
    var LibDb: string:= Fx.P('lib.sqlite');
    var PrjDb: string:= Fx.P('prj.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]);
    TT3.Go(Fx, ['index', Fx.P('prj'), '--db', PrjDb]);

    var Refs: TTwinRows:= TT3.Sql(Fx, PrjDb, 'SELECT r.name_text AS n, r.start_line AS l FROM refs r JOIN files f ON f.id = r.file_id ' +
      'WHERE f.path LIKE ''%impl_only_routine_type_uses.pas'' AND r.kind = ''type_use'' ORDER BY r.start_line, r.name_text');
    var Got: string:= '';
    for var I: Integer:= 0 to Refs.Count - 1 do
      Got:= Got + (if Got = '' then '' else ' ') + Refs.Cell(I, 'l') + ':' + Refs.Cell(I, 'n');
    FRec.Add(ID_SET, SameText(Got, WANT_SET), 'got=[' + Got + ']');
    for var Ln: Integer in LINES_ONE do
      FRec.Add(IdOne(Ln), Refs.CountWhere(['l', IntToStr(Ln), 'n', 'TImportedType']) = 1, '');

    var Dups: TTwinRows:= TT3.Sql(Fx, PrjDb, 'SELECT s.qualified_name AS q, s.start_line AS l, count(*) AS c FROM symbols s ' +
      'GROUP BY s.qualified_name, s.start_line, s.kind HAVING count(*) > 1');
    FRec.Add(ID_NODUP, Dups.Count = 0, 'dups=' + IntToStr(Dups.Count));
    var Params: TTwinRows:= TT3.Sql(Fx, PrjDb, 'SELECT s.qualified_name AS q FROM symbols s JOIN files f ON f.id = s.file_id ' +
      'WHERE f.path LIKE ''%impl_only_routine_type_uses.pas'' AND s.kind = ''param'' ORDER BY s.start_line, s.qualified_name');
    FRec.Add(ID_PARAMS, Params.Count = 6, 'count=' + IntToStr(Params.Count));  // dl:ok magic-literal@5e02 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins

    // End to end: lint-all with unused-unit-in-uses over both DBs.
    var Finds: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', PrjDb, '--db', LibDb, '--rule', 'unused-unit-in-uses']);
    var Uuiu: Integer:= 0;
    var TypesHits: Integer:= 0;
    var UnusedHits: Integer:= 0;
    var UnusedLine: Integer:= 0;
    var UnusedFile: string:= '';
    for var F: TTwinFind in Finds do
      if F.Rule = 'unused-unit-in-uses' then
      begin
        Inc(Uuiu);
        if F.Msg.Contains('''' + TYPES_UNIT + '''') then
          Inc(TypesHits);
        if F.Msg.Contains('''' + UNUSED_UNIT + '''') then
        begin
          Inc(UnusedHits);
          UnusedLine:= F.Line;
          UnusedFile:= F.FileName;
        end;
      end;
    FRec.Add(ID_CONTROL, (UnusedHits = 1) and (UnusedLine = 19) and SameText(UnusedFile, HOST_UNIT + '.pas'),  // dl:ok large-magic-number@c7bd, magic-literal@c7bd -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      'hits=' + IntToStr(UnusedHits) + ' line=' + IntToStr(UnusedLine));
    FRec.Add(ID_NOTREP, TypesHits = 0, 'hits=' + IntToStr(TypesHits));
    FRec.Add(ID_EXACT, Uuiu = 1, 'count=' + IntToStr(Uuiu));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2ImplOnlySignatureTypeUsesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2ImplOnlySignatureTypeUsesTest.T1ImplOnlyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ImplOnlyCheck', [ID_SET, IdOne(49), IdOne(59), IdOne(69), ID_NODUP, ID_PARAMS, ID_CONTROL, ID_NOTREP, ID_EXACT]);  // dl:ok large-magic-number@e681, magic-literal@e681 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  TDUnitX.RegisterTestFixture(TDLT4cs2ImplOnlySignatureTypeUsesTest);

end.
