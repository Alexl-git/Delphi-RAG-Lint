unit DLT.V311resolve.Links;

/// <summary>2.11 RESOLVE311: a reference that names a class of the library, a compiler routine called in a class with an ancestor
/// in the library, the stored depth of a parse, and a walk up the callers that follows no guess.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One index per fixture folder; every check reads one row of it or one answer.</summary>
  [TestFixture]
  [Category('v311resolve')]
  TDLTV311resolveLinksTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckNames(AFx: TC4Fx);
    procedure CheckCopies(AFx: TC4Fx);
    procedure CheckWords(AFx: TC4Fx);
    procedure CheckRoot(AFx: TC4Fx);
    procedure CheckTwins(AFx: TC4Fx);
    procedure CheckDdl(AFx: TC4Fx);
    procedure CheckSections(AFx: TC4Fx);
    procedure CheckImplicit(AFx: TC4Fx);
    procedure CheckRows(const ARows: TArray<string>; const AAnswer: string);
    procedure CheckDepth(AFx: TC4Fx);
    procedure CheckWalk(AFx: TC4Fx);
  public
    /// <summary>Indexes the fixtures and records all checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311resolveLinksCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DRagLint.Query.CallerWalk;

const
  FIXTURES  = 'tests\dltester\areas\v311resolve\fixtures\';
  SHOWN_OUT = 7000;   { characters of the tool output in a failure message }

  { check id = file, line, kind and name of a reference, then what it is bound to }
  CT_NAMES: TArray<string> = [
    'with-inherited-value-member=UseWith 19 call Mark Lib.Paint.TLibBrush.Mark ',
    'with-inherited-value-read=UseWith 20 read Wide Lib.Paint.TLibBrush.Wide value',
    'with-lets-local-through=UseWith 19 read At UseWith.TArrow.Paint.At ',
    'with-lets-parameter-through=UseWith 18 read pWide UseWith.TArrow.Paint.pWide ',
    'with-lets-own-method-through=UseWith 20 call Paint UseWith.TArrow.Paint ',
    'with-parameter-hides-the-value=UseWith 29 read Wide UseWith.TArrow.Hide.Wide ',
    'enum-inherited-enumerator=UseEnum 54 call S UseEnum.TRow.S ',
    'enum-second-parameter=UseEnum 56 call S UseEnum.TRow.S ',
    'enum-ancestor-instance=UseEnum 58 call S UseEnum.TRow.S ',
    'enum-alias=UseEnum 60 call S UseEnum.TRow.S ',
    'enum-function-result=UseEnum 62 call S UseEnum.TRow.S ',
    'enum-inferred-variable=UseEnum 65 call S UseEnum.TRow.S ',
    'enum-inferred-from-call=UseEnum 70 call S UseEnum.TRow.S ',
    'enum-inferred-variable-keeps-its-members=UseEnum 71 call GetEnumerator UseEnum.TBase.GetEnumerator ',
    'enum-element-without-member=UseEnum 67 call S - ',
    'enum-own-parameter-stays-open=UseEnum 49 call S - ',
    'value-beside-far-type=UseHook 14 read LibHook Lib.Hook.LibHook value',
    'type-used-last=UseHookRef 14 read LibHook Lib.HookRef.LibHook type',
    'alias-as-written=UseKeyMsg 8 type_use TKeyMsg Lib.KeyMsg.TKeyMsg type',
    'far-type=FarHook 8 type_use LibHook Lib.HookRef.LibHook type',
    'intrinsic-in-library-class=UseNames 23 call Assigned System.@intrinsic.Assigned intrinsic',
    'intrinsic-in-library-class-2=UseNames 23 call Inc System.@intrinsic.Inc intrinsic',
    'class-name-read=UseNames 24 read TLibList Lib.Base.TLibList type',
    'cast=UseNames 25 call TLibRect Lib.Base.TLibRect type',
    'raised-class=UseNames 27 raise ELibError Lib.Base.ELibError type',
    'handled-class=UseNames 29 handle ELibError Lib.Base.ELibError type',
    { controls: the ancestor has a method of the name, a unit of the library declares it }
    'ancestor-method=UseNames 36 call Inc Lib.Base.TLibCounter.Inc ',
    'intrinsic-beside-method=UseNames 35 call Assigned System.@intrinsic.Assigned intrinsic',
    'unit-routine=UseOdd 14 call Assigned Lib.Odd.Assigned ',
    { UseLoops.pas: the member is declared as &For }
    'escaped-library=UseLoops 33 call For Lib.Loops.TLibLoops.&For ',
    'escaped-library-escaped=UseLoops 34 call &For Lib.Loops.TLibLoops.&For ',
    'escaped-library-chain=UseLoops 35 call Wait Lib.Loops.TLibLoops.Wait ',
    'escaped-own=UseLoops 30 call For UseLoops.TOwnLoops.&For ',
    'escaped-own-escaped=UseLoops 31 call &For UseLoops.TOwnLoops.&For ',
    'escaped-own-chain=UseLoops 32 call Wait UseLoops.TOwnLoops.Wait ',
    { UseQual.pas: a library type behind the name of its unit; in the last row a parameter has the name of the unit }
    'unit-cast=UseQual 15 call TLibRect Lib.Base.TLibRect type',
    'unit-name=UseQual 15 read Base Base namespace',
    'unit-type=UseQual 17 member-access TLibList Lib.Base.TLibList type',
    'unit-type-member=UseQual 17 call Create Lib.Base.TLibList.Create ',
    'unit-name-shadowed=UseQual 24 read Base UseQual.Shadow.Base ',
    { UseConst.pas: an element of an array of const is a TVarRec, and System is a unit of every file }
    'const-element-member=UseConst 24 member-access VType UseConst.TVarRec.VType ',
    'const-with-member=UseConst 23 read VInteger UseConst.TVarRec.VInteger ',
    'const-with-local=UseConst 23 read Total UseConst.AddUp.Total ',
    'system-unit-name=UseConst 24 read System System namespace',
    'console-intrinsic=UseConst 24 call Writeln System.@intrinsic.Writeln intrinsic',
    { UseHidden.pas: unit Far, which it does not use, has a TLibRect; unit Near, which it uses, a TLibBag without parameters
      and, in its implementation, a TLibPanel }
    'type-of-unused-unit=UseHidden 8 type_use TLibRect Lib.Base.TLibRect type',
    'type-with-parameters=UseHidden 8 type_use TLibBag Lib.Bags.TLibBag type',
    'type-without-parameters=UseHidden 8 type_use TLibBag Near.TLibBag ',
    'class-reference-type=UseHidden 8 type_use TLibClass Lib.Bags.TLibClass type',
    'type-of-implementation=UseHidden 8 type_use TLibPanel Lib.Base.TLibPanel type',
    { UseReach.pas: the library has a Base and an FMX.Base; unit Far, which it does not use, has a Quiet }
    'variable-of-two-scopes=UseReach 17 read LibApp Lib.Base.LibApp value',
    'member-of-two-scopes=UseReach 17 call Paint Lib.Base.TLibPanel.Paint ',
    'routine-of-unused-unit=UseReach 18 call Quiet Lib.Plain.Quiet ',
    'project-type-behind-unit=UseReach 19 TNode @6',
    'compiler-constant=UseReach 20 read maxint System.MaxInt value',
    'class-reference-member=UseReach 23 call Create Lib.Base.TLibList.Create ',
    { Twins.pas: three types of one name; and a record of its own beside the library type with parameters }
    'twin-compared=UseDiffer 20 TDiffer @6',
    'twin-plain=Twins 23 TPair @9',
    'twin-one-parameter=Twins 24 TPair @13',
    'twin-two-parameters=Twins 25 TPair @17',
    'own-plain-type-hides-no-generic=Twins 27 type_use TLibBag Lib.Bags.TLibBag type',
    { UseTable.pas: a function that needs arguments, in a constant table: its address }
    'function-in-table=UseTable 23 read Conv2 UseTable.Conv2 ',
    'function-in-record-constant=UseTable 25 read ConvFail UseTable.ConvFail '];
  { Twins.pas: an alias that has the name of its generic type; two types of one name with one and with two parameters }
  CT_TWINS: TArray<string> = [
    'alias-of-own-name=41 Signal 8',
    'one-parameter=42 Add 15',
    'two-parameters=43 Add 20'];
  { UseCopy.pas: the project holds a copy of Lib.Cond, because it is compiled with other checks than the library }
  CT_COPIES: TArray<string> = [
    'copied-unit=copies 1',
    'alias-of-copied-type=24 Free System.TObject.Free',
    'copied-type=25 Free System.TObject.Free',
    'member-of-copied-type=26 Add Lib.Cond.TCondList.Add'];
  { UseWords.pas: the project holds a copy of System.SysUtils, and copies of two units with a class TArray that UseWords does not use; the type of a value, and the member called on it }
  CT_WORDS: TArray<string> = [
    'words-copied-units=copies 3',
    'element-of-split-of-call=17 OfCall string',
    'member-of-element-of-split=17 Trim System.SysUtils.TStringHelper.Trim',
    'element-of-split-of-text=19 OfText string',
    'element-of-integer-array=21 Code Integer',
    'array-value-is-no-class=23 Whole -'];
  { two folders with a copy of the same units; the user stands beside the old ones }
  CT_ROOT: TArray<string> = [
    'root-of-class-without-parent=18 Free System.TObject.Free root\System.pas',
    'root-behind-unknown-parent=19 Free - -',
    'copy-without-declarations=20 LoadPlat Plat.LoadPlat root\new\Plat.pas',
    'copy-beside=Scan root\old\Scan.pas'];
  { MSDDL.SQL: parent, kind, name, line and text of the symbols, blanks folded; 13 with the table and ID }
  CT_DDL: TArray<string> = [
    'ddl-domain-text=- sql_domain D_LEVEL 1 INTEGER DEFAULT 1 CHECK (VALUE BETWEEN 1 AND 5)',
    'ddl-domain-quoted=- sql_domain d Kind 2 CHAR(1) CHECK (VALUE IN (''A;'', ''B''))',
    'ddl-comma-in-comment=T1 sql_column LEVEL 5 D_LEVEL',
    'ddl-comma-in-block-comment=T1 sql_column LAST 7 INTEGER',
    'ddl-column-check=T1 sql_column KIND 6 CHAR(1) CHECK (KIND IN (''A'',''B''))',
    'ddl-column-named-check=T1 sql_column CHECK_SUM 8 INTEGER',
    'ddl-table-check=T1 sql_constraint CHK_LAST 9 CHECK (LAST > 0 AND LAST < 10)',
    'ddl-check-without-name=T1 sql_constraint CHECK 12 CHECK (ID > 0)',
    'ddl-alter-check=T1 sql_constraint CHK_ID 14 CHECK (ID < 1000)',
    'ddl-alter-second-check=T1 sql_constraint CHECK 14 CHECK (KIND <> '';'')',
    'ddl-alter-far-table=- sql_constraint Far Check 15 CHECK (N > 1)',
    'ddl-count=rows 13'];
  { Prog.dpr and Kit.pas: line, name and target of the calls and variable uses in a main block and in the unit sections }
  CT_SECTIONS: TArray<string> = [
    'sec-init-inline-var=Kit.pas 21 Go Kit.TKit.Go',
    'sec-init-read-of-inline-var=Kit.pas 21 Z Kit.initialization.Z',
    'sec-init-handler-var=Kit.pas 25 Go Kit.TKit.Go',
    'sec-init-handler-read=Kit.pas 25 F Kit.initialization.F',
    'sec-final-inferred-var=Kit.pas 29 Go Kit.TKit.Go',
    'sec-main-inline-var=Prog.dpr 23 Go Prog.TBox.Go',
    'sec-main-read-of-inline-var=Prog.dpr 23 B Prog.B',
    'sec-main-for-in-var=Prog.dpr 24 D Prog.D',
    'sec-main-anonymous-param=Prog.dpr 30 Go Prog.TBox.Go',
    'sec-main-anonymous-local=Prog.dpr 29 Go Prog.TBox.Go',
    'sec-main-anonymous-local-write=Prog.dpr 28 T Prog.T',
    'sec-main-handler-var=Prog.dpr 35 Go Kit.TKit.Go',
    'sec-main-handler-read=Prog.dpr 35 E Prog.E',
    'sec-main-program-var=Prog.dpr 21 Go Prog.TBox.Go',
    'sec-routine-does-not-see-main=Prog.dpr 18 B Kit.B',
    'sec-routine-call-does-not-see-main=Prog.dpr 18 Go Kit.TKit.Go',
    'sec-main-stays-without-owner=owned 0'];
  { UseColl.pas: line, name and target of the type uses with the target's line; then the stored type parameters }
  CT_IMPLICIT: TArray<string> = [
    'implicit-heritage=5 TObject System.TObject 4',
    'implicit-generic-array=6 TArray System.TArray 7',
    'implicit-generic-array-in-routine=27 TArray System.TArray 7',
    'implicit-record=7 TGUID System.TGUID 8',
    'implicit-as-argument=12 TObject System.TObject 4',
    'implicit-used-unit-goes-first=8 TProbe Coll.TProbe 7',
    'implicit-class-method-names-the-class=29 TArray Coll.TArray 4',
    'implicit-unknown-stays-open=13 TNowhere - 0',
    'implicit-unit-not-used-stays-open=14 TFarType - 0',
    'root-behind-own-property=33 UnitName UseColl.TWords.UnitName 23',
    'root-behind-own-constant=34 Create UseColl.TWords.Create 20',
    'root-behind-own-variable=35 ToString UseColl.TWords.ToString 22',
    'root-answers-the-rest=36 Free System.TObject.Free 5',
    'params-over-two-lines=9 TIndexed Coll.TIndexed 9',
    'params-twin-without=10 TIndexed Coll.TIndexed 13',
    'params-with-comment=11 TComparer Coll.TComparer 15',
    'params-comments-with-commas=12 TPair Coll.TPair 18',
    'params-text-over-two-lines=Coll.TIndexed: TInfo: class; TOptions: record',
    'params-text-with-comment=Coll.TComparer: T',
    'params-text-comments-with-commas=Coll.TPair: K , V'];
  CT_DEPTH: TArray<string> = ['depth-stored', 'depth-second-deep-run', 'depth-shallow-run', 'depth-shallow-again', 'depth-old-rows'];
  CT_WALK: TArray<string> = ['walk-certain', 'walk-guess', 'walk-guess-exists'];

function IdsOf(const ARows: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Row: string in ARows do Result:= Result + [Row.Split(['='])[0]];
end;

procedure TDLTV311resolveLinksTest.CheckNames(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('lib'), '--db', AFx.P('lib.sqlite'), '--deep']);
  AFx.Run(['index', AFx.P('names'), '--db', AFx.P('names.sqlite'), '--deep', '--library-db', AFx.P('lib.sqlite')]);
  var Answer: string:= AFx.Run(['sql', '--db', AFx.P('names.sqlite'), '--limit', '0', '--query',
    'SELECT ''['' || replace(replace(f.path, ''' + AFx.P('names') + '\'', ''''), ''.pas'', '''') || '' '' || r.start_line || '' '' || r.kind || '' '' || r.name_text || ' +
    ''' '' || COALESCE(r.external_target, t.qualified_name, s.qualified_name, ''-'') || '' '' || COALESCE(r.external_kind, '''') || ''] ['' || replace(replace(f.path, ''' + AFx.P('names') + '\'', ''''), ''.pas'', '''') || '' '' || r.start_line || '' '' || r.name_text || '' @'' || COALESCE(s.start_line, 0) || '']'' AS r FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN call_edges c ON c.ref_id = r.id LEFT JOIN symbols t ON t.id = c.target_symbol_id LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind IN (''call'', ''read'', ''raise'', ''handle'', ''member-access'', ''type_use'') ORDER BY 1']).Out;
  for var Row: string in CT_NAMES do
  begin
    var Parts: TArray<string>:= Row.Split(['=']);
    FRec.Add(Parts[0], Answer.Contains('[' + Parts[1] + ']'), 'wanted [' + Parts[1] + '] in ' + Copy(Answer, 1, SHOWN_OUT));
  end;
end;

procedure TDLTV311resolveLinksTest.CheckCopies(AFx: TC4Fx);
begin
  AFx.Run(['index', '--project', AFx.P('copies\Copies.dproj'), '--db', AFx.P('copies.sqlite'), '--library-db', AFx.P('lib.sqlite')]);
  var Answer: string:= AFx.Run(['sql', '--db', AFx.P('copies.sqlite'), '--query', 'SELECT ''[copies '' || count(*) || '']'' AS r FROM project_copies UNION ALL ' +
    'SELECT ''['' || r.start_line || '' '' || r.name_text || '' '' || COALESCE(r.external_target, s.qualified_name, ''-'') || '']'' FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''call''']).Out;
  for var Row: string in CT_COPIES do
  begin
    var Parts: TArray<string>:= Row.Split(['=']);
    FRec.Add(Parts[0], Answer.Contains('[' + Parts[1] + ']'), 'wanted [' + Parts[1] + '] in ' + Copy(Answer, 1, SHOWN_OUT));
  end;
end;

procedure TDLTV311resolveLinksTest.CheckWords(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('sysutils\lib'), '--db', AFx.P('syslib.sqlite'), '--deep']);
  AFx.Run(['index', '--project', AFx.P('sysutils\app\Words.dproj'), '--db', AFx.P('words.sqlite'), '--library-db', AFx.P('syslib.sqlite')]);
  CheckRows(CT_WORDS, AFx.Run(['sql', '--db', AFx.P('words.sqlite'), '--limit', '0', '--query', 'SELECT ''[copies '' || count(*) || '']'' AS r FROM project_copies UNION ALL ' +
    'SELECT ''['' || r.start_line || '' '' || r.name_text || '' '' || CASE r.kind WHEN ''read'' THEN COALESCE(y.type_qname, ''-'') ELSE COALESCE(r.external_target, s.qualified_name, ''-'') END || '']'' ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN ref_types y ON y.ref_id = r.id LEFT JOIN symbols s ON s.id = r.symbol_id WHERE f.path LIKE ''%UseWords.pas''']).Out);
