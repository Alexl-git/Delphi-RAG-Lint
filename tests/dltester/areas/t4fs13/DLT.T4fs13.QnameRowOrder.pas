unit DLT.T4fs13.QnameRowOrder;

/// <summary>Twin of run_qname_row_order.ps1: FindSymbolsByQualifiedName returns an ORDERED result and Result[0] is the row a reader wants. A forward-declared class owns two rows and the BODY must win (hover --qname reports the body's line); an overload pair is separated by the implementation span; a single-row qname is untouched; a second hover repeats the first.</summary>
/// <remarks>Twin of run_qname_row_order.ps1, check for check: 12 labels in the runner's order. The fixture OrdKit.pas is written and indexed into a scratch folder with the private engine; the DB is read with the runners' DlSqlite probe (TH12.Scalar on the scratch DB). Expected line numbers are read from the DB, never hard-coded. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_qname_row_order.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13QnameRowOrderTest = class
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
    procedure T1QnameRowOrderCheck(const pId: string);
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
  LabFwdRows = 'precondition: OrdKit.TFwd owns exactly 2 symbols rows';
  LabFwdStub = 'precondition: exactly ONE of them is a stub by the engine''s own predicate';
  LabFwdTie = 'de-vacuator: under (file_id, start_line, id) ALONE the STUB would be first';
  LabFwdHover = 'ASSERT: hover --qname OrdKit.TFwd reports the BODY''s line, not the stub''s';
  LabOvRows = 'precondition: OrdKit.TOv.Go owns exactly 2 symbols rows';
  LabOvImpl = 'precondition: exactly ONE of them carries an implementation span';
  LabOvTie = 'de-vacuator: under (file_id, start_line, id) ALONE the ABSTRACT row would be first';
  LabOvHover = 'ASSERT: hover --qname OrdKit.TOv.Go reports the IMPLEMENTED overload''s line';
  LabOtherRows = 'precondition: OrdKit.TOther owns exactly 1 row (the control is a control)';
  LabOtherHover = 'control: a single-row qname still reports its own line';
  LabSmoke = 'smoke: a second hover of both names repeats the first run exactly';
  StubTerm = 'kind IN (''class'',''interface'') AND COALESCE(TRIM(heritage),'''')='''' AND end_line<=start_line';
  ImplSpan = 'impl_start_line IS NOT NULL AND impl_start_line>0';
  NoJson = '<no json>';
  Fixture = '''
    unit OrdKit;

    interface

    type
      // SHAPE 1: a forward class declaration. The parser emits a SEPARATE class
      // symbol for it, in the SAME file, with empty heritage and end_line =
      // start_line -- so 'OrdKit.TFwd' owns two rows and this one is the stub. It is
      // declared FIRST, so under (file_id, start_line, id) alone it wins.
      TFwd = class;

      // Present only so the forward declaration has a reason to exist (a reader
      // deleting it would otherwise make the fixture look pointless).
      TOther = class(TObject)
      private
        FLink: TFwd;
      end;

      // ...and the real body, which is what a hover must report.
      TFwd = class(TObject)
      private
        FValue: Integer;
      public
        function Twice: Integer;
      end;

      // SHAPE 2: an overload pair sharing one qualified name, whose ABSTRACT member
      // is declared first and carries no implementation span. Only the impl term
      // separates these two, and it is the only shape it can separate -- a type row
      // never has an impl span at all.
      TOv = class(TObject)
      public
        procedure Go(A: Integer); overload; virtual; abstract;
        procedure Go(const A: string); overload;
      end;

    implementation

    function TFwd.Twice: Integer;
    begin
      Result:= FValue * 2;
    end;

    procedure TOv.Go(const A: string);
    begin
    end;

    end.
    ''';

/// <summary>The runners' HoverDefLine: def_line of the first JSON line `hover --qname` prints (stdout and stderr merged), or '&lt;no json&gt;'.</summary>
function HoverDefLine(const pExe, pDb, pQName, pCwd: string): string;
begin
  var Code: Integer;
  var Txt: string:= TH12.Both(pExe, ['hover', '--qname', pQName, '--db', pDb, '--format', 'json'], pCwd, Code);
  Result:= NoJson;
  for var L: string in TH12.Lines(Txt) do
    if L.TrimLeft.StartsWith('{') then
    begin
      var M: TMatch:= TRegEx.Match(L, '"def_line":\s*(-?\d+)');
      Result:= (if M.Success then M.Groups[1].Value else '');
      Exit;
    end;
end;

