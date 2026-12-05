unit DLT.T3s3.X6T0;

/// <summary>Twin of run_v163_X6_t0.ps1. 1.63 EXT163-PREP T0 of LOOKUP-SPEC rows X6-4 / X6-5 / X6-6: CreateForm literal args in a .dpr (class + variable, in order), the empty literal '' as a lit_kind 'string' row, and the new call_arg_counts table (one row per 'call' ref, also with no literal argument; every one of the 13 call refs of the fixture has its row).</summary>
/// <remarks>Same 8 checks as the runner (X6-4 index exit + order, X6-6, X6-5 table / counts / negative / positive control / every call ref -> 8 tests). Fixtures tests\fixtures\v163\x64-dpr-createform, x66-empty-literal and x65-argcount are copied into scratch folders and indexed by a SPAWNED engine; every answer comes from `sql --json`. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X6_t0.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3X6T0Test = class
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
    procedure T1X6T0Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s3.Common,
  DLT.TwinKit;



procedure TDLT3s3X6T0Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3x6t0');
  try
    var I: TT3Idx:= TT3s3.Idx(Fx, 'tests\fixtures\v163\x64-dpr-createform', 'x64');
    FRec.Add('X6-4 index exit 0', I.Rc = 0, 'rc=' + IntToStr(I.Rc));
    var R: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT c.call_line AS ln, c.arg_index AS ai, c.lit_kind AS k, c.value AS v FROM call_literal_args c JOIN files f ON f.id = c.file_id ' +
      'WHERE c.callee_name = ''CreateForm'' AND f.path LIKE ''%.dpr'' ORDER BY c.call_line, c.arg_index');
    var Got: string:= TT3s3.Cols(R, ['v', 'k'], '/', ',');
    FRec.Add('X6-4 three CreateForm calls, class + variable, in .dpr order', SameText(Got, 'TMainForm64/ident,MainForm64/ident,TData64/ident,Data64/ident,TOther64/ident,Other64/ident'), 'got=' + Got);

    I:= TT3s3.Idx(Fx, 'tests\fixtures\v163\x66-empty-literal', 'x66');
    R:= TT3s3.Q(Fx, I.Db, 'SELECT call_line AS ln, callee_name AS cn, arg_index AS ai, value AS v, lit_kind AS k FROM call_literal_args WHERE lit_kind = ''string'' ORDER BY call_line, arg_index');
    Got:= '';
    for var N: Integer:= 0 to R.Count - 1 do
      Got:= Got + (if N = 0 then '' else ',') + R.Cell(N, 'cn') + '@' + R.Cell(N, 'ln') + '[' + R.Cell(N, 'ai') + ']=''' + R.Cell(N, 'v') + '''';
    FRec.Add('X6-6 Locate('''') + Open('''') + Open(''nonempty'')', SameText(Got, 'Locate@27[0]='''',Open@28[0]='''',Open@29[0]=''nonempty'''), 'got=' + Got);

    I:= TT3s3.Idx(Fx, 'tests\fixtures\v163\x65-argcount', 'x65');
    var Ok: Boolean;
    R:= TT3s3.Q(Fx, I.Db, 'SELECT a.call_line AS ln, a.call_col AS col, a.arg_count AS n, a.has_parens AS p, r.name_text AS nm FROM call_arg_counts a JOIN refs r ON r.file_id = a.file_id ' +
      'AND r.start_line = a.call_line AND r.start_col = a.call_col AND r.kind = ''call'' WHERE a.call_line BETWEEN 30 AND 35 ORDER BY a.call_line, a.call_col', Ok);
    FRec.Add('X6-5 call_arg_counts table answers', Ok, 'query failed = table missing (1.61)');
    Got:= '';
    for var N: Integer:= 0 to R.Count - 1 do
      Got:= Got + (if N = 0 then '' else ',') + R.Cell(N, 'nm') + '@' + R.Cell(N, 'ln') + ':' + R.Cell(N, 'n') + '/' + R.Cell(N, 'p');
    FRec.Add('X6-5 counts per call', SameText(Got, 'Open@30:1/1,Open@31:1/1,Pick@31:1/1,Open@32:0/0,Open@33:1/1,Open@34:1/1,Open@35:0/1'), 'got=' + Got);
    var Orphan: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT COUNT(*) AS n FROM call_arg_counts a WHERE NOT EXISTS (SELECT 1 FROM refs r WHERE r.file_id = a.file_id AND r.start_line = a.call_line ' +
      'AND r.start_col = a.call_col AND r.kind = ''call'')', Ok);
    FRec.Add('X6-5 negative: every row joins a call ref', Ok and (Orphan.Cell(0, 'n') = '0'), 'n=' + (if Ok then Orphan.Cell(0, 'n') else 'query failed'));
    var Pc: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT c.arg_count AS lit, a.arg_count AS cnt FROM call_literal_args c JOIN call_arg_counts a ON a.file_id = c.file_id AND a.call_line = c.call_line ' +
      'AND a.call_col = c.call_col WHERE c.call_line = 34', Ok);
    FRec.Add('X6-5 positive control: agrees with call_literal_args.arg_count', Ok and (Pc.Count = 1) and (Pc.Cell(0, 'lit') = Pc.Cell(0, 'cnt')), '');
    var Cr: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT COUNT(*) AS n, SUM(CASE WHEN EXISTS (SELECT 1 FROM call_arg_counts a WHERE a.file_id = r.file_id AND a.call_line = r.start_line ' +
      'AND a.call_col = r.start_col) THEN 0 ELSE 1 END) AS miss FROM refs r WHERE r.kind = ''call''', Ok);
    FRec.Add('X6-5 every call ref has its call_arg_counts row (call ref emitted last)', Ok and (Cr.Cell(0, 'n') = '13') and (Cr.Cell(0, 'miss') = '0'),
      'calls=' + (if Ok then Cr.Cell(0, 'n') else 'query failed') + ' missing=' + (if Ok then Cr.Cell(0, 'miss') else ''));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3X6T0Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3X6T0Test.T1X6T0Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X6T0Check', ['X6-4 index exit 0', 'X6-4 three CreateForm calls, class + variable, in .dpr order',
    'X6-6 Locate('''') + Open('''') + Open(''nonempty'')', 'X6-5 call_arg_counts table answers', 'X6-5 counts per call',
    'X6-5 negative: every row joins a call ref', 'X6-5 positive control: agrees with call_literal_args.arg_count',
    'X6-5 every call ref has its call_arg_counts row (call ref emitted last)']);
  TDUnitX.RegisterTestFixture(TDLT3s3X6T0Test);

end.