end;

procedure TDLTV311resolveLinksTest.CheckRoot(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('root'), '--db', AFx.P('root.sqlite')]);
  var Answer: string:= AFx.Run(['sql', '--db', AFx.P('root.sqlite'), '--query',
    'SELECT ''['' || r.start_line || '' '' || r.name_text || '' '' || COALESCE(s.qualified_name, ''-'') || '' '' || COALESCE(f.path, ''-'') || '']'' AS r ' +
    'FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN files f ON f.id = s.file_id WHERE r.kind = ''call'' ' +
    'UNION ALL SELECT ''['' || u.unit_name || '' '' || COALESCE(f.path, ''-'') || '']'' FROM unit_uses u LEFT JOIN files f ON f.id = u.target_file_id']).Out;
  Answer:= Answer.Replace(IncludeTrailingPathDelimiter(AFx.P('')), '');
  for var Row: string in CT_ROOT do
  begin
    var Parts: TArray<string>:= Row.Split(['=']);
    FRec.Add(Parts[0], Answer.Contains('[' + Parts[1] + ']'), 'wanted [' + Parts[1] + '] in ' + Copy(Answer, 1, SHOWN_OUT));
  end;
end;

procedure TDLTV311resolveLinksTest.CheckTwins(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('twins'), '--db', AFx.P('twins.sqlite'), '--deep']);
  var Answer: string:= AFx.Run(['sql', '--db', AFx.P('twins.sqlite'), '--query', 'SELECT ''['' || r.start_line || '' '' || r.name_text || '' '' || t.start_line || '']'' AS r ' +
    'FROM call_edges c JOIN refs r ON r.id = c.ref_id JOIN symbols t ON t.id = c.target_symbol_id WHERE c.confidence = ''certain''']).Out;
  CheckRows(CT_TWINS, Answer);
