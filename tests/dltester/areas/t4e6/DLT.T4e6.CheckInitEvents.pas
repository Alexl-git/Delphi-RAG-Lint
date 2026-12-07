unit DLT.T4e6.CheckInitEvents;

/// <summary>Twin of run_check_init_events.ps1: check-init lane EVENTS (HappensBefore.Events CollectEvents / HbIsNeverSet).
/// Indexes the three happens-before events fixtures with the engine, builds HbEventsHarness.dpr (dcc64, CLI search path + src\charts)
/// and checks its JSON answers (writers / uses rows, target kind, usage errors, --at, NEVER-SET twins) plus the cross-check
/// read-never-assigned &lt;=&gt; NEVER-SET.</summary>
/// <remarks>FIXDCC: the engine part (index, sql, lint) is compile-free; the harness compile goes through TT4e6.GatedBat (one TT4eDcc
/// slot) in a TT4e6Fx scratch tree laid out like the repo (the dpr names its unit with a relative "in" path four levels up).
/// The runner exits 2 without a Check when the harness does not compile: that is the extra first test here. Loops over fixed case
/// lists expand to one test per case. 47 checks + the compile exit -> 48 tests. Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_check_init_events.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CheckInitEventsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixtures, builds (gated) and runs the harness for every case.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CheckInitEventsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e6.Common;

const
  HARNESS_DIR = 'tests\fixtures\happens-before\events-harness';
  EVENTS_UNIT = 'src\query\DRagLint.Query.HappensBefore.Events.pas';
  FX_GLOBAL = 'events-global';
  FX_ARGS = 'events-args';
  FX_SOFT = 'events-softwriters';
  EXIT_USAGE = 2;
  MIN_CROSS = 5;
  LOG_LINES = 8;
  COMPILES = 'HbEventsHarness.dpr compiles (runner exit 2 otherwise)';
  ERR_CASES: array[0..4, 0..1] of string = (('evgData.UseIt.L', 'is a local variable'), ('TEvgCfg.Name', 'is a property'),
    ('TEvgRec.RVal', 'is a record field'), ('cEvgTyped', 'is a constant'), ('NoSuchVar', 'unknown target "NoSuchVar"'));
  ARG_CASES: array[0..3, 0..1] of string = (('GFill', 'evaData.pas:42:8|evaData.Run|var-arg|true|true||1|evArgs'),
    ('GOut', 'evaData.pas:43:7|evaData.Run|out-arg|true|true||1|evArgs'), ('GInc', 'evaData.pas:48:7|evaData.Run|var-arg|true|true||1|evArgs'),
    ('GDpr', 'evArgs.dpr:11:8|evArgs|var-arg|true|true||0|'));

type
  /// <summary>One harness answer: exit code, parsed stdout (exit 0 only), stderr.</summary>
  THb = record
    Code: Integer;
    J: TJSONValue;
    Err: string;
  end;

var
  GIds: TArray<string>;

