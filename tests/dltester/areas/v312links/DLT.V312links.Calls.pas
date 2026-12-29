unit DLT.V312links.Calls;

/// <summary>2.12 LINKS312: which overload a call names when the types of its arguments prove one, and members behind the
/// types that generic classes declare inside.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One index per fixture folder; every check reads one row of it.</summary>
  [TestFixture]
  [Category('v312links')]
  TDLTV312linksCallsTest = class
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
    procedure V312linksCallsCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils;

const
  FIXTURES  = 'tests\dltester\areas\v312links\fixtures\';
  LIBRARY_FOLDER = 'lib'; { fixture folder + lib = the library that folder sees }
  SHOWN_OUT = 7000;   { characters of the tool output in a failure message }

  { check id = unit, line and name of a reference, then the line of the declaration it is bound to, ? for a choice that
    is not proven, - for none }
  CT_NESTED: TArray<string> = [
    'nested-alias-of-generic-nested=Lists 55 LeftMost Lists.TWalk.TNode.LeftMost 21',
    'nested-field-of-generic-nested=Lists 56 Value Lists.TWalk.TNode.Value 20',
    'nested-cast=Lists 57 LeftMost Lists.TWalk.TNode.LeftMost 21',
    'nested-pointer-to-alias=Lists 58 Turn Shapes.TMoves.TItem.Turn 20',
    'nested-cast-pointer-to-alias=Lists 59 Turn Shapes.TMoves.TItem.Turn 20',
    'cast-plain-beside-generic=Lists 60 CountOf Shapes.ICounted.CountOf 7',
    'cast-generic-beside-plain=Lists 61 FirstOf Lists.ICounted.FirstOf 12',
    'nested-hides-unit-type=Lists 62 Wrong - 0'];

  { a row with open- in its id is a call no type proves: it must stay a choice }
  CT_CHOICE: TArray<string> = [
    'choice-text-sum=Choice 95 Put Choice.TSink.Put 28',
    'choice-length-of-text=Choice 96 Put Choice.TSink.Put 29',
    'choice-constant-of-one-character=Choice 97 Put Choice.TSink.Put 33',
    'choice-constant-text=Choice 98 Put Choice.TSink.Put 28',
    'choice-comparison=Choice 99 Put Choice.TSink.Put 32',
    'choice-descendant=Choice 100 Put Choice.TSink.Put 34',
    'choice-enum-value=Choice 101 Put Choice.TSink.Put 35',
    'choice-set-of-enum=Choice 102 Put Choice.TSink.Put 36',
    'choice-conditional-text=Choice 103 Put Choice.TSink.Put 28',
    'choice-open-length-of-array=Choice 104 Put Choice.TSink.Put 28 ?',
    'choice-open-unknown-type=Choice 105 Put Choice.TSink.Put 28 ?',
    'choice-open-two-interfaces=Choice 106 Take Choice.TSink.Take 37 ?',
    'choice-second-of-two-class=Choice 107 Pair Choice.TSink.Pair 39',
    'choice-second-of-two-number=Choice 108 Pair Choice.TSink.Pair 41',
    'choice-open-second-of-two=Choice 109 Pair Choice.TSink.Pair 39 ?',
    'choice-plain-before-generic=Choice 110 Gen Choice.TSink.Gen 43',
    'choice-generic-by-inference=Choice 111 Gen Choice.TSink.Gen 44',
    'choice-type-argument=Choice 112 Gen Choice.TSink.Gen 44',
    'choice-type-argument-two=Choice 113 Gen Choice.TSink.Gen 45',
    'choice-receiver-argument=Choice 114 Add Choice.TBag.Add 49',
    'choice-receiver-same-instance=Choice 115 Add Choice.TBag.Add 51',
    'choice-ancestor-argument=Choice 116 Add Choice.TBag.Add 49',
    'choice-ancestor-argument-array=Choice 117 Add Choice.TBag.Add 50',
    'choice-exact-array=Vectors 21 Equals Vectors.Vector.Equals 14',
    'choice-length-beside-bytes=Spans 17 Range Spans.TSpan.Range 8',
    'choice-word-beside-bytes=Spans 18 Range Spans.TSpan.Range 8',
    'choice-bytes-beside-length=Spans 19 Range Spans.TSpan.Range 7'];

  { the lines of Values.pas; each target is what the compiler chose (Delphi 13, Win64) }
  CT_VALUES: TArray<string> = [
    'value-constructor=Values 68 Put Values.TOut.Put 48',
    'value-constructor-text=Values 69 Put Values.TOut.Put 48',
    'value-helper-on-type=Values 70 Put Values.TOut.Put 47',
    'value-helper-on-value=Values 71 Put Values.TOut.Put 47',
    'value-enum-qualified=Values 72 Opt Values.TOut.Opt 51',
    'value-enum-scoped=Values 73 Opt Values.TOut.Opt 52',
    'value-helper-result=Values 74 One Values.TOut.One 54',
    'value-array-of-generic=Values 74 Glue Values.TTextHelper.Glue 21',
    'value-array-property=Values 75 Glue Values.TTextHelper.Glue 21',
    'value-array-function=Values 76 Glue Values.TTextHelper.Glue 21',
    'value-arrays-joined=Values 77 Glue Values.TTextHelper.Glue 21',
    'value-array-copy=Values 78 Glue Values.TTextHelper.Glue 21',
    'value-list-of-texts=Values 79 Glue Values.TTextHelper.Glue 21',
    'value-character-of-text=Values 80 One Values.TOut.One 53',
    'value-generic-ancestor=Values 81 Add Values.TBox.Add 33',
    'value-generic-array=Values 82 Add Values.TBox.Add 32',
    'value-generic-constructor=Values 83 Add Values.TBox.Add 33',
    'value-sizeof=Values 84 Load Values.TOut.Load 56',
    'value-native-width=Values 85 Load Values.TOut.Load 57'];

  { the type of a call that has overloads: the number of arguments leaves one result type, or the step stays open }
  CT_STEPS: TArray<string> = [
    'step-escaped-name=Loops 34 Run Loops.ILoop.Run 12',
    'step-plain-name=Loops 35 Tasks Loops.ILoop.Tasks 11',
    'step-behind-step=Loops 35 Run Loops.ILoop.Run 12',
    'step-next-line=Loops 37 Tasks Loops.ILoop.Tasks 11',
    'step-open-two-results=Loops 38 Run - 0',
    'step-escaped-overload=Loops 34 &For Loops.Par.&For 21'];

  { a helper in the project for an ancestor of a library class; a class reference of the project }
  CT_HEIRS: TArray<string> = [
    'heir-helped-type=Heirs 27 PutInt Heirs.TFlowHelper.PutInt 10',
    'heir-descendant=Heirs 28 PutInt Heirs.TFlowHelper.PutInt 10',
    'heir-nearer-member=Heirs 29 Lock Flows.TFileFlow.Lock 0',
    'heir-class-reference=Heirs 30 ClassName System.TObject.ClassName 0',
    'heir-dictionary-value=Heirs 36 PutInt Heirs.TFlowHelper.PutInt 10',
    'heir-dictionary-pair=Heirs 37 Reset Flows.TLink.Reset 0',
    'heir-own-ancestor-beside-library=Bags 24 Put Bags.TBag.Put 12',
    'heir-array-beside-library=Bags 25 Put Bags.TBag.Put 10',
    'heir-library-interface=Bags 26 Put Bags.TBag.Put 11'];

