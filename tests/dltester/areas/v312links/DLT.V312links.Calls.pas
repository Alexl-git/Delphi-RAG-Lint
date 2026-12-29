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

  { a property with an index beside a value that takes one; each target is what the compiler chose (Delphi 13, both platforms).
    A row with open- in its id: the property is a library's, its index is not read there }
  CT_SLOTS: TArray<string> = [
    'slot-property=Slots 164 Put Slots.TOut.Put 57',
    'slot-property-sum=Slots 165 Put Slots.TOut.Put 57',
    'slot-default=Slots 166 Put Slots.TOut.Put 57',
    'slot-own=Slots 167 Put Slots.TOut.Put 57',
    'slot-self=Slots 168 Put Slots.TOut.Put 57',
    'slot-self-default=Slots 169 Put Slots.TOut.Put 57',
    'slot-chain=Slots 170 Put Slots.TOut.Put 57',
    'slot-behind-function=Slots 171 Put Slots.TOut.Put 57',
    'slot-default-of-result=Slots 172 Put Slots.TOut.Put 57',
    'slot-then-character=Slots 174 Put Slots.TOut.Put 58',
    'slot-default-then-character=Slots 175 Put Slots.TOut.Put 58',
    'slot-two-indexes=Slots 176 Put Slots.TOut.Put 57',
    'slot-two-indexes-own=Slots 177 Put Slots.TOut.Put 57',
    'slot-two-indexes-then-character=Slots 178 Put Slots.TOut.Put 58',
    'slot-class-property=Slots 179 Put Slots.TOut.Put 57',
    'slot-class-property-own=Slots 180 Put Slots.TOut.Put 57',
    'slot-class-property-of-value=Slots 181 Put Slots.TOut.Put 57',
    'slot-list=Slots 182 Put Slots.TOut.Put 60',
    'slot-list-own=Slots 183 Put Slots.TOut.Put 60',
    'slot-list-element=Slots 184 Put Slots.TOut.Put 57',
    'slot-list-character=Slots 185 Put Slots.TOut.Put 58',
    'slot-mark=Slots 186 Put Slots.TOut.Put 58',
    'slot-number=Slots 187 Put Slots.TOut.Put 59',
    'slot-record=Slots 192 Put Slots.TOut.Put 57',
    'slot-record-default=Slots 193 Put Slots.TOut.Put 57',
    'slot-pointer=Slots 194 Put Slots.TOut.Put 57',
    'slot-element=Slots 196 Put Slots.TOut.Put 57',
    'slot-element-default=Slots 197 Put Slots.TOut.Put 57',
    'slot-hard-cast=Slots 199 Put Slots.TOut.Put 57',
    'character-parameter=Slots 200 Put Slots.TOut.Put 58',
    'character-field=Slots 201 Put Slots.TOut.Put 58',
    'character-field-of-value=Slots 202 Put Slots.TOut.Put 58',
    'character-plain-property=Slots 203 Put Slots.TOut.Put 58',
    'character-plain-property-of-value=Slots 204 Put Slots.TOut.Put 58',
    'character-of-result=Slots 205 Put Slots.TOut.Put 58',
    'character-of-call=Slots 206 Put Slots.TOut.Put 58',
    'character-of-own-result=Slots 207 Put Slots.TOut.Put 58',
    'character-record-field=Slots 208 Put Slots.TOut.Put 58',
    'element-field=Slots 211 Put Slots.TOut.Put 57',
    'element-field-of-value=Slots 212 Put Slots.TOut.Put 57',
    'element-character=Slots 213 Put Slots.TOut.Put 58',
    'element-character-comma=Slots 214 Put Slots.TOut.Put 58',
    'element-fixed=Slots 215 Put Slots.TOut.Put 57',
    'element-fixed-character=Slots 216 Put Slots.TOut.Put 58',
    'grid-cell=Slots 217 Put Slots.TOut.Put 57',
    'grid-cell-twice=Slots 218 Put Slots.TOut.Put 57',
    'nest-cell=Slots 220 Put Slots.TOut.Put 57',
    'nest-cell-twice=Slots 221 Put Slots.TOut.Put 57',
    'pointer-element=Slots 224 Put Slots.TOut.Put 57',
    'element-unit=Slots 227 Put Slots.TOut.Put 57',
    'element-unit-character=Slots 228 Put Slots.TOut.Put 58',
    'with-slot=Slots 231 Put Slots.TOut.Put 57',
    'with-two-indexes=Slots 233 Put Slots.TOut.Put 57',
    'with-list=Slots 234 Put Slots.TOut.Put 60',
    'with-element=Slots 235 Put Slots.TOut.Put 57',
    'with-record-slot=Slots 239 Put Slots.TOut.Put 57',
    'slot-interface=Slots 247 Put Slots.TOut.Put 57',
    'open-shelf-with=Readers 42 Put Readers.TReader.Put 11 ?'];

  { a method that a nearer class declares again, with the type parameter filled in or under another name of the type; numbers
    of SizeOf and Length; a helper beside its type; a call by inherited alone; the element of an array of an own type. Targets as the compiler chose; open- where the platforms
    differ or the choice is not proven }
  CT_AGAIN: TArray<string> = [
    'inherited-named-of-constructor=Boxes 132 Create Boxes.TOwned.Create 33',
    'inherited-named-beside-class-destructor=Boxes 137 Destroy Boxes.TOwned.Destroy 34',
    'char-both=Boxes 190 Swap Boxes.TText.Swap 49',
    'open-char-beside-unread=Boxes 191 Swap Boxes.TText.Swap 49 ?',
    'inherited-beside-class-constructor=Boxes 152 Create Boxes.TOwned.Create 33',
    'inherited-alone-destroy=Boxes 157 Destroy Boxes.TOwned.Destroy 34',
    'sum-fixed-array=Sums 113 Put Sums.TOut.Put 11',
    'sum-fixed-array-element=Sums 114 Put Sums.TOut.Put 8',
    'sum-of-bytes=Sums 115 Pair Sums.TOut.Pair 14',
    'sum-of-word=Sums 116 Pair Sums.TOut.Pair 14',
    'sum-behind-literal=Sums 117 Pair Sums.TOut.Pair 14',
    'sum-none=Sums 118 Pair Sums.TOut.Pair 12',
    'open-sum-unsigned=Sums 119 Half Sums.TOut.Half 17 ?',
    'sum-size-and-cardinal=Sums 120 Least Sums.TOut.Least 19',
    'sum-cardinal-and-size=Sums 121 Least Sums.TOut.Least 19',
    'sum-size-and-integer=Sums 122 Least Sums.TOut.Least 20',
    'sum-size-and-int64=Sums 123 Least Sums.TOut.Least 19',
    'open-sum-word-and-size=Sums 124 Least Sums.TOut.Least 19 ?',
    'inherited-alone-of-constructor=Boxes 167 Create Boxes.TMiddle.Create 26',
    'inherited-alone=Boxes 172 Go Boxes.TMiddle.Go 27',
    'helper-of-named-twice=Boxes 186 Create Boxes.TBoxHelper.Create 19',
    'helper-before-own=Boxes 187 Create Boxes.TBoxHelper.Create 17',
    'helper-before-own-same=Boxes 188 Create Boxes.TBoxHelper.Create 18',
    'helper-has-none=Boxes 189 Create Boxes.TBox.Create 14',
    'array-of-inline-variable=Pieces 34 Take Pieces.Take 8',
    'array-of-variable=Pieces 35 Take Pieces.Take 8',
    'array-class-by-unit=Pieces 36 Take Pieces.Take 9',
    'kind-function-named-as-class=Kinds 118 Put Kinds.TOut.Put 22',
    'kind-function-of-self=Kinds 119 Put Kinds.TOut.Put 22',
    'kind-field=Kinds 120 Put Kinds.TOut.Put 26',
    'kind-self=Kinds 121 Put Kinds.TOut.Put 24',
    'kind-class-type=Kinds 122 Put Kinds.TOut.Put 22 ?',
    'kind-conditional-constant-list=Kinds 139 All Kinds.TOut.All 28',
    'kind-constant-list=Kinds 140 All Kinds.TOut.All 28',
    'kind-marks=Kinds 141 All Kinds.TOut.All 28',
    'kind-marks-literal-first=Kinds 142 All Kinds.TOut.All 28',
    'kind-mark-and-text=Kinds 143 All Kinds.TOut.All 27',
    'kind-mark-and-variable=Kinds 144 All Kinds.TOut.All 27',
    'kind-conditional-constant=Kinds 145 Put Kinds.TOut.Put 23',
    'open-kind-conditional-constant=Kinds 146 Put Kinds.TOut.Put 22',
    'kind-choice-literal-and-mark=Kinds 147 Put Kinds.TOut.Put 23',
    'kind-choice-literal-and-cast=Kinds 148 Put Kinds.TOut.Put 23',
    'kind-choice-character-and-literal=Kinds 149 Put Kinds.TOut.Put 23',
    'kind-choice-literals=Kinds 150 Put Kinds.TOut.Put 23',
    'kind-choice-literal-and-text=Kinds 151 Put Kinds.TOut.Put 22',
    'kind-choice-mark-and-text=Kinds 152 Put Kinds.TOut.Put 22',
    'kind-created-by-reference=Kinds 153 Use Kinds.TOut.Use 29',
    'kind-loaded-by-reference=Kinds 154 Use Kinds.TOut.Use 29',
    'kind-created=Kinds 155 Use Kinds.TOut.Use 29',
    'kind-created-by-reference-object=Kinds 156 Put Kinds.TOut.Put 24',
    'kind-reference=Kinds 157 Put Kinds.TOut.Put 25',
    'kind-class-name=Kinds 158 Put Kinds.TOut.Put 25',
    'kind-constant-named-create=Kinds 159 Put Kinds.TOut.Put 22',
    'kind-class-constant=Kinds 160 Put Kinds.TOut.Put 22',
    'face-self-nearer-class=Faces 132 Create Faces.TNear.Create 31',
    'face-self-nearer-class-two=Faces 133 Create Faces.TNear.Create 32',
    'self-of-class-method=Faces 138 Item Faces.TOut.Item 50',
    'self-of-class-method-own=Faces 139 Own Faces.TOut.Own 53',
    'self-of-class-method-nested=Faces 146 Item Faces.TOut.Item 50',
    'self-of-method=Faces 155 Item Faces.TOut.Item 49',
    'self-of-method-own=Faces 156 Own Faces.TOut.Own 52',
    'face-ancestor-listed-first=Faces 180 Put Faces.TOut.Put 45',
    'face-ancestor-listed-last=Faces 181 Put Faces.TOut.Put 45',
    'face-one-listed=Faces 182 Put Faces.TOut.Put 45',
    'face-ancestor-listed-again=Faces 183 Put Faces.TOut.Put 45',
    'face-only-ancestor-listed=Faces 184 Put Faces.TOut.Put 44',
    'face-three=Faces 185 Three Faces.TOut.Three 48',
    'face-other=Faces 186 Put Faces.TOut.Put 44 ?',
    'again-inside=Again 113 Drop Again.TPieces.Drop 21',
    'again-inside-override=Again 114 Code Again.TPieces.Code 22',
    'again-inside-self=Again 115 Drop Again.TPieces.Drop 21',
    'again-inside-generic=Again 125 Drop Again.TPairs.Drop 29',
    'again-generic=Again 185 Drop Again.TPieces.Drop 21',
    'again-generic-override=Again 186 Code Again.TPieces.Code 22',
    'again-generic-array=Again 187 Many Again.TPieces.Many 23',
    'again-generic-beside-object=Again 188 Find Again.TPieces.Find 24',
    'again-other-name=Again 189 Pick Again.TPieces.Pick 25',
    'again-other-name-literal=Again 190 Pick Again.TPieces.Pick 25',
    'again-generic-heir=Again 191 Drop Again.TPairs.Drop 29',
    'again-override-other-name=Again 192 Size Again.TSecond.Size 40',
    'again-override-text=Again 193 Size Again.TFirst.Size 34',
    'again-const=Again 194 Mark Again.TSecond.Mark 41',
    'again-const-literal=Again 195 Mark Again.TSecond.Mark 41',
    'again-const-text=Again 196 Mark Again.TFirst.Mark 36',
    'open-own-type-integer=Again 197 Kind Again.TSecond.Kind 42 ?',
    'open-own-type=Again 198 Kind Again.TSecond.Kind 42 ?',
    'number-times-size=Numbers 136 One Numbers.TSum.One 12',
    'number-size-times=Numbers 137 One Numbers.TSum.One 12',
    'number-fixed-length=Numbers 138 One Numbers.TSum.One 12',
    'number-fixed-length-less=Numbers 139 One Numbers.TSum.One 12',
    'number-length-times-size=Numbers 140 One Numbers.TSum.One 12',
    'open-number-native=Numbers 141 One Numbers.TSum.One 12 ?',
    'number-size-and-cardinal=Numbers 142 Two Numbers.TSum.Two 16',
    'number-length-and-fixed=Numbers 143 Two Numbers.TSum.Two 15',
    'number-cardinal-and-size=Numbers 144 Two Numbers.TSum.Two 16',
    'number-size-and-integer=Numbers 145 Two Numbers.TSum.Two 15',
    'number-native-times=Numbers 146 Room Numbers.TSum.Room 17',
    'number-native-and-integer=Numbers 147 Room Numbers.TSum.Room 17',
    'number-length-beside-arrays=Numbers 148 Check Numbers.TSum.Check 20',
    'open-number-bytes-beside-generic=Numbers 149 Check Numbers.TSum.Check 19 ?',
    'number-size-unsigned=Numbers 150 Sign Numbers.TSum.Sign 22',
    'number-times-size-unsigned=Numbers 151 Sign Numbers.TSum.Sign 23',
    'open-number-narrow-unsigned=Numbers 152 Sign Numbers.TSum.Sign 22 ?',
    'open-number-below-zero=Numbers 153 Sign Numbers.TSum.Sign 22 ?',
    'date-routine-named-as-type=Numbers 154 Day Numbers.TSum.Day 26',
    'date-result=Numbers 155 Day Numbers.TSum.Day 26',
    'date-variable=Numbers 156 Day Numbers.TSum.Day 26',
    'cell-own-type=Cells 22 FCells element Cells.TCell',
    'cell-own-type-of-list=Cells 23 FMore element Cells.TCell',
    'cell-other-name=Cells 24 FRooms element Cells.TRoom'];

  { the index of a library: System itself declares TDateTime there }
  CT_DATES: TArray<string> = [
    'date-of-system-result=Days 33 Put Days.TDays.Put 9',
    'date-of-system-variable=Days 34 Put Days.TDays.Put 9'];

  { a helper the unit does not use: only a variable or field declared where it is seen has it; `inherited;` of a message method }
  CT_HELPED: TArray<string> = [
    'helper-unseen-local=UserU 12 Show Plain.TBox.Show 6',
    'helper-of-field-elsewhere=UserU 13 Show Help.TBoxHelper.Show 6',
    'helper-unseen-property=UserU 14 Show Plain.TBox.Show 6',
    'helper-unseen-index-property=UserU 17 Show Plain.TBox.Show 6',
    'helper-of-variable-elsewhere=UserU 19 Show Help.TBoxHelper.Show 6',
    'helper-unseen-pointer=UserU 22 Show Plain.TBox.Show 6',
    'helper-unseen-cast=UserU 23 Show Plain.TBox.Show 6',
    'helper-unseen-type-name=UserU 24 Make Plain.TBox.Make 7',
    'helper-unseen-element=UserU 25 Show Plain.TBox.Show 6',
    'helper-unseen-element-elsewhere=UserU 26 Show Plain.TBox.Show 6',
    'helper-of-record-field=UserU 28 Show Help.TBoxHelper.Show 6',
    'message-other-parameter=Mess 32 WMSize Mess.TMid.WMSize 13',
    'message-other-message=Mess 33 WMOther Mess.TBase.WMOther 8',
    'message-on-next-line=Mess 36 WMLate Mess.TBase.WMLate 10'];

  { a type parameter beside a private type of its name; a helped type beside another type of its name }
  CT_NAMED: TArray<string> = [
    'helper-over-short-alias=Cover 24 Show Cover.TCellHelper.Show 11',
    'helper-hidden-beside-result=Reader 16 AddAll Lists.TLines.AddAll 7',
    'helper-unseen-late-uses=Reader 21 Make Plain.TBox.Make 7',
    'open-type-parameter-value=Maybes 57 Add Maybes.TText.Add 13 ?',
    'open-type-parameter-result=Maybes 58 Add Maybes.TText.Add 13 ?',
    'helper-of-one-of-two-names=Uses2 10 Make Help.TBoxHelper.Make 7',
    'helper-of-variable-one-of-two=Uses2 11 Show Help.TBoxHelper.Show 6'];

  { two helpers of one type: a cast of a variable to its own type keeps the helper of the place the variable was declared at, a cast
    to another type, of a property, a call or an element takes the one of the site; each target is what both compilers chose }
  CT_CASTS: TArray<string> = [
    'two-own-variable=UOwn 20 Who LibH.TLibHA.Who 6',
    'two-own-brackets=UOwn 22 Who LibH.TLibHA.Who 6',
    'two-own-cast=UOwn 23 Who LibH.TLibHA.Who 6',
    'two-own-cast-brackets=UOwn 24 Who LibH.TLibHA.Who 6',
    'two-own-cast-twice=UOwn 25 Who LibH.TLibHA.Who 6',
    'two-own-cast-unit-type=UOwn 27 Who LibH.TLibHA.Who 6',
    'two-own-cast-local=UOwn 28 Who UOwn.TOwnA.Who 6',
    'two-own-cast-from-object=UOwn 29 Who UOwn.TOwnA.Who 6',
    'two-own-cast-local-object=UOwn 30 Who UOwn.TOwnA.Who 6',
    'two-own-cast-descendant=UOwn 31 Who UOwn.TOwnA.Who 6',
    'two-own-cast-to-descendant=UOwn 32 Who UOwn.TOwnA.Who 6',
    'two-own-cast-pointer=UOwn 33 Who UOwn.TOwnA.Who 6',
    'two-own-cast-field=UOwn 34 Who LibH.TLibHA.Who 6',
    'two-own-cast-property=UOwn 35 Who UOwn.TOwnA.Who 6',
    'two-own-cast-dereferenced=UOwn 38 Who UOwn.TOwnA.Who 6',
    'two-own-dereferenced=UOwn 39 Who UOwn.TOwnA.Who 6',
    'two-own-element=UOwn 40 Who UOwn.TOwnA.Who 6',
    'two-own-cast-element=UOwn 41 Who UOwn.TOwnA.Who 6',
    'two-own-record-cast=UOwn 45 Who LibH.TLibHR.Who 9',
    'two-own-record-cast-local=UOwn 46 Who UOwn.TOwnR.Who 9',
    'two-own-record-cast-field=UOwn 47 Who LibH.TLibHR.Who 9',
    'two-own-with-variable=UOwn 49 Who LibH.TLibHA.Who 6',
    'two-later-variable=ULater 11 Who LibH.TLibHA.Who 6',
    'two-later-brackets=ULater 13 Who LibH.TLibHA.Who 6',
    'two-later-cast=ULater 14 Who LibH.TLibHA.Who 6',
    'two-later-cast-brackets=ULater 15 Who LibH.TLibHA.Who 6',
    'two-later-cast-twice=ULater 16 Who LibH.TLibHA.Who 6',
    'two-later-cast-unit-type=ULater 18 Who LibH.TLibHA.Who 6',
    'two-later-cast-local=ULater 19 Who MainH.TMainHA.Who 6',
    'two-later-cast-from-object=ULater 20 Who MainH.TMainHA.Who 6',
    'two-later-cast-local-object=ULater 21 Who MainH.TMainHA.Who 6',
    'two-later-cast-descendant=ULater 22 Who MainH.TMainHA.Who 6',
    'two-later-cast-to-descendant=ULater 23 Who MainH.TMainHA.Who 6',
    'two-later-cast-pointer=ULater 24 Who MainH.TMainHA.Who 6',
    'two-later-cast-field=ULater 25 Who LibH.TLibHA.Who 6',
    'two-later-cast-property=ULater 26 Who MainH.TMainHA.Who 6',
    'two-later-cast-dereferenced=ULater 29 Who MainH.TMainHA.Who 6',
    'two-later-dereferenced=ULater 30 Who MainH.TMainHA.Who 6',
    'two-later-element=ULater 31 Who MainH.TMainHA.Who 6',
    'two-later-cast-element=ULater 32 Who MainH.TMainHA.Who 6',
    'two-later-record-cast=ULater 36 Who LibH.TLibHR.Who 9',
    'two-later-record-cast-local=ULater 37 Who MainH.TMainHR.Who 9',
    'two-later-record-cast-field=ULater 38 Who LibH.TLibHR.Who 9',
    'two-later-with-variable=ULater 40 Who LibH.TLibHA.Who 6',
    'two-unseen-variable=UUnseen 11 Who LibH.TLibHA.Who 6',
    'two-unseen-brackets=UUnseen 13 Who LibH.TLibHA.Who 6',
    'two-unseen-cast=UUnseen 14 Who LibH.TLibHA.Who 6',
    'two-unseen-cast-brackets=UUnseen 15 Who LibH.TLibHA.Who 6',
    'two-unseen-cast-twice=UUnseen 16 Who LibH.TLibHA.Who 6',
    'two-unseen-cast-unit-type=UUnseen 18 Who LibH.TLibHA.Who 6',
    'two-unseen-cast-local=UUnseen 19 Who BaseU.TA.Who 6',
    'two-unseen-cast-from-object=UUnseen 20 Who BaseU.TA.Who 6',
    'two-unseen-cast-local-object=UUnseen 21 Who BaseU.TA.Who 6',
    'two-unseen-cast-descendant=UUnseen 22 Who BaseU.TA.Who 6',
    'two-unseen-cast-to-descendant=UUnseen 23 Who BaseU.TA.Who 6',
    'two-unseen-cast-pointer=UUnseen 24 Who BaseU.TA.Who 6',
    'two-unseen-cast-field=UUnseen 25 Who LibH.TLibHA.Who 6',
    'two-unseen-cast-property=UUnseen 26 Who BaseU.TA.Who 6',
    'two-unseen-cast-dereferenced=UUnseen 29 Who BaseU.TA.Who 6',
    'two-unseen-dereferenced=UUnseen 30 Who BaseU.TA.Who 6',
    'two-unseen-element=UUnseen 31 Who BaseU.TA.Who 6',
    'two-unseen-cast-element=UUnseen 32 Who BaseU.TA.Who 6',
    'two-unseen-record-cast=UUnseen 36 Who LibH.TLibHR.Who 9',
    'two-unseen-record-cast-local=UUnseen 37 Who BaseU.TR.Who 11',
    'two-unseen-record-cast-field=UUnseen 38 Who LibH.TLibHR.Who 9',
    'two-unseen-with-variable=UUnseen 40 Who LibH.TLibHA.Who 6'];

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
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges c ON c.ref_id = r.id LEFT JOIN symbols s ON s.id = COALESCE(c.target_symbol_id, r.symbol_id) ' +
    'UNION ALL SELECT ''['' || replace(replace(f.path, ''' + AFx.P(AFolder) + '\'', ''''), ''.pas'', '''') || '' '' || r.start_line || '' '' || r.name_text || '' element '' || t.type_qname || '']'' ' +
    'FROM ref_subscript_types t JOIN refs r ON r.id = t.ref_id JOIN files f ON f.id = r.file_id']).Out;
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
    Fx.CopyFixture(FIXTURES + 'slots' + LIBRARY_FOLDER, 'slots' + LIBRARY_FOLDER);
    CheckFolder(Fx, 'slots', CT_SLOTS);
    CheckFolder(Fx, 'again', CT_AGAIN);
    CheckFolder(Fx, 'dates', CT_DATES);
    CheckFolder(Fx, 'helped', CT_HELPED);
    CheckFolder(Fx, 'named', CT_NAMED);
    CheckFolder(Fx, 'casts', CT_CASTS);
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
  TC4Registry.Add('V312linksCallsCheck', IdsOf(CT_NESTED + CT_CHOICE + CT_VALUES + CT_STEPS + CT_HEIRS + CT_SLOTS + CT_AGAIN + CT_DATES + CT_HELPED + CT_NAMED + CT_CASTS));
  TDUnitX.RegisterTestFixture(TDLTV312linksCallsTest);

end.