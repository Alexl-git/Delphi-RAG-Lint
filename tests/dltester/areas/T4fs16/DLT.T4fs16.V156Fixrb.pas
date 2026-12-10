unit DLT.T4fs16.V156Fixrb;

/// <summary>Twin of run_v156_FIXRB.ps1 (1.56 fix lane FIXR-B, REV-1 #2 / #6 / #13): M -- the except-context memo of the data-flow extractor is keyed on the WALK (three same-shape units each name THEIR handled class, with DRAGLINT_DFX_TEST_REUSE=1 set for the index run); C -- the declared scalar class of a field / function result comes from the scope that declares it (C-WRONG rows get no class, C-KEEP rows keep theirs, C-OWN rows get their own class); I -- idx_refs_file_line is built by an index run only (a writable open by test-store-freshness does not build it, the next index run does).</summary>
/// <remarks>Twin of run_v156_FIXRB.ps1. Same 27 checks as the runner (1:1; a runner label is the Check name). Spawned CLI calls (index, sql --json, test-store-freshness) on scratch copies of tests\fixtures\v156\FIXRB; a JSON null cell stays distinct from an empty string (TT4s16.SqlRows), because the runner reads rows with ConvertFrom-Json. The index of the I group is dropped and counted through the engine's sqlite3.dll (TS8Sql). Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_FIXRB.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16V156FixrbTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S16FixrbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs8.Common,
  DLT.T4fs16.H3Common;

const
  RowSql = 'SELECT s.name AS routine, d.dst_kind, d.dst_line, d.dst_name, d.src_kind, d.src_line, d.src_name, d.val_class ' +
    'FROM data_flows d JOIN symbols s ON s.id = d.symbol_id LIMIT 100000';
  IdxSql = 'SELECT count(*) FROM sqlite_master WHERE type=''index'' AND name=''idx_refs_file_line''';
  MarkerCount = 11;

type
  TRow = record
    Routine, DstKind, SrcKind, SrcName, ValClass: string;
    DstLine: Integer;
  end;

  TPred = reference to function(const pRow: TRow): Boolean;

function RowsOf(pFx: TC4Fx; const pDb: string): TArray<TRow>;
begin
  Result:= nil;
  var Q: TS16Rows:= TT4s16.SqlRows(pFx, pDb, RowSql);
  for var I: Integer:= 0 to High(Q.Rows) do
  begin
    var R: TRow;
    R.Routine:= Q.Cell(I, 'routine');
    R.DstKind:= Q.Cell(I, 'dst_kind');
    R.DstLine:= StrToIntDef(Q.Cell(I, 'dst_line'), -1);
    R.SrcKind:= Q.Cell(I, 'src_kind');
    R.SrcName:= Q.Cell(I, 'src_name');
    R.ValClass:= Q.Cell(I, 'val_class');
    Result:= Result + [R];
  end;
end;

/// <summary>The runner's Has: at least one row satisfies pPred.</summary>
function Has(const pRows: TArray<TRow>; pPred: TPred): Boolean;
begin
  Result:= False;
  for var R: TRow in pRows do
    if pPred(R) then
      Exit(True);
end;

function Where(const pRows: TArray<TRow>; pPred: TPred): TArray<TRow>;
begin
  Result:= nil;
  for var R: TRow in pRows do
    if pPred(R) then
      Result:= Result + [R];
end;

function SrcNames(const pRows: TArray<TRow>; const pRoutine: string): string;
begin
  Result:= '';
  for var R: TRow in pRows do
    if R.Routine = pRoutine then
      Result:= Result + (if Result = '' then '' else ',') + R.SrcName;
end;

/// <summary>The runner's `index` helper of the I group: the idx_refs_file_line count, after an optional drop.</summary>
function IdxCount(const pDb: string; pDrop: Boolean): string;  // dl:ok boolean-flag-parameter@931b -- REVIEWED 2026-12-09 DTEST4F: twin helper mirrors the runner switch parameter
begin
  if pDrop then
    TS8Sql.Exec(pDb, 'DROP INDEX IF EXISTS idx_refs_file_line');
  Result:= TS8Sql.Scalar(pDb, IdxSql);
end;