function IdsOf(const ARows: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Row: string in ARows do Result:= Result + [Row.Split(['='])[0]];
end;

{ ARows: id=what must stand between [ and ] in the list of references. }
procedure TDLTV312linksCallsTest.CheckFolder(AFx: TC4Fx; const AFolder: string; const ARows: TArray<string>);
begin
  AFx.CopyFixture(FIXTURES + AFolder, AFolder);
  var Lib: string:= 'none';
  if TDirectory.Exists(AFx.P(AFolder + LIBRARY_FOLDER)) then
  begin
    Lib:= AFx.P(AFolder + LIBRARY_FOLDER + '.sqlite');
    AFx.Run(['index', AFx.P(AFolder + LIBRARY_FOLDER), '--db', Lib, '--deep']);
  end;
  AFx.Run(['index', AFx.P(AFolder), '--db', AFx.P(AFolder + '.sqlite'), '--deep', '--library-db', Lib]);
  var Answer: string:= AFx.Run(['sql', '--db', AFx.P(AFolder + '.sqlite'), '--limit', '0', '--query',
    'SELECT ''['' || replace(replace(f.path, ''' + AFx.P(AFolder) + '\'', ''''), ''.pas'', '''') || '' '' || r.start_line || '' '' || r.name_text || '' '' || ' +
    'COALESCE(s.qualified_name, r.external_target, ''-'') || '' '' || COALESCE(s.start_line, 0) || CASE c.confidence WHEN ''ambiguous'' THEN '' ?'' ELSE '''' END || '']'' AS r ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges c ON c.ref_id = r.id LEFT JOIN symbols s ON s.id = COALESCE(c.target_symbol_id, r.symbol_id)']).Out;
  for var Row: string in ARows do
  begin
    var Parts: TArray<string>:= Row.Split(['='], 2);
    FRec.Add(Parts[0], Answer.Contains('[' + Parts[1] + ']'), 'wanted [' + Parts[1] + '] in ' + Copy(Answer, 1, SHOWN_OUT));
  end;
end;

procedure TDLTV312linksCallsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v312linkscalls');
  try
    CheckFolder(Fx, 'nested', CT_NESTED);
    CheckFolder(Fx, 'choice', CT_CHOICE + CT_VALUES);
    CheckFolder(Fx, 'steps', CT_STEPS);
    Fx.CopyFixture(FIXTURES + 'heirs' + LIBRARY_FOLDER, 'heirs' + LIBRARY_FOLDER);
    CheckFolder(Fx, 'heirs', CT_HEIRS);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV312linksCallsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV312linksCallsTest.V312linksCallsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V312linksCallsCheck', IdsOf(CT_NESTED + CT_CHOICE + CT_VALUES + CT_STEPS + CT_HEIRS));
  TDUnitX.RegisterTestFixture(TDLTV312linksCallsTest);

end.