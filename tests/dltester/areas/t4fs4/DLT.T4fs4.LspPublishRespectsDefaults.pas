unit DLT.T4fs4.LspPublishRespectsDefaults;

/// <summary>Twin of run_lsp_publish_respects_defaults.ps1 (FP3c): the LSP's publishDiagnostics honours the SAME default-disabled rule set the
/// CLI honours. nil-comparison (OFF by default) is not published, with the controls that "publish nothing" / "delete the rule" cannot satisfy:
/// the default-ON empty-except in the same file is published, `lint --rule nil-comparison` still reports it, a drag-lint-lint.json opting the
/// rule in republishes it; STATIC: one definition of the default-off set (catalog, LSP and CLI sources) and `rules --json` agrees with it.</summary>
/// <remarks>15 tests, 1:1 with the runner's Check lines. Two scripted `lsp` sessions WITHOUT --db (as the runner; DRAGLINT_CONTEXT_DEFAULTS
/// points at a missing scratch file) and CLI `lint` / `rules --json`; the STATIC checks read the WORKTREE sources (src\lint\DRagLint.Lint.RuleCatalog.pas,
/// src\cli\DRagLint.CLI.pas, src\lsp\DRagLint.LSP.Completion.pas). Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_publish_respects_defaults.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspPublishRespectsDefaultsTest = class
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
    procedure T1LspPublishRespectsDefaultsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_NOPUB = 'nil-comparison is NOT published by default';
  ID_CTL1 = 'CONTROL: the default-ON finding in the same file IS still published';
  ID_CLI1 = 'CLI `lint` also hides nil-comparison by default (this is the parity being enforced)';
  ID_CLI2 = 'CONTROL: `--rule nil-comparison` still reports it on the CLI';
  ID_OPT1 = 'CONTROL: drag-lint-lint.json "enabled":["nil-comparison"] republishes it';
  ID_OPT2 = 'CONTROL: the opt-in run still carries the default-ON finding too';
  ID_ST1 = 'BUILTIN_RULES_OFF_BY_DEFAULT is declared in the rule catalog';
  ID_ST2 = 'the LSP consumes it';
  ID_ST3 = 'the CLI consumes it';
  ID_ST4 = 'no literal rule id is appended to DefDisabled anywhere in the CLI';
  ID_ST5 = 'the CLI verbs loop over the shared constants instead (scan is not vacuous)';
  ID_CAT1 = 'the constant parsed out of the catalog source is non-empty';
  ID_CAT2 = 'every id in the constant is present in the catalogue (not a typo)';
  ID_CAT3 = 'none of them is advertised as default_enabled=true';
  ID_ST6 = 'the LSP no longer passes a literal False for default-disabled';
  FIXTURE = '''
    unit FixtureNilCmp;

    interface

    type
      TFoo = class
      public
        procedure Go(const AObj: TObject);
      end;

    implementation

    procedure TFoo.Go(const AObj: TObject);
    var
      I: Integer;
    begin
      if AObj = nil then
        Exit;
      I := AObj.GetHashCode;
      I := I;
    end;

    end.
    ''';
  MIN_IDS = 10;
  MIN_LOOPS = 3;

/// <summary>The runners' PublishedCodes: one `lsp` session without --db; every "code" string found in its stdout, framed with '|'.</summary>
function PublishedCodes(pFx: TC4Fx; const pPasFile: string): string;
begin
  var Uri: string:= TS4.Uri(pPasFile);
  var R: TT4fRpcResult:= TS4.Lsp(pFx, [], TS4.Hdr + TS4.Open(Uri, pFx.Text(pPasFile.Substring(pFx.Work.Length + 1))) + TS4.Tail(99));  // dl:ok large-magic-number@4f7e, magic-literal@4f7e -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  try
    Result:= '|';
    for var M: TMatch in TRegEx.Matches(R.Proc.StdOut, '"code":"([a-z0-9\-]+)"') do
      Result:= Result + M.Groups[1].Value + '|';
  finally
    R.Free;
  end;
end;

