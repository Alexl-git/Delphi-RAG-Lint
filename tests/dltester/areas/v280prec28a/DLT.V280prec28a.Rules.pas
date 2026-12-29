unit DLT.V280prec28a.Rules;

/// <summary>Precision of the default lint rules a to l in 2.8: wrong findings that are gone, silent forms that are reported now.</summary>
/// <remarks>Each fixture folder under tests\lint-project is indexed on its own, then lint-all runs the one rule with an empty
/// config. In a .pas a line marked // HIT must carry the rule and every other line must not; a .dfm has no comments, its lines are
/// named in the test case. Category v280prec28a.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per fixture file.</summary>
  [TestFixture]
  [Category('v280prec28a')]
  TDLTV280Prec28ATest = class
  public
    /// <summary>The finding lines of a rule in a fixture unit equal its HIT lines.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFolder">Folder below tests\lint-project; a sub-folder lib is indexed first, as the library.</param>
    /// <param name="pFile">Fixture file name.</param>
    /// <param name="pHits">Expected number of HIT lines, so that an unmarked fixture cannot pass by accident.</param>
    [Test]
    [TestCase('closure: several names in one declaration', 'closure-captures-loop-local,p28a_forms,uClosure.pas,2')]
    [TestCase('concat: numeric field is silent', 'concat-in-loop,p28a_forms,uConcatField.pas,3')]
    [TestCase('cleartext: UseTLS is silent', 'cleartext-protocol,p28a_forms,uFtpTls.pas,0')]
    [TestCase('cleartext: no TLS', 'cleartext-protocol,p28a_forms,uFtpPlain.pas,2')]
    [TestCase('nesting: for..in is a level', 'deep-nesting,p28a_forms,uNesting.pas,1')]
    [TestCase('collection-modified-in-loop', 'collection-modified-in-loop,p28a_rules,uWalk.pas,1')]
    [TestCase('division-by-zero-literal', 'division-by-zero-literal,p28a_rules,uZero.pas,1')]
    [TestCase('integer-division-to-float', 'integer-division-to-float,p28a_rules,uQuotient.pas,1')]
    [TestCase('constructor-call-on-instance', 'constructor-call-on-instance,p28a_rules,uMake.pas,1')]
    [TestCase('deprecated-rtl-function', 'deprecated-rtl-function,p28a_rules,uWinLong.pas,1')]
    [TestCase('first-char-address', 'first-char-address,p28a_rules,uFirstChar.pas,1')]
    [TestCase('empty-finally', 'empty-finally,p28a_rules,uEmptyParts.pas,1')]
    [TestCase('empty-on-handler', 'empty-on-handler,p28a_rules,uEmptyHandler.pas,4')]
    [TestCase('empty-conditional', 'empty-conditional,p28a_rules,uEmptyElse.pas,1')]
    [TestCase('classname-string-compare', 'classname-string-compare,p28a_rules,uClassText.pas,2')]
    [TestCase('filename-compare-case', 'filename-compare-case,p28a_rules,uFileText.pas,1')]
    [TestCase('loop-var-too-narrow', 'loop-var-too-narrow,p28a_rules,uNarrowLoop.pas,2')]
    [TestCase('empty-loop-body', 'empty-loop-body,p28a_rules,uDrain.pas,2')]
    [TestCase('hardcoded-credential', 'hardcoded-credential,p28a_rules,uSecretText.pas,3')]
    [TestCase('hardcoded-ip-address', 'hardcoded-ip-address,p28a_rules,uAddress.pas,2')]
    [TestCase('identity-op', 'identity-op,p28a_rules,uIdentity.pas,2')]
    [TestCase('ifthen-both-branches', 'ifthen-both-branches,p28a_rules,uIfThen.pas,17')]
    [TestCase('indexof-result-unchecked', 'indexof-result-unchecked,p28a_rules,uIndex.pas,1')]
    [TestCase('global-formatsettings-modified', 'global-formatsettings-modified,p28a_rules,uFormat.pas,1')]
    [TestCase('is-prefix-not-boolean', 'is-prefix-not-boolean,p28a_rules,uIsNames.pas,1')]
    [TestCase('compiler-magic-comments', 'compiler-magic-comments,p28a_rules,uMarkers.pas,1')]
    [TestCase('checks-disabled-directive', 'checks-disabled-directive,p28a_rules,uChecks.pas,1')]
    [TestCase('empty-procedure-body', 'empty-procedure-body,p28a_rules,uEmptyBody.pas,2')]
    [TestCase('empty-db-password', 'empty-db-password,p28a_rules,uDbLogin.pas,3')]
    [TestCase('bare-except', 'bare-except,p28a_rules,uCatchAll.pas,1')]
    [TestCase('case-with-too-few-branches', 'case-with-too-few-branches,p28b_rules,uFewArms.pas,1')]
    [TestCase('boolean-expression-complexity', 'boolean-expression-complexity,p28b_rules,uFlatList.pas,1')]
    [TestCase('component-fixed-pixels', 'component-fixed-pixels,p28b_rules,uPaintPixels.pas,1')]
    [TestCase('control-fixed-bounds', 'control-fixed-bounds,p28b_rules,uBounds.pas,2')]
    [TestCase('confusable-identifier', 'confusable-identifier,p28b_rules,uLookAlike.pas,1')]
    [TestCase('local-field-prefix', 'local-field-prefix,p28b_rules,uPrefix.pas,2')]
    [TestCase('local-shadows-field', 'local-shadows-field,p28b_rules,uShadow.pas,1')]
    [TestCase('default-encoding-io', 'default-encoding-io,p28b_rules,uTextFile.pas,1')]
    [TestCase('event-call-without-assigned', 'event-call-without-assigned,p28b_rules,uEvents.pas,1')]
    [TestCase('free-of-parameter', 'free-of-parameter,p28b_rules,uFreeParam.pas,1')]
    [TestCase('float-equality-comparison', 'float-equality-comparison,p28b_rules,uFloatSame.pas,1')]
    [TestCase('function-result-not-set', 'function-result-not-set,p28b_rules,uWithResult.pas,1')]
    [TestCase('abstract-method-not-overridden', 'abstract-method-not-overridden,p28b_rules,uAbstractUse.pas,1')]
    [TestCase('abstract-method-instantiation', 'abstract-method-instantiation,p28b_rules,uCreateOpen.pas,1')]
    [TestCase('abstract-method-instantiation (uCreateOther)', 'abstract-method-instantiation,p28b_rules,uCreateOther.pas,0')]
    [TestCase('argument-narrows', 'argument-narrows,p28b_rules,uCounts.pas,1')]
    [TestCase('hides-ancestor-virtual', 'hides-ancestor-virtual,p28b_rules,uHides.pas,1')]
    [TestCase('interface-reference-cycle', 'interface-reference-cycle,p28b_rules,uCycleRoot.pas,1')]
    [TestCase('is-always-true', 'is-always-true,p28b_rules,uAssertIs.pas,1')]
    [TestCase('infinite-loop-no-exit', 'infinite-loop-no-exit,p28b_rules,uForever.pas,1')]
    [TestCase('for-bound-modified-in-body', 'for-bound-modified-in-body,p28b_rules,uBoundLeave.pas,1')]
    [TestCase('const-string-param-mutated', 'const-string-param-mutated,p28b_rules,uInsertOwn.pas,1')]
    [TestCase('enum-bare-read-scoped', 'enum-bare-read-scoped,p28b_rules,uScopedNames.pas,1')]
    [TestCase('inherited-wrong-method', 'inherited-wrong-method,p28b_rules,uInheritedName.pas,1')]
    [TestCase('function-name-reads-itself', 'function-name-reads-itself,p28b_rules,uOwnName.pas,1')]
    [TestCase('constant-index-out-of-range', 'constant-index-out-of-range,p28b_rules,uZeroBased.pas,0')]
    [TestCase('constant-index-out-of-range (uOneBased)', 'constant-index-out-of-range,p28b_rules,uOneBased.pas,1')]
    [TestCase('address-of-local-returned', 'address-of-local-returned,p28b_rules,uLocalAddress.pas,1')]
    [TestCase('format-argument-count', 'format-argument-count,p28b_rules,uFormatSpec.pas,1')]
    [TestCase('inherited-called-twice', 'inherited-called-twice,p28b_rules,uTwice.pas,1')]
    [TestCase('criticalsection-not-released', 'criticalsection-not-released,p28b_rules,uLockPair.pas,1')]
    [TestCase('free-of-owned-item', 'free-of-owned-item,p28b_rules,uOwnedItem.pas,1')]
    [TestCase('freeonterminate-then-wait', 'freeonterminate-then-wait,p28b_rules,uSelfFreeing.pas,1')]
    [TestCase('createprocess-readonly-commandline', 'createprocess-readonly-commandline,p28b_rules,uCommandLine.pas,1')]
    [TestCase('loop-condition-invariant', 'loop-condition-invariant,p28b_rules,uReaderLoop.pas,1')]
    [TestCase('cookie-without-secure', 'cookie-without-secure,p28b_rules,uCookies.pas,1')]
    [TestCase('double-free: named harmless shapes', 'double-free,p28c_rules,uFreeTwice.pas,1')]
    [TestCase('exception-escapes-thread: named harmless shapes', 'exception-escapes-thread,p28c_rules,uWorkers.pas,1')]
    [TestCase('field-by-name-in-loop: named harmless shapes', 'field-by-name-in-loop,p28c_rules,uColumns.pas,1')]
    [TestCase('container-items-leak: named harmless shapes', 'container-items-leak,p28c_rules,uPairs.pas,1')]
    [TestCase('global-set-in-initialization-never-freed: named harmless shapes', 'global-set-in-initialization-never-freed,p28c_rules,uGlobals.pas,1')]
    [TestCase('dictionary-get-without-check: named harmless shapes', 'dictionary-get-without-check,p28c_rules,uLookup.pas,1')]
    [TestCase('field-created-not-freed: named harmless shapes', 'field-created-not-freed,p28c_rules,uHolder.pas,1')]
    [TestCase('dataset-open-without-close: named harmless shapes', 'dataset-open-without-close,p28c_rules,uCursor.pas,1')]
    [TestCase('handle-leak: named harmless shapes', 'handle-leak,p28c_rules,uBitmaps.pas,1')]
    [TestCase('evaluation-order-dependence: named harmless shapes', 'evaluation-order-dependence,p28c_rules,uOrder.pas,1')]
    [TestCase('evaluation-order-dependence: a counter in a table, keyed by an inline variable', 'evaluation-order-dependence,p28c_rules,uTally.pas,1')]
    [TestCase('discarded-effect-free-result: named harmless shapes', 'discarded-effect-free-result,p28c_rules,uDropped.pas,1')]
    [TestCase('empty-conditional: else before else, IOResult', 'empty-conditional,p28c_rules,uEmptyElse.pas,1')]
    [TestCase('loop-var-after-loop: counter of an anonymous method', 'loop-var-after-loop,p28c_rules,uCounter.pas,1')]
    [TestCase('equals: a virtual Equals with its own parameter type', 'equals-without-gethashcode,p28c_rules,uSame.pas,1')]
    [TestCase('format: declared parameters and literal numbers', 'format-specifier-type-mismatch,p28c_rules,uSpecifiers.pas,4')]
    [TestCase('event call: a guard function named Has..Handler', 'event-call-without-assigned,p28c_rules,uHandlers.pas,1')]
    [TestCase('float equality: a value that means none', 'float-equality-comparison,p28c_rules,uSentinel.pas,2')]
    [TestCase('encoding: a cast to a picture type', 'default-encoding-io,p28c_rules,uPicture.pas,1')]
    [TestCase('inherited: the own method is called as well', 'inherited-wrong-method,p28c_rules,uOverrides.pas,1')]
    [TestCase('abstract method: a class helper', 'abstract-method-not-overridden,p28c_rules,uHelper.pas,1')]
    [TestCase('boolean expression: arithmetic on bits', 'boolean-expression-complexity,p28c_rules,uBits.pas,2')]
    [TestCase('for bound: the address of storage behind a pointer', 'for-bound-modified-in-body,p28c_rules,uBounds.pas,1')]
    [TestCase('discarded result: a container changes, an empty hook', 'discarded-effect-free-result,p28c_rules,uHooks.pas,2')]
    [TestCase('address of a local: a typed constant, the head of a list', 'address-of-local-returned,p28c_rules,uAddress.pas,1')]
    [TestCase('const string: the own Insert of a class', 'const-string-param-mutated,p28c_rules,uProps.pas,1')]
    [TestCase('cookie: an own class TCookie', 'cookie-without-secure,p28c_rules,uRich.pas,0')]
    [TestCase('cookie: a response cookie', 'cookie-without-secure,p28c_rules,uSession.pas,1')]
    [TestCase('critical section: the constructor of a guard', 'criticalsection-not-released,p28c_rules,uGuard.pas,1')]
    [TestCase('begin and end: four forms that need no finally', 'begin-end-pair-not-in-finally,p28c_rules,uPairClasses.pas,2')]
    [TestCase('dictionary: an own array type', 'dictionary-get-without-check,p28c_rules,uOwnDictionary.pas,0')]
    [TestCase('dictionary: a key that is registered', 'dictionary-get-without-check,p28c_rules,uKeyList.pas,1')]
    [TestCase('empty body: a class with a forward declaration', 'empty-procedure-body,p28c_rules,uForward.pas,1')]
    [TestCase('interface holder: a local variable', 'interface-holder-of-non-refcounted,p28c_rules,uHeldLong.pas,1')]
    [TestCase('bare except: a helper that raises', 'bare-except,p28c_rules,uRaisesOn.pas,1')]
    [TestCase('checks off between PUSHOPT and POPOPT', 'checks-disabled-directive,p28c_rules,uSwitches.pas,1')]
    [TestCase('empty loop: work without parentheses', 'empty-loop-body,p28c_rules,uDrains.pas,2')]
    [TestCase('identity: parts of a number, lists, corners', 'identity-op,p28c_rules,uRows.pas,2')]
    [TestCase('is prefix: criteria and COM methods', 'is-prefix-not-boolean,p28c_rules,uAnswers.pas,2')]
    [TestCase('credential: tables of names', 'hardcoded-credential,p28c_rules,uNames.pas,2')]
    [TestCase('index result: tested by the same question', 'indexof-result-unchecked,p28c_rules,uListed.pas,1')]
    [TestCase('empty handler: EAbort', 'empty-on-handler,p28c_rules,uQuietAbort.pas,1')]
    [TestCase('first character: text that is never empty', 'first-char-address,p28c_rules,uFirstChar.pas,1')]
    [TestCase('loop counter: length of a short string', 'loop-var-too-narrow,p28c_rules,uShortText.pas,1')]
    [TestCase('guid: the safecall twin, an id of the system', 'duplicate-interface-guid,p28c_rules,uTwinGuids.pas,1')]
    [TestCase('default value: public property, constant, parameter, function', 'component-default-mismatch,p28c_rules,uDefaults.pas,2')]
    [TestCase('same branches: empty ones, one under a directive', 'case-same-branches,p28c_rules,uBranches.pas,1')]
    [TestCase('absolute path: prefix, XPath, bare drive', 'hardcoded-absolute-path,p28c_rules,uPlaces.pas,4')]
    [TestCase('asm: both processors in one block', 'asm-without-win64-variant,p28c_rules,uTwoProcessors.pas,1')]
    [TestCase('format specifier: %: is index 0', 'format-specifier-invalid,p29_rules,uShapes.pas,1')]
    [TestCase('format count: nothing paired behind a malformed specifier', 'format-argument-count,p29_rules,uShapes.pas,1')]
    [TestCase('order: constructors write their own object', 'evaluation-order-dependence,p29_rules,uShapes.pas,1')]
    [TestCase('create inside try: an object is there already', 'create-inside-try,p29_rules,uShapes.pas,1')]
    [TestCase('null: a character constant', 'null-compare,p29_rules,uShapes.pas,1')]
    [TestCase('registry: opened for reading', 'registry-hklm-write,p29_rules,uShapes.pas,1')]
    [TestCase('network: clients with a timeout of their own', 'network-client-without-timeout,p29_rules,uShapes.pas,1')]
    [TestCase('money: the amount of a colour change', 'money-as-float,p29_rules,uShapes.pas,1')]
    [TestCase('forward: a generic type', 'unneeded-forward-declaration,p29_rules,uShapes.pas,1')]
    [TestCase('const string: Insert of the class', 'const-string-param-mutated,p29_rules,uShapes.pas,0')]
    [TestCase('console: Write of a stream', 'writeln-in-gui-app,p29_rules,uStreamWrite.pas,2')]
    [TestCase('start value: TValue.Empty', 'start-value-lost-in-trygetvalue,p29_rules,uStart.pas,1')]
    [TestCase('empty loop: the condition does the work', 'empty-loop-body,p29_rules,uShapes.pas,1')]
    [TestCase('and chain: a routine that reads on', 'duplicate-logical-operand,p29_rules,uShapes.pas,1')]
    [TestCase('two var parameters: EmptyParam', 'same-variable-two-var-params,p29_rules,uTwoVars.pas,1')]
    [TestCase('free: only a guard that raises stands between', 'unprotected-object-free,p29_more,uShapesB.pas,1')]
    [TestCase('free: a unit of tests', 'unprotected-object-free,p29_more,uTestsB.pas,0')]
    [TestCase('field: a container, a nested routine or a with block sets it', 'referenced-never-set,p29_more,uShapesB.pas,1')]
    [TestCase('hook: a control that paints itself', 'missing-inherited-call,p29_more,uShapesB.pas,1')]
    [TestCase('cast: the distance of two addresses', 'win64-pointer-cast,p29_more,uShapesB.pas,1')]
    [TestCase('indentation: a block head that is commented out', 'misleading-indentation,p29_more,uShapesB.pas,1')]
    [TestCase('string base: Copy and Insert take 0 as 1', 'string-index-base,p29_more,uShapesB.pas,1')]
    [TestCase('list: a combo box and the last line before Exit', 'missing-begin-update,p29_more,uShapesB.pas,1')]
    [TestCase('stream: a read of the whole stream', 'stream-read-result-ignored,p29_more,uShapesB.pas,1')]
    [TestCase('handle: a library kept for its entry points', 'handle-leak,p29_more,uShapesB.pas,1')]
    [TestCase('money: a discount', 'money-as-float,p29_more,uShapesB.pas,1')]
    [TestCase('uses: a type inside the ancestor', 'unit-missing-from-uses,p29_more,uNames.pas,1')]
    [TestCase('taint: the user writes the whole statement', 'taint-sql-injection,p29_more,uSqlTool.pas,8')]
    [TestCase('uses: a type inside a class that is no ancestor', 'unit-missing-from-uses,p29_kept,uKept.pas,1')]
    [TestCase('field: a write of another class, a weak reference', 'referenced-never-set,p29_kept,uKept.pas,2')]
    [TestCase('stream: the size of something else', 'stream-read-result-ignored,p29_kept,uKept.pas,1')]
    [TestCase('cast: an address minus a size', 'win64-pointer-cast,p29_kept,uKept.pas,1')]
    [TestCase('handle: a library read for its texts, a region that clips nothing', 'handle-leak,p29_kept,uKept.pas,2')]
    [TestCase('create inside try: the object before it is lost', 'create-inside-try,p29_kept,uKept.pas,1')]
    [TestCase('list: a list box with the name of a combo box, a line before Break', 'missing-begin-update,p29_kept,uFill.pas,2')]
    [TestCase('registry: opened for writing later', 'registry-hklm-write,p29_kept,uKept.pas,1')]
    [TestCase('format count: %: in front', 'format-argument-count,p29_kept,uKept.pas,1')]
    [TestCase('money: an amount beside a colour', 'money-as-float,p29_kept,uKept.pas,1')]
    [TestCase('null: a pointer to a Variant', 'null-compare,p29_kept,uKept.pas,1')]
    [TestCase('sql: UPDATE OR INSERT names its row', 'sql-update-delete-without-where,p29_more,uSqlTool.pas,1')]
    [TestCase('inherited: the ancestor of another unit declares it', 'inherited-without-ancestor,p29_more,uFormChild.pas,1')]
    procedure HitLinesOnly(const pRule, pFolder, pFile: string; pHits: Integer);
    /// <summary>The finding lines of a rule in a form file.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFile">Form file in tests\lint-project\p28a_dfm.</param>
    /// <param name="pLines">Expected lines, '-' between them; empty for none.</param>
    [Test]
    [TestCase('type: field nested in its dataset', 'dfm-control-field-type-mismatch,uNested.dfm,47')]
    [TestCase('required: field nested in its dataset', 'dfm-required-field-without-control,uNested.dfm,20')]
    [TestCase('declared property: ancestors in the library, an interposer class', 'dfm-property-not-declared,uInterposer.dfm,8-12')]
    [TestCase('declared property: an unknown one on the interposer itself', 'dfm-property-not-declared,uOwnGrid.dfm,5')]
    [TestCase('credential: lint-all reads the form of a unit', 'dfm-hardcoded-credential,uConn.dfm,5-9-14')]
    procedure FormLines(const pRule, pFile, pLines: string);
    /// <summary>The finding lines of a rule in a form file of another folder.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFolder">Folder below tests\lint-project; its sub-folder lib is the library.</param>
    /// <param name="pFile">Form file.</param>
    /// <param name="pLines">Expected lines, '-' between them; empty for none.</param>
    [Test]
    [TestCase('declared property: a class of the name that is no component', 'dfm-property-not-declared,p29_dfm,uPicForm.dfm,8')]
    [TestCase('password edit: the ancestor form owns it', 'dfm-password-edit-unmasked,p29_dfm,uPassForm.dfm,5')]
    [TestCase('accelerator: the items of a bar manager', 'dfm-conflicting-accelerator,p29_dfm,uPassForm.dfm,21')]
    [TestCase('accelerator: two items of one bar', 'dfm-conflicting-accelerator,p29_kept,uBars.dfm,23')]
    procedure FormLinesIn(const pRule, pFolder, pFile, pLines: string);
    /// <summary>dfm-hardcoded-credential answers the same for the form, its unit and its folder, each place once.</summary>
    [Test]
    procedure CredentialInEveryScope;
    /// <summary>Rules with fewer than 90 right findings of 100 are off, and `rules --json` gives the measured reason.</summary>
    [Test]
    procedure RulesBelowNinetyAreOff;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;
