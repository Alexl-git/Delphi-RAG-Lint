unit DLT.T4e7.ParserNorefs;

/// <summary>Twin of run_parser_norefs.ps1 (E-PARSER-NOREFS): `inherited X`, property specifiers, a for-in iterator and
/// record-constant field names each hold a ref row bound to the RIGHT symbol (an incremental re-emit writes the same rows),
/// rename plans decide every site, and, with RAD Studio, renames applied through the compile gate keep the program's stdout.</summary>
/// <remarks>FIXDCC + ENGDCC: index / sql / rename --plan on the process route (TT4e7Fx, scratch DBs, a stub library indexed in
/// the scratch folder); every `rename --apply` (the engine compiles) through TT4eDcc.GatedRun; the fixture build through
/// TT4e7.GatedBat. `sql --json` rows are positional and mapped onto columns[].name. rsvars.bat missing -> the gate half's 14
/// tests pass with the runner's SKIP text. 59 checks -> 59 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_parser_norefs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7ParserNorefsTest = class
  strict private
    FRec: TC4Rec;
    FSkipGate: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7ParserNorefsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e7.Common;

type
  /// <summary>One positional sql row mapped onto its column names.</summary>
  TNrRow = record
    L: Integer;
    K, N, Rcv, Bound, Ext: string;
  end;

  /// <summary>A New-Lab copy.</summary>
  TNrLab = record
    Root, Dproj, Db, Types: string;
  end;

  /// <summary>The run state of the twin (the runner's script-scope variables).</summary>
  TNrRun = record
  public
    Fx: TT4e7Fx;
    Rec: TC4Rec;
    Lib: string;
    N: Integer;
    Refs: TArray<TNrRow>;
    Lines: TArray<string>;
    function NewLab: TNrLab;
    function Rows(const pLab: TNrLab): TArray<TNrRow>;
    function LineOf(const pPat: string; pNth: Integer = 1): Integer;
    function At(pLine: Integer; const pName: string): TArray<string>;
    procedure Bound(const pLabel: string; pLine: Integer; const pName, pKind, pQName: string);
  end;

const
  FIXTURE = 'tests\fixtures\parser_norefs';
  RF = 'record-field';
  ROWS_SQL = 'select r.start_line l, r.start_col c, r.kind k, r.name_text n, coalesce(r.receiver_text,'''') rcv, ' +
    'coalesce(s.qualified_name,'''') bound, coalesce(r.external_target,'''') ext from refs r left join symbols s on ' +
    's.id = r.symbol_id join files f on f.id = r.file_id where f.path like ''%NrTypes.pas''';
  MIN_ROWS = 50;
  PLANS: array[0..5, 0..1] of string = (('NrTypes.TPoint2.Alpha', 'Aleph'), ('NrTypes.Use.Y', 'Why'),
    ('NrTypes.TOtherPt.X', 'Xx'), ('NrTypes.TBase.Run', 'Exec'), ('NrTypes.TBase.GetVal', 'Fetch'),
    ('NrTypes.TBase.Count', 'Tally'));
  C_SHAPE = 'the raw shape holds rows';
  C_INC = 'inc bound rows unchanged';
  C_IDOER = 'plan NrTypes.IDoer: the implements token holds a ref';
  C_RUNS = 'the fixture runs and prints';
  C_P1A = 'p1 apply exit 0';
  C_P1B = 'p1 stdout unchanged';
  C_P1C = 'p1 COne and the nested sites follow';
  C_P1D = 'p1 the other record stays';
  C_P2A = 'p2 apply exit 0';
  C_P2B = 'p2 the iterator and its read follow';
  C_P2C = 'p2 stdout unchanged';
  C_P3A = 'p3 apply exit 0';
  C_P3B = 'p3 own site follows, TPoint''s does not';
  C_P4A = 'p4 apply exit 0';
  C_P4B = 'p4 inherited follows';
  C_P5A = 'p5 apply exit 0';
  C_P5B = 'p5 the read specifier follows';
  GATE: array[0..13] of string = (C_RUNS, C_P1A, C_P1B, C_P1C, C_P1D, C_P2A, C_P2B, C_P2C, C_P3A, C_P3B, C_P4A, C_P4B, C_P5A,
    C_P5B);
  BOUND_IDS: array[0..35] of string = ('pin MakeA().Count read', 'pin MakeA().Count write',
    'i1 inherited Twice in an expression', 'i2 inherited Val: a property', 'i4 inherited Run; a statement call',
    'i5 inherited Take(4): args', 'i6 under a nested Run: the ancestor, not the nested one', 'i7 inherited in a condition',
    'i8 inherited Make(N)', 'i9 inherited Make(N).Count', 'i10 a bare inherited: one call row named after its method',
    'i11 a library parent: external, not a project symbol', 's1 read a method', 's2 write a method', 's3 stored',
    's4 default const', 's5 read + write a field: two rows', 's6 index const', 's7 read under index', 's8 read a field',
    's9 implements: a second type_use of IDoer', 'f1 iterator X', 'f2 iterator Y, never read',
    'f3 for var Z: a declaration, no row', 'r1 typed const', 'r2 second field', 'r3 outer field', 'r4 nested record',
    'r5 field of an inline array', 'r6 field of a named array', 'r7 const of an inline array', 'r8 const of a named array',
    'r9 same name, other record: only its own type answers', 'r10 var initializer', 'r11 routine-local const',
    'r12 a library record: external, not TOtherPt.X');