/// <summary>True when pItem is one of pItems.</summary>
function InList(const pItems: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pItems do
    if S = pItem then
      Exit(True);
end;

/// <summary>Reads a worktree source file, '' when absent (the runner's Test-Path guard).</summary>
function Source(const pRel: string): string;
begin
  var F: string:= TDLPaths.Repo(pRel);
  Result:= (if TFile.Exists(F) then TFile.ReadAllText(F) else '');
end;

/// <summary>The first line of pText matching pPattern (case-insensitive), trimmed; '' when none.</summary>
function FirstLine(const pText, pPattern: string): string;
begin
  Result:= '';
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if TS2.Rx(L, pPattern) then
      Exit(L.Trim);
end;

procedure TDLT4fs4LspPublishRespectsDefaultsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4pd');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('default\FixtureNilCmp.pas', FIXTURE);
    Fx.Put('optin\FixtureNilCmp.pas', FIXTURE);
    // the opt-in half only: config discovery walks UP from the file, so this reaches the optin copy and not the default one
    Fx.Put('optin\drag-lint-lint.json', '{ "enabled": ["nil-comparison"] }');
    var Def: string:= PublishedCodes(Fx, Fx.P('default\FixtureNilCmp.pas'));
    FRec.Add(ID_NOPUB, not Def.Contains('|nil-comparison|'), 'published=[' + Def + ']');
    FRec.Add(ID_CTL1, Def.Contains('|self-assignment|'), 'looked for self-assignment in [' + Def + ']');
    var CliDefault: string:= TS2.Go(Fx, ['lint', Fx.P('default\FixtureNilCmp.pas')]).Both;
    FRec.Add(ID_CLI1, not TS2.Rx(CliDefault, 'nil-comparison'), TS2.Lines(CliDefault, ':\s+\['));
    var CliOptIn: string:= TS2.Go(Fx, ['lint', Fx.P('default\FixtureNilCmp.pas'), '--rule', 'nil-comparison']).Both;
    FRec.Add(ID_CLI2, TS2.Rx(CliOptIn, 'nil-comparison'), FirstLine(CliOptIn, 'nil-comparison'));
    var Opt: string:= PublishedCodes(Fx, Fx.P('optin\FixtureNilCmp.pas'));
    FRec.Add(ID_OPT1, Opt.Contains('|nil-comparison|'), 'published=[' + Opt + ']');
    FRec.Add(ID_OPT2, Opt.Contains('|self-assignment|'), 'published=[' + Opt + ']');
    // STATIC: one definition of the default-off set
    var CatTxt: string:= Source('src\lint\DRagLint.Lint.RuleCatalog.pas');
    var CliTxt: string:= TDLPaths.CliSource;
    var LspTxt: string:= Source('src\lsp\DRagLint.LSP.Completion.pas');
    FRec.Add(ID_ST1, TS2.Rx(CatTxt, 'BUILTIN_RULES_OFF_BY_DEFAULT_CORE\s*:\s*TArray<string>\s*=') and
      TS2.Rx(CatTxt, 'function BUILTIN_RULES_OFF_BY_DEFAULT\s*:\s*TArray<string>;') and
      TS2.Rx(CatTxt, 'Result\s*:=\s*BUILTIN_RULES_OFF_BY_DEFAULT_CORE\s*\+\s*GProviderOff\s*\+\s*IndexOff\s*;'),
      'src\lint\DRagLint.Lint.RuleCatalog.pas (const _CORE + function returning _CORE + GProviderOff + IndexOff)');
    FRec.Add(ID_ST2, TS2.Rx(LspTxt, 'BUILTIN_RULES_OFF_BY_DEFAULT'), FirstLine(LspTxt, 'BUILTIN_RULES_OFF_BY_DEFAULT'));
    FRec.Add(ID_ST3, TS2.Rx(CliTxt, 'BUILTIN_RULES_OFF_BY_DEFAULT'), FirstLine(CliTxt, 'BUILTIN_RULES_OFF_BY_DEFAULT'));
    var Appends: string:= '';
    for var L: string in CliTxt.Replace(#13#10, #10).Split([#10]) do
      if TS2.Rx(L, 'DefDisabled\s*:=\s*DefDisabled\s*\+\s*\[\s*''') then
        Appends:= Appends + L.Trim + #10;
    FRec.Add(ID_ST4, Appends = '', (if Appends <> '' then Appends else 'all appends go through a shared constant'));
    var Loops: Integer:= TRegEx.Matches(CliTxt, 'for var \w+: string in (BUILTIN|PROJECT)_RULES_OFF_BY_DEFAULT').Count;
    FRec.Add(ID_ST5, Loops >= MIN_LOOPS, 'loops=' + IntToStr(Loops) + ' -- lint and lint-project contribute two each; lint-all concatenates');
    // CATALOGUE: `rules --json` agrees with the engine (the literal list is the _CORE const)
    var Ids: TArray<string>:= nil;
    var Body: string:= TRegEx.Match(CatTxt, 'BUILTIN_RULES_OFF_BY_DEFAULT_CORE\s*:\s*TArray<string>\s*=\s*\[(?<b>[^\]]*)\]', [roIgnoreCase]).Groups['b'].Value;
    for var M: TMatch in TRegEx.Matches(Body, '''([a-z0-9\-]+)''') do
      Ids:= Ids + [M.Groups[1].Value];
    FRec.Add(ID_CAT1, Length(Ids) >= MIN_IDS, 'ids=' + IntToStr(Length(Ids)));
    var Seen: Integer:= 0;
    var OnAnyway: string:= '';
    var J: TJSONValue:= TJSONObject.ParseJSONValue(TS2.Txt(Fx, ['rules', '--json']));
    try
      var Rows: TJSONArray:= nil;
      if J is TJSONObject then
        Rows:= TJSONObject(J).GetValue<TJSONArray>('rules', nil)
      else if J is TJSONArray then
        Rows:= TJSONArray(J);
      if Rows <> nil then
        for var V: TJSONValue in Rows do
        begin
          var Id: string:= V.GetValue<string>('id', '');
          if not InList(Ids, Id) then
            Continue;
          Inc(Seen);
          if V.GetValue<Boolean>('default_enabled', False) then
            OnAnyway:= OnAnyway + (if OnAnyway = '' then '' else ',') + Id + '(' + V.GetValue<string>('source', '') + ')';
        end;
    finally
      J.Free;
    end;
    FRec.Add(ID_CAT2, Seen = Length(Ids), 'matched ' + IntToStr(Seen) + ' of ' + IntToStr(Length(Ids)));
    FRec.Add(ID_CAT3, OnAnyway = '', 'advertised ON: [' + OnAnyway + ']');
    FRec.Add(ID_ST6, not TS2.Rx(LspTxt, 'ShouldKeep\(\s*F\.RuleId\s*,\s*False\s*\)'), TS2.Lines(LspTxt, 'ShouldKeep\('));
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspPublishRespectsDefaultsTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspPublishRespectsDefaultsTest.T1LspPublishRespectsDefaultsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspPublishRespectsDefaultsCheck', [ID_NOPUB, ID_CTL1, ID_CLI1, ID_CLI2, ID_OPT1, ID_OPT2, ID_ST1, ID_ST2, ID_ST3, ID_ST4, ID_ST5,
    ID_CAT1, ID_CAT2, ID_CAT3, ID_ST6]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspPublishRespectsDefaultsTest);

end.