function ErrId(pI: Integer): string;
begin
  Result:= ERR_CASES[pI, 0] + ': exit 2, ''' + ERR_CASES[pI, 1] + '''';
end;

function ArgWriterId(pI: Integer): string;
begin
  Result:= ARG_CASES[pI, 0] + ': one counting argument writer';
end;

function ArgUseId(pI: Integer): string;
begin
  Result:= ARG_CASES[pI, 0] + ': the argument is no use';
end;

function BuildIds: TArray<string>;
begin
  Result:= [COMPILES,
    'GCache: target is a unit-variable with zero value nil',
    'GCache: writers = create-into (callers CallA, CallB) + := nil + FreeAndNil (assign-nil, do not count)',
    'GCache: uses = Assigned(GCache) guarded-test, GCache.Free judged (FreeAndNil arg is no use)',
    'GCount: assign counts; DFM-bound handler names BOTH bindings in fired_by, callers 0',
    'GCount (assign-nil twin): verdict not NEVER-SET, no blocker',
    'GPtr := nil: assign-nil, does not count',
    'GPtr: only nil writes -> not NEVER-SET, blocker nil-write-only',
    'GPtr <> nil is a guarded-test use',
    'GProc :=<newline> nil (procedural, right side on the next line): assign-nil',
    'GProc = nil is a guarded-test use',
    'GIntf (interface): := nil in Reset and in FormCreate (fired_by MainForm.OnCreate), neither counts',
    'MainForm: Application.CreateForm(.., MainForm) in the program block is a var-arg writer',
    'GNever: no writer -> NEVER-SET, no blocker, its read is a use',
    'TEvgCfg.CInstances is a class-var, written in Init',
    'TEvgCfg.FName is an instance-field with zero value '''', written in Init',
    'bare GAmb: exit 2, ambiguous, both candidates printed',
    'qualified evgOther.GAmb resolves (control): initialization writer'];
  for var I: Integer:= Low(ERR_CASES) to High(ERR_CASES) do
    Result:= Result + [ErrId(I)];
  Result:= Result + ['--at on a use: target GCache, the ONE use judged',
    '--at file:line with one variable on the line resolves without a column',
    '--at on the declaration: every use is judged',
    '--at line with three variables: exit 2, add the column, candidates',
    'QName and a --at naming another variable: exit 2',
    '--at on a file the index does not hold: exit 2'];
  for var I: Integer:= Low(ARG_CASES) to High(ARG_CASES) do
    Result:= Result + [ArgWriterId(I), ArgUseId(I)];
  Result:= Result + ['GFillTwice: two var-arg rows, one per call',
    'GConst (control): const and value arguments write nothing -> NEVER-SET, two uses',
    'GPlain: NEVER-SET, no blocker',
    'GPlainTwin (+ Poke(@GPlainTwin)): address-of soft writer, MAY-BE-UNSET, blocker soft-writer',
    'GWith: the unresolved write inside `with` is with-opaque, soft',
    'GAbs: GAlias := 4 (GAlias absolute GAbs) is a soft writer; the absolute clause is no use',
    'GAlias: an absolute overlay itself (limits absolute-overlay)',
    'edtName: DFM component -> dfm-stream writer (counts), published, zero nil',
    'FCount (published control): private field, not streamed -> NEVER-SET, not published',
    'cross-check positive control: both lists have at least 5 variables',
    'cross-check: read-never-assigned <=> NEVER-SET for every fixture unit variable'];
end;

{ PowerShell property access on parsed JSON: a missing value or JSON null reads as ''. }
function JV(pJ: TJSONValue; const pPath: string): TJSONValue;
begin
  Result:= nil;
  if pJ <> nil then
    Result:= pJ.FindValue(pPath);
  if Result is TJSONNull then
    Result:= nil;
end;

function JS(pJ: TJSONValue; const pPath: string): string;
begin
  var V: TJSONValue:= JV(pJ, pPath);
  Result:= if V = nil then '' else V.Value;
end;