function PlanId(pI: Integer): string;
begin
  Result:= 'plan ' + PLANS[pI, 0] + ' -> ' + PLANS[pI, 1] + ': every occurrence decided';
end;

function Ids: TArray<string>;
begin
  Result:= [C_SHAPE];
  for var B: string in BOUND_IDS do
    Result:= Result + [B];
  Result:= Result + [C_INC];
  for var I: Integer:= 0 to High(PLANS) do
    Result:= Result + [PlanId(I)];
  Result:= Result + [C_IDOER];
  for var G: string in GATE do
    Result:= Result + [G];
end;

function TNrRun.NewLab: TNrLab;
begin
  Inc(N);
  Result.Root:= Fx.P('p' + N.ToString);  // dl:ok duplicate-code@fbee -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  TDirectory.CreateDirectory(Result.Root);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do
  begin
    var Ext: string:= TPath.GetExtension(F);
    if SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dproj') then
      TFile.Copy(F, TPath.Combine(Result.Root, TPath.GetFileName(F)), True);
  end;
  Result.Db:= Result.Root + '.sqlite';
  Result.Dproj:= TPath.Combine(Result.Root, 'NrProg.dproj');
  Result.Types:= TPath.Combine(Result.Root, 'NrTypes.pas');
  Fx.IndexProj(Result.Dproj, Result.Db, ['--library-db', Lib]);
end;

function CellText(pV: TJSONValue): string;
begin
  if (pV = nil) or (pV is TJSONNull) then
    Exit('');
  Result:= pV.Value;
end;

function TNrRun.Rows(const pLab: TNrLab): TArray<TNrRow>;
begin
  Result:= nil;
  Fx.OutOnly:= True;
  { --limit 0: every row -- the 200-row cap hid 'write Y' (f2) once 1.69 added the bare-inherited row }
  var R: TC4Res:= Fx.Run(['sql', '--db', pLab.Db, '--query', ROWS_SQL, '--json', '--limit', '0']);
  Fx.OutOnly:= False;
  if R.J is not TJSONObject then
    Exit;
  var Names: TArray<string>:= nil;
  for var C: TJSONObject in C4Objs(R.J, 'columns') do
    Names:= Names + [C4Str(C, 'name')];
  var Arr: TJSONArray:= TJSONObject(R.J).GetValue<TJSONArray>('rows', nil);
  if Arr = nil then
    Exit;
  for var V: TJSONValue in Arr do
  begin
    if V is not TJSONArray then
      Continue;
    var Row: TNrRow;
    Row.L:= 0;
    for var I: Integer:= 0 to High(Names) do
    begin
      if I >= TJSONArray(V).Count then
        Break;
      var T: string:= CellText(TJSONArray(V).Items[I]);
      if Names[I] = 'l' then
        Row.L:= StrToIntDef(T, 0)
      else if Names[I] = 'k' then
        Row.K:= T
      else if Names[I] = 'n' then
        Row.N:= T
      else if Names[I] = 'rcv' then
        Row.Rcv:= T
      else if Names[I] = 'bound' then
        Row.Bound:= T
      else if Names[I] = 'ext' then
        Row.Ext:= T;
    end;
    Result:= Result + [Row];
  end;
