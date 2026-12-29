unit DLT.T4fS10.Tails167Lint;

/// <summary>Twin of run_v167_TAILS167_LINT.ps1: four tails of the 1.67 measurement lanes. T1: `lint-all` on a DB copy without --project uses the project the index recorded (the project-dependent rules ifdef-undefined-symbol / schema-maxlen-drift still run) and, when none resolves, a NOTE names every wanted project rule that did not run (stderr in --json, the text summary counts them). T2: `lint-all --rule` narrows execution even when the list names review-marker-reason-unreviewed (no .scm rule compiled, no flow checker), while review-marker-unused still runs every checker. T3: the default text report stays out of the source tree (under the engine's temp folder; --output still wins). T4: `repo seed-fb --ddl` refuses a lone ^ line without SET TERM (exit 1, file and line, nothing written) and reads a SET TERM ^ script with the same stored domain as the ; script.</summary>
/// <remarks>32 checks as the runner (1:1), run once in SetupFixture. Every engine call is spawned with TEMP and TMP pointing into the scratch folder (restored after the call) and DRAGLINT_PROFILE=1 for T2, as the runner's Invoke-Dl. The T1 fixture is the repo's tests\lint\schema copied into the scratch folder; T4.9 reads the DDL name from the twin of run_regen_verify_exit_codes.ps1 (t4cs4; the runner was retired in 2.2). Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_TAILS167_LINT.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10Tails167LintTest = class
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
    procedure T1Tails167LintCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

const
  EnvTemp = 'TEMP';
  EnvTmp = 'TMP';
  LibWin64 = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@01e3 -- REVIEWED 2026-12-09 DTEST4F: the machine platform library the runner's engine resolves through its drag-lint.json; named only inside a scratch manifest for one run, opened read-only by the engine (owner ruling 2026-12-09)

type
  TProj = record
    Dir: string;
    Proj: string;
    Db: string;
    Rc: Integer;
  end;

  TTails = class
  strict private
    FWorkDir: string;
    FTmp: string;
  public
    constructor Create(const pWorkDir: string);
    function Dl(const pArgs: array of string; const pProfile: Boolean = False): TDLProcResult;
    function NewProject(const pName: string; pWithRepo: Boolean; const pDbDir: string = ''): TProj;
    property WorkDir: string read FWorkDir;
    property Tmp: string read FTmp;
  end;

constructor TTails.Create(const pWorkDir: string);
begin
  inherited Create;
  FWorkDir:= pWorkDir;
  FTmp:= TPath.Combine(pWorkDir, 'tmp');
  TDirectory.CreateDirectory(FTmp);
end;

