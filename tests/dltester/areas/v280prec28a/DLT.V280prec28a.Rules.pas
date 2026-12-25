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
    [TestCase('empty-on-handler', 'empty-on-handler,p28a_rules,uEmptyHandler.pas,2')]
    [TestCase('empty-conditional', 'empty-conditional,p28a_rules,uEmptyElse.pas,1')]
    [TestCase('classname-string-compare', 'classname-string-compare,p28a_rules,uClassText.pas,2')]
    [TestCase('filename-compare-case', 'filename-compare-case,p28a_rules,uFileText.pas,1')]
    [TestCase('loop-var-too-narrow', 'loop-var-too-narrow,p28a_rules,uNarrowLoop.pas,2')]
    [TestCase('empty-loop-body', 'empty-loop-body,p28a_rules,uDrain.pas,2')]
    [TestCase('hardcoded-credential', 'hardcoded-credential,p28a_rules,uSecretText.pas,3')]
    [TestCase('hardcoded-ip-address', 'hardcoded-ip-address,p28a_rules,uAddress.pas,2')]
    [TestCase('identity-op', 'identity-op,p28a_rules,uIdentity.pas,2')]
    [TestCase('ifthen-both-branches', 'ifthen-both-branches,p28a_rules,uIfThen.pas,8')]
    [TestCase('indexof-result-unchecked', 'indexof-result-unchecked,p28a_rules,uIndex.pas,1')]
    [TestCase('global-formatsettings-modified', 'global-formatsettings-modified,p28a_rules,uFormat.pas,1')]
    [TestCase('is-prefix-not-boolean', 'is-prefix-not-boolean,p28a_rules,uIsNames.pas,1')]
    [TestCase('compiler-magic-comments', 'compiler-magic-comments,p28a_rules,uMarkers.pas,1')]
    [TestCase('checks-disabled-directive', 'checks-disabled-directive,p28a_rules,uChecks.pas,1')]
    [TestCase('empty-procedure-body', 'empty-procedure-body,p28a_rules,uEmptyBody.pas,1')]
    [TestCase('empty-db-password', 'empty-db-password,p28a_rules,uDbLogin.pas,1')]
    [TestCase('bare-except', 'bare-except,p28a_rules,uCatchAll.pas,1')]
    procedure HitLinesOnly(const pRule, pFolder, pFile: string; pHits: Integer);
    /// <summary>The finding lines of a rule in a form file.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFile">Form file in tests\lint-project\p28a_dfm.</param>
    /// <param name="pLines">Expected lines, '-' between them; empty for none.</param>
    [Test]
    [TestCase('type: field nested in its dataset', 'dfm-control-field-type-mismatch,uNested.dfm,47')]
    [TestCase('required: field nested in its dataset', 'dfm-required-field-without-control,uNested.dfm,20')]
    [TestCase('credential: lint-all reads the form of a unit', 'dfm-hardcoded-credential,uConn.dfm,5-9-14')]
    procedure FormLines(const pRule, pFile, pLines: string);
    /// <summary>dfm-hardcoded-credential answers the same for the form, its unit and its folder, each place once.</summary>
    [Test]
    procedure CredentialInEveryScope;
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
procedure TDLTV280Prec28ATest.HitLinesOnly(const pRule, pFolder, pFile: string; pHits: Integer);
begin
  var Work: string:= TDLWorkDir.New('v280prec28a');
  try
    var Src: string;
    var Json: string:= LintFixture(Work, pRule, pFolder, Src);
    var Want: TArray<string>:= nil;
    var Text: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Src, pFile));
    for var I: Integer:= 0 to High(Text) do
      if Text[I].Contains(HIT_MARK) then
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
  var Work: string:= TDLWorkDir.New('v280prec28a');
  try
    var Src: string;
    var Json: string:= LintFixture(Work, pRule, FORM_FOLDER, Src);
    Assert.AreEqual(pLines.Replace('-', ','), FindingLines(Json, pRule, pFile), pRule + ': finding lines');
  finally
    TDLWorkDir.Drop(Work);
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
