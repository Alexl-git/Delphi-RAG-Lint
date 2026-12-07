unit DLT.T4bs5.V156B14;

/// <summary>Twin of run_v156_B14.ps1 (1.56 EXT-B3 B14 field lineage facts: ds_field_accesses / loop_facts / data_flows dsfield rows of tests\fixtures\b14 through sql --json (T1..T12, T16)).</summary>
/// <remarks>Wrapper twin: the subject is a PowerShell tool / graph pipeline, so the twin runs the runner script in a pwsh child (TDLProcess, -Exe = the lane engine) and records each PASS / FAIL line as one check (60 checks, one test each; ids are the check names of the runner). A SKIP line records nothing. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_B14.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5V156B14Test = class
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
    procedure T1V156B14Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs5.Common;

procedure TDLT4bs5V156B14Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5v156b14');
  try
    var R: TDLProcResult:= TT5.Pwsh(Fx, 'tests\autotest\run_v156_B14.ps1', ['-Exe', TT3.Exe]);
    TT5.RecordChecks(FRec, R.Both, '^.*?(?=\s{2,}|$)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5V156B14Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5V156B14Test.T1V156B14Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V156B14Check', [
    'fixture markers found (fixture input)', 'index exits 0', 'data_flows has rows at all (POSITIVE CONTROL for every negative below)',
    'ds_field_accesses has rows', 'loop_facts has rows', 'T1 two read rows at the product line',
    'T1 QTY: byname, literal, AsFloat, dataset qryO, root other', 'T1 PRICE: byname, literal, AsFloat',
    'T2 write row: shape accessor, field_text tblMTOTAL, name_kind component',
    'T2 flow rows at the SAME position are of kind write (the walk''s own row), never dsfield', 'T2 dsfield source QTY, via local, class float',
    'T2 dsfield source PRICE, via local', 'T2 the dsfield source sits at the read row''s position', 'T3 write row: byname NOTE on tblM, AsString',
    'T3 flow: dst dsfield NOTE / tblM <- src dsfield NAME, direct', 'T3 no write-kind row at that site (never both kinds)',
    'T3 rhs range starts at the right side', 'T4 write row: values FLAG, no accessor, rhs range 4 wide (True)',
    'T4 no flow row at that position (positive control: T3 has one)',
    'T5 write row: field_name empty, name_text vName, name_kind expr (a local variable)', 'T5 flow row: dsfield with an empty dst_name',
    'T6 FTbl.FieldByName(''X'') write: root_kind field', 'T6 exactly one destination kind, with a dsfield source A from parameter 0',
    'T8 pSrc.FieldByName(''A'') read: root_kind param, root_index 0', 'T7 vT[''Y''] write: shape default, root_kind local',
    'T7 exactly one destination kind (dsfield), with a dsfield source X', 'find: bare qryO.FindField(''QTY'') is a read row, shape find, no accessor',
    'accessor read on a local (vF.AsFloat): row with root_kind local',
    'the field object read by name reaches the write through the local (dsfield QTY, via local)',
    'index: tblM.Fields[0] write and qryC.Fields[1] read, name_kind index', 'Clear on a by-name field: write, accessor Clear, no rhs range',
    'exactly one row for the Clear site (the core is not reported a second time)', 'Assign: write, shape accessor, rhs range = the argument',
    'FieldValues read and default-property read', 'accessor READ rows: the private field and the parameter, NOT the form component',
    'accessor read on a parameter gives a dsfield source (index 0); on the private field the walk''s own ref at the same position',
    'a string local carries the dsfield sources NAME and CITY to a by-name write', 'T9 Sum: one while loop, whole statement range, no parent',
    'T9 condition range lies on the while line, after the keyword',
    'T9 the write after the loop has a dsfield source AMOUNT inside the loop range, via local', 'T9 for loop (positive control for the kind column)',
    'T9 for-in + nested repeat: parent = the for-in''s ordinal; until condition range', 'T9 ordinals are 0..n-1 in file order',
    'T10 write row: root_kind with, with_ctx tblM, TOTAL, dataset_text empty', 'T10 the read row keeps dataset_text qryO and carries the with context',
    'T11 6b: dsfield row with source QTY, cond 1', 'T11 6b: the parameter in the right side is a param source',
    'T10 two with entities: innermost first', 'T10 accessor read inside with: row emitted (private field)',
    'T11 every flow row whose destination lies in a with body is a dsfield row with cond 1', 'T12 Fill: write row root_kind param, root_index 0',
    'T12 flow: dst dsfield, dst_index 0 <- src param 1', 'T12 caller: argument 1 has a dsfield source RATE; argument 0 has a row too',
    'Plain (no dataset code): no access row, no dsfield flow (positive control: Direct has both)', 'access ordinals are 0..n-1 in file order',
    'no two access rows share a position and mode', 'never a write row and a dsfield row at one position (there are rows of both kinds)',
    'T16 reindex exits 0, the new write is there', 'T16 one more access row than before, ordinals still 0..n-1', 'T16 counts equal a fresh index']);
  TDUnitX.RegisterTestFixture(TDLT4bs5V156B14Test);

end.