end;

procedure TDLTV311resolveLinksTest.CheckDdl(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('ddl'), '--db', AFx.P('ddl.sqlite')]);
  var Answer: string:= AFx.Run(['sql', '--db', AFx.P('ddl.sqlite'), '--query', 'SELECT ''['' || COALESCE(p.name, ''-'') || '' '' || s.kind || '' '' || s.name || '' '' || ' +
    's.start_line || '' '' || COALESCE(s.signature, '''') || '']'' AS r FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id UNION ALL SELECT ''[rows '' || count(*) || '']'' FROM symbols']).Out;
  Answer:= TRegEx.Replace(Answer, '\s+', ' ');
  CheckRows(CT_DDL, Answer);
end;

{ The last row counts the references of the main block that name an owner: readers know a main block by its empty owner. }
procedure TDLTV311resolveLinksTest.CheckSections(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('sections'), '--db', AFx.P('sections.sqlite')]);
  CheckRows(CT_SECTIONS, AFx.Run(['sql', '--db', AFx.P('sections.sqlite'), '--limit', '0', '--query', 'SELECT ''['' || replace(f.path, ''' + AFx.P('sections') + '\'', '''') || '' '' || ' +
    'r.start_line || '' '' || r.name_text || '' '' || s.qualified_name || '']'' AS r FROM refs r JOIN files f ON f.id = r.file_id JOIN symbols s ON s.id = r.symbol_id UNION ALL ' +
    'SELECT ''[owned '' || count(*) || '']'' FROM refs r JOIN symbols p ON p.id = r.enclosing_symbol_id AND p.kind = ''program''']).Out);
