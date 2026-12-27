unit DLT.V300orm.Carry;

/// <summary>2.10: a domain binding in the unit of a column that has another property name now is not lost; repo ddl names the none
/// record whose parent has none.</summary>
/// <remarks>Category v300orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Process, DLT.V260ormbind26.Common;

type
  /// <summary>What a run must not lose without a word.</summary>
  [TestFixture]
  [Category('v300orm')]
  TDLV300OrmCarry = class
  strict private
    class function MadeBy28(const pRig: TBindRig; const pSet: string): string;
  public
    /// <summary>A unit of 2.8 has the property MODIFIED (MODIFIED_2 since 2.9) with a converted type, and nothing names the binding:
    /// update-orm leaves the units as they are, names the column and the option, and ends with exit code 5. With the option the
    /// property gets its new name and keeps its type.</summary>
    [Test] procedure ConvertedColumnOfRenamedProperty;
    /// <summary>The same for a routine of one's own that region 3 or region 9 calls for that column.</summary>
    [Test] procedure RoutinesOfRenamedProperty;
    /// <summary>repo ddl: one warning per foreign key of a none record whose parent has no none record, and their number in --json.
    /// Control: none with the records of both parents.</summary>
    [Test] procedure NoneRecordWithoutParent;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, DLT.Paths;

const
  AREA = 'v300orm';
  EXIT_SET_NOT_WRITTEN = 5;
  SPAN_BIND = 'D_SPAN:type=System.TimeSpan.TTimeSpan;read=uBindFx.DaysToSpan;write=uBindFx.SpanToDays;same=uBindFx.SameSpan';
  UNITS: array [0 .. 2] of string = ('\orm\iLATER.PAS', '\orm\uLATER.PAS', '\srv\uLATER_SERVER.PAS');
  DIR = 'u28';

{ the units drag-lint 2.8.0 wrote for span.sql with the binding pSet; returns the text of all }
class function TDLV300OrmCarry.MadeBy28(const pRig: TBindRig; const pSet: string): string;
begin
  Result:= '';
  for var Name: string in UNITS do
  begin
    TDirectory.CreateDirectory(TPath.GetDirectoryName(pRig.P(DIR + Name)));
    TFile.Copy(TDLPaths.Repo(BIND_AREAS + AREA + '\fixture\' + pSet + '.' + TPath.GetFileNameWithoutExtension(Name) + '-2.8.txt'), pRig.P(DIR + Name));
    Result:= Result + pRig.Text(DIR + Name);
  end;
  Assert.IsFalse(Result.Contains('MODIFIED_2'), 'premise: the property has the name of 2.8');
end;
procedure TDLV300OrmCarry.ConvertedColumnOfRenamedProperty;
begin
  var Rig: TBindRig:= TBindRig.Create('v300ormspan', AREA, 'span.sql');
  try
    var Before: string:= MadeBy28(Rig, 'span');
    var R: TDLProcResult:= Rig.Update(DIR, ['--apply']);
    var After: string:= '';
    for var Name: string in UNITS do
      After:= After + Rig.Text(DIR + Name);
    Assert.AreEqual(Before, After, False, 'the units are left as they are');
    Assert.AreEqual(EXIT_SET_NOT_WRITTEN, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    Assert.IsTrue(R.Both.Contains('column MODIFIED is TTimeSpan') and R.Both.Contains('--domain-bind "D_SPAN:'), Copy(R.Both, 1, MSG_LEN));
    R:= Rig.Update(DIR, [OPT_BIND, SPAN_BIND, '--apply']);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    Assert.IsTrue(TRegEx.IsMatch(Rig.Text(DIR + UNITS[1]), 'property MODIFIED_2 *: TTimeSpan '), 'the new name, the same type');
  finally
    Rig.Free;
  end;
end;

procedure TDLV300OrmCarry.RoutinesOfRenamedProperty;
begin
  for var Bind: string in ['reset=ResetSpan', 'save=SaveSpan'] do
  begin
    var Rig: TBindRig:= TBindRig.Create('v300ormroutine', AREA, 'span.sql');
    try
      MadeBy28(Rig, Bind.Split(['='])[0]);
      var R: TDLProcResult:= Rig.Update(DIR, ['--apply']);
      Assert.AreEqual(EXIT_SET_NOT_WRITTEN, R.ExitCode, Bind + ': ' + Copy(R.Both, 1, MSG_LEN));
      Assert.Contains(R.Both, '--domain-bind "D_SPAN:' + Bind.Replace('=', '=<Unit>.'));
    finally
      Rig.Free;
    end;
  end;
end;

procedure TDLV300OrmCarry.NoneRecordWithoutParent;
const
  OPT = '--none-record';
  CITY = 'CITY:ID=0';
begin
  var Rig: TBindRig:= TBindRig.Create('v300ormnone', 'v260ormnone26', 'none.sql');
  try
    var Args: TArray<string>:= ['--output', Rig.P('ddl'), OPT, CITY];
    var R: TDLProcResult:= Rig.Verb('ddl', Args);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    for var Parent: string in ['COUNTRY', 'MEASURE'] do
      Assert.Contains(R.StdErr, 'WARNING: the none record of CITY points to ' + Parent + ' through the foreign key FK_CITY_' + Parent);
    Assert.Contains(Rig.Verb('ddl', Args + ['--json']).StdOut, '"none_record_gaps": 2');
    R:= Rig.Verb('ddl', Args + [OPT, 'COUNTRY:ID=0;NAME=''N/A''', OPT, 'MEASURE:CODE=''N/A''']);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    Assert.IsFalse(R.Both.Contains('WARNING'), Copy(R.Both, 1, MSG_LEN));
  finally
    Rig.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300OrmCarry);

end.