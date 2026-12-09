unit DLT.T4fs13.UsesPaddedName;

/// <summary>Twin of run_uses_padded_name.ps1: a used unit's name is not the source text between its dots. A `uses Alpha  .Config` clause stores unit_name 'Alpha.Config' and resolves; a `unit Gamma&lt;space,VT,FF&gt;.Config` line yields a clean unit symbol name and qualified-name prefix; the unit-name-matches-file lint compares the stripped name but quotes the author's raw text.</summary>
/// <remarks>Twin of run_uses_padded_name.ps1, check for check: 14 labels in the runner's order (index, parse, P1/P2 read the fixture bytes, A1..A4 site 1, B1..B3 site 2, C1..C3 the lint rule). The probes are the runners' DlSqlite reads of the scratch DB (TH12.Scalar); the lint runs are spawned engine calls. No python or node is involved on the twin side. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_padded_name.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13UsesPaddedNameTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UsesPaddedNameCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.WorkDir,
  DLT.T4fs12.H2Common;

const
  LabIndex = 'index exits 0';
  LabParse = 'index reports 0 parse errors (a padded dotted name is legal Delphi and must parse)';
  LabP1 = 'P1: PadUser.pas really contains "Alpha  .Config" (interior spaces)';
  LabP2 = 'P2: Gamma.Config.pas really contains a #11 and a #12 byte';
  LabA1 = 'A1: the padded clause stored unit_name EXACTLY ''Alpha.Config''';
  LabA2 = 'A2: ...and the row RESOLVES to Alpha.Config.pas';
  LabA3 = 'A3 control: the UNPADDED ''Beta.Config'' in the same clause resolves too';
  LabA4 = 'A4 sweep: no unit_uses row anywhere carries embedded whitespace';
  LabB1 = 'B1: the skUnit symbol''s own name is EXACTLY ''Gamma.Config''';
  LabB2 = 'B2: a symbol the unit declares is keyed ''Gamma.Config.TGammaCtl''';
  LabB3 = 'B3 sweep: no kind=unit symbol name carries whitespace, #11 and #12 included';
  LabC1 = 'C1: no unit-name-matches-file finding on the padded ''unit Gamma<pad>.Config'' in Gamma.Config.pas';
  LabC2 = 'C2 de-vacuates C1: the rule IS on and DOES fire on a genuine mismatch (Other<pad>.Thing in Mismatch.pas)';
  LabC3 = 'C3: the finding''s message quotes the AUTHOR''S RAW text, padding intact';
  VerticalTab = #11;
  FormFeed = #12;
  WsGlob = 'GLOB ''*['' || char(32) || char(9) || char(10) || char(11) || char(12) || char(13) || '']*''';
  ResolveTail = 'SELECT COALESCE(f.path,''<UNRESOLVED>'') FROM unit_uses u LEFT JOIN files f ON f.id=u.target_file_id WHERE u.unit_name=''';
  RuleName = 'unit-name-matches-file';
  AlphaFixture = '''
    unit Alpha.Config;

    // The unit the PADDED `uses Alpha  .Config` names. It shares its dotted TAIL
    // ('config') with Beta.Config, which costs nothing here but keeps the fixture
    // honest if rule B ever stopped being bare-only: two units carrying one tail is
    // ambiguous, so no tail-based pass could rescue the padded row either.

    interface

    implementation

    end.
    ''';
  BetaFixture = '''
    unit Beta.Config;

    // The CONTROL target: `uses Beta.Config` is written without padding in the same
    // clause, so if A2 is red and A3 is green the defect is the padding and not the
    // resolver.

    interface

    implementation

    end.
    ''';
  GammaTail = '''
    ;

    // The padding above is SPACE + #11 + #12. This value becomes the skUnit symbol's
    // name AND the qualified-name prefix of TGammaCtl below.

    interface

    type
      TGammaCtl = class
      private
        FMarker: Integer;
      published
        property Marker: Integer read FMarker write FMarker;
      end;

    implementation

    end.
    ''';
  MismatchTail = '''
    ;

    interface

    implementation

    end.
    ''';
  UserFixture = '''
    unit PadUser;

    interface

    uses
      Alpha  .Config,   // PADDED, the house-style alignment that produced 147 rows here
      Beta.Config;      // the unpadded control

    implementation

    end.
    ''';

/// <summary>The runners' LintUnitName: `lint file --rule unit-name-matches-file`, stdout and stderr merged, split into lines.</summary>
function LintUnitName(const pExe, pWork, pFile, pCwd: string): TArray<string>;
begin
  var Code: Integer;
  Result:= TH12.Lines(TH12.Both(pExe, ['lint', TPath.Combine(pWork, pFile), '--rule', RuleName], pCwd, Code));
end;