end;

function TNrRun.LineOf(const pPat: string; pNth: Integer): Integer;
begin
  var Seen: Integer:= 0;
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], pPat, [roIgnoreCase]) then
    begin
      Inc(Seen);
      if Seen = pNth then
        Exit(I + 1);
    end;
  raise ET4e7.CreateFmt('no line /%s/ #%d', [pPat, pNth]);
end;

function TNrRun.At(pLine: Integer; const pName: string): TArray<string>;
begin
  Result:= nil;
  for var R: TNrRow in Refs do
    if (R.L = pLine) and SameText(R.N, pName) then
      Result:= Result + [R.K + '>' + R.Bound + (if R.Ext <> '' then '|' + R.Ext else '')];
end;

function CountEq(const pItems: TArray<string>; const pWant: string): Integer;
begin
  Result:= 0;
  for var S: string in pItems do
    if SameText(S, pWant) then
      Inc(Result);
end;

procedure TNrRun.Bound(const pLabel: string; pLine: Integer; const pName, pKind, pQName: string);
begin
  var A: TArray<string>:= At(pLine, pName);
  Rec.Add(pLabel, CountEq(A, pKind + '>' + pQName) > 0, Format('line %d %s : [%s]', [pLine, pName, string.Join('; ', A)]));
end;

function BoundCount(const pRows: TArray<TNrRow>): Integer;
begin
  Result:= 0;
  for var R: TNrRow in pRows do
    if (R.Bound <> '') or (R.Ext <> '') then
      Inc(Result);
end;