const
  HIT_MARK    = '// HIT';
  LIB_DIR     = 'lib';
  FORM_FOLDER = 'p28a_dfm';
  SHOWN_CHARS = 300;

/// <summary>The lines of a lint-all --json answer (a bare array) that report pFile, as a sorted comma list.</summary>
function FindingLines(const pJson, pRule, pFile: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    var Lines: TList<Integer>:= TList<Integer>.Create;
    try
      for var F: TJSONValue in TJSONArray(Doc) do
        if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith('\' + pFile, True) then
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

/// <summary>lint-all of a copy of the fixture folder with one rule; pSrc answers the copied source folder below pWork.</summary>
function LintFixture(const pWork, pRule, pFolder: string; out pSrc: string): string;
begin
  pSrc:= TPath.Combine(pWork, 'src');
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\' + pFolder), pSrc);
  var Cfg: string:= TPath.Combine(pWork, 'empty.json');
  TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
  var Db: string:= TPath.Combine(pWork, 'm.sqlite');
  var LibDb: string:= 'none';
  if TDirectory.Exists(TPath.Combine(pSrc, LIB_DIR)) then
  begin
    LibDb:= TPath.Combine(pWork, 'lib.sqlite');
    var LibSrc: string:= TPath.Combine(pWork, LIB_DIR);
    TDirectory.Move(TPath.Combine(pSrc, LIB_DIR), LibSrc);
    TDLEngine.Run(['index', LibSrc, '--db', LibDb, '--library-db', 'none'], pWork);
  end;
  TDLEngine.Run(['index', pSrc, '--db', Db, '--library-db', LibDb], pWork);
  Result:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', LibDb, '--json', '--quiet', '--config', Cfg,
    '--rules-dir', TDLPaths.Repo('rules'), '--rule', pRule], pWork).StdOut;