{ @($x.path) as strings: an array's elements, a scalar as one element, nothing when missing. }
function JArr(pJ: TJSONValue; const pPath: string): TArray<string>;
begin
  Result:= [];
  var V: TJSONValue:= JV(pJ, pPath);
  if V is TJSONArray then
  begin
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [E.Value];
  end
  else if V <> nil then
    Result:= [V.Value];
end;

function JItems(pJ: TJSONValue; const pPath: string): TArray<TJSONValue>;
begin
  Result:= [];
  var V: TJSONValue:= JV(pJ, pPath);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [E];
end;

function Leaf(pV: TJSONValue): string;
begin
  Result:= ExtractFileName(JS(pV, 'file'));
end;

function WriterRows(pJ: TJSONValue): TArray<string>;
begin
  Result:= [];
  for var W: TJSONValue in JItems(pJ, 'writers') do
  begin
    var Count: string:= JS(W, 'callers.count');
    Result:= Result + [Leaf(W) + ':' + JS(W, 'line') + ':' + JS(W, 'col') + '|' + JS(W, 'routine') + '|' + JS(W, 'how') + '|' +
      JS(W, 'resolved').ToLower + '|' + JS(W, 'counts').ToLower + '|' + JS(W, 'fired_by') + '|' +
      (if Count = '' then '0' else Count) + '|' + string.Join(',', JArr(W, 'callers.top'))];
  end;
end;

function UseRows(pJ: TJSONValue): TArray<string>;
begin
  Result:= [];
  for var U: TJSONValue in JItems(pJ, 'uses') do
    Result:= Result + [Leaf(U) + ':' + JS(U, 'line') + ':' + JS(U, 'col') + '|' + JS(U, 'routine') + '|' +
      string.Join(',', JArr(U, 'reasons'))];
end;

function Same(const pGot, pWant: array of string): Boolean;
begin
  Result:= string.Join(#10, pGot) = string.Join(#10, pWant);
end;

function GotText(const pGot: TArray<string>): string;
begin
  Result:= 'got: ' + string.Join(' ;; ', pGot);
end;

function Has(const pItems: TArray<string>; const pWant: string): Boolean;
begin
  Result:= False;
  for var S: string in pItems do
    if SameText(S, pWant) then
      Exit(True);
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLT4e6CheckInitEventsTest.SetupFixture; // dl:ok cyclomatic-complexity@3c35 -- REVIEWED 2026-12-06 DTEST4E t4e6: one straight branch per Check of run_check_init_events.ps1, kept in the runner's order so twin and runner read side by side
begin
  FRec:= TC4Rec.Create;
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  var Dbs: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6hbev');
  try
    for var F: string in [FX_GLOBAL, FX_ARGS, FX_SOFT] do
    begin
      Fx.CopyFixture('tests\fixtures\happens-before\' + F, 'src\' + F);
      Dbs.Add(F, Fx.P(F + '.sqlite'));
      Fx.Index(Fx.P('src\' + F), Dbs[F]);
    end;
    { the harness, laid out like the repo so its "in '..\..\..\..\src\query\..'" path resolves inside scratch }
    Fx.CopyFixture(HARNESS_DIR, 'repo\' + HARNESS_DIR);
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Fx.P('repo\' + EVENTS_UNIT)));
    TFile.Copy(TDLPaths.Repo(EVENTS_UNIT), Fx.P('repo\' + EVENTS_UNIT), True);
    var Out: string:= Fx.P('out');
    TDirectory.CreateDirectory(Out);
    TDirectory.CreateDirectory(Fx.P('dcu'));
    var Args2: string:= TT4e6.CliDccArgs.Replace('-U"', '-U"' + TDLPaths.Repo('src\charts') + ';');
    var B: TDLProcResult:= TT4e6.GatedBat(Fx.Work, ['cd /d "' + Fx.P('repo\' + HARNESS_DIR) + '"',
      'dcc64 -B ' + Args2 + ' -E"' + Out + '" -NU"' + Fx.P('dcu') + '" HbEventsHarness.dpr']);
    var Built: Boolean:= B.Both.Contains('BUILD_EXITCODE=0');
    FRec.Add(COMPILES, Built, 'FATAL: harness did not compile -- ' + TT4e6.Tail(B.Both, LOG_LINES));
    if not Built then
    begin
      TT4e6.NotReached(FRec, GIds, 1, 'FATAL: harness did not compile (exit 2)');
      Exit;
    end;
    TT4e6.CopyTreeSitterDlls(Out);
    var Harness: string:= TPath.Combine(Out, 'HbEventsHarness.exe');

    var Hb: TFunc<string, string, string, THb>:= function(pFx, pTarget, pAt: string): THb
      begin
        var A: TArray<string>:= [Dbs[pFx], (if pTarget <> '' then pTarget else '-')];
        if pAt <> '' then
          A:= A + [pAt];
        var R: TDLProcResult:= TDLProcess.Run(Harness, A, Fx.Work);
        Result.Code:= R.ExitCode;
        Result.Err:= R.StdErr;
        Result.J:= nil;
        if R.ExitCode = 0 then
        begin
          Result.J:= TJSONObject.ParseJSONValue(R.StdOut);
          if Result.J <> nil then
            Keep.Add(Result.J);
        end;
      end;

    var I: Integer:= 1;
    var Chk: TProc<Boolean, string>:= procedure(pOk: Boolean; pDetail: string)
      begin
        FRec.Add(GIds[I], pOk, pDetail);
        Inc(I);
      end;

    var R: THb:= Hb(FX_GLOBAL, 'evgData.GCache', '');
    var W: TArray<string>:= WriterRows(R.J);
    var U: TArray<string>:= UseRows(R.J);
    Chk(SameText(JS(R.J, 'target.kind'), 'unit-variable') and SameText(JS(R.J, 'target.zero_value'), 'nil') and (JS(R.J, 'target.line') = '25'), '');
    Chk(Same(W, ['evgData.pas:47:3|evgData.SetUp|create-into|true|true||2|evgData.CallA,evgData.CallB',
      'evgData.pas:63:3|evgData.Reset|assign-nil|true|false||0|', 'evgData.pas:68:14|evgData.Reset|assign-nil|true|false||0|']), GotText(W));
    Chk(Same(U, ['evgData.pas:75:15|evgData.UseIt|guarded-test', 'evgData.pas:76:5|evgData.UseIt|']), GotText(U));
    R:= Hb(FX_GLOBAL, 'evgData.GCount', '');
    W:= WriterRows(R.J);
    Chk(Same(W, ['evgData.pas:48:3|evgData.SetUp|assign|true|true||2|evgData.CallA,evgData.CallB',
      'evgMain.pas:28:3|evgMain.TMainForm.btnGoClick|assign|true|true|MainForm.btnGo.OnClick, MainForm.btnAgain.OnClick|0|']), GotText(W));
    Chk(SameText(JS(R.J, 'verdict'), 'MAY-BE-UNSET') and (Length(JArr(R.J, 'reasons')) = 0), '');
    R:= Hb(FX_GLOBAL, 'evgData.GPtr', '');
    W:= WriterRows(R.J);
    U:= UseRows(R.J);
    Chk(Same(W, ['evgData.pas:64:3|evgData.Reset|assign-nil|true|false||0|']), GotText(W));
    Chk(SameText(JS(R.J, 'verdict'), 'MAY-BE-UNSET') and SameText(string.Join(',', JArr(R.J, 'reasons')), 'nil-write-only'), '');
    Chk(Same(U, ['evgData.pas:77:6|evgData.UseIt|guarded-test']), GotText(U));
    R:= Hb(FX_GLOBAL, 'evgData.GProc', '');
    W:= WriterRows(R.J);
    U:= UseRows(R.J);
    Chk(Same(W, ['evgData.pas:66:3|evgData.Reset|assign-nil|true|false||0|']), GotText(W));
    Chk(Same(U, ['evgData.pas:81:6|evgData.UseIt|guarded-test']), GotText(U));
    R:= Hb(FX_GLOBAL, 'evgData.GIntf', '');
    W:= WriterRows(R.J);
    Chk(Same(W, ['evgData.pas:65:3|evgData.Reset|assign-nil|true|false||0|',
      'evgMain.pas:34:3|evgMain.TMainForm.FormCreate|assign-nil|true|false|MainForm.OnCreate|0|']), GotText(W));
    R:= Hb(FX_GLOBAL, 'evgMain.MainForm', '');
    W:= WriterRows(R.J);
    Chk(Same(W, ['evGlobal.dpr:15:37|evGlobal|var-arg|true|true||0|']), GotText(W));
    R:= Hb(FX_GLOBAL, 'evgData.GNever', '');
    Chk(SameText(JS(R.J, 'verdict'), 'NEVER-SET') and (Length(JItems(R.J, 'writers')) = 0) and
      Same(UseRows(R.J), ['evgData.pas:78:19|evgData.UseIt|']), '');
    R:= Hb(FX_GLOBAL, 'TEvgCfg.CInstances', '');
    Chk(SameText(JS(R.J, 'target.kind'), 'class-var') and Same(WriterRows(R.J), ['evgData.pas:89:3|evgData.TEvgCfg.Init|assign|true|true||0|']), '');
    R:= Hb(FX_GLOBAL, 'evgData.TEvgCfg.FName', '');
    Chk(SameText(JS(R.J, 'target.kind'), 'instance-field') and (JS(R.J, 'target.zero_value') = '''''') and
      Same(WriterRows(R.J), ['evgData.pas:88:3|evgData.TEvgCfg.Init|assign|true|true||0|']), '');
    R:= Hb(FX_GLOBAL, 'GAmb', '');
    Chk((R.Code = EXIT_USAGE) and Rx(R.Err, 'ambiguous target "GAmb"') and Rx(R.Err, 'candidate: evgData\.GAmb') and
      Rx(R.Err, 'candidate: evgOther\.GAmb'), R.Err);
    R:= Hb(FX_GLOBAL, 'evgOther.GAmb', '');
    Chk((R.Code = 0) and Same(WriterRows(R.J), ['evgOther.pas:13:3|evgOther.initialization|assign|true|true||0|']), '');
    for var K: Integer:= Low(ERR_CASES) to High(ERR_CASES) do
    begin
      R:= Hb(FX_GLOBAL, ERR_CASES[K, 0], '');
      Chk((R.Code = EXIT_USAGE) and Rx(R.Err, TRegEx.Escape(ERR_CASES[K, 1])), R.Err);
    end;
    R:= Hb(FX_GLOBAL, '', 'evgData.pas:76:5');
    Chk((R.Code = 0) and SameText(JS(R.J, 'target.qname'), 'evgData.GCache') and Same(UseRows(R.J), ['evgData.pas:76:5|evgData.UseIt|']), '');
    R:= Hb(FX_GLOBAL, '', 'evgData.pas:76');
    Chk((R.Code = 0) and Same(UseRows(R.J), ['evgData.pas:76:5|evgData.UseIt|']), '');
    R:= Hb(FX_GLOBAL, '', 'evgData.pas:25:3');
    Chk((R.Code = 0) and (Length(JItems(R.J, 'uses')) = 2), '');
    R:= Hb(FX_GLOBAL, '', 'evgData.pas:78');
    Chk((R.Code = EXIT_USAGE) and Rx(R.Err, 'names 3 variables') and Rx(R.Err, 'candidate: evgData\.GNever'), R.Err);
    R:= Hb(FX_GLOBAL, 'evgData.GCount', 'evgData.pas:76:5');
    Chk((R.Code = EXIT_USAGE) and Rx(R.Err, '--at names evgData\.GCache, not evgData\.GCount'), R.Err);
    R:= Hb(FX_GLOBAL, '', 'nosuch.pas:3');
    Chk((R.Code = EXIT_USAGE) and Rx(R.Err, 'no indexed file matches'), R.Err);
    for var K: Integer:= Low(ARG_CASES) to High(ARG_CASES) do
    begin
      R:= Hb(FX_ARGS, ARG_CASES[K, 0], '');
      W:= WriterRows(R.J);
      Chk(Same(W, [ARG_CASES[K, 1]]), GotText(W));
      Chk(Length(JItems(R.J, 'uses')) = 0, '');
    end;
    R:= Hb(FX_ARGS, 'GFillTwice', '');
    W:= WriterRows(R.J);
    Chk(Same(W, ['evaData.pas:46:8|evaData.Run|var-arg|true|true||1|evArgs', 'evaData.pas:47:8|evaData.Run|var-arg|true|true||1|evArgs']), GotText(W));
    R:= Hb(FX_ARGS, 'GConst', '');
    Chk(SameText(JS(R.J, 'verdict'), 'NEVER-SET') and (Length(JItems(R.J, 'writers')) = 0) and
      Same(UseRows(R.J), ['evaData.pas:44:8|evaData.Run|', 'evaData.pas:45:9|evaData.Run|']), '');
    R:= Hb(FX_SOFT, 'GPlain', '');
    Chk(SameText(JS(R.J, 'verdict'), 'NEVER-SET') and (Length(JArr(R.J, 'reasons')) = 0) and (Length(JItems(R.J, 'writers')) = 0), '');
    R:= Hb(FX_SOFT, 'GPlainTwin', '');
    W:= WriterRows(R.J);
    Chk(SameText(JS(R.J, 'verdict'), 'MAY-BE-UNSET') and SameText(string.Join(',', JArr(R.J, 'reasons')), 'soft-writer') and
      Same(W, ['evsData.pas:34:9|evsData.Touch|address-of|false|false||0|']), GotText(W));
    R:= Hb(FX_SOFT, 'GWith', '');
    W:= WriterRows(R.J);
    Chk(Same(W, ['evsData.pas:32:5|evsData.Touch|with-opaque|false|false||0|']), GotText(W));
    R:= Hb(FX_SOFT, 'GAbs', '');
    W:= WriterRows(R.J);
    Chk(SameText(JS(R.J, 'verdict'), 'MAY-BE-UNSET') and Same(W, ['evsData.pas:33:3|evsData.Touch|address-of|false|false||0|']) and
      Same(UseRows(R.J), ['evsData.pas:35:42|evsData.Touch|']), GotText(W));
    R:= Hb(FX_SOFT, 'GAlias', '');
    Chk(Has(JArr(R.J, 'limits'), 'absolute-overlay'), '');
    R:= Hb(FX_SOFT, 'TSoftForm.edtName', '');
    W:= WriterRows(R.J);
    Chk(Same(W, ['evsForm.dfm:7:3|evsForm.TSoftForm (DFM streaming of SoftForm)|dfm-stream|true|true||0|']) and
      Has(JArr(R.J, 'limits'), 'published') and SameText(JS(R.J, 'target.zero_value'), 'nil'), GotText(W));
    R:= Hb(FX_SOFT, 'TSoftForm.FCount', '');
    Chk(SameText(JS(R.J, 'verdict'), 'NEVER-SET') and not Has(JArr(R.J, 'limits'), 'published'), '');

    { cross-check: read-never-assigned <=> HbIsNeverSet NEVER-SET }
    var RuleSet: TStringList:= TStringList.Create;
    var HbSet: TStringList:= TStringList.Create;
    try
      Fx.OutOnly:= True;
      for var F: string in [FX_GLOBAL, FX_ARGS, FX_SOFT] do
      begin
        var Q: TC4Res:= Fx.Run(['sql', '--db', Dbs[F], '--query',
          'SELECT s.qualified_name AS q FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE s.kind = ''var'' AND p.kind = ''unit'' ORDER BY 1',
          '--json']);
        for var Row: TJSONValue in JItems(Q.J, 'rows') do
          if (Row is TJSONArray) and (TJSONArray(Row).Count > 0) then
          begin
            var QName: string:= TJSONArray(Row).Items[0].Value;
            var H: THb:= Hb(F, QName, '');
            if (H.Code = 0) and SameText(JS(H.J, 'verdict'), 'NEVER-SET') then
              HbSet.Add(QName);
          end;
        for var Pas: string in TDirectory.GetFiles(Fx.P('src\' + F), '*.pas') do
        begin
          var L: TC4Res:= Fx.Run(['lint', Pas, '--db', Dbs[F], '--rule', 'read-never-assigned', '--json']);
          var Arr: TJSONValue:= TJSONObject.ParseJSONValue(L.Out.Trim);
          if Arr <> nil then
            Keep.Add(Arr);
          if Arr is TJSONArray then
            for var Fd: TJSONValue in TJSONArray(Arr) do
            begin
              var M: TMatch:= TRegEx.Match(JS(Fd, 'message'), 'Global variable (\w+) is read', [roIgnoreCase]);
              if M.Success then
                RuleSet.Add(TPath.GetFileNameWithoutExtension(Pas) + '.' + M.Groups[1].Value);
            end;
        end;
      end;
      Fx.OutOnly:= False;
      RuleSet.Sort;
      HbSet.Sort;
      Chk((RuleSet.Count >= MIN_CROSS) and (HbSet.Count >= MIN_CROSS), 'rule: ' + RuleSet.CommaText + ' hb: ' + HbSet.CommaText);
      Chk(Same(RuleSet.ToStringArray, HbSet.ToStringArray), 'rule: ' + RuleSet.CommaText + ' hb: ' + HbSet.CommaText);
    finally
      RuleSet.Free;
      HbSet.Free;
    end;
  finally
    Fx.Free;
    Dbs.Free;
    Keep.Free;
  end;
end;

procedure TDLT4e6CheckInitEventsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CheckInitEventsTest.TT4e6CheckInitEventsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  GIds:= BuildIds;
  TC4Registry.Add('TT4e6CheckInitEventsCheck', GIds);
  TDUnitX.RegisterTestFixture(TDLT4e6CheckInitEventsTest);

end.