procedure RunBoundChecks(var pS: TNrRun);
begin
  pS.Bound(BOUND_IDS[0], pS.LineOf('Result \+ MakeA\(\)\.Count'), 'Count', 'member-access', 'NrTypes.TBase.Count');
  pS.Bound(BOUND_IDS[1], pS.LineOf('^  MakeA\(\)\.Count:= 1'), 'Count', 'member-access', 'NrTypes.TBase.Count');
  var L: Integer:= pS.LineOf('inherited Twice \+ inherited Val');
  pS.Bound(BOUND_IDS[2], L, 'Twice', 'member-access', 'NrTypes.TBase.Twice');
  pS.Bound(BOUND_IDS[3], L, 'Val', 'member-access', 'NrTypes.TBase.Val');
  pS.Bound(BOUND_IDS[4], pS.LineOf('^  inherited Run;'), 'Run', 'call', 'NrTypes.TBase.Run');
  pS.Bound(BOUND_IDS[5], pS.LineOf('inherited Take\(4\)'), 'Take', 'call', 'NrTypes.TBase.Take');
  pS.Bound(BOUND_IDS[6], pS.LineOf('^  inherited Run;', 2), 'Run', 'call', 'NrTypes.TBase.Run');
  pS.Bound(BOUND_IDS[7], pS.LineOf('if inherited Twice > 0'), 'Twice', 'member-access', 'NrTypes.TBase.Twice');
  L:= pS.LineOf('inherited Make\(N\)\.Count');
  pS.Bound(BOUND_IDS[8], L, 'Make', 'call', 'NrTypes.TBase.Make');
  pS.Bound(BOUND_IDS[9], L, 'Count', 'member-access', 'NrTypes.TBase.Count');
  { 1.69 INHERITED-EDGE: a bare inherited is a call of its method's own name (Run) on the parent. }
  L:= pS.LineOf('^  inherited;$');
  var C: Integer:= 0;
  var Bare: TNrRow:= Default(TNrRow);
  var Seen: string:= '';
  for var R: TNrRow in pS.Refs do
    if R.L = L then
    begin
      Inc(C);
      Bare:= R;
      Seen:= Seen + R.K + '>' + R.N + '/' + R.Rcv + '; ';
    end;
  pS.Rec.Add(BOUND_IDS[10], (C = 1) and (Bare.K = 'call') and (Bare.N = 'Run') and (Bare.Rcv = 'inherited'),
    'rows=' + C.ToString + ' [' + Seen + ']');
  var A: TArray<string>:= pS.At(pS.LineOf('^  inherited Clear;'), 'Clear');
  C:= 0;
  for var S: string in A do
    if C4Rx(S, '^call>\|.*TStringList\.Clear') then
      Inc(C);
  pS.Rec.Add(BOUND_IDS[11], C = 1, '[' + string.Join('; ', A) + ']');

  L:= pS.LineOf('property Val: Integer read GetVal');
  pS.Bound(BOUND_IDS[12], L, 'GetVal', 'property-spec', 'NrTypes.TBase.GetVal');
  pS.Bound(BOUND_IDS[13], L, 'SetVal', 'property-spec', 'NrTypes.TBase.SetVal');
  pS.Bound(BOUND_IDS[14], L, 'IsStored', 'property-spec', 'NrTypes.TBase.IsStored');
  pS.Bound(BOUND_IDS[15], L, 'CDefault', 'read', 'NrTypes.CDefault');
  L:= pS.LineOf('property Raw: Integer read FVal write FVal');
  A:= pS.At(L, 'FVal');
  pS.Rec.Add(BOUND_IDS[16], CountEq(A, 'property-spec>NrTypes.TBase.FVal') = 2, '[' + string.Join(' ', A) + ']');
  L:= pS.LineOf('property Slot: Integer index CIdx');
  pS.Bound(BOUND_IDS[17], L, 'CIdx', 'read', 'NrTypes.CIdx');
  pS.Bound(BOUND_IDS[18], L, 'GetIdx', 'property-spec', 'NrTypes.TBase.GetIdx');
  L:= pS.LineOf('property Doer: IDoer read FDoer implements IDoer');
  pS.Bound(BOUND_IDS[19], L, 'FDoer', 'property-spec', 'NrTypes.TBase.FDoer');
  A:= pS.At(L, 'IDoer');
  pS.Rec.Add(BOUND_IDS[20], CountEq(A, 'type_use>NrTypes.IDoer') = 2, '[' + string.Join(' ', A) + ']');

  pS.Bound(BOUND_IDS[21], pS.LineOf('for X in A do'), 'X', 'write', 'NrTypes.Use.X');
  pS.Bound(BOUND_IDS[22], pS.LineOf('for Y in A do'), 'Y', 'write', 'NrTypes.Use.Y');
  A:= pS.At(pS.LineOf('for var Z in A do'), 'Z');
  pS.Rec.Add(BOUND_IDS[23], Length(A) = 0, '[' + string.Join('; ', A) + ']');

  L:= pS.LineOf('COne: TPoint2 =');
  pS.Bound(BOUND_IDS[24], L, 'Alpha', RF, 'NrTypes.TPoint2.Alpha');
  pS.Bound(BOUND_IDS[25], L, 'Beta', RF, 'NrTypes.TPoint2.Beta');
  L:= pS.LineOf('CBox: TBox =');
  pS.Bound(BOUND_IDS[26], L, 'Corner', RF, 'NrTypes.TBox.Corner');
  pS.Bound(BOUND_IDS[27], L, 'Alpha', RF, 'NrTypes.TPoint2.Alpha');
  pS.Bound(BOUND_IDS[28], pS.LineOf('^    Pts: \(\(Alpha'), 'Alpha', RF, 'NrTypes.TPoint2.Alpha');
  pS.Bound(BOUND_IDS[29], pS.LineOf('^    Named: \(\(Alpha'), 'Alpha', RF, 'NrTypes.TPoint2.Alpha');
  pS.Bound(BOUND_IDS[30], pS.LineOf('CArr: array'), 'Alpha', RF, 'NrTypes.TPoint2.Alpha');
  pS.Bound(BOUND_IDS[31], pS.LineOf('CAlias: TPairs'), 'Alpha', RF, 'NrTypes.TPoint2.Alpha');
  A:= pS.At(pS.LineOf('COther: TOtherPt'), 'Alpha');
  pS.Rec.Add(BOUND_IDS[32], SameText(string.Join(';', A), RF + '>NrTypes.TOtherPt.Alpha'), '[' + string.Join('; ', A) + ']');
  pS.Bound(BOUND_IDS[33], pS.LineOf('VOne: TPoint2 ='), 'Alpha', RF, 'NrTypes.TPoint2.Alpha');
  pS.Bound(BOUND_IDS[34], pS.LineOf('CLocal: TPoint2 ='), 'Alpha', RF, 'NrTypes.TPoint2.Alpha');
  A:= pS.At(pS.LineOf('CLib: TPoint ='), 'X');
  pS.Rec.Add(BOUND_IDS[35], C4Rx(string.Join(';', A), '^record-field>\|.*TPoint\.X'), '[' + string.Join('; ', A) + ']');
end;

procedure TDLT4e7ParserNorefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkipGate:= '';
  var S: TNrRun;
  S.N:= 0;
  S.Rec:= FRec;
  S.Fx:= TT4e7Fx.Create('t4e7norefs');
  try
    try
      S.Fx.CopyFixture(FIXTURE + '\libstub', 'lib');
      S.Lib:= S.Fx.P('lib.sqlite');
      S.Fx.Run(['index', S.Fx.P('lib'), '--db', S.Lib, '--library-db', 'none']);
      var Lab: TNrLab:= S.NewLab;
      S.Refs:= S.Rows(Lab);
      S.Lines:= TFile.ReadAllText(Lab.Types, TEncoding.ASCII).Split([#13#10]);
      FRec.Add(C_SHAPE, (Length(S.Refs) > MIN_ROWS) and (S.Refs[0].K <> ''), 'rows=' + Length(S.Refs).ToString);
      RunBoundChecks(S);

      var P: TNrLab:= S.NewLab;
      var B1: Integer:= BoundCount(S.Rows(P));
      TFile.AppendAllText(P.Types, #13#10, TEncoding.ASCII);
      S.Fx.IndexProj(P.Dproj, P.Db, ['--library-db', S.Lib]);
      var B2: Integer:= BoundCount(S.Rows(P));
      FRec.Add(C_INC, B1 = B2, Format('before=%d after=%d', [B1, B2]));

      S.Fx.OutOnly:= True;
      for var I: Integer:= 0 to High(PLANS) do
      begin
        var R: TC4Res:= S.Fx.Run(['rename', '--kind', 'symbol', '--name', PLANS[I, 0], '--to', PLANS[I, 1], '--db', Lab.Db,
          '--library-db', S.Lib, '--plan', '--json']);
        FRec.Add(PlanId(I), (R.Code = 0) and (R.J <> nil) and (C4Len(R.J, 'refusals') = 0), R.Out);
      end;
      var Ri: TC4Res:= S.Fx.Run(['rename', '--kind', 'symbol', '--name', 'NrTypes.IDoer', '--to', 'IWorker', '--db', Lab.Db,
        '--library-db', S.Lib, '--plan', '--json']);
      var NoRef: Boolean:= False;
      for var O: TJSONObject in C4Objs(Ri.J, 'refusals') do
        if SameText(C4Str(O, 'kind'), 'no-ref-occurrence') then
          NoRef:= True;
      FRec.Add(C_IDOER, (Ri.J <> nil) and not NoRef, Ri.Out);
      S.Fx.OutOnly:= False;

      if not TT4eDcc.Available then
      begin
        FSkipGate:= 'SKIP: the gate half needs rsvars.bat (' + T4E_RSVARS + ')';
        Exit;
      end;
      var BuildLab: TFunc<string, Boolean>:=
        function(pRoot: string): Boolean
        begin
          var Bb: TDLProcResult:= TT4e7.GatedBat(S.Fx.Work, TPath.GetFileName(pRoot) + '.bld.bat', ['cd /D "' + pRoot + '"',
            'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal NrProg.dproj']);
          Result:= C4Rx(Bb.StdOut, 'BUILD_EXITCODE=0');
        end;
      var StdoutOf: TFunc<string, string>:=
        function(pRoot: string): string
        begin
          var Best: string:= '';
          for var F: string in TDirectory.GetFiles(pRoot, 'NrProg.exe', TSearchOption.soAllDirectories) do
            if (Best = '') or (TFile.GetLastWriteTime(F) > TFile.GetLastWriteTime(Best)) then
              Best:= F;
          if Best = '' then
            Exit('<no exe>');
          Result:= TDLProcess.Run(Best, [], pRoot).Both;
        end;
      var Apply: TFunc<TNrLab, string, string, TDLProcResult>:=
        function(pLab: TNrLab; pQ, pTo: string): TDLProcResult
        begin
          Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['rename', '--kind', 'symbol', '--name', pQ, '--to', pTo, '--db',
            pLab.Db, '--library-db', S.Lib, '--project', pLab.Dproj, '--build-timeout', '600', '--build-in-project', '--apply', '--no-backup'],
            S.Fx.Work);
        end;
      var Base: TNrLab:= S.NewLab;
      if not BuildLab(Base.Root) then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'FATAL: the untouched fixture does not build (the runner exits 2)');
        Exit;
      end;
      var Want: string:= StdoutOf(Base.Root);
      FRec.Add(C_RUNS, C4Rx(Want, '\d'), Want);

      P:= S.NewLab;
      var A: TDLProcResult:= Apply(P, 'NrTypes.TPoint2.Alpha', 'Aleph');
      var X: string:= TFile.ReadAllText(P.Types, TEncoding.ASCII);
      FRec.Add(C_P1A, (A.ExitCode = 0) and C4Rx(A.Both, 'compile gate'), A.Both);
      var Got: string:= StdoutOf(P.Root);
      FRec.Add(C_P1B, Got = Want, Got);
      FRec.Add(C_P1C, C4Rx(X, 'COne: TPoint2 = \(Aleph: 1') and C4Rx(X, 'Corner: \(Aleph: 3') and
        C4Rx(X, 'CArr: array\[0\.\.1\] of TPoint2 = \(\(Aleph: 6') and C4Rx(X, 'CAlias: TPairs = \(\(Aleph: 18'), X);
      FRec.Add(C_P1D, C4Rx(X, 'COther: TOtherPt = \(Alpha: 22'), X);

      P:= S.NewLab;
      A:= Apply(P, 'NrTypes.Use.X', 'Elem');
      X:= TFile.ReadAllText(P.Types, TEncoding.ASCII);
      FRec.Add(C_P2A, (A.ExitCode = 0) and C4Rx(A.Both, 'compile gate'), A.Both);
      FRec.Add(C_P2B, C4Rx(X, 'for Elem in A do') and C4Rx(X, 'Result \+ Elem;'), X);
      Got:= StdoutOf(P.Root);
      FRec.Add(C_P2C, Got = Want, Got);

      P:= S.NewLab;
      A:= Apply(P, 'NrTypes.TOtherPt.X', 'Xx');
      X:= TFile.ReadAllText(P.Types, TEncoding.ASCII);
      FRec.Add(C_P3A, (A.ExitCode = 0) and C4Rx(A.Both, 'compile gate'), A.Both);
      FRec.Add(C_P3B, C4Rx(X, 'Lat: 23; Xx: 30') and C4Rx(X, 'CLib: TPoint = \(X: 24'), X);

      P:= S.NewLab;
      A:= Apply(P, 'NrTypes.TBase.Run', 'Exec');
      X:= TFile.ReadAllText(P.Types, TEncoding.ASCII);
      FRec.Add(C_P4A, (A.ExitCode = 0) and C4Rx(A.Both, 'compile gate'), A.Both);
      FRec.Add(C_P4B, C4Rx(X, 'inherited Exec;') and not C4Rx(X, 'inherited Run;'), X);
      P:= S.NewLab;
      A:= Apply(P, 'NrTypes.TBase.GetVal', 'Fetch');
      X:= TFile.ReadAllText(P.Types, TEncoding.ASCII);
      FRec.Add(C_P5A, (A.ExitCode = 0) and C4Rx(A.Both, 'compile gate'), A.Both);
      FRec.Add(C_P5B, C4Rx(X, 'read Fetch write SetVal'), X);
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    S.Fx.Free;
  end;
end;

procedure TDLT4e7ParserNorefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7ParserNorefsTest.TT4e7ParserNorefsCheck(const pId: string);
begin
  if FSkipGate <> '' then
    for var G: string in GATE do
      if G = pId then
        Assert.Pass(FSkipGate);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7ParserNorefsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7ParserNorefsTest);

end.
