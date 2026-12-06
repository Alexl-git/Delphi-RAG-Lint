unit DLT.T3s10.V165OrmtT3;

/// <summary>Twin of run_v165_ORMT_T3.ps1 (1.65 ORMT-T3, ORM redo T3, OrmLegacyForm): `repo adopt-regions` adopts members written by an OLDER generator in strict mode -- a member matches the generator when it equals it after a fixed list of named equivalences (autodoc-lines, end-tail-comment, identifier-case, param-p-prefix, dataservice-field-names, inject-attribute); any other difference keeps the member. L1 / L2 a legacy Create and class declaration are adopted with their legacy forms listed, L3-L7 positive controls (a real code change, a hand doc line, a capturing rename, an unlisted tail comment, a string in another case) stay kept, L8 --apply (strip = old bytes, marker hash = the legacy body's own, update-orm keeps the markers), L9 second run, L10 --json legacy_forms.</summary>
/// <remarks>14 runner checks -> 14 tests, 1:1 (ids = the runner's Check names). Repository and fresh units by spawned engine calls (DLT.T3s10.Common TT10.AdoptFixture); each case copies the fresh units into its own folder and edits the server unit; the T3 cases run adopt-regions over the server folder only (A-CREATE is also an id of uORDERS.PAS); unit text is Windows-1252 as in the runner. Category t3s10.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T3s10.Common;