end;

// positive-control: closure-captures-loop-local, concat-in-loop, cleartext-protocol, deep-nesting, collection-modified-in-loop, division-by-zero-literal, integer-division-to-float, constructor-call-on-instance, deprecated-rtl-function, first-char-address, empty-finally, empty-on-handler, empty-conditional
// positive-control: classname-string-compare, filename-compare-case, loop-var-too-narrow, empty-loop-body, hardcoded-credential, hardcoded-ip-address, identity-op, ifthen-both-branches
// positive-control: indexof-result-unchecked, global-formatsettings-modified, is-prefix-not-boolean, compiler-magic-comments, checks-disabled-directive, empty-procedure-body, empty-db-password, bare-except
// positive-control: case-with-too-few-branches, boolean-expression-complexity, component-fixed-pixels, control-fixed-bounds, confusable-identifier, local-field-prefix, local-shadows-field, default-encoding-io, event-call-without-assigned, free-of-parameter, float-equality-comparison, function-result-not-set, abstract-method-not-overridden, abstract-method-instantiation, argument-narrows, hides-ancestor-virtual, interface-reference-cycle
// positive-control: same-variable-two-var-params, duplicate-logical-operand, empty-loop-body, format-specifier-invalid, format-argument-count, evaluation-order-dependence, create-inside-try, null-compare, registry-hklm-write, network-client-without-timeout, money-as-float, unneeded-forward-declaration, writeln-in-gui-app, start-value-lost-in-trygetvalue
// positive-control: begin-end-pair-not-in-finally, dictionary-get-without-check, interface-holder-of-non-refcounted
// positive-control: is-always-true, infinite-loop-no-exit, for-bound-modified-in-body, const-string-param-mutated, enum-bare-read-scoped, inherited-wrong-method, function-name-reads-itself, constant-index-out-of-range, address-of-local-returned, format-argument-count, inherited-called-twice, criticalsection-not-released, free-of-owned-item, freeonterminate-then-wait, createprocess-readonly-commandline, loop-condition-invariant, cookie-without-secure
procedure TDLTV280Prec28ATest.HitLinesOnly(const pRule, pFolder, pFile: string; pHits: Integer);
begin
  var Work: string:= TDLWorkDir.New('v280prec28a');
  try
    var Src: string;
    var Json: string:= LintFixture(Work, pRule, pFolder, Src);
    var Want: TArray<string>:= nil;
    var Text: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Src, pFile));
    for var I: Integer:= 0 to High(Text) do
      { a line can name the rule it is marked for }
      if Text[I].EndsWith(HIT_MARK) or Text[I].EndsWith(HIT_MARK + ' ' + pRule) then
        Want:= Want + [(I + 1).ToString];
    Assert.AreEqual(pHits, Integer(Length(Want)), 'HIT marks in the fixture');
    Assert.AreEqual(string.Join(',', Want), FindingLines(Json, pRule, pFile), pRule + ': finding lines vs HIT lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

// positive-control: dfm-control-field-type-mismatch, dfm-required-field-without-control, dfm-hardcoded-credential
procedure TDLTV280Prec28ATest.FormLines(const pRule, pFile, pLines: string);
begin
  FormLinesIn(pRule, FORM_FOLDER, pFile, pLines);
end;

// positive-control: dfm-property-not-declared, dfm-password-edit-unmasked, dfm-conflicting-accelerator
procedure TDLTV280Prec28ATest.FormLinesIn(const pRule, pFolder, pFile, pLines: string);
begin
  var Work: string:= TDLWorkDir.New('v280prec28a');
  try
    var Src: string;
    var Json: string:= LintFixture(Work, pRule, pFolder, Src);
    Assert.AreEqual(pLines.Replace('-', ','), FindingLines(Json, pRule, pFile), pRule + ': finding lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV280Prec28ATest.RulesBelowNinetyAreOff;
const
  OFF_RULES: array[0..15] of string = ('assert-call', 'case-magic-numbers', 'classname-string-compare', 'const-casing',
    'duplicate-global-decl', 'empty-case-branch', 'fixed-array-counter-unchecked', 'form-no-ui-path', 'gettickcount-wraparound',
    'global-only-uses-edge', 'ignored-must-use-result', 'inherited-bare', 'large-magic-number', 'local-var-casing',
    'locale-sensitive-conversion', 'lossy-cast');
  STAYS_ON = 'format-argument-count';
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json'], TDLPaths.RepoRoot).StdOut);
  try
    var Seen: Integer:= 0;
    for var Row: TJSONValue in Doc.GetValue<TJSONArray>('rules') do
    begin
      var Id: string:= Row.GetValue<string>('id');
      if SameText(Id, STAYS_ON) then Assert.IsTrue(Row.GetValue<Boolean>('default_enabled'), Id);
      if not MatchText(Id, OFF_RULES) then Continue;
      Inc(Seen);
      Assert.IsFalse(Row.GetValue<Boolean>('default_enabled'), Id);
      Assert.Contains(Row.ToString, 'OFF since 2.8', Id + ': reason');
    end;
    Assert.AreEqual(Integer(Length(OFF_RULES)), Seen, 'rules found');
  finally
    Doc.Free;
  end;
end;

// positive-control: dfm-hardcoded-credential
procedure TDLTV280Prec28ATest.CredentialInEveryScope;
const
  RULE = 'dfm-hardcoded-credential';
  FORM = 'uConn.dfm';
  WANT = '5,9,14';
begin
  var Folder: string:= TDLPaths.Repo('tests\lint-project\' + FORM_FOLDER);
  var Work: string:= TDLWorkDir.New('v280prec28a');
  try
    var Cfg: string:= TPath.Combine(Work, 'empty.json');
    TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
    for var Target: string in [Folder, TPath.Combine(Folder, 'uConn.pas'), TPath.Combine(Folder, FORM)] do
    begin
      var Json: string:= TDLEngine.Run(['lint', Target, '--json', '--quiet', '--config', Cfg, '--rules-dir', TDLPaths.Repo('rules'), '--rule', RULE], Work).StdOut;
      Assert.AreEqual(WANT, FindingLines(Json, RULE, FORM), 'lint ' + ExtractFileName(Target));
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280Prec28ATest);

end.
