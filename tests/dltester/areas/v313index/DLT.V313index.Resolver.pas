unit DLT.V313index.Resolver;

/// <summary>2.13 INDEX313R: what the resolver links without a new row in the index: casts to the types of the compiler, the
/// built-in enumeration of `for .. in`, and `TSame = type TBase` as an argument.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One index per fixture folder; every check reads one row of it.</summary>
  [TestFixture]
  [Category('v313index')]
  TDLTV313indexResolverTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckFolder(AFx: TC4Fx; const AFolder: string; const ARows: TArray<string>);
  public
    /// <summary>Indexes the fixtures and records all checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V313indexResolverCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows;

const
  FIXTURES       = 'tests\dltester\areas\v313index\fixtures\';
  LIBRARY_FOLDER = 'lib';  { fixture folder + lib = the library that folder sees }
  SHOWN_OUT      = 7000;   { characters of the tool output in a failure message }
  FORIN_OFF      = 'DRAGLINT_FORIN_INTRINSIC_OFF';

  { check id = unit, line, kind and name of a reference, then its target, the line of the declaration (0: not in this index) and
    the kind of an external target. Each target is what dcc64 and dcc32 take. }
  CT_CASTS: TArray<string> = [
    'cast-byte=Casts 47 call Byte System.Byte 0 type',
    'cast-integer=Casts 48 call Integer System.Integer 0 type',
    'cast-lower-case=Casts 49 call integer System.Integer 0 type',
    'cast-pointer=Casts 50 call Pointer System.Pointer 0 type',
    'cast-type-as-argument=Casts 51 read Char System.Char 0 type',
    'cast-type-as-bound=Casts 52 read Integer System.Integer 0 type',
    'cast-with-unit=Casts 53 call Integer System.Integer 0 type',
    'cast-with-unit-member=Casts 53 member-access Integer System.Integer 0 type',
    'cast-in-method=Casts 34 call Byte System.Byte 0 type',
    'cast-below-library-class=Casts 39 call Integer System.Integer 0 type',
    'cast-beside-local-routine=Casts 73 call Int64 System.Int64 0 type',
    'cast-control-library-type=Casts 54 call LongWord Compat.LongWord 0 type',
    'cast-control-used-routine=Casts 55 call SmallInt Hides.SmallInt 5 -',
    'cast-control-with=Casts 57 call Word Casts.TBox.Word 13 -',
    'cast-control-own-method=Casts 33 call Word Casts.TBox.Word 13 -',
    'cast-control-library-field=Casts 40 write Single Compat.TPane.Single 0 value',
    'cast-control-local-routine=Casts 71 call Cardinal Casts.Named.Cardinal 63 -',
    'cast-control-local-constant=Casts 72 read Double Casts.Named.Double 69 -'];

  { the rows of a for..in whose collection is no local, parameter or field with a written type }
  CT_LOOPS: TArray<string> = [
    'loop-local-constant=Loops 85 call GetEnumerator System.@intrinsic.ForIn.GetEnumerator 0 intrinsic',
    'loop-local-constant-move=Loops 85 call MoveNext System.@intrinsic.ForIn.MoveNext 0 intrinsic',
    'loop-local-constant-current=Loops 85 member-access Current System.@intrinsic.ForIn.Current 0 intrinsic',
    'loop-unit-constant=Loops 86 call GetEnumerator System.@intrinsic.ForIn.GetEnumerator 0 intrinsic',
    'loop-element=Loops 92 call GetEnumerator System.@intrinsic.ForIn.GetEnumerator 0 intrinsic',
    'loop-variable-without-type=Loops 94 call GetEnumerator System.@intrinsic.ForIn.GetEnumerator 0 intrinsic',
    'loop-library-property=Loops 95 call GetEnumerator System.@intrinsic.ForIn.GetEnumerator 0 intrinsic'];
  CT_LOOPS_ALWAYS: TArray<string> = [
    'loop-control-record=Loops 96 call GetEnumerator Loops.TWalk.GetEnumerator 27 -',
    'loop-control-record-of-function=Loops 97 call GetEnumerator Loops.TWalk.GetEnumerator 27 -',
    'loop-control-library-class=Loops 98 call GetEnumerator Shelf.TPages.GetEnumerator 0 -'];

  { TSame = type TBase has the members and the ancestors of TBase and is no TBase }
  CT_TWINS: TArray<string> = [
    'twin-argument=Twins 123 call Take Twins.TSink.Take 46 -',
    'twin-descendant=Twins 124 call Take Twins.TSink.Take 46 -',
    'twin-plain-alias-of-it=Twins 125 call Take Twins.TSink.Take 46 -',
    'twin-own-overload=Twins 127 call Keep Twins.TSink.Keep 48 -',
    'twin-not-its-overload=Twins 128 call Keep Twins.TSink.Keep 47 -',
    'twin-control-cast=Twins 126 call Take Twins.TSink.Take 45 -',
    'twin-control-ancestor=Twins 112 call Far Twins.TSink.Far 49 -',
    'twin-control-ancestor-of-descendant=Twins 113 call Far Twins.TSink.Far 49 -',
    'twin-member=Twins 114 call Ping Twins.TBase.Ping 14 -',
    'twin-member-of-second=Twins 116 call Ping Twins.TBase.Ping 14 -',
    'twin-member-of-record=Twins 119 call Move Twins.TSpot.Move 29 -',
    'twin-member-of-interface=Twins 121 call Serve Twins.ISvc.Serve 34 -',
    'twin-inherited=Twins 69 call Ping Twins.TBase.Ping 14 -'];

  { a property that a class republishes, a value of a generic ancestor, a real constant without a type, a condition in the arguments }
  CT_REST: TArray<string> = [
    'rest-republished-property=Rest 94 call Holds Rest.Holds 47 -',
    'rest-generic-ancestor=Rest 95 call Holds Rest.Holds 47 -',
    'rest-member-of-generic-ancestor=Rest 96 call Holds Rest.Holds 47 -',
    'rest-member-of-far-ancestor=Rest 97 call Holds Rest.Holds 47 -',
    'rest-control-interface=Rest 98 call Holds Rest.Holds 46 -',
    'rest-interface-below-strong-alias=Rest 127 call Fit Rest.Fit 121 -',
    'rest-control-interface-itself=Rest 128 call Fit Rest.Fit 117 -',
    'rest-real-constant=Rest 103 call Near Rest.Near 48 - ?',
    'rest-control-extended=Rest 104 call Near Rest.Near 48 -',
    'rest-control-single=Rest 105 call Near Rest.Near 49 -',
    'rest-real-constants-only=Rest 148 call Near Rest.Near 48 -',
    'rest-real-literal-stays-open=Rest 149 call Near Rest.Near 48 - ?',
    'rest-condition-off=Rest 106 call Put Rest.Put 50 -',
    'rest-condition-with-else=Rest 108 call Put Rest.Put 50 -',
    'rest-condition-on=Rest 134 call Put Rest.Put 51 -',
    'rest-condition-not-defined=Rest 135 call Put Rest.Put 50 -',
    'rest-condition-over-lines=Rest 136 call Put Rest.Put 51 -',
    'rest-condition-around-name=Rest 141 call Put Rest.Put 51 -',
    'rest-condition-begun-before=Rest 143 call Put Rest.Put 51 -',
    'rest-control-comment=Rest 107 call Put Rest.Put 50 -'];

  { the project has its own copy of a unit of the library, and its program uses it }
  CT_COPY: TArray<string> = [
    'copy-property=uUse 9 member-access HasValue uBox.TBox.GetHasValue 11 -',
    'copy-method=uUse 10 call GetValueOrDefault uBox.TBox.GetValueOrDefault 13 -',
    'copy-field=uUse 10 member-access Value uBox.TBox.Value 15 -',
    'copy-plain-class=uUse 11 member-access Go uBox.TPlain.Go 18 -',
    'copy-control-library=Ad.dpr 6 call Give uCont.TCont.Give 0 -'];

  { `uses OldShelf` with the unit alias OldShelf=uShelfNew of the project, a unit of the library }
  CT_ALIAS: TArray<string> = [
    'alias-method=uUser 14 call Put uShelfNew.TShelf.Put 0 -',
    'alias-type-with-unit=uUser 15 call Put uShelfNew.TShelf.Put 0 -',
    'alias-routine=uUser 16 call MakeShelf uShelfNew.MakeShelf 0 -',
    'alias-routine-with-unit=uUser 17 call MakeShelf uShelfNew.MakeShelf 0 -',
    'alias-unit-name=uUser 17 read OldShelf OldShelf 0 namespace',
    'alias-cast=uUser 18 call TShelf uShelfNew.TShelf 0 type'];

  { two programs with another unit behind the alias: nothing is known }
  CT_ALIAS_TWO: TArray<string> = [
    'alias-two-routine=uUser 16 call MakeShelf - 0 -',
    'alias-two-routine-with-unit=uUser 17 call MakeShelf - 0 -',
    'alias-two-cast=uUser 18 call TShelf - 0 -'];

  { for..in over a string, an array and a set never calls the GetEnumerator of a helper }
  CT_HELPER: TArray<string> = [
    'helper-string=StrHelp 63 call GetEnumerator System.@intrinsic.ForIn.GetEnumerator 0 intrinsic',
    'helper-string-move=StrHelp 63 call MoveNext System.@intrinsic.ForIn.MoveNext 0 intrinsic',
    'helper-array=StrHelp 65 call GetEnumerator System.@intrinsic.ForIn.GetEnumerator 0 intrinsic',
    'helper-set=StrHelp 67 call GetEnumerator System.@intrinsic.ForIn.GetEnumerator 0 intrinsic',
    'helper-control-class=StrHelp 69 call GetEnumerator StrHelp.TShelf.GetEnumerator 28 -',
    'helper-control-written=StrHelp 71 call GetEnumerator StrHelp.TTextHelper.GetEnumerator 16 -'];

  OFF_MARK = 'off-'; { the same row with the switch set: it must be missing }