type
  /// <summary>run_v165_ORMT_T3.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165OrmtT3Test = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FRp: string;
    FFresh: string;
    /// <summary>The runner's AdoptSrv: `repo adopt-regions` over the server folder with the given extra arguments.</summary>
    /// <param name="pDir">The case folder.</param>
    /// <param name="pMore">The extra arguments.</param>
    /// <returns>Exit code and output.</returns>
    function AdoptSrv(const pDir: string; const pMore: array of string): TOrmRun;
    /// <summary>The runner's CaseOf: a case folder whose server unit is edited; returns the folder, the file and the text before / after.</summary>
    /// <param name="pName">The case folder name.</param>
    /// <param name="pEdit">The edit applied to the server unit text.</param>
    /// <param name="pDir">The case folder.</param>
    /// <param name="pFile">The server unit file.</param>
    /// <param name="pBefore">The text before the edit.</param>
    /// <param name="pAfter">The text after the edit.</param>
    procedure CaseOf(const pName: string; pEdit: TFunc<string, string>; out pDir, pFile, pBefore, pAfter: string);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1OrmtT3Check(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions;

const
  STAMP = '2026-11-23T00:00:00Z';
  SERVER = 'uORDERS_SERVER.PAS';
  CREATE_ARGS = '''ORDERS'', ''ORDERS'', '''');';
  KEEP_CREATE = '(?m)^  keep TDataService_ORDERS_SERVER\.Create: ';
  ADOPT_CREATE = '(?m)^  adopt A-CREATE:';
  ID_A0 = 'A0 fixture: gen-orm + gen-dataservice wrote the four units';
  ID_L0 = 'L0 fixture: the legacy shapes are in the unit';
  ID_L1 = 'L1 a legacy Create is adopted, its legacy forms listed';
  ID_L2 = 'L2 a legacy class declaration is adopted (autodoc lines, inject attribute, Obj parameter)';
  ID_L3 = 'L3 positive control: a legacy Create with a real code change is kept';
  ID_L4 = 'L4 positive control: a legacy declaration with a hand doc line is kept';
  ID_L5 = 'L5 pThreadStorage declared, ThreadStorage used: no rename, Create kept';
  ID_L6 = 'L6 end; // hand fix is a difference: Create kept';
  ID_L7 = 'L7 a string in another case is a difference: Create kept';
  ID_L8A = 'L8a --apply: both legacy members adopted, strip = the old bytes, CRLF + ASCII, paired';
  ID_L8B = 'L8b the marker hash is the legacy body''s own (reads intact, not hand-edited)';
  ID_L8C = 'L8c update-orm after it: exit 0, no REFUSED, both adopted markers kept';
  ID_L9 = 'L9 a second --apply changes nothing';
  ID_L10 = 'L10 --json: adopted[].legacy_forms lists the forms for the legacy Create, [] for a strict member';

/// <summary>The runner's LegacyCreate: the Create written the way an older generator did (ThreadStorage parameter, Inherited, end; // procedure).</summary>
function LegacyCreate(const pText: string): string;
begin
  Result:= TT10.ReplaceEach(pText, '(?s)constructor TDataService_ORDERS_SERVER\.Create\(const pThreadStorage(.*?)\r\nbegin\r\n  inherited Create\(pThreadStorage, (.*?)\r\nend;',
    function(pM: TMatch): string
    begin
      Result:= 'constructor TDataService_ORDERS_SERVER.Create(const ThreadStorage' + pM.Groups[1].Value + #13#10'begin'#13#10'  Inherited Create(ThreadStorage, ' +
        pM.Groups[2].Value + #13#10'end; // procedure';
    end);
end;

/// <summary>The runner's LegacyDecl: the class declaration with the old inject attribute and the autodoc lines.</summary>
function LegacyDecl(const pText: string): string;
begin
  var Autodoc: string:= '    /// <param name="Obj"><!-- drag-lint:auto type -->const ImcORDERS</param>'#13#10 +
    '    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; QRYLoad.RecordCount'#13#10 +
    '    /// &gt; 0.</returns>'#13#10 +
    '    /// <remarks>'#13#10 +
    '    /// <!-- drag-lint:auto -->Load the row // 1 This is the'#13#10 +
    '    /// one where you actually do the work'#13#10 +
    '    /// <!-- drag-lint:auto BEGIN -->'#13#10 +
    '    /// <para>Called from: uX.Y (uX.pas)</para>'#13#10 +
    '    /// <!-- drag-lint:auto END -->'#13#10 +
    '    /// </remarks>'#13#10;
  Result:= pText.Replace('    [InjectAttribute]', '    [Spring.Container.Common.Inject]').Replace('    procedure ReadRow(const pObj: ImcORDERS); override;',
    Autodoc + '    procedure ReadRow(const Obj: ImcORDERS); override;');
end;

function TDLT3s10V165OrmtT3Test.AdoptSrv(const pDir: string; const pMore: array of string): TOrmRun;
begin
  var A: TArray<string>:= ['repo', 'adopt-regions', '--repo', FRp, '--server-dir', pDir, '--table', 'ORDERS', '--no-backup'];
  for var S: string in pMore do
    A:= A + [S];
  Result:= TT10.Run(FFx, A);
end;

procedure TDLT3s10V165OrmtT3Test.CaseOf(const pName: string; pEdit: TFunc<string, string>; out pDir, pFile, pBefore, pAfter: string);
begin
  pDir:= TT10.NewCase(FFx, FFresh, pName, False);
  pFile:= TPath.Combine(pDir, SERVER);
  pBefore:= TT10.ReadText(pFile);
  pAfter:= pEdit(pBefore);
  TT10.WriteText(pFile, pAfter);
end;

procedure TDLT3s10V165OrmtT3Test.SetupFixture;  // dl:ok cyclomatic-complexity@a6d5 -- REVIEWED 2026-12-06 DTEST3: one runner script transcribed check for check; each check id maps to one Add in run order
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t3s10t3');
  var Js: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  try
    var Ok: Boolean;
    var GenOut: string;
    TT10.AdoptFixture(FFx, STAMP, FRp, FFresh, Ok, GenOut);
    FRec.Add(ID_A0, Ok, GenOut);

    // L1 + L2 dry run
    var D, F, T0, T1: string;
    CaseOf('l1', function(pT: string): string begin Result:= LegacyDecl(LegacyCreate(pT)); end, D, F, T0, T1);
    FRec.Add(ID_L0, (T1 <> T0) and T1.Contains('Inherited Create(ThreadStorage,') and T1.Contains('end; // procedure') and T1.Contains('[Spring.Container.Common.Inject]') and  // dl:ok boolean-expression-complexity@a5d2 -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
      T1.Contains('drag-lint:auto type') and T1.Contains('ReadRow(const Obj:'));
    var H: string:= TT10.Hash(F);
    var R: TOrmRun:= AdoptSrv(D, []);
    FRec.Add(ID_L1, (R.Code = 0) and C4Rx(R.Out, '(?m)^  adopt A-CREATE: lines \d+-\d+ \(\d+ line\(s\)\); legacy forms: identifier-case, param-p-prefix, end-tail-comment$'), R.Out);
    FRec.Add(ID_L2, (R.Code = 0) and C4Rx(R.Out, '(?m)^  adopt A-TDATASERVICE_ORDERS_SERVER: lines \d+-\d+ \(\d+ line\(s\)\); legacy forms: autodoc-lines, param-p-prefix, inject-attribute$') and
      (TT10.Hash(F) = H), R.Out);

    // L3 positive control: one real code change
    var D3, F3, B3, A3: string;
    CaseOf('l3', function(pT: string): string begin Result:= LegacyCreate(pT).Replace(CREATE_ARGS, '''ORDERS'', ''ORDERS'', ''X'');'); end, D3, F3, B3, A3);
    R:= AdoptSrv(D3, []);
    FRec.Add(ID_L3, A3.Contains('''X'');') and (R.Code = 0) and C4Rx(R.Out, KEEP_CREATE + '\d+ line\(s\) the generator does not write') and not C4Rx(R.Out, ADOPT_CREATE), R.Out);

    // L4 positive control: one hand doc line
    CaseOf('l4', function(pT: string): string begin Result:= LegacyDecl(pT).Replace('    /// <remarks>'#13#10, '    /// <summary>my own note</summary>'#13#10'    /// <remarks>'#13#10); end, D3, F3, B3, A3);
    R:= AdoptSrv(D3, []);
    FRec.Add(ID_L4, A3.Contains('my own note') and (R.Code = 0) and C4Rx(R.Out, '(?m)^  keep TDataService_ORDERS_SERVER: ') and
      not C4Rx(R.Out, '(?m)^  adopt A-TDATASERVICE_ORDERS_SERVER:'), R.Out);

    // L5 a rename that would capture another identifier
    CaseOf('l5', function(pT: string): string begin Result:= pT.Replace('  inherited Create(pThreadStorage, ', '  inherited Create(ThreadStorage, '); end, D3, F3, B3, A3);
    R:= AdoptSrv(D3, []);
    FRec.Add(ID_L5, A3.Contains('Create(ThreadStorage,') and (R.Code = 0) and C4Rx(R.Out, KEEP_CREATE) and not C4Rx(R.Out, ADOPT_CREATE), R.Out);

    // L6 a tail comment that is not on the list
    CaseOf('l6', function(pT: string): string begin Result:= LegacyCreate(pT).Replace('end; // procedure', 'end; // hand fix'); end, D3, F3, B3, A3);
    R:= AdoptSrv(D3, []);
    FRec.Add(ID_L6, A3.Contains('end; // hand fix') and (R.Code = 0) and C4Rx(R.Out, KEEP_CREATE) and not C4Rx(R.Out, ADOPT_CREATE), R.Out);

    // L7 identifier case is not string case
    CaseOf('l7', function(pT: string): string begin Result:= LegacyCreate(pT).Replace(CREATE_ARGS, '''orders'', ''ORDERS'', '''');'); end, D3, F3, B3, A3);
    R:= AdoptSrv(D3, []);
    FRec.Add(ID_L7, A3.Contains('''orders''') and (R.Code = 0) and C4Rx(R.Out, KEEP_CREATE) and not C4Rx(R.Out, ADOPT_CREATE), R.Out);

    // L8 apply (over the L1 case)
    R:= AdoptSrv(D, ['--apply']);
    var T2: string:= TT10.ReadText(F);
    var CrHash, CrBody, DcHash, DcBody: string;
    TT10.BodyOf(T2, 'A-CREATE', CrHash, CrBody);
    TT10.BodyOf(T2, 'A-TDATASERVICE_ORDERS_SERVER', DcHash, DcBody);
    FRec.Add(ID_L8A, (R.Code = 0) and TT10.HasId(TT10.AdoptIds(T2), 'A-CREATE') and TT10.HasId(TT10.AdoptIds(T2), 'A-TDATASERVICE_ORDERS_SERVER') and  // dl:ok boolean-expression-complexity@cd9f -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
      (TT10.StripAdopt(T2) = T1) and not TT10.NonAscii(T2) and not TT10.BareLf(T2) and TT10.Paired(T2), R.Out);
    FRec.Add(ID_L8B, (CrHash <> '') and (TT10.OrmHash(CrBody) = CrHash) and CrBody.Contains('Inherited Create(ThreadStorage,') and (DcHash <> '') and
      (TT10.OrmHash(DcBody) = DcHash), CrHash + ' ' + DcHash);
    R:= TT10.Run(FFx, ['repo', 'update-orm', '--repo', FRp, '--code-dir', D, '--server-dir', D, '--client-dir', D, '--table', 'ORDERS', '--no-backup', '--apply']);
    var T3: string:= TT10.ReadText(F);
    FRec.Add(ID_L8C, (R.Code = 0) and not C4Rx(R.Out, 'REFUSED') and T3.Contains('''DB-RAD A-CREATE hash=') and T3.Contains('''DB-RAD A-TDATASERVICE_ORDERS_SERVER hash='), R.Out);

    // L9 second run
    H:= TT10.Hash(F);
    R:= AdoptSrv(D, ['--apply']);
    FRec.Add(ID_L9, (R.Code = 0) and (TT10.Hash(F) = H) and not C4Rx(R.Out, '(?m)^  adopt '), R.Out);

    // L10 --json
    var D10, F10, B10, A10: string;
    CaseOf('l10', function(pT: string): string begin Result:= LegacyCreate(pT); end, D10, F10, B10, A10);
    R:= TT10.RunOut(FFx, ['repo', 'adopt-regions', '--repo', FRp, '--server-dir', D10, '--table', 'ORDERS', '--json']);
    var J: TJSONValue:= TT10.Doc(Js, R.Out);
    var SrvJ: TJSONObject:= TT10.UnitEnding(J, 'uORDERS_SERVER.PAS');
    var CrJ: TJSONObject:= nil;
    var RrJ: TJSONObject:= nil;
    for var E: TJSONObject in C4Objs(SrvJ, 'adopted') do
    begin
      if (CrJ = nil) and SameText(C4Str(E, 'id'), 'A-CREATE') then
        CrJ:= E;
      if (RrJ = nil) and SameText(C4Str(E, 'id'), 'A-READROW') then
        RrJ:= E;
    end;
    FRec.Add(ID_L10, (R.Code = 0) and (CrJ <> nil) and (string.Join(',', C4Strs(CrJ, 'legacy_forms')) = 'identifier-case,param-p-prefix,end-tail-comment') and  // dl:ok boolean-expression-complexity@f149 -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
      (RrJ <> nil) and TT10.HasKey(RrJ, 'legacy_forms') and (C4Len(RrJ, 'legacy_forms') = 0), R.Out);
  finally
    Js.Free;
    FFx.Free;
    FFx:= nil;
  end;
end;

procedure TDLT3s10V165OrmtT3Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165OrmtT3Test.T1OrmtT3Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OrmtT3Check', [ID_A0, ID_L0, ID_L1, ID_L2, ID_L3, ID_L4, ID_L5, ID_L6, ID_L7, ID_L8A, ID_L8B, ID_L8C, ID_L9, ID_L10]);
  TDUnitX.RegisterTestFixture(TDLT3s10V165OrmtT3Test);

end.