procedure TDLT4fs16V156FixrbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-fixrb');
  try
    // ---- M: the except-context memo (#2)
    Fx.CopyFixture('tests\fixtures\v156\FIXRB\exc', 'exc');
    var Sizes: TList<Int64>:= TList<Int64>.Create;
    try
      for var F: string in TDirectory.GetFiles(Fx.P('exc'), '*.pas') do
        if not Sizes.Contains(TFile.GetSize(F)) then
          Sizes.Add(TFile.GetSize(F));
      FRec.Add('M0 the three units have ONE length (fixture input: same shape, same ranges)', Sizes.Count = 1, 'sizes=' + IntToStr(Sizes.Count));
    finally
      Sizes.Free;
    end;
    var DbM: string:= Fx.P('m.sqlite');
    SetEnvironmentVariable('DRAGLINT_DFX_TEST_REUSE', '1');
    var RcM: Integer;
    try
      RcM:= TT3.Go(Fx, ['index', Fx.P('exc'), '--db', TT4fDb.Guard(DbM)]).ExitCode;
    finally
      SetEnvironmentVariable('DRAGLINT_DFX_TEST_REUSE', nil);
    end;
    FRec.Add('M index exits 0', RcM = 0, 'rc=' + IntToStr(RcM));
    var Ex: TArray<TRow>:= Where(RowsOf(Fx, DbM), function(const R: TRow): Boolean begin Result:= R.SrcKind = 'except'; end);
    FRec.Add('M1 uExcAA: the handler row names EFooErr (POSITIVE CONTROL: except rows exist)',
      Has(Ex, function(const R: TRow): Boolean begin Result:= (R.Routine = 'RunAA') and (R.SrcName = 'EFooErr'); end), 'rows=' + IntToStr(Length(Ex)));
    FRec.Add('M2 uExcBB: the handler row names EBarErr, not the class of the unit walked before it',
      Has(Ex, function(const R: TRow): Boolean begin Result:= (R.Routine = 'RunBB') and (R.SrcName = 'EBarErr'); end) and
      not Has(Ex, function(const R: TRow): Boolean begin Result:= (R.Routine = 'RunBB') and (R.SrcName <> 'EBarErr'); end), 'got=[' + SrcNames(Ex, 'RunBB') + ']');
    FRec.Add('M3 uExcCC: the handler row names EQuxErr',
      Has(Ex, function(const R: TRow): Boolean begin Result:= (R.Routine = 'RunCC') and (R.SrcName = 'EQuxErr'); end) and
      not Has(Ex, function(const R: TRow): Boolean begin Result:= (R.Routine = 'RunCC') and (R.SrcName <> 'EQuxErr'); end), 'got=[' + SrcNames(Ex, 'RunCC') + ']');

    // ---- C: scope-keyed declared classes (#6)
    Fx.CopyFixture('tests\fixtures\v156\FIXRB\cls', 'cls');
    var Marks: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
    try
      var Ln: Integer:= 0;
      for var Line: string in TFile.ReadAllLines(Fx.P('cls\uFixRbCls.pas')) do
      begin
        Inc(Ln);
        var Hit: TMatch:= TRegEx.Match(Line, '\{ (M-[A-Z-]+) \}');
        if Hit.Success then
          Marks.AddOrSetValue(Hit.Groups[1].Value, Ln);
      end;
      FRec.Add('C0 fixture markers found (fixture input)', Marks.Count = MarkerCount, 'markers=' + IntToStr(Marks.Count));
      var DbC: string:= Fx.P('c.sqlite');
      var RcC: Integer:= TT3.Go(Fx, ['index', Fx.P('cls'), '--db', TT4fDb.Guard(DbC)]).ExitCode;
      FRec.Add('C index exits 0', RcC = 0, 'rc=' + IntToStr(RcC));
      var All: TArray<TRow>:= Where(RowsOf(Fx, DbC), function(const R: TRow): Boolean begin Result:= R.DstKind = 'arg'; end);
      var At: TFunc<string, TArray<TRow>>:= function(pMark: string): TArray<TRow>
        begin
          var L: Integer:= (if Marks.ContainsKey(pMark) then Marks[pMark] else -2);  // dl:ok magic-literal@57f4 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
          Result:= Where(All, function(const R: TRow): Boolean begin Result:= R.DstLine = L; end);
        end;
      var NoClass: TPred:= function(const R: TRow): Boolean begin Result:= R.ValClass <> ''; end;
      var Cls: TFunc<string, string>:= function(pMark: string): string
        begin
          Result:= 'classes=[';
          var First: Boolean:= True;
          for var R: TRow in At(pMark) do
          begin
            Result:= Result + (if First then '' else ' ') + R.SrcKind + ':' + R.SrcName + ':' + R.ValClass;
            First:= False;
          end;
          Result:= Result + ']';
        end;
      var Recv: TPred:= function(const R: TRow): Boolean begin Result:= (R.SrcKind = 'param') and (R.ValClass = ''); end;
      FRec.Add('C-WRONG pOther.Total (a string property of TOther): POSITIVE CONTROL -- the receiver row exists', Has(At('M-OTHER'), Recv), Cls('M-OTHER'));
      FRec.Add('C-WRONG pOther.Total gets NO class from TOrderA.Total: Currency', not Has(At('M-OTHER'), NoClass), Cls('M-OTHER'));
      FRec.Add('C-WRONG pRec.CharLength (a string record field): POSITIVE CONTROL -- the receiver row exists', Has(At('M-REC'), Recv), Cls('M-REC'));
      FRec.Add('C-WRONG pRec.CharLength gets NO class from the unit function CharLength: Integer', not Has(At('M-REC'), NoClass), Cls('M-REC'));
      FRec.Add('C-WRONG FOther.Total (field of type TOther): POSITIVE CONTROL -- the pre-1.56 ref row exists',
        Has(At('M-FIELD-OTHER'), function(const R: TRow): Boolean begin Result:= (R.SrcKind = 'ref') and (R.SrcName = 'Total') and (R.ValClass = ''); end), Cls('M-FIELD-OTHER'));
      FRec.Add('C-WRONG FOther.Total gets NO class', not Has(At('M-FIELD-OTHER'), NoClass), Cls('M-FIELD-OTHER'));
      FRec.Add('C-KEEP pOrder.Total (TOrderA declares Total: Currency): value row, val_class currency',
        Has(At('M-SELF'), function(const R: TRow): Boolean begin Result:= (R.SrcKind = 'ref') and (R.SrcName = 'Total') and (R.ValClass = 'currency'); end), Cls('M-SELF'));
      FRec.Add('C-KEEP FSelf.Total (field of type TOrderA): value row, val_class currency',
        Has(At('M-FIELD-SELF'), function(const R: TRow): Boolean begin Result:= (R.SrcKind = 'ref') and (R.SrcName = 'Total') and (R.ValClass = 'currency'); end), Cls('M-FIELD-SELF'));
      FRec.Add('C-KEEP bare Total inside a TOrderA method: value row, val_class currency',
        Has(At('M-OWN-BARE'), function(const R: TRow): Boolean begin Result:= (R.SrcKind = 'ref') and (R.ValClass = 'currency'); end), Cls('M-OWN-BARE'));
      FRec.Add('C-KEEP bare CharLength (the unit function): value row, val_class int',
        Has(At('M-BARE'), function(const R: TRow): Boolean begin Result:= (R.SrcKind = 'ref') and (R.ValClass = 'int'); end), Cls('M-BARE'));
      FRec.Add('C-KEEP the unit variable GRate: Currency keeps its class beside a local GRate: string elsewhere',
        Has(At('M-GLOBAL'), function(const R: TRow): Boolean begin Result:= (R.SrcKind = 'global') and (R.ValClass = 'currency'); end), Cls('M-GLOBAL'));  // dl:ok duplicate-code@61cf -- REVIEWED 2026-12-09 DTEST4F: repeated arms mirror repeated runner blocks one for one
      FRec.Add('C-KEEP the local GRate: string: POSITIVE CONTROL -- the parameter reaches the sink through it', Has(At('M-LOCAL'), Recv), Cls('M-LOCAL'));
      FRec.Add('C-KEEP the local GRate: string has no class', not Has(At('M-LOCAL'), NoClass), Cls('M-LOCAL'));
      FRec.Add('C-OWN TOrderA.FCode: Integer: POSITIVE CONTROL -- the pre-1.56 field row is kept',
        Has(At('M-CODE-A'), function(const R: TRow): Boolean begin Result:= (R.SrcKind = 'field') and (R.SrcName = 'FCode') and (R.ValClass = ''); end), Cls('M-CODE-A'));
      FRec.Add('C-OWN TOrderA.FCode: Integer: a value row of ITS class (int), though TOrderB.FCode is a string',
        Has(At('M-CODE-A'), function(const R: TRow): Boolean begin Result:= (R.SrcKind = 'field') and (R.ValClass = 'int'); end), Cls('M-CODE-A'));
      FRec.Add('C-OWN TOrderB.FCode: string: the field row exists and has no class',
        Has(At('M-CODE-B'), function(const R: TRow): Boolean begin Result:= (R.SrcKind = 'field') and (R.ValClass = ''); end) and not Has(At('M-CODE-B'), NoClass), Cls('M-CODE-B'));

      // ---- I: idx_refs_file_line is built by an index run only (#13)
      FRec.Add('I0 a new DB has the index after its first index run (POSITIVE CONTROL)', IdxCount(DbC, False) = '1', 'idx=' + IdxCount(DbC, False));
      FRec.Add('I1 the index is dropped (fixture input: a DB of an older engine)', IdxCount(DbC, True) = '0');
      var RcT: Integer:= TT3.Go(Fx, ['test-store-freshness', '--db', TT4fDb.Guard(DbC)]).ExitCode;
      FRec.Add('I2 a writable open that is no index run (test-store-freshness) exits 0 and does NOT build it', (RcT = 0) and (IdxCount(DbC, False) = '0'),
        'rc=' + IntToStr(RcT) + ' idx=' + IdxCount(DbC, False));
      var RcI: Integer:= TT3.Go(Fx, ['index', Fx.P('cls'), '--db', TT4fDb.Guard(DbC)]).ExitCode;
      FRec.Add('I3 the next index run builds it', (RcI = 0) and (IdxCount(DbC, False) = '1'), 'rc=' + IntToStr(RcI) + ' idx=' + IdxCount(DbC, False));
    finally
      Marks.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16V156FixrbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16V156FixrbTest.T1S16FixrbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16FixrbCheck', ['M0 the three units have ONE length (fixture input: same shape, same ranges)', 'M index exits 0',
    'M1 uExcAA: the handler row names EFooErr (POSITIVE CONTROL: except rows exist)', 'M2 uExcBB: the handler row names EBarErr, not the class of the unit walked before it',
    'M3 uExcCC: the handler row names EQuxErr', 'C0 fixture markers found (fixture input)', 'C index exits 0',
    'C-WRONG pOther.Total (a string property of TOther): POSITIVE CONTROL -- the receiver row exists', 'C-WRONG pOther.Total gets NO class from TOrderA.Total: Currency',
    'C-WRONG pRec.CharLength (a string record field): POSITIVE CONTROL -- the receiver row exists', 'C-WRONG pRec.CharLength gets NO class from the unit function CharLength: Integer',
    'C-WRONG FOther.Total (field of type TOther): POSITIVE CONTROL -- the pre-1.56 ref row exists', 'C-WRONG FOther.Total gets NO class',
    'C-KEEP pOrder.Total (TOrderA declares Total: Currency): value row, val_class currency', 'C-KEEP FSelf.Total (field of type TOrderA): value row, val_class currency',
    'C-KEEP bare Total inside a TOrderA method: value row, val_class currency', 'C-KEEP bare CharLength (the unit function): value row, val_class int',
    'C-KEEP the unit variable GRate: Currency keeps its class beside a local GRate: string elsewhere',
    'C-KEEP the local GRate: string: POSITIVE CONTROL -- the parameter reaches the sink through it', 'C-KEEP the local GRate: string has no class',
    'C-OWN TOrderA.FCode: Integer: POSITIVE CONTROL -- the pre-1.56 field row is kept', 'C-OWN TOrderA.FCode: Integer: a value row of ITS class (int), though TOrderB.FCode is a string',
    'C-OWN TOrderB.FCode: string: the field row exists and has no class', 'I0 a new DB has the index after its first index run (POSITIVE CONTROL)',
    'I1 the index is dropped (fixture input: a DB of an older engine)', 'I2 a writable open that is no index run (test-store-freshness) exits 0 and does NOT build it',
    'I3 the next index run builds it']);
  TDUnitX.RegisterTestFixture(TDLT4fs16V156FixrbTest);

end.