function WithoutSwitch(const ARows: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Row: string in ARows do Result:= Result + [OFF_MARK + Row];
end;

function IdsOf(const ARows: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Row: string in ARows do Result:= Result + [Row.Split(['='])[0]];
end;

procedure TDLTV313indexResolverTest.CheckFolder(AFx: TC4Fx; const AFolder: string; const ARows: TArray<string>);
begin
  if not TDirectory.Exists(AFx.P(AFolder)) then AFx.CopyFixture(FIXTURES + AFolder, AFolder);
  var Lib: string:= 'none';
  if TDirectory.Exists(AFx.P(AFolder + LIBRARY_FOLDER)) then
  begin
    Lib:= AFx.P(AFolder + LIBRARY_FOLDER + '.sqlite');
    AFx.Run(['index', AFx.P(AFolder + LIBRARY_FOLDER), '--db', Lib, '--deep']);
  end;
  if TFile.Exists(AFx.P(AFolder + '.sqlite')) then TFile.Delete(AFx.P(AFolder + '.sqlite'));
  AFx.Run(['index', AFx.P(AFolder), '--db', AFx.P(AFolder + '.sqlite'), '--deep', '--library-db', Lib]);
  var Answer: string:= AFx.Run(['sql', '--db', AFx.P(AFolder + '.sqlite'), '--limit', '0', '--query',
    'SELECT ''['' || replace(replace(f.path, ''' + AFx.P(AFolder) + '\'', ''''), ''.pas'', '''') || '' '' || r.start_line || '' '' || r.kind || '' '' || r.name_text || '' '' || ' +
    'COALESCE(s.qualified_name, r.external_target, ''-'') || '' '' || COALESCE(s.start_line, 0) || '' '' || COALESCE(r.external_kind, ''-'') || ' +
    'CASE c.confidence WHEN ''ambiguous'' THEN '' ?'' ELSE '''' END || '']'' AS r ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges c ON c.ref_id = r.id LEFT JOIN symbols s ON s.id = COALESCE(c.target_symbol_id, r.symbol_id)']).Out;
  for var Row: string in ARows do
  begin
    var Parts: TArray<string>:= Row.Split(['='], 2);
    var IsThere: Boolean:= Answer.Contains('[' + Parts[1] + ']');
    FRec.Add(Parts[0], Answer.Contains('[') and (IsThere <> Parts[0].StartsWith(OFF_MARK)), '[' + Parts[1] + '] in ' + Copy(Answer, 1, SHOWN_OUT));
  end;
end;

procedure TDLTV313indexResolverTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v313indexresolver');
  try
    Fx.CopyFixture(FIXTURES + 'rcasts' + LIBRARY_FOLDER, 'rcasts' + LIBRARY_FOLDER);
    CheckFolder(Fx, 'rcasts', CT_CASTS);
    Fx.CopyFixture(FIXTURES + 'rforin' + LIBRARY_FOLDER, 'rforin' + LIBRARY_FOLDER);
    CheckFolder(Fx, 'rforin', CT_LOOPS + CT_LOOPS_ALWAYS);
    SetEnvironmentVariable(FORIN_OFF, '1');
    try
      CheckFolder(Fx, 'rforin', WithoutSwitch(CT_LOOPS));
    finally
      SetEnvironmentVariable(FORIN_OFF, nil);
    end;
    CheckFolder(Fx, 'ralias', CT_TWINS);
    CheckFolder(Fx, 'rrest', CT_REST);
    Fx.CopyFixture(FIXTURES + 'rcopy' + LIBRARY_FOLDER, 'rcopy' + LIBRARY_FOLDER);
    CheckFolder(Fx, 'rcopy', CT_COPY);
    Fx.CopyFixture(FIXTURES + 'runit' + LIBRARY_FOLDER, 'runit' + LIBRARY_FOLDER);
    CheckFolder(Fx, 'runit', CT_ALIAS);
    Fx.CopyFixture(FIXTURES + 'runittwo' + LIBRARY_FOLDER, 'runittwo' + LIBRARY_FOLDER);
    CheckFolder(Fx, 'runittwo', CT_ALIAS_TWO);
    CheckFolder(Fx, 'rhelp', CT_HELPER);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV313indexResolverTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV313indexResolverTest.V313indexResolverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V313indexResolverCheck', IdsOf(CT_CASTS + CT_LOOPS + CT_LOOPS_ALWAYS + WithoutSwitch(CT_LOOPS) + CT_TWINS + CT_REST + CT_COPY + CT_ALIAS + CT_ALIAS_TWO + CT_HELPER));
  TDUnitX.RegisterTestFixture(TDLTV313indexResolverTest);

end.