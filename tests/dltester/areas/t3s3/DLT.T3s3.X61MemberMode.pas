unit DLT.T3s3.X61MemberMode;

/// <summary>Twin of run_v163_X61_member_mode.ps1. 1.63 EXT163-FACTS row X6-1 (CONTRACTS-163 C1, option A): the nullable column refs.access_mode on every 'member-access' ref, written by the PARSER, so a LIBRARY member (TFDQuery.Filtered, no member symbol) has a mode (read / write / readwrite / var); project members keep access_mode = member_accesses.mode; a non-member ref carries NULL.</summary>
/// <remarks>Same 9 checks as the runner (pin 32, column answers, library lines 28 30 33 34, project controls 35 and 37, negative NULL -> 9 tests). Fixture tests\fixtures\v163\x61-member-mode is copied into a scratch folder and indexed by a SPAWNED engine; the refs come from `sql --json`. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X61_member_mode.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3X61MemberModeTest = class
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
    procedure T1X61MemberModeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s3.Common,
  DLT.TwinKit;

const
  WantMode: array[0..3] of string = ('read', 'write', 'readwrite', 'var');
  WantLine: array[0..3] of Integer = (28, 30, 33, 34);

procedure TDLT3s3X61MemberModeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3x61membermode');
  try
    var I: TT3Idx:= TT3s3.Idx(Fx, 'tests\fixtures\v163\x61-member-mode', 'x61');
    var Pin: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT kind AS k FROM refs WHERE start_line = 32 AND name_text = ''Filtered''');
    FRec.Add('pin 32 with-target is a write ref', Pin.Has(['k', 'write']), '');
    var Ok: Boolean;
    var R: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT r.start_line AS ln, r.receiver_text AS rc, r.access_mode AS am, m.mode AS mm FROM refs r LEFT JOIN member_accesses m ON m.ref_id = r.id ' +
      'WHERE r.kind = ''member-access'' AND r.start_line BETWEEN 28 AND 39', Ok);
    FRec.Add('X6-1 refs.access_mode answers', Ok, 'query failed = column missing (1.61)');
    for var K: Integer:= 0 to 3 do  // dl:ok magic-literal@f198 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    begin
      var At: TArray<Integer>:= R.Idx(['ln', IntToStr(WantLine[K])]);
      FRec.Add('X6-1 library member line ' + IntToStr(WantLine[K]) + ' = ' + WantMode[K], (Length(At) = 1) and SameText(R.Cell(At[0], 'am'), WantMode[K]),
        'got=' + (if Length(At) = 1 then R.Cell(At[0], 'am') else 'no row'));
    end;
    for var Ln: Integer in [35, 37] do  // dl:ok large-magic-number@c242, magic-literal@c242 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    begin
      var At: TArray<Integer>:= R.Idx(['ln', IntToStr(Ln)]);
      FRec.Add('positive control project member line ' + IntToStr(Ln) + ' access_mode = member_accesses.mode',
        (Length(At) = 1) and (R.Cell(At[0], 'mm') <> '') and SameText(R.Cell(At[0], 'am'), R.Cell(At[0], 'mm')),
        'got=' + (if Length(At) = 1 then R.Cell(At[0], 'am') + '/' + R.Cell(At[0], 'mm') else 'no row'));
    end;
    var N: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT COUNT(*) AS n FROM refs WHERE kind <> ''member-access'' AND access_mode IS NOT NULL', Ok);
    FRec.Add('negative: non-member refs carry NULL', Ok and (N.Cell(0, 'n') = '0'), 'n=' + (if Ok then N.Cell(0, 'n') else 'query failed'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3X61MemberModeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3X61MemberModeTest.T1X61MemberModeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X61MemberModeCheck', ['pin 32 with-target is a write ref', 'X6-1 refs.access_mode answers', 'X6-1 library member line 28 = read',
    'X6-1 library member line 30 = write', 'X6-1 library member line 33 = readwrite', 'X6-1 library member line 34 = var',
    'positive control project member line 35 access_mode = member_accesses.mode',
    'positive control project member line 37 access_mode = member_accesses.mode', 'negative: non-member refs carry NULL']);
  TDUnitX.RegisterTestFixture(TDLT3s3X61MemberModeTest);

end.