procedure TDLT4fs13QnameRowOrderTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Root: string:= TDLWorkDir.New('t4fs13-qrow');
  try
    var Exe: string:= TH12.NewEngine(TT3.Exe, TPath.Combine(Root, 'eng'), '');
    var Work: string:= TPath.Combine(Root, 'fixture');
    TDirectory.CreateDirectory(Work);
    TH12.Ascii(TPath.Combine(Work, 'OrdKit.pas'), Fixture);
    var Db: string:= TPath.Combine(Root, 'ord.sqlite');
    var Code: Integer;
    var IdxOut: string:= TH12.Both(Exe, ['index', Work, '--db', Db], Root, Code);
    FRec.Add(LabIndex, Code = 0, 'exit=' + Code.ToString + '; ' + IdxOut);

    var FwdRows: string:= TH12.Scalar(Db, 'SELECT COUNT(*) FROM symbols WHERE qualified_name=''OrdKit.TFwd''');
    FRec.Add(LabFwdRows, FwdRows = '2', 'rows=' + FwdRows);
    var FwdStubs: string:= TH12.Scalar(Db, 'SELECT COUNT(*) FROM symbols WHERE qualified_name=''OrdKit.TFwd'' AND ' + StubTerm);  // dl:ok sql-injection-concat@42e4 -- REVIEWED 2026-12-09 DTEST4F: fixed probe SQL on a scratch DB; no external input
    FRec.Add(LabFwdStub, FwdStubs = '1', 'stub rows=' + FwdStubs);
    var FwdTie: string:= TH12.Scalar(Db, 'SELECT CASE WHEN ' + StubTerm + ' THEN ''STUB'' ELSE ''BODY'' END FROM symbols WHERE qualified_name=''OrdKit.TFwd'' ORDER BY file_id, start_line, id LIMIT 1');
    FRec.Add(LabFwdTie, FwdTie = 'STUB', 'tie-breakers-alone first row=' + FwdTie);
    var FwdBody: string:= TH12.Scalar(Db, 'SELECT start_line FROM symbols WHERE qualified_name=''OrdKit.TFwd'' AND NOT (' + StubTerm + ')');  // dl:ok sql-injection-concat@a79f -- REVIEWED 2026-12-09 DTEST4F: fixed probe SQL on a scratch DB; no external input
    var FwdStub: string:= TH12.Scalar(Db, 'SELECT start_line FROM symbols WHERE qualified_name=''OrdKit.TFwd'' AND ' + StubTerm);  // dl:ok sql-injection-concat@cd6e -- REVIEWED 2026-12-09 DTEST4F: fixed probe SQL on a scratch DB; no external input
    var FwdHover: string:= HoverDefLine(Exe, Db, 'OrdKit.TFwd', Root);
    FRec.Add(LabFwdHover, SameText(FwdHover, FwdBody), 'def_line=' + FwdHover + ' want=' + FwdBody + ' (the stub is at line ' + FwdStub + ')');

    var OvRows: string:= TH12.Scalar(Db, 'SELECT COUNT(*) FROM symbols WHERE qualified_name=''OrdKit.TOv.Go''');
    FRec.Add(LabOvRows, OvRows = '2', 'rows=' + OvRows);
    var OvImpl: string:= TH12.Scalar(Db, 'SELECT COUNT(*) FROM symbols WHERE qualified_name=''OrdKit.TOv.Go'' AND ' + ImplSpan);  // dl:ok sql-injection-concat@090b -- REVIEWED 2026-12-09 DTEST4F: fixed probe SQL on a scratch DB; no external input
    FRec.Add(LabOvImpl, OvImpl = '1', 'rows with an impl span=' + OvImpl);
    var OvTie: string:= TH12.Scalar(Db, 'SELECT CASE WHEN ' + ImplSpan + ' THEN ''IMPL'' ELSE ''ABSTRACT'' END FROM symbols WHERE qualified_name=''OrdKit.TOv.Go'' ORDER BY file_id, start_line, id LIMIT 1');
    FRec.Add(LabOvTie, OvTie = 'ABSTRACT', 'tie-breakers-alone first row=' + OvTie);
    var OvImplLine: string:= TH12.Scalar(Db, 'SELECT start_line FROM symbols WHERE qualified_name=''OrdKit.TOv.Go'' AND ' + ImplSpan);  // dl:ok sql-injection-concat@bf51 -- REVIEWED 2026-12-09 DTEST4F: fixed probe SQL on a scratch DB; no external input
    var OvAbsLine: string:= TH12.Scalar(Db, 'SELECT start_line FROM symbols WHERE qualified_name=''OrdKit.TOv.Go'' AND (impl_start_line IS NULL OR impl_start_line<=0)');
    var OvHover: string:= HoverDefLine(Exe, Db, 'OrdKit.TOv.Go', Root);
    FRec.Add(LabOvHover, SameText(OvHover, OvImplLine), 'def_line=' + OvHover + ' want=' + OvImplLine + ' (the abstract one is at line ' + OvAbsLine + ')');

    var OtherRows: string:= TH12.Scalar(Db, 'SELECT COUNT(*) FROM symbols WHERE qualified_name=''OrdKit.TOther''');
    FRec.Add(LabOtherRows, OtherRows = '1', 'rows=' + OtherRows);
    var OtherLine: string:= TH12.Scalar(Db, 'SELECT start_line FROM symbols WHERE qualified_name=''OrdKit.TOther''');
    var OtherHover: string:= HoverDefLine(Exe, Db, 'OrdKit.TOther', Root);
    FRec.Add(LabOtherHover, SameText(OtherHover, OtherLine), 'def_line=' + OtherHover + ' want=' + OtherLine);

    var Again: string:= HoverDefLine(Exe, Db, 'OrdKit.TFwd', Root) + '/' + HoverDefLine(Exe, Db, 'OrdKit.TOv.Go', Root);
    FRec.Add(LabSmoke, SameText(Again, FwdHover + '/' + OvHover), 'second run=' + Again + ' first run=' + FwdHover + '/' + OvHover);
  finally
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLT4fs13QnameRowOrderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13QnameRowOrderTest.T1QnameRowOrderCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1QnameRowOrderCheck', [LabIndex, LabFwdRows, LabFwdStub, LabFwdTie, LabFwdHover, LabOvRows, LabOvImpl, LabOvTie, LabOvHover, LabOtherRows, LabOtherHover, LabSmoke]);
  TDUnitX.RegisterTestFixture(TDLT4fs13QnameRowOrderTest);

end.