{ The runner's Invoke-Dl: TEMP / TMP inside the scratch (restored after the call), optional DRAGLINT_PROFILE. }
function TTails.Dl(const pArgs: array of string; const pProfile: Boolean): TDLProcResult;  // dl:ok boolean-flag-parameter@f4f9 -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner helper signature (Invoke-Dl -Profile / New-Project -WithRepo); kept 1:1 with the runner
begin
  var OldTemp: string:= GetEnvironmentVariable(EnvTemp);
  var OldTmp: string:= GetEnvironmentVariable(EnvTmp);
  var OldProf: string:= GetEnvironmentVariable('DRAGLINT_PROFILE');
  SetEnvironmentVariable(EnvTemp, PChar(FTmp));
  SetEnvironmentVariable(EnvTmp, PChar(FTmp));
  if pProfile then SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    Result:= TT4S10.Eng(pArgs, FWorkDir);
  finally
    SetEnvironmentVariable(EnvTemp, PChar(OldTemp));
    SetEnvironmentVariable(EnvTmp, PChar(OldTmp));
    if pProfile then SetEnvironmentVariable('DRAGLINT_PROFILE', (if OldProf = '' then nil else PChar(OldProf)));
  end;
end;

function TTails.NewProject(const pName: string; pWithRepo: Boolean; const pDbDir: string): TProj;  // dl:ok boolean-flag-parameter@394d -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner helper signature (Invoke-Dl -Profile / New-Project -WithRepo); kept 1:1 with the runner
begin
  Result.Dir:= TPath.Combine(FWorkDir, pName);
  TDirectory.Copy(TDLPaths.Repo('tests\lint\schema'), Result.Dir);
  var Lim: string:= TPath.Combine(Result.Dir, 'uLimits.pas');
  TFile.WriteAllText(Lim, TFile.ReadAllText(Lim).Replace('implementation'#13#10, 'implementation'#13#10#13#10'{$IFDEF TAILS167_NEVER_DEFINED}'#13#10'const X = 1;'#13#10'{$ENDIF}'#13#10), TEncoding.ASCII);
  if pWithRepo then
  begin
    var Bk: string:= TPath.Combine(FWorkDir, pName + '-repo.txt');
    TFile.Copy(TPath.Combine(Result.Dir, 'repo.txt'), Bk);
    Dl(['repo', 'restore', '--in', Bk, '--repo', TPath.Combine(Result.Dir, 'schema.dlrepo')]);
  end
  else
    TFile.Delete(TPath.Combine(Result.Dir, '_D-RAG\drag-lint-project.json'));
  var DbDir: string:= (if pDbDir = '' then TPath.Combine(FWorkDir, pName + '-dbcopy') else pDbDir);
  TDirectory.CreateDirectory(DbDir);
  Result.Db:= TT4fDb.Guard(TPath.Combine(DbDir, pName + '.sqlite'));
  Result.Proj:= TPath.Combine(Result.Dir, 'SchemaLintFixture.dproj');
  Result.Rc:= Dl(['index', '--project', Result.Proj, '--db', Result.Db]).ExitCode;
end;

{ The runner's Rules-Of: the rule of every element of the --json array; '<no json>' when the text is not JSON. }
function RulesOf(const pJson: string): TArray<string>;
begin
  Result:= nil;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Trim);
  try
    if J = nil then
    begin
      Result:= ['<no json>'];
      Exit;
    end;
    var Items: TArray<TJSONValue>:= nil;
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do Items:= Items + [E]
    else
      Items:= [J];
    for var E: TJSONValue in Items do
      if (E is TJSONObject) and (TJSONObject(E).GetValue('rule') <> nil) then Result:= Result + [TJSONObject(E).GetValue('rule').Value];
  finally
    J.Free;
  end;
end;

function HasRule(const pRules: TArray<string>; const pRule: string): Boolean;
begin
  Result:= False;
  for var R: string in pRules do
    if SameText(R, pRule) then Result:= True;
end;

function CountRule(const pRules: TArray<string>; const pRule: string): Integer;
begin
  Result:= 0;
  for var R: string in pRules do
    if SameText(R, pRule) then Inc(Result);
end;

function Parses(const pText: string): Boolean;
begin
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  Result:= J <> nil;
  J.Free;
end;

function LinesMatching(const pText, pPattern: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, pPattern, [roIgnoreCase]) then Result:= Result + [L];
end;

function AnyUnder(const pDir, pMask: string): Boolean;
begin
  Result:= TDirectory.Exists(pDir) and (Length(TDirectory.GetFiles(pDir, pMask, TSearchOption.soAllDirectories)) > 0);
end;

{ The runner's Domain-Text: the stored D_CODE block of a repository's text backup. }
function DomainText(pT: TTails; const pRepo: string): string;
begin
  var Bk: string:= pRepo + '.txt';
  pT.Dl(['repo', 'backup', '--repo', pRepo, '--out', Bk]);
  if not TFile.Exists(Bk) then Exit('<no backup>');
  var L: TArray<string>:= TFile.ReadAllLines(Bk);
  var I: Integer:= -1;
  for var K: Integer:= 0 to High(L) do
    if L[K] = '[DL_DOMAINS D_CODE]' then
    begin
      I:= K;
      Break;
    end;
  if I < 0 then Exit('<no D_CODE>');
  var J: Integer:= I + 1;
  while (J < Length(L)) and not L[J].StartsWith('#end') and not L[J].StartsWith('[') do Inc(J);
  Result:= '';
  for var K: Integer:= I to J - 1 do Result:= Result + (if K = I then '' else #10) + L[K];
end;

procedure TDLT4fS10Tails167LintTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-tails167');
  try
    var T: TTails:= TTails.Create(Fx.Work);
    try
      // T1: project-dependent rules on a DB copy
      var Cp: TProj:= T.NewProject('withrepo', True);
      FRec.Add('T1.0 control: the fixture project indexes into a DB outside its folder', Cp.Rc = 0);
      const Ifd = 'ifdef-undefined-symbol';
      const Sml = 'schema-maxlen-drift';
      var A: TDLProcResult:= T.Dl(['lint-all', '--db', Cp.Db, '--project', Cp.Proj, '--rule', Ifd, '--json']);
      FRec.Add('T1.1 control: with --project, ifdef-undefined-symbol reports the undefined define', HasRule(RulesOf(A.StdOut), Ifd), A.StdErr);
      var B: TDLProcResult:= T.Dl(['lint-all', '--db', Cp.Db, '--rule', Ifd, '--json']);
      FRec.Add('T1.2 without --project, the project the DB recorded is used: ifdef-undefined-symbol reports it', HasRule(RulesOf(B.StdOut), Ifd),
        'rules=[' + string.Join(',', RulesOf(B.StdOut)) + '] err=[' + B.StdErr.Trim + ']');
      var C: TDLProcResult:= T.Dl(['lint-all', '--db', Cp.Db, '--project', Cp.Proj, '--rule', Sml, '--json']);
      FRec.Add('T1.3 control: with --project, schema-maxlen-drift reads the repository and fires', HasRule(RulesOf(C.StdOut), Sml), C.StdErr);
      var D: TDLProcResult:= T.Dl(['lint-all', '--db', Cp.Db, '--rule', Sml, '--json']);
      var NC: Integer:= CountRule(RulesOf(C.StdOut), Sml);
      var ND: Integer:= CountRule(RulesOf(D.StdOut), Sml);
      FRec.Add('T1.4 without --project, schema-maxlen-drift finds the same repository through the recorded project', (ND > 0) and (ND = NC),
        'with=' + IntToStr(NC) + ' without=' + IntToStr(ND) + ' err=[' + D.StdErr.Trim + ']');

      // a DB that records no project at all
      var DirSrc: string:= TPath.Combine(T.WorkDir, 'dironly\src');
      var DirDb: string:= TT4fDb.Guard(TPath.Combine(T.WorkDir, 'dironly\dir.sqlite'));
      TDirectory.CreateDirectory(DirSrc);
      for var F: string in TDirectory.GetFiles(Cp.Dir, '*.pas') do TFile.Copy(F, TPath.Combine(DirSrc, TPath.GetFileName(F)));
      T.Dl(['index', DirSrc, '--db', DirDb]);
      var E: TDLProcResult:= T.Dl(['lint-all', '--db', DirDb, '--rule', Ifd + ',repo-visible-drift', '--json']);
      FRec.Add('T1.5 no project resolves (--json): stderr names both asked rules as not run',
        TT4S10.Rx(E.StdErr, 'not run') and TT4S10.Rx(E.StdErr, TRegEx.Escape(Ifd)) and TT4S10.Rx(E.StdErr, 'repo-visible-drift'), 'err=[' + E.StdErr.Trim + ']');
      FRec.Add('T1.5b control: stdout is still one JSON document', Parses(E.StdOut));
      var F6: TDLProcResult:= T.Dl(['lint-all', '--db', DirDb, '--rule', Ifd + ',repo-visible-drift']);
      var Sum: string:= string.Join('', LinesMatching(F6.StdOut, '^lint-all: \d+ finding'));
      FRec.Add('T1.6 text mode: the summary line counts the 2 rules not run', TT4S10.Rx(Sum, '2 project rule\(s\) not run'), 'summary=[' + Sum + ']');
      var G: TDLProcResult:= T.Dl(['lint-all', '--db', DirDb]);
      FRec.Add('T1.7 default run, no project: the note names the default-ON platform-divergent-define', TT4S10.Rx(G.StdOut + G.StdErr, 'not run[^\r\n]*platform-divergent-define'),
        string.Join(' / ', LinesMatching(G.StdOut + G.StdErr, 'not run')));

      var DirDb2: string:= TT4fDb.Guard(TPath.Combine(T.WorkDir, 'dirproj\dir2.sqlite'));
      TDirectory.CreateDirectory(TPath.GetDirectoryName(DirDb2));
      T.Dl(['index', Cp.Dir, '--db', DirDb2]);
      var K: TDLProcResult:= T.Dl(['lint-all', '--db', DirDb2, '--rule', Ifd, '--json']);
      FRec.Add('T1.10 a directory index holding exactly one program file (its .dproj beside it) resolves to that project', HasRule(RulesOf(K.StdOut), Ifd),
        'rules=[' + string.Join(',', RulesOf(K.StdOut)) + '] err=[' + K.StdErr.Trim + ']');

      var Nr: TProj:= T.NewProject('norepo', False);
      var H: TDLProcResult:= T.Dl(['lint-all', '--db', Nr.Db, '--rule', 'repo-visible-drift', '--json']);
      FRec.Add('T1.8 project resolves but names no field repository: an asked repo rule is noted',
        TT4S10.Rx(H.StdErr, 'not run') and TT4S10.Rx(H.StdErr, 'no field repository') and TT4S10.Rx(H.StdErr, 'repo-visible-drift'), 'err=[' + H.StdErr.Trim + ']');
      // the runner's engine finds the machine platform library through its drag-lint.json; the private engine has none, so this one run names the real Win64 library in a scratch manifest (read-only use)
      var LibManifest: string:= TPath.Combine(T.Tmp, 'lib-manifest.json');
      TFile.WriteAllText(LibManifest, '{"settings":{"defaultPlatform":"Win64"},"indexes":{"outDir":"' + T.Tmp.Replace('\','\\') + '","exclude":[],"sections":[{"name":"Library","db":"' + LibWin64.Replace('\','\\') + '","source":"registry-libraries","platforms":["Win64"],"include":[]}]}}', TEncoding.ASCII);
      SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(LibManifest));
      var I: TDLProcResult;
      try
        I:= T.Dl(['lint-all', '--db', Nr.Db, '--json']);
      finally
        SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
      end;
      FRec.Add('T1.9 control (LINTJSON-STDERR): a default --json run on a resolvable project keeps stderr empty',
        { 2.8: lint-all --json shows its progress on stderr, 2.12: and which settings it uses; those lines are the only ones allowed, --quiet drops them too }
        TRegEx.Replace(I.StdErr, '(?m)^lint-all: ((\[\d+/\d+\] )?\d+% |settings: ).*$', '').Trim.Length = 0, 'err=[' + I.StdErr.Trim + ']');
      FRec.Add('T1.9b control: and its ifdef / schema rules are not claimed as not run', not TT4S10.Rx(I.StdOut + I.StdErr, 'not run'));

      // T2: --rule narrows execution
      var Src: string:= TPath.Combine(T.WorkDir, 't2src');
      TDirectory.CreateDirectory(Src);
      TFile.WriteAllText(TPath.Combine(Src, 'T2Unit.pas'), 'unit T2Unit;'#13#10#13#10'interface'#13#10#13#10'procedure Noisy;'#13#10#13#10'implementation'#13#10#13#10 +
        'procedure Noisy; // dl:ok empty-procedure-body -- kept empty on purpose'#13#10'var'#13#10'  Unused: Integer;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
      var T2Db: string:= TT4fDb.Guard(TPath.Combine(T.WorkDir, 't2db\t2.sqlite'));
      TDirectory.CreateDirectory(TPath.GetDirectoryName(T2Db));
      T.Dl(['index', Src, '--db', T2Db]);
      var N: TDLProcResult:= T.Dl(['lint-all', '--db', T2Db, '--rule', 'unused-local,review-marker-reason-unreviewed', '--json'], True);
      var Rs: TArray<string>:= RulesOf(N.StdOut);
      FRec.Add('T2.1 a list with review-marker-reason-unreviewed narrows: no .scm rule is compiled', not TT4S10.Rx(N.StdErr, 'rules compiled'), string.Join(' / ', LinesMatching(N.StdErr, 'rule-load')));
      FRec.Add('T2.2 ... and the flow checker (not asked) does not run', not TT4S10.Rx(N.StdErr, 'FlowChecker\.Check\s+\d'), string.Join(' / ', LinesMatching(N.StdErr, 'FlowChecker')));
      FRec.Add('T2.3 control: the narrowed run still reports both asked rules', HasRule(Rs, 'unused-local') and HasRule(Rs, 'review-marker-reason-unreviewed'), 'rules=[' + string.Join(',', Rs) + ']');
      var M: TDLProcResult:= T.Dl(['lint-all', '--db', T2Db, '--rule', 'unused-local,review-marker-unused', '--json'], True);
      FRec.Add('T2.4 control: a list with review-marker-unused still runs every checker (the .scm rules compile)', TT4S10.Rx(M.StdErr, 'rules compiled'), string.Join(' / ', LinesMatching(M.StdErr, 'rule-load')));
      FRec.Add('T2.5 control: so the live empty-procedure-body marker is not reported unused', not HasRule(RulesOf(M.StdOut), 'review-marker-unused'), 'rules=[' + string.Join(',', RulesOf(M.StdOut)) + ']');

      // T3: the default report stays out of the source tree
      var P3: TProj:= T.NewProject('rep', False, TPath.Combine(T.WorkDir, 'rep\_D-RAG'));
      var Name: string:= 'lint-report-' + FormatDateTime('yyyymmdd', Now) + '.txt';
      T.Dl(['lint-all', '--db', P3.Db, '--project', P3.Proj]);
      FRec.Add('T3.1 with --project: no report in the project folder', not TFile.Exists(TPath.Combine(P3.Dir, Name)), P3.Dir);
      var R2: TDLProcResult:= T.Dl(['lint-all', '--db', P3.Db]);
      FRec.Add('T3.2 without --project: no report beside the DB (the project''s _D-RAG)', not TFile.Exists(TPath.Combine(TPath.GetDirectoryName(P3.Db), Name)), TPath.GetDirectoryName(P3.Db));
      var Said: string:= '';
      var Mt: TMatch:= TRegEx.Match(R2.StdOut, 'report: (.+?)\s*$', [roMultiLine]);
      if Mt.Success then Said:= Mt.Groups[1].Value;
      var TmpFull: string:= TPath.GetFullPath(T.Tmp);
      FRec.Add('T3.3 the summary names the report, under the temp folder, and it exists',
        (Said <> '') and StartsText(TmpFull, TPath.GetFullPath(Said)) and TFile.Exists(Said), 'said=[' + Said + ']');
      FRec.Add('T3.4 nothing named lint-report-* anywhere under the project copy', not AnyUnder(P3.Dir, 'lint-report-*.txt'), P3.Dir);
      var Outp: string:= TPath.Combine(T.WorkDir, 'explicit-report.txt');
      T.Dl(['lint-all', '--db', P3.Db, '--project', P3.Proj, '--output', Outp]);
      FRec.Add('T3.5 control: --output still writes exactly there', TFile.Exists(Outp), Outp);

      // T4: seed-fb --ddl and the statement terminator
      var T4: string:= TPath.Combine(T.WorkDir, 't4');
      TDirectory.CreateDirectory(T4);
      const Nl = #13#10;
      const Caret = '-- statements end with a lone ^ line, no SET TERM' + Nl + 'CREATE DOMAIN D_CODE AS VARCHAR(20) NOT NULL CHECK (VALUE <> '''')' + Nl + '^' + Nl + 'CREATE SEQUENCE G_ORD' + Nl + '^' + Nl +
        'CREATE TABLE CUSTOMER (ID INTEGER NOT NULL, CODE D_CODE, CONSTRAINT PK_CUSTOMER PRIMARY KEY (ID))' + Nl + '^' + Nl;
      const SetTerm = 'SET TERM ^ ;' + Nl + 'CREATE DOMAIN D_CODE AS VARCHAR(20) NOT NULL CHECK (VALUE <> '''')^' + Nl + 'CREATE SEQUENCE G_ORD^' + Nl +
        'CREATE TABLE CUSTOMER (ID INTEGER NOT NULL, CODE D_CODE, CONSTRAINT PK_CUSTOMER PRIMARY KEY (ID))^' + Nl + 'CREATE TRIGGER T_BI FOR CUSTOMER BEFORE INSERT AS' + Nl + 'BEGIN' + Nl +
        '  NEW.ID = NEXT VALUE FOR G_ORD;' + Nl + 'END^' + Nl + 'SET TERM ; ^' + Nl;
      const Semi = 'CREATE DOMAIN D_CODE AS VARCHAR(20) NOT NULL CHECK (VALUE <> '''');' + Nl + 'CREATE SEQUENCE G_ORD;' + Nl +
        'CREATE TABLE CUSTOMER (ID INTEGER NOT NULL, CODE D_CODE, CONSTRAINT PK_CUSTOMER PRIMARY KEY (ID));' + Nl;
      TFile.WriteAllText(TPath.Combine(T4, 'caret.sql'), Caret, TEncoding.ASCII);
      TFile.WriteAllText(TPath.Combine(T4, 'setterm.sql'), SetTerm, TEncoding.ASCII);
      TFile.WriteAllText(TPath.Combine(T4, 'semi.sql'), Semi, TEncoding.ASCII);
      var RepoA: string:= TPath.Combine(T4, 'a.dlrepo');
      var X: TDLProcResult:= T.Dl(['repo', 'seed-fb', '--repo', RepoA, '--ddl', TPath.Combine(T4, 'caret.sql'), '--apply']);
      FRec.Add('T4.1 a lone ^ line without SET TERM is refused: exit 1', X.ExitCode = 1, 'exit=' + IntToStr(X.ExitCode) + ' out=[' + X.StdOut.Trim + ']');
      FRec.Add('T4.2 ... the message names the file, the line and the terminator', TT4S10.Rx(X.StdErr, 'caret\.sql\(3\)') and TT4S10.Rx(X.StdErr, 'SET TERM'), 'err=[' + X.StdErr.Trim + ']');
      FRec.Add('T4.3 ... and nothing was written (no repository file)', not TFile.Exists(RepoA));
      var Y: TDLProcResult:= T.Dl(['repo', 'seed-fb', '--repo', TPath.Combine(T4, 'b.dlrepo'), '--ddl', TPath.Combine(T4, 'setterm.sql'), '--apply']);
      FRec.Add('T4.4 SET TERM ^ over the whole script: the ordinary DDL is read (domain, table, sequence applied)',
        (Y.ExitCode = 0) and TT4S10.Rx(Y.StdOut, 'D_CODE') and TT4S10.Rx(Y.StdOut, 'CUSTOMER') and TT4S10.Rx(Y.StdOut, 'G_ORD'), 'exit=' + IntToStr(Y.ExitCode) + ' out=[' + Y.StdOut.Trim + '] err=[' + Y.StdErr.Trim + ']');
      FRec.Add('T4.5 ... the trigger body inside the block is still skipped, not listed as unknown', not TT4S10.Rx(Y.StdOut + Y.StdErr, 'unknown statement'), 'out=[' + Y.StdOut.Trim + ']');
      var Z: TDLProcResult:= T.Dl(['repo', 'seed-fb', '--repo', TPath.Combine(T4, 'c.dlrepo'), '--ddl', TPath.Combine(T4, 'semi.sql'), '--apply']);
      FRec.Add('T4.6 control: the same DDL with ; is read', (Z.ExitCode = 0) and TT4S10.Rx(Z.StdOut, 'D_CODE') and TT4S10.Rx(Z.StdOut, 'CUSTOMER'), 'exit=' + IntToStr(Z.ExitCode) + ' err=[' + Z.StdErr.Trim + ']');
      var DSemi: string:= DomainText(T, TPath.Combine(T4, 'c.dlrepo'));
      var DTerm: string:= DomainText(T, TPath.Combine(T4, 'b.dlrepo'));
      FRec.Add('T4.7 control: the ; script stores D_CODE with its CHECK text', TT4S10.Rx(DSemi, 'CHECK \(VALUE <> ''''\)'), DSemi);
      FRec.Add('T4.8 the SET TERM script stores the very same D_CODE row', DTerm = DSemi, 'semi=[' + DSemi + '] term=[' + DTerm + ']');
      // The runner was retired in 2.2 (PSF22E); its twin names the same DDL, so the DDL name is read from the twin.
      var Ex: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4cs4\DLT.T4cs4.RegenVerifyExitCodes.pas'));
      var Mm: TMatch:= TRegEx.Match(Ex, 'fieldrepo\\regen\\verify\\([A-Za-z0-9_.-]+\.sql)');
      var Fed: string:= (if Mm.Success then TDLPaths.Repo('tests\fieldrepo\regen\verify\' + Mm.Groups[1].Value) else '');
      var Q: TDLProcResult;
      var QRan: Boolean:= Fed <> '';
      if QRan then Q:= T.Dl(['repo', 'seed-fb', '--repo', TPath.Combine(T4, 'd.dlrepo'), '--ddl', Fed, '--apply']);
      FRec.Add('T4.9 the DDL run_regen_verify_exit_codes.ps1 feeds to seed-fb is accepted', QRan and (Q.ExitCode = 0), 'file=[' + Fed + '] err=[' + (if QRan then Q.StdErr.Trim else '') + ']');
    finally
      T.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fS10Tails167LintTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10Tails167LintTest.T1Tails167LintCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Tails167LintCheck', ['T1.0 control: the fixture project indexes into a DB outside its folder',
    'T1.1 control: with --project, ifdef-undefined-symbol reports the undefined define',
    'T1.2 without --project, the project the DB recorded is used: ifdef-undefined-symbol reports it',
    'T1.3 control: with --project, schema-maxlen-drift reads the repository and fires',
    'T1.4 without --project, schema-maxlen-drift finds the same repository through the recorded project',
    'T1.5 no project resolves (--json): stderr names both asked rules as not run', 'T1.5b control: stdout is still one JSON document',
    'T1.6 text mode: the summary line counts the 2 rules not run', 'T1.7 default run, no project: the note names the default-ON platform-divergent-define',
    'T1.10 a directory index holding exactly one program file (its .dproj beside it) resolves to that project',
    'T1.8 project resolves but names no field repository: an asked repo rule is noted',
    'T1.9 control (LINTJSON-STDERR): a default --json run on a resolvable project keeps stderr empty', 'T1.9b control: and its ifdef / schema rules are not claimed as not run',
    'T2.1 a list with review-marker-reason-unreviewed narrows: no .scm rule is compiled', 'T2.2 ... and the flow checker (not asked) does not run',
    'T2.3 control: the narrowed run still reports both asked rules', 'T2.4 control: a list with review-marker-unused still runs every checker (the .scm rules compile)',
    'T2.5 control: so the live empty-procedure-body marker is not reported unused', 'T3.1 with --project: no report in the project folder',
    'T3.2 without --project: no report beside the DB (the project''s _D-RAG)', 'T3.3 the summary names the report, under the temp folder, and it exists',
    'T3.4 nothing named lint-report-* anywhere under the project copy', 'T3.5 control: --output still writes exactly there',
    'T4.1 a lone ^ line without SET TERM is refused: exit 1', 'T4.2 ... the message names the file, the line and the terminator', 'T4.3 ... and nothing was written (no repository file)',
    'T4.4 SET TERM ^ over the whole script: the ordinary DDL is read (domain, table, sequence applied)', 'T4.5 ... the trigger body inside the block is still skipped, not listed as unknown',
    'T4.6 control: the same DDL with ; is read', 'T4.7 control: the ; script stores D_CODE with its CHECK text', 'T4.8 the SET TERM script stores the very same D_CODE row',
    'T4.9 the DDL run_regen_verify_exit_codes.ps1 feeds to seed-fb is accepted']);
  TDUnitX.RegisterTestFixture(TDLT4fS10Tails167LintTest);

end.