/// <summary>The lines of pLines that mention the rule (PowerShell -match, case-insensitive).</summary>
function RuleHits(const pLines: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var L: string in pLines do
    if TH12.Match(L, RuleName) then
      Result:= Result + [L];
end;

/// <summary>The runners' Sql helper for one cell: the first cell, trimmed.</summary>
function Cell(const pDb, pQuery: string): string;
begin
  Result:= TH12.Scalar(pDb, pQuery).Trim;
end;

function JoinHits(const pHits: TArray<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pHits);
end;

procedure TDLT4fs13UsesPaddedNameTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Root: string:= TDLWorkDir.New('t4fs13-padded');
  try
    var Exe: string:= TH12.NewEngine(TT3.Exe, TPath.Combine(Root, 'eng'), '');
    var Work: string:= TPath.Combine(Root, 'fixture');
    TDirectory.CreateDirectory(Work);
    var Pad: string:= ' ' + VerticalTab + FormFeed;
    TH12.Ascii(TPath.Combine(Work, 'Alpha.Config.pas'), AlphaFixture);
    TH12.Ascii(TPath.Combine(Work, 'Beta.Config.pas'), BetaFixture);
    TH12.Ascii(TPath.Combine(Work, 'Gamma.Config.pas'), 'unit Gamma' + Pad + '.Config' + GammaTail);
    TH12.Ascii(TPath.Combine(Work, 'Mismatch.pas'), 'unit Other' + Pad + '.Thing' + MismatchTail);
    TH12.Ascii(TPath.Combine(Work, 'PadUser.pas'), UserFixture);

    var Db: string:= TPath.Combine(Root, 'padded.sqlite');
    var Code: Integer;
    var IdxOut: string:= TH12.Both(Exe, ['index', Work, '--db', Db], Root, Code);
    var IdxFlat: string:= string.Join(' ', TH12.Lines(IdxOut));
    FRec.Add(LabIndex, Code = 0, 'exit=' + Code.ToString + '; ' + IdxFlat);
    FRec.Add(LabParse, not TH12.Match(IdxFlat, '[1-9]\d* errors'), IdxFlat);

    var UserText: string:= TEncoding.ASCII.GetString(TFile.ReadAllBytes(TPath.Combine(Work, 'PadUser.pas')));
    FRec.Add(LabP1, TH12.Match(UserText, 'Alpha {2}\.Config'), 'if an editor collapsed the alignment the rest would pass for the wrong reason');
    var GammaBytes: TBytes:= TFile.ReadAllBytes(TPath.Combine(Work, 'Gamma.Config.pas'));
    var HasVt: Boolean:= False;
    var HasFf: Boolean:= False;
    for var B: Byte in GammaBytes do
    begin
      HasVt:= HasVt or (B = Ord(VerticalTab));
      HasFf:= HasFf or (B = Ord(FormFeed));
    end;
    FRec.Add(LabP2, HasVt and HasFf, 'VT=' + HasVt.ToString(TUseBoolStrs.True) + ' FF=' + HasFf.ToString(TUseBoolStrs.True));

    var A1: string:= Cell(Db, 'SELECT COUNT(*) FROM unit_uses WHERE unit_name = ''Alpha.Config''');
    FRec.Add(LabA1, A1 = '1', 'rows=' + A1 + ' -- stored values now: [' + Cell(Db, 'SELECT GROUP_CONCAT(unit_name, '' ; '') FROM unit_uses') + ']');
    var A2: string:= Cell(Db, ResolveTail + 'Alpha.Config''');
    FRec.Add(LabA2, TH12.Match(A2, '[\\/]Alpha\.Config\.pas$'), 'target=' + A2);
    var A3: string:= Cell(Db, ResolveTail + 'Beta.Config''');
    FRec.Add(LabA3, TH12.Match(A3, '[\\/]Beta\.Config\.pas$'), 'target=' + A3);
    var A4: string:= Cell(Db, 'SELECT COUNT(*) FROM unit_uses WHERE unit_name ' + WsGlob);  // dl:ok sql-injection-concat@8b01 -- REVIEWED 2026-12-09 DTEST4F: fixed probe SQL on a scratch DB; no external input
    FRec.Add(LabA4, A4 = '0', 'rows with whitespace=' + A4);

    var B1: string:= Cell(Db, 'SELECT COUNT(*) FROM symbols WHERE kind=''unit'' AND name=''Gamma.Config''');
    FRec.Add(LabB1, B1 = '1', 'rows=' + B1 + ' -- unit names stored: [' + Cell(Db, 'SELECT GROUP_CONCAT(name, '' ; '') FROM symbols WHERE kind=''unit''') + ']');
    var B2: string:= Cell(Db, 'SELECT COUNT(*) FROM symbols WHERE qualified_name=''Gamma.Config.TGammaCtl''');
    FRec.Add(LabB2, B2 = '1', 'rows=' + B2 + ' -- qnames seen: [' + Cell(Db, 'SELECT GROUP_CONCAT(qualified_name, '' ; '') FROM symbols WHERE name=''TGammaCtl''') + ']');
    var B3: string:= Cell(Db, 'SELECT COUNT(*) FROM symbols WHERE kind=''unit'' AND name ' + WsGlob);  // dl:ok sql-injection-concat@4629 -- REVIEWED 2026-12-09 DTEST4F: fixed probe SQL on a scratch DB; no external input
    FRec.Add(LabB3, B3 = '0', 'rows with whitespace=' + B3);

    var C1: TArray<string>:= RuleHits(LintUnitName(Exe, Work, 'Gamma.Config.pas', Root));
    FRec.Add(LabC1, Length(C1) = 0, 'findings=[' + JoinHits(C1, ' | ') + ']');
    var C2: TArray<string>:= RuleHits(LintUnitName(Exe, Work, 'Mismatch.pas', Root));
    FRec.Add(LabC2, Length(C2) = 1, 'findings=[' + JoinHits(C2, ' | ') + ']');
    FRec.Add(LabC3, TH12.Match(JoinHits(C2, ' '), TRegEx.Escape('Other' + Pad + '.Thing')), 'message=[' + JoinHits(C2, ' | ') + ']');
  finally
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLT4fs13UsesPaddedNameTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13UsesPaddedNameTest.T1UsesPaddedNameCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsesPaddedNameCheck', [LabIndex, LabParse, LabP1, LabP2, LabA1, LabA2, LabA3, LabA4, LabB1, LabB2, LabB3, LabC1, LabC2, LabC3]);
  TDUnitX.RegisterTestFixture(TDLT4fs13UsesPaddedNameTest);

end.
