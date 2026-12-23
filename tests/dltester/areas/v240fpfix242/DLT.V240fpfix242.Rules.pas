unit DLT.V240fpfix242.Rules;

/// <summary>FP fixes of two ON rules: nil-check-after-dereference skips a re-test that runs under an enclosing
/// positive nil test; for-bound-modified-in-body no longer reads `@A[I]` as a change of I.</summary>
/// <remarks>The fixture folder tests\lint-project\fpfix242 is indexed on its own, then lint-all --rule runs with an
/// empty config. In each unit a line marked // HIT must carry the rule and no other line may. uNilGuarded: the
/// unguarded deref-then-test, the else branch of a guard, a negated guard and a guard on another name still fire; a
/// then-branch of `if Assigned(L)` / `if (L <> nil) and ..` does not. uForBoundAddr: `@A[I]` (alone and after a
/// sibling loop on the same variable) does not fire; `@N` of the bound and `N := N - 1` still do.
/// Category v240fpfix242.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of nil-check-after-dereference and for-bound-modified-in-body on the fpfix242 fixture.</summary>
  [TestFixture]
  [Category('v240fpfix242')]
  TDLTV240FpFix242RulesTest = class
  public
    /// <summary>nil-check-after-dereference reports exactly the four HIT lines of uNilGuarded (unguarded, else branch,
    /// negated guard, guard on another name) and neither re-test under a positive guard.</summary>
    [Test]
    procedure NilCheckHitLinesOnly;
    /// <summary>for-bound-modified-in-body reports exactly the two HIT lines of uForBoundAddr (address of the bound,
    /// assignment to the bound) and neither loop that takes `@A[I]`.</summary>
    [Test]
    procedure ForBoundHitLinesOnly;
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
  FIXTURE     = 'tests\lint-project\fpfix242';
  HIT_MARK    = '// HIT';
  SHOWN_CHARS = 200;
  NIL_HITS    = 4;
  FOR_HITS    = 2;

/// <summary>Sorted, comma-joined start lines of pRule findings in unit pUnit of a lint-all --json answer (a bare array).</summary>
function RuleLines(const pJson, pRule, pUnit: string): string;
begin
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
    try
      Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
      for var F: TJSONValue in TJSONArray(Doc) do
        if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith(pUnit + '.pas', True) then
          Lines.Add(F.GetValue<Integer>('start_line', 0));
    finally
      Doc.Free;
    end;
    Lines.Sort;
    var Parts: TArray<string>:= nil;
    for var L: Integer in Lines do Parts:= Parts + [IntToStr(L)];
    Result:= string.Join(',', Parts);
  finally
    Lines.Free;
  end;
end;

/// <summary>Comma-joined 1-based lines of pUnit that carry HIT_MARK; asserts there are pCount of them.</summary>
function HitLines(const pUnit: string; pCount: Integer): string;
begin
  var Marks: TArray<string>:= nil;
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].Contains(HIT_MARK) then Marks:= Marks + [IntToStr(I + 1)];
  Assert.AreEqual<Integer>(pCount, Length(Marks), pUnit + ': fixture marks');
  Result:= string.Join(',', Marks);
end;

/// <summary>Indexes the fixture into a new work folder and runs lint-all --rule pRule; returns its JSON.</summary>
function LintFixture(const pWork, pRule: string): string;
begin
  var Src: string:= TPath.Combine(pWork, 'src');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Src);
  var Cfg: string:= TPath.Combine(pWork, 'empty.json');
  TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
  var Db: string:= TPath.Combine(pWork, 'm.sqlite');
  TDLEngine.Run(['index', Src, '--db', Db], pWork);
  var R: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', Db, '--json', '--quiet', '--config', Cfg,
    '--rules-dir', TDLPaths.Repo('rules'), '--rule', pRule], pWork);
  Result:= R.StdOut;
end;

/// <summary>Asserts that pRule reports exactly the HIT lines of pUnit.</summary>
procedure CheckRule(const pRule, pUnit: string; pCount: Integer);
begin
  var Work: string:= TDLWorkDir.New('v240fpfix242');
  try
    var Want: string:= HitLines(pUnit, pCount);
    Assert.AreEqual(Want, RuleLines(LintFixture(Work, pRule), pRule, pUnit), pRule + ': finding lines vs HIT lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

// positive-control: nil-check-after-dereference
procedure TDLTV240FpFix242RulesTest.NilCheckHitLinesOnly;
begin
  CheckRule('nil-check-after-dereference', 'uNilGuarded', NIL_HITS);
end;

// positive-control: for-bound-modified-in-body
procedure TDLTV240FpFix242RulesTest.ForBoundHitLinesOnly;
begin
  CheckRule('for-bound-modified-in-body', 'uForBoundAddr', FOR_HITS);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV240FpFix242RulesTest);

end.
