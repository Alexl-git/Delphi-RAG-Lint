unit DLT.V280prec28b.Rules;

/// <summary>False positives of the default rules m to z that 2.8 removes, each with the finding that must stay.</summary>
/// <remarks>Each fixture folder under tests\lint-project is indexed on its own, then lint-all runs the one rule with an empty
/// config. A line marked // HIT must carry the rule, every other line must not; // HIT hint says that
/// the severity is hint. Category v280prec28b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per fixture unit: the finding lines are exactly the HIT lines.</summary>
  [TestFixture]
  [Category('v280prec28b')]
  TDLTV280Prec28BTest = class
  public
    /// <summary>The finding lines of a rule in a fixture unit equal its HIT lines.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFolder">Folder below tests\lint-project; a sub-folder lib is indexed first, as the library.</param>
    /// <param name="pFile">Fixture file name.</param>
    /// <param name="pHits">Expected number of HIT lines, so that an unmarked fixture cannot pass by accident.</param>
    [Test]
    [TestCase('null: a constant named Null is silent', 'null-compare,prec28b_nullcmp,uNullConst.pas,2')]
    [TestCase('raw memory: a fresh block is cleared', 'managed-type-raw-memory,prec28b_rawmem,uFreshBlock.pas,4')]
    [TestCase('ctor: no ancestor has a constructor', 'missing-inherited-ctor,prec28b_ctor,uCtors.pas,3')]
    [TestCase('object free: the finally part protects it', 'unprotected-object-free,prec28b_objfree,uObjFree.pas,4')]
    [TestCase('listed unit: the form registers itself', 'unit-used-by-no-unit,prec28b_listed,uPicker.pas,0')]
    [TestCase('listed unit: a form nothing opens', 'unit-used-by-no-unit,prec28b_listed,uLonely.pas,1')]
    [TestCase('listed unit: start-up code of another processor', 'unit-used-by-no-unit,prec28b_listed,uOtherCpu.pas,0')]
    [TestCase('listed unit: nothing uses it', 'unit-used-by-no-unit,prec28b_listed,uPlain.pas,1')]
    [TestCase('literal stored first in a try', 'used-before-assignment,prec28b_uba,uFirstInTry.pas,1')]
    [TestCase('size of a field, method of a field', 'used-before-assignment,prec28b_uba,uFieldCall.pas,3')]
    [TestCase('who takes a new object', 'object-leak,prec28b_owned,uKeepers.pas,3')]
    [TestCase('character array as an address', 'used-before-assignment,prec28b_uba,uApiText.pas,1')]
    [TestCase('filled by an overload, a with or nobody', 'used-before-assignment,prec28b_uba,uFilledBy.pas,4')]
    [TestCase('unit named without its scope', 'used-before-assignment,prec28b_uba,uShortUnit.pas,1')]
    [TestCase('min max: Result is a number too', 'manual-min-max,prec28b_minmax,uMinMaxResult.pas,3')]
    [TestCase('self assignment: a property runs its setter', 'self-assignment,prec28b_selfassign,uSelfAssign.pas,4')]
    [TestCase('size: a record of a C header is no interface', 'wrong-size-memory-op,prec28b_memop,uSize.pas,2')]
    [TestCase('leak: the pointer leaves in an integer', 'raw-memory-leak,prec28b_memop,uLeak.pas,3')]
    [TestCase('dtor: no ancestor has a destructor', 'missing-inherited-dtor,prec28b_ctor,uDtors.pas,2')]
    [TestCase('hooks: TObject has an empty one', 'missing-inherited-dtor,prec28b_ctor,uHooks.pas,3')]
    [TestCase('message: DoExit is the default work of CM_EXIT', 'message-handler-without-inherited,prec28b_msg,uMsg.pas,2')]
    [TestCase('before assignment: an address, a cast target and a library record are no reads', 'used-before-assignment,prec28b_uba,uUbaStorage.pas,8')]
    [TestCase('before assignment: a record helper routine and an alias of a library record', 'used-before-assignment,prec28b_rechelper,uHelperStart.pas,3')]
    [TestCase('result not set: a record helper routine and a with block set it', 'function-result-not-set,prec28b_rechelper,uHelperResult.pas,1')]
    [TestCase('swallowed: RaiseOuterException raises', 'try-except-swallowed,prec28b_swallow,uOuterRaise.pas,1')]
    [TestCase('leak: another routine, raise, an interface or an array takes the object', 'object-leak,prec28b_leak,uLeakOwner.pas,2')]
    [TestCase('private member: type arguments are a use, a resolution clause is no member', 'unused-private-member,prec28b_privmem,uPrivMember.pas,2')]
    [TestCase('field written by other code of its unit', 'referenced-never-set,prec28b_neverset,uNeverSet.pas,1')]
    [TestCase('field filled through PChar, a cast or another class', 'read-never-assigned,prec28b_rna,uReadOnlyField.pas,2')]
    [TestCase('interface local: nil test, equal condition, as', 'not-assigned-interface,prec28b_nai,uIfaceNil.pas,2')]
    [TestCase('accessor names another member spelled like the property', 'property-references-itself,prec28b_propself,uPropSelf.pas,1')]
    [TestCase('constructor: a sibling constructor, a stored method', 'virtual-method-in-constructor,prec28b_virtctor,uVirtCtor.pas,2')]
    [TestCase('type names: p in lower case, __T', 'type-name-prefix,prec28b_typename,uTypeNames.pas,3')]
    [TestCase('getter: an effect further down is not its own', 'property-getter-with-effect,prec28b_getter,uGetters.pas,2')]
    [TestCase('query in loop: except part, rights statement', 'query-in-loop,prec28b_queryloop,uQueryLoop.pas,2')]
    [TestCase('begin update: a model object has no repaint', 'missing-begin-update,prec28b_mixed,uBeginUpdate.pas,1')]
    [TestCase('stream: a memory stream writes all', 'stream-read-result-ignored,prec28b_mixed,uStreams.pas,2')]
    [TestCase('C strings: StrLen and StrPos only read', 'unsafe-string-api,prec28b_mixed,uCStrings.pas,3')]
    [TestCase('literal: a const that is a code', 'unreadable-literal,prec28b_mixed,uLiterals.pas,4')]
    [TestCase('out param: a bare inherited sets it', 'out-param-not-set,prec28b_mixed,uOutParam.pas,1')]
    [TestCase('local: an interface kept for its reference', 'write-only-local,prec28b_mixed,uKeepAlive.pas,1')]
    [TestCase('debug text: Login is no log routine', 'outputdebugstring,prec28b_mixed,uDebugNames.pas,3')]
    [TestCase('pointer cast: a 32-bit branch is no Win64 mistake', 'win64-pointer-cast,prec28b_narrow,uNarrowPointer.pas,2')]
    [TestCase('count cast: a 32-bit branch is no Win64 mistake', 'nativeint-truncation,prec28b_narrow,uNarrowCount.pas,1')]
    [TestCase('recursion: another overload is not the routine', 'unconditional-recursion,prec28b_recursion,uRecursion.pas,3')]
    [TestCase('with: a counted object handed to an interface', 'with-on-temporary,prec28b_with,uWithNew.pas,1')]
    [TestCase('missing uses: values of a nameless enumeration', 'unit-missing-from-uses,prec28b_setvalues,uSetValues.pas,1')]
    [TestCase('threadvar: a section of a class ends', 'threadvar-managed,prec28b_small,uThreadVars.pas,2')]
    [TestCase('thread: started in two branches', 'thread-use-after-free-on-terminate,prec28b_small,uRestart.pas,2')]
    [TestCase('registry: rooted again before the write', 'registry-hklm-write,prec28b_small,uRegRoot.pas,1')]
    [TestCase('console: the unit has its own Write', 'writeln-in-gui-app,prec28b_small,uOwnWrite.pas,0')]
    [TestCase('console: the finding that stays', 'writeln-in-gui-app,prec28b_small,uConsoleText.pas,1')]
    [TestCase('label: a jump of an asm block', 'unused-label,prec28b_small,uAsmLabel.pas,1')]
    [TestCase('pointer size: a multiple is no comparison', 'sizeof-pointer-assumption,prec28b_small,uPointerMath.pas,1')]
    [TestCase('dead store: a property switched off and on again', 'overwrite-before-read,prec28b_small,uSwitchAgain.pas,3')]
    [TestCase('dead store: read on another way or in another build', 'overwrite-before-read,prec28b_small,uDeadStores.pas,2')]
    [TestCase('draw: uForeignNames.pas', 'type-name-prefix,prec28b_draw,uForeignNames.pas,3')]
    [TestCase('draw: uOwnNames.pas', 'type-name-prefix,prec28b_draw,uOwnNames.pas,2')]
    [TestCase('draw: uGenerated.pas', 'type-name-prefix,prec28b_draw,uGenerated.pas,0')]
    [TestCase('a signature something else dictates', 'unused-parameter,prec28b_contract,uContract.pas,4')]
    [TestCase('interface method in a private section, address through the class, second body', 'unused-parameter,prec28b_contract,uContract2.pas,3')]
    [TestCase('draw: uTable.pas', 'unused-parameter,prec28b_draw,uTable.pas,3')]
    [TestCase('draw: uTakesError.pas', 'try-except-swallowed,prec28b_draw,uTakesError.pas,1')]
    [TestCase('draw: uShownLines.pas', 'missing-begin-update,prec28b_draw,uShownLines.pas,1')]
    [TestCase('draw: uAlignment.pas', 'win64-pointer-cast,prec28b_draw,uAlignment.pas,2')]
    [TestCase('draw: uWatched.pas', 'var-param-never-written,prec28b_draw,uWatched.pas,1')]
    [TestCase('draw: uNullType.pas', 'null-compare,prec28b_draw,uNullType.pas,1')]
    [TestCase('draw: uZeroConst.pas', 'read-never-assigned,prec28b_draw,uZeroConst.pas,1')]
    [TestCase('draw: uParserEvent.pas', 'virtual-method-in-constructor,prec28b_draw,uParserEvent.pas,1')]
    [TestCase('draw: uNewInWith.pas', 'with-hides-outer-symbol,prec28b_draw,uNewInWith.pas,2')]
    [TestCase('draw: uPipeStage.pas', 'sleep-in-vcl,prec28b_draw,uPipeStage.pas,1')]
    [TestCase('draw: uCipherUse.pas', 'weak-cipher,prec28b_draw,uCipherUse.pas,1')]
    [TestCase('self assignment: a field without the prefix F', 'self-assignment,prec28b_selfassign,uSelfField.pas,2')]
    [TestCase('before assignment: a record of arrays starts empty, TryParse of a number', 'used-before-assignment,prec28b_uba,uUbaEmpty.pas,3')]
    [TestCase('children: one class per kind of error', 'too-many-children,prec28b_small,uManyKinds.pas,1')]
    [TestCase('sorted from an option, duplicates accepted', 'stringlist-unsorted,prec28b_small,uSortedNames.pas,1')]
    [TestCase('index loop: an element that a call changes', 'index-loop-to-for-in,prec28b_small,uAddsUp.pas,1')]
    [TestCase('a record and an enum of one name', 'rtti-unavailable,prec28b_small,uSideView.pas,1')]
    [TestCase('with opens the record', 'read-never-assigned,prec28b_rna,uProfile.pas,3')]
    [TestCase('cast inside a with', 'redundant-cast,prec28b_with,uWithCast.pas,1')]
    [TestCase('with on an array element', 'used-before-assignment,prec28b_uba,uWithSlot.pas,1')]
    [TestCase('one number tested twice', 'used-before-assignment,prec28b_uba,uZeroGuard.pas,2')]
    [TestCase('for goes on from the variable', 'self-assignment,prec28b_selfassign,uForFrom.pas,1')]
    [TestCase('method asked for by an interface', 'unused-private-member,prec28b_privmem,uDropSource.pas,1')]
    [TestCase('handed over when there is one', 'object-leak,prec28b_leak,uMadByKind.pas,1')]
    [TestCase('the constructor above is empty', 'missing-inherited-ctor,prec28b_ctor,uEmptyAbove.pas,1')]
    [TestCase('array type constructor', 'object-leak,prec28b_leak,uArrayMake.pas,1')]
    [TestCase('files itself with its owner', 'object-leak,prec28b_leak,uSelfFiled.pas,1')]
    [TestCase('a store for the compiler', 'overwrite-before-read,prec28b_uba,uForCompiler.pas,3')]
    [TestCase('Assigned asked twice', 'used-before-assignment,prec28b_uba,uAssignedTwice.pas,1')]
    [TestCase('command: the user chose it', 'taint-command-injection,prec28b_taint,uOwnCommand.pas,4')]
    [TestCase('path: typed, received, Move of memory', 'taint-path-traversal,prec28b_taint,uOwnFolder.pas,3')]
    [TestCase('sql: rows are not the file name', 'taint-sql-injection,prec28b_taint,uTables.pas,1')]
    [TestCase('unknown unit without a library', 'used-unit-not-resolvable,prec28b_nolib,uNoLibrary.pas,0')]
    [TestCase('unknown unit with a library', 'used-unit-not-resolvable,prec28b_withlib,uWithLibrary.pas,1')]
    [TestCase('used in asm, called Dummy', 'unused-parameter,prec28b_small,uParams.pas,1')]
    [TestCase('the number of an index property', 'unused-parameter,prec28b_small,uIndexed.pas,1')]
    [TestCase('console: a buffer and its size', 'writeln-in-gui-app,prec28b_small,uBuffer.pas,1')]
    [TestCase('a condition that asks Terminated', 'thread-loop-without-terminated,prec28b_small,uStops.pas,2')]
    [TestCase('the try behind the constructor frees it', 'object-leak,prec28b_small,uGuardedNew.pas,1')]
    [TestCase('a routine that only refuses', 'unused-parameter,prec28b_small,uStubs.pas,1')]
    [TestCase('with on an element writes the field', 'referenced-never-set,prec28b_small,uStubFields.pas,1')]
    [TestCase('names for foreign memory', 'unused-private-member,prec28b_small,uOverlay.pas,1')]
    [TestCase('a dynamic array given as a pointer', 'managed-type-raw-memory,prec28b_small,uByPointer.pas,2')]
    [TestCase('a procedure given as an argument', 'virtual-method-in-constructor,prec28b_small,uHandOver.pas,1')]
    [TestCase('two loops over the same numbers', 'used-before-assignment,prec28b_uba,uSameBounds.pas,1')]
    [TestCase('untyped out filled through a cast', 'out-param-not-set,prec28b_small,uEnumNext.pas,1')]
    [TestCase('one comment above a group of switches', 'undocumented-check-suppression,prec28b_small,uSwitchedOff.pas,2')]
    [TestCase('set and read under the same test', 'used-before-assignment,prec28b_uba,uSameTest.pas,4')]
    [TestCase('a finally reached two ways', 'used-before-assignment,prec28b_uba,uTwoWays.pas,3')]
    [TestCase('EndPaint of an own BeginPaint', 'used-before-assignment,prec28b_uba,uPaint.pas,1')]
    [TestCase('a field named like the property', 'property-references-itself,prec28b_small,uOwnName.pas,1')]
    [TestCase('an ancestor with an empty Paint', 'missing-inherited-call,prec28b_small,uEmptyHook.pas,1')]
    [TestCase('an object that ends its own life', 'object-leak,prec28b_uba,uEndsItself.pas,1')]
    [TestCase('open array, New, fields by hand', 'managed-type-raw-memory,prec28b_small,uRaw.pas,2')]
    [TestCase('one space, below a directive', 'misleading-indentation,prec28b_small,uIndented.pas,1')]
    [TestCase('an anonymous method', 'sleep-in-vcl,prec28b_small,uSleeps.pas,1')]
    [TestCase('controls reached by a loop or an up-down', 'unconnected-control,prec28b_form,uChoices.pas,2')]
    [TestCase('a helper hides the method', 'used-before-assignment,prec28b_small,uHelperFill.pas,1')]
    [TestCase('Raise.., EAbort, a kept text', 'try-except-swallowed,prec28b_small,uSwallows.pas,2')]
    [TestCase('pages and TypeInfo', 'prefer-case,prec28b_small,uPages.pas,2')]
    [TestCase('a menu', 'missing-begin-update,prec28b_small,uFills.pas,1')]
    [TestCase('Self of a class helper', 'unrelated-class-cast,prec28b_typename,uHelperSelf.pas,1')]
    [TestCase('cast: two nested classes of one name', 'unrelated-class-cast,prec28b_small,uTwoMaps.pas,1')]
    [TestCase('parentheses: a comment after the bracket', 'redundant-parentheses,prec28b_mixed,uParens.pas,2')]
    [TestCase('result by name: a local spelled like the method', 'pascal-style-result,prec28b_mixed,uOwnName.pas,1')]
    [TestCase('range test: a character has no InRange', 'manual-inrange,prec28b_mixed,uCharRange.pas,2')]
    [TestCase('money: a scale amount is a factor', 'money-as-float,prec28b_mixed,uAmounts.pas,2')]
    [TestCase('raw memory: cleared before the first use', 'managed-type-raw-memory,prec28b_rawmem,uFirstTouch.pas,3')]
    [TestCase('byte count: a ShortString is no reference', 'wrong-size-memory-op,prec28b_memop,uShortText.pas,1')]
    [TestCase('bare program: the application name decides', 'process-bare-exe-name,prec28b_mixed,uStartTool.pas,1')]
    [TestCase('command line: one literal in a variable', 'unsafe-shellexecute,prec28b_mixed,uFixedLine.pas,1')]
    [TestCase('cipher: declaring a value uses nothing', 'weak-cipher,prec28b_mixed,uCipherMode.pas,2')]
    [TestCase('cipher: a translated header', 'weak-cipher,prec28b_mixed,uCipherHeader.pas,1')]
    [TestCase('money: a parameter prefix is no part of the word', 'money-as-float,prec28b_mixed,uPrices.pas,2')]
    [TestCase('unused unit: the form file reads its module', 'unused-unit-in-uses,prec28b_dfmunit,uOrderForm.pas,1')]
    procedure HitLinesOnly(const pRule, pFolder, pFile: string; pHits: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  HIT_MARK    = '// HIT';
  HINT_MARK   = '// HIT hint';
  ERROR_MARK  = '// HIT error';
  LIB_DIR     = 'lib';
  SHOWN_CHARS = 300;

/// <summary>The lines of a lint-all --json answer (a bare array) that report pFile, as a sorted comma list; pSeverity '' = any.</summary>
function FindingLines(const pJson, pRule, pFile, pSeverity: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    var Lines: TList<Integer>:= TList<Integer>.Create;
    try
      for var F: TJSONValue in TJSONArray(Doc) do
        if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith('\' + pFile, True)
           and ((pSeverity = '') or (F.GetValue<string>('severity', '') = pSeverity)) then
          Lines.Add(F.GetValue<Integer>('start_line', 0));
      Lines.Sort;
      var Parts: TArray<string>:= nil;
      for var L: Integer in Lines do
        Parts:= Parts + [L.ToString];
      Result:= string.Join(',', Parts);
    finally
      Lines.Free;
    end;
  finally
    Doc.Free;
  end;
end;

// positive-control: null-compare, managed-type-raw-memory, manual-min-max, message-handler-without-inherited, missing-inherited-ctor, missing-inherited-dtor, not-assigned-interface, object-leak,
// positive-control: property-references-itself, raw-memory-leak, read-never-assigned, self-assignment, try-except-swallowed, referenced-never-set, unprotected-object-free, unused-private-member, used-before-assignment, wrong-size-memory-op,
// positive-control: virtual-method-in-constructor, type-name-prefix, property-getter-with-effect, query-in-loop, missing-begin-update, stream-read-result-ignored,
// positive-control: unsafe-string-api, unreadable-literal, out-param-not-set, function-result-not-set, redundant-parentheses, pascal-style-result, manual-inrange, threadvar-managed, thread-use-after-free-on-terminate, registry-hklm-write, writeln-in-gui-app, unused-label, sizeof-pointer-assumption, unrelated-class-cast, overwrite-before-read, too-many-children, write-only-local, outputdebugstring, win64-pointer-cast, nativeint-truncation
// positive-control: unconditional-recursion, with-on-temporary, unit-missing-from-uses, money-as-float, process-bare-exe-name, unsafe-shellexecute, weak-cipher, unused-unit-in-uses
procedure TDLTV280Prec28BTest.HitLinesOnly(const pRule, pFolder, pFile: string; pHits: Integer);
begin
  var Work: string:= TDLWorkDir.New('v280prec28b');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.Copy(TDLPaths.Repo('tests\lint-project\' + pFolder), Src);
    var Cfg: string:= TPath.Combine(Work, 'empty.json');
    TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    var LibDb: string:= 'none';
    if TDirectory.Exists(TPath.Combine(Src, LIB_DIR)) then
    begin
      LibDb:= TPath.Combine(Work, 'lib.sqlite');
      var LibSrc: string:= TPath.Combine(Work, LIB_DIR);
      TDirectory.Move(TPath.Combine(Src, LIB_DIR), LibSrc);
      TDLEngine.Run(['index', LibSrc, '--db', LibDb, '--library-db', 'none'], Work);
    end;
    TDLEngine.Run(['index', Src, '--db', Db, '--library-db', LibDb], Work);
    var Json: string:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', LibDb, '--json', '--quiet', '--config', Cfg,
      '--rules-dir', TDLPaths.Repo('rules'), '--rule', pRule], Work).StdOut;
    var Want: TArray<string>:= nil;
    var Hints: TArray<string>:= nil;
    var Errors: TArray<string>:= nil;
    var Text: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Src, pFile));
    for var I: Integer:= 0 to High(Text) do
      if Text[I].Contains(HIT_MARK) then
      begin
        for var Twice: Integer:= 1 to High(Text[I].Split([HIT_MARK])) do { one mark per finding }
          Want:= Want + [(I + 1).ToString];
        if Text[I].Contains(HINT_MARK) then Hints:= Hints + [(I + 1).ToString];
        if Text[I].Contains(ERROR_MARK) then Errors:= Errors + [(I + 1).ToString];
      end;
    Assert.AreEqual(pHits, Integer(Length(Want)), 'HIT marks in the fixture');
    Assert.AreEqual(string.Join(',', Want), FindingLines(Json, pRule, pFile, ''), pRule + ': finding lines vs HIT lines');
    if Hints <> nil then
      Assert.AreEqual(string.Join(',', Hints), FindingLines(Json, pRule, pFile, 'hint'), pRule + ': hint lines vs HIT hint lines');
    if Errors <> nil then
      Assert.AreEqual(string.Join(',', Errors), FindingLines(Json, pRule, pFile, 'error'), pRule + ': error lines vs HIT error lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280Prec28BTest);

end.