end;

{ ARows: id=what must stand between [ and ] in AAnswer. }
procedure TDLTV311resolveLinksTest.CheckRows(const ARows: TArray<string>; const AAnswer: string);
begin
  for var Row: string in ARows do
  begin
    var Parts: TArray<string>:= Row.Split(['=']);
    FRec.Add(Parts[0], AAnswer.Contains('[' + Parts[1] + ']'), 'wanted [' + Parts[1] + '] in ' + Copy(AAnswer, 1, SHOWN_OUT));
  end;
end;

{ Decls.pas reads nothing: its depth cannot be seen in its references. }
procedure TDLTV311resolveLinksTest.CheckImplicit(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('implicit'), '--db', AFx.P('implicit.sqlite')]);
  CheckRows(CT_IMPLICIT, AFx.Run(['sql', '--db', AFx.P('implicit.sqlite'), '--limit', '0', '--query', 'SELECT ''['' || r.start_line || '' '' || r.name_text || '' '' || ' +
    'COALESCE(s.qualified_name, ''-'') || '' '' || COALESCE(s.start_line, 0) || '']'' AS r FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges c ON c.ref_id = r.id ' +
    'LEFT JOIN symbols s ON s.id = COALESCE(c.target_symbol_id, r.symbol_id) WHERE f.path LIKE ''%UseColl.pas'' UNION ALL SELECT ''['' || qualified_name || '': '' || generic_params || '']'' FROM symbols WHERE generic_params <> ''''']).Out);
end;
procedure TDLTV311resolveLinksTest.CheckDepth(AFx: TC4Fx);
const
  AGAIN = 'Depth: re-parsed';

  function Indexed(const AFlag: string): string;
  begin
    Result:= AFx.Run(['index', AFx.P('depth'), '--db', AFx.P('depth.sqlite'), AFlag]).Out;
  end;

  function Depths: string;
  begin
    Result:= AFx.Run(['sql', '--db', AFx.P('depth.sqlite'), '--query', 'SELECT ''['' || group_concat(COALESCE(deep, ''-''), '' '') || '']'' AS r FROM files']).Out;
  end;

begin
  Indexed('--deep');
  FRec.Add('depth-stored', Depths.Contains('[1 1]'), Depths);
  var Second: string:= Indexed('--deep');
  FRec.Add('depth-second-deep-run', not Second.Contains(AGAIN) and Second.Contains('skipped 2 up-to-date'), Copy(Second, 1, SHOWN_OUT));
  var Shallow: string:= Indexed('--shallow');
  FRec.Add('depth-shallow-run', Shallow.Contains(AGAIN + ' 2 file(s)') and Depths.Contains('[0 0]'), Copy(Shallow, 1, SHOWN_OUT));
  Shallow:= Indexed('--shallow');
  FRec.Add('depth-shallow-again', not Shallow.Contains(AGAIN), Copy(Shallow, 1, SHOWN_OUT));
  { rows from before the column: the references answer, so the file without a read is parsed once more and then known }
  Indexed('--deep');
  var Store: TSQLiteSymbolStore:= TSQLiteSymbolStore.Create(AFx.P('depth.sqlite'));
  var Held: ISymbolStore:= Store;
  { an older engine has no such column: then the other checks still answer }
  if Store.GetConnection.ExecSQLScalar('SELECT count(*) FROM pragma_table_info(''files'') WHERE name = ''deep''') > 0 then
    Store.GetConnection.ExecSQL('UPDATE files SET deep = NULL');
  Held:= nil;
  var Old: string:= Indexed('--deep');
  FRec.Add('depth-old-rows', Old.Contains(AGAIN + ' 1 file(s)') and not Indexed('--deep').Contains(AGAIN), Copy(Old, 1, SHOWN_OUT));
end;

{ Take(FromNowhere) could be either overload; the edge names the first one, which is a guess. }
procedure TDLTV311resolveLinksTest.CheckWalk(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('walk'), '--db', AFx.P('walk.sqlite'), '--deep']);
  var Store: TSQLiteSymbolStore:= TSQLiteSymbolStore.Create(AFx.P('walk.sqlite'));
  var Held: ISymbolStore:= Store;
  var Hops: TDictionary<Int64, Integer>:= TDictionary<Int64, Integer>.Create;
  try
    var Guess: Integer:= Store.GetConnection.ExecSQLScalar('SELECT count(*) FROM call_edges WHERE confidence = ''ambiguous''');
    FRec.Add('walk-guess-exists', Guess = 1, Guess.ToString);
    var First: Int64:= Store.GetConnection.ExecSQLScalar('SELECT min(id) FROM symbols WHERE name = ''Take''');
    WalkCallers(Store.GetConnection, [First], CALLER_WALK_DEPTH, 0, nil, Hops);
    var Reached: string:= '';
    for var Id: Int64 in Hops.Keys do Reached:= Reached + ' ' + Held.GetSymbolById(Id).Name + ' ';
    FRec.Add('walk-certain', Reached.Contains(' Sure '), Reached);
    FRec.Add('walk-guess', not Reached.Contains(' Doubtful '), Reached);
  finally
    Hops.Free;
  end;
end;

procedure TDLTV311resolveLinksTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v311resolvelinks');
  try
    for var Folder: string in ['lib', 'names', 'copies', 'sysutils', 'root', 'ddl', 'sections', 'implicit', 'twins', 'walk', 'depth'] do Fx.CopyFixture(FIXTURES + Folder, Folder);
    CheckNames(Fx);
    CheckCopies(Fx);
    CheckWords(Fx);
    CheckRoot(Fx);
    CheckTwins(Fx);
    CheckDdl(Fx);
    CheckSections(Fx);
    CheckImplicit(Fx);
    CheckDepth(Fx);
    CheckWalk(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV311resolveLinksTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV311resolveLinksTest.V311resolveLinksCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V311resolveLinksCheck', IdsOf(CT_NAMES) + IdsOf(CT_COPIES) + IdsOf(CT_WORDS) + IdsOf(CT_ROOT) + IdsOf(CT_DDL) + IdsOf(CT_SECTIONS) + IdsOf(CT_IMPLICIT) + IdsOf(CT_TWINS) + CT_DEPTH + CT_WALK);
  TDUnitX.RegisterTestFixture(TDLTV311resolveLinksTest);

end.