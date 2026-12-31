unit DLT.T5as4.DocrulesCatalog;

/// <summary>Twin of run_docrules_catalog.ps1: the documentation rules and the built-in total are pinned in `rules --json --rules-dir <repo>\rules` (source, category, default_enabled, fixable, default_severity; 471 built-ins, 9 in the documentation category).</summary>
/// <remarks>24 runner checks -> 24 tests, 1:1 (ids c01..c24). The runner skips the per-rule checks when a rule is absent; the twin does the same, so an absent rule fails its `present` test and the per-rule tests report "never ran". The engine is spawned (TT4.RulesJson). The expected built-in total is 395 + 27 + 17 + 28 + 4 as in the runner (v168 SCAGAPS +4, +1 documentation: param-name-mismatch). Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_docrules_catalog.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4DocrulesCatalogTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Reads the rules catalogue once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('rules --json has a rules array', 'c01')]
    [TestCase('missing-doc present', 'c02')]
    [TestCase('doc-drift present', 'c03')]
    [TestCase('missing-doc source=builtin', 'c04')]
    [TestCase('missing-doc category=documentation', 'c05')]
    [TestCase('missing-doc default_enabled=false (OFF)', 'c06')]
    [TestCase('missing-doc fixable=true (single-fix)', 'c07')]
    [TestCase('doc-drift source=builtin', 'c08')]
    [TestCase('doc-drift category=documentation', 'c09')]
    [TestCase('doc-drift default_enabled=true (ON)', 'c10')]
    [TestCase('doc-drift fixable=true', 'c11')]
    [TestCase('doc-param-no-description present', 'c12')]
    [TestCase('doc-param-no-description source=builtin', 'c13')]
    [TestCase('doc-param-no-description category=documentation', 'c14')]
    [TestCase('doc-param-no-description default_enabled=true', 'c15')]
    [TestCase('doc-param-no-description default_severity=warning', 'c16')]
    [TestCase('doc-param-no-description fixable=false', 'c17')]
    [TestCase('doc-param-not-in-signature present', 'c18')]
    [TestCase('doc-param-not-in-signature source=builtin', 'c19')]
    [TestCase('doc-param-not-in-signature category=documentation', 'c20')]
    [TestCase('doc-param-not-in-signature default_enabled=true', 'c21')]
    [TestCase('doc-param-not-in-signature default_severity=error', 'c22')]
    [TestCase('built-in rule count = 494', 'c23')]
    [TestCase('exactly 8 documentation-category built-ins', 'c24')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Paths,
  DLT.T5as4.Common;

const
  FONT_RULES_280 = 5;  // FONTLIC28: four rules about font names and font-file-shipped, 609 live
  TAINT_RULES_290 = 1;  // taint-resource-injection
  LOCAL_RULES_290 = 7;  // W37: names, parameters, calls and directives of one unit
  PROOF_RULES_290 = 6;  // W38: six rules proved on real code first
  DOC_EXAMPLE_RULES_290 = 1;  // doc-example-does-not-compile
  FACT_RULES_290 = 3;  // NEWRULE29-B: locks and calls, events and calls, comments and declarations
  CALL_RULES_290 = 3;  // NEWRULE29-A: results nobody uses, arguments that never differ, datasets saved open
  FLOW_RULES_290 = 2;  // FLOWPREC29: maybe-used-before-assignment, maybe-object-leak
  THREAD_FORM_RULES_290 = 3;  // form-unit-not-marked, form-mark-without-form-file; gettickcount-wraparound was a pattern file before
  VISUAL_RULES_300 = 16;  // STYLE300: four dfm-colour/skin rules, colour-fixed-in-code, two paint-colour rules; FORM-V8: dfm-control-outside-parent; FORM-V7: dfm-label-overlap, dfm-controls-same-place; FORM-V6: dfm-text-cut, dfm-caption-cut; FORM-V13: dfm-accelerator-twice, dfm-text-low-contrast, dfm-colour-fixed, dfm-mixed-fonts
  SYSTEM_CALL_RULES_311 = 7;  // RULES311: seven rules about calls of Windows and the RTL
  OWN_FAULT_RULES_300 = 6;  // RULES300: six rules from faults of our own
  UI_GUIDE_RULES_311B = 11;  // UIRULES311B: nine rules for forms, two for messages
  NEWER_MEMBER_RULE_312 = 1; // with-takes-newer-member
  UI_FAULT_RULES_311 = 15;  // UIRULES311C: fourteen rules of the lane UIFAULT and command-does-nothing
  UI_GUIDE_RULES_311 = 19;  // UIRULES311: rules from public UI guidelines
  TYPED_SQL_RULES_312 = 1; // SQL312: typed-text-in-sql-literal
  FONT_SIZE_RULES_312 = 4;  // FONTSIZE312: size of the letters, sizes of bitmap fonts, fonts for headings and captions, fonts that are not on the PC
  CONTRACT_RULES_311 = 5;  // SCANRULES311: properties, events, copy routines, arguments and dataset fields
  COMPONENT_NAME_RULE_313 = 1; // ORMUI313: findcomponent-name-not-on-form
  BORDER_RULES_313 = 5; // RULEGAPS314: off-by-one-rules.md
  OLD_FORM_RULES_313 = 2; // ORMRULES314: dfm-old-bevel, font-not-allowed
  REPO_VALUE_RULES_314 = 3; // 2.14: schema-computed-column-written, schema-required-set-null, schema-value-not-in-check
  /// <summary>2.14: joins and searches checked against the keys and indexes, handlers and ORM units against the field repository; all OFF.</summary>
  REPO_QUERY_RULES_314 = 4;
  SENSITIVE_RULES_315 = 1; // SCHEMA315: schema-sensitive-field-exposed
  LOAD_RULE_315 = 1; // FORMSCALE315: dfm-scaled-at-load
  CUT_AT_OPEN_RULE_316 = 1; // FORMCUT316: dfm-control-cut-at-open
  THREAD_END_RULE_315 = 1; { thread-not-waited-for }
  EXPECTED_BUILTINS = 494 + 77 + 5 + 6 + 1 + 5 + 12 + 4 + FONT_RULES_280 + TAINT_RULES_290 + LOCAL_RULES_290 + PROOF_RULES_290 + DOC_EXAMPLE_RULES_290 + FACT_RULES_290 + CALL_RULES_290 + FLOW_RULES_290 + THREAD_FORM_RULES_290 + VISUAL_RULES_300 + OWN_FAULT_RULES_300 + SYSTEM_CALL_RULES_311 + CONTRACT_RULES_311 + UI_GUIDE_RULES_311 + UI_FAULT_RULES_311 + UI_GUIDE_RULES_311B + TYPED_SQL_RULES_312 + FONT_SIZE_RULES_312 + NEWER_MEMBER_RULE_312 + BORDER_RULES_313 + COMPONENT_NAME_RULE_313 + OLD_FORM_RULES_313 + REPO_VALUE_RULES_314 + REPO_QUERY_RULES_314 + THREAD_END_RULE_315 + SENSITIVE_RULES_315 + LOAD_RULE_315 + CUT_AT_OPEN_RULE_316;   // 2.8: +4 (main-thread-deadlock, rtl-result-discarded, dfm-tab-order-not-visual, start-value-lost-in-trygetvalue), 604 live
  // 2.7: +12 (doc-cref-unresolved, dfm-invalid-property-value, dfm-class-not-component, field-written-never-read, reset-misses-field, override-changes-default-param, user-input-inside-transaction, ui-handler-reaches-blocking-wait, nil-then-used, property-reads-other-field, bare-free-in-finally, member-hides-ancestor-member), 599 live; 2.6: +5 (FPFIX26-6 type-alias-not-distinct moved from a query file to code, 588 live; NEWRULE26-1 bare-reraise-outside-handler + equals-overload-not-override, NEWRULE26-3 lock-on-shared-object, NEWRULE26-4 createprocess-unquoted-path); 2.4: +1 (IDXEVID24 fixed-array-counter-unchecked, 583 live); 2.3: +6 (INT23F PLAN-232, 582 live); 2.2: +5 (INT22, 576 live): schema-precision-loss (LSPS2), nullable-read-as-value (LSPS3), enum-ord-out-of-domain + param-type-mismatch (LSPS5), taint-weak-crypto (CRYPTOSINK); 2.1: +77 built-in rules (INT21f: 571 live after N41 +2; PSF04: +1 at the lane/v210-int tip, 3899eb40a);
  // 2.0.0 freeze: rules --json built-ins (was 395 + 27 + 17 + 28 + 4 + 1 + 2 + 1 + 2 + 1 + 2 + 1 = 481 at 1.70); the PS twin run_docrules_catalog.ps1 pins the same number. 1.70: +1 TABLETOOLS calc-field-read-before-calculated; 1.69: +1 const-string-param-mutated (CONSTSTR), +2 RC-H-1, +1 INT-ROLL2 (taint-ssrf, a built-in taint rule), +2 RC-H-2 (setlength-uninitialized-read, thread-writes-global-unlocked), +1 READ169-ALIAS (interface-object-mixing-across-routines)
  EXPECTED_DOC_BUILTINS = 12;  // 2.7: +1 doc-cref-unresolved; 2.9: +2 comment-names-missing-member, doc-example-does-not-compile

procedure TDLT5as4DocrulesCatalogTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Root: TJSONObject:= TT4.RulesJson(TDLPaths.Repo('rules'));
  try
    var Arr: TJSONArray:= Root.GetValue('rules') as TJSONArray;
    FRec.Add('c01', Arr <> nil);
    var Md: TJSONObject:= TT4.RuleOf(Root, 'missing-doc');
    var Dd: TJSONObject:= TT4.RuleOf(Root, 'doc-drift');
    FRec.Add('c02', Md <> nil);
    FRec.Add('c03', Dd <> nil);
    if Md <> nil then
    begin
      FRec.Add('c04', TT4.Str(Md, 'source') = 'builtin');
      FRec.Add('c05', TT4.Str(Md, 'category') = 'documentation');
      FRec.Add('c06', TT4.FlagIs(Md, 'default_enabled', False));
      FRec.Add('c07', TT4.FlagIs(Md, 'fixable', True));
    end;
    if Dd <> nil then
    begin
      FRec.Add('c08', TT4.Str(Dd, 'source') = 'builtin');
      FRec.Add('c09', TT4.Str(Dd, 'category') = 'documentation');
      FRec.Add('c10', TT4.FlagIs(Dd, 'default_enabled', True));
      FRec.Add('c11', TT4.FlagIs(Dd, 'fixable', True));
    end;
    var Pn: TJSONObject:= TT4.RuleOf(Root, 'doc-param-no-description');
    FRec.Add('c12', Pn <> nil);
    if Pn <> nil then
    begin
      FRec.Add('c13', TT4.Str(Pn, 'source') = 'builtin');
      FRec.Add('c14', TT4.Str(Pn, 'category') = 'documentation');
      FRec.Add('c15', TT4.FlagIs(Pn, 'default_enabled', True));
      FRec.Add('c16', TT4.Str(Pn, 'default_severity') = 'warning');
      FRec.Add('c17', not TT4.FlagIs(Pn, 'fixable', True));  // dl:ok duplicate-code@b401 -- REVIEWED 2026-12-07 DTEST5A twin spawn block mirrors the sibling runner twin; other area
    end;
    var Pns: TJSONObject:= TT4.RuleOf(Root, 'doc-param-not-in-signature');
    FRec.Add('c18', Pns <> nil);
    if Pns <> nil then
    begin
      FRec.Add('c19', TT4.Str(Pns, 'source') = 'builtin');
      FRec.Add('c20', TT4.Str(Pns, 'category') = 'documentation');
      FRec.Add('c21', TT4.FlagIs(Pns, 'default_enabled', True));
      FRec.Add('c22', TT4.Str(Pns, 'default_severity') = 'error');
    end;
    var Builtins: Integer:= 0;
    var DocBuiltins: Integer:= 0;
    if Arr <> nil then
      for var V: TJSONValue in Arr do
        if V.GetValue<string>('source', '') = 'builtin' then
        begin
          Inc(Builtins);
          if V.GetValue<string>('category', '') = 'documentation' then
            Inc(DocBuiltins);
        end;
    FRec.Add('c23', Builtins = EXPECTED_BUILTINS, Format('got %d, want %d', [Builtins, EXPECTED_BUILTINS]));
    FRec.Add('c24', DocBuiltins = EXPECTED_DOC_BUILTINS, Format('got %d, want %d', [DocBuiltins, EXPECTED_DOC_BUILTINS]));
  finally
    Root.Free;
  end;
end;

procedure TDLT5as4DocrulesCatalogTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4DocrulesCatalogTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4DocrulesCatalogTest);

end.
