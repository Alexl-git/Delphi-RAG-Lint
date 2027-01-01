unit DLT.V311orm.Copies;

/// <summary>2.11 lane ORM311: Assign and AssignTo of a generated row class give the other object every value, also in a unit TableTools wrote.</summary>
/// <remarks>TableTools wrote `with Source as T do fX:= X;`, which copies the source onto itself. Category v311orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>One table with every kind of column, among them a name with a dollar sign.</summary>
  [TestFixture]
  [Category('v311orm')]
  TDLV311OrmCopies = class
  strict private
    FRig: TOrmRig;
    procedure MakeOld;
    function RunCopies: string;
  public
    /// <summary>A repository and the units of today.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>gen-orm writes the right form: values and NULL, in all three ways to copy.</summary>
    [Test]
    procedure NewUnitCopies;
    /// <summary>Positive control: the program sees that the old form copies nothing.</summary>
    [Test]
    procedure ControlOldFormCopiesNothing;
    /// <summary>update-orm writes the right form into an old unit and refuses nothing.</summary>
    [Test]
    procedure UpdateRepairsOldUnit;
    /// <summary>With hand code in the regions the old form stays, and the output says what that means.</summary>
    [Test]
    procedure KeptOldFormIsNamed;
    /// <summary>An old unit update-orm does not change is named once, with the reason: a copy, a class without a table. For the units of tables that
    /// --table leaves out there is one line, which says so; without --table there is none.</summary>
    [Test]
    procedure OtherOldUnitsAreNamed;
    /// <summary>--table with the name the units have, FIB_THINGS for FIB$THINGS, names the table that is meant.</summary>
    [Test]
    procedure TableByTheNameOfItsUnit;
  end;

implementation

uses
  System.SysUtils, System.RegularExpressions, DLT.V270ormbin27.Common;

const
  REPO = 'c.dlrepo';
  UNITS = 'orm';
  SCRIPT = 'copies.sql';
  PROGRAM_NAME = 'Copies';
  CLASS_UNIT = UNITS + '\uALLKINDS.PAS';
  ALL_OK = 'ALL OK';
  SELF_COPY = 'copies the object onto itself';
  HAND_LINE = '      DoSomethingByHand;';
  EXIT_WRONG_TABLE = 1;

procedure TDLV311OrmCopies.Setup;
begin
  FRig:= TOrmRig.Create('v311copies');
  FRig.NewRepository(REPO, SCRIPT);
  FRig.Generate(REPO, UNITS);
end;

procedure TDLV311OrmCopies.TearDown;
begin
  FreeAndNil(FRig);
end;

{ regions 4 and 6 and the head of their methods as TableTools wrote them }
procedure TDLV311OrmCopies.MakeOld;
begin
  var Text: string:= FRig.Fx.Text(CLASS_UNIT);
  for var Param: string in ['pSource', 'pDest'] do
  begin
    var Region: string:= if Param = 'pSource' then '4' else '6';
    var Head: string:= Format('  if %s is not TmcALLKINDS then'#13#10'    inherited'#13#10'  else'#13#10'  begin', [Param]);
    Assert.Contains(Text, Head);
    Text:= Text.Replace(Head, Format('  if not (%0:s is TmcALLKINDS) then inherited'#13#10'  else'#13#10'    with %0:s as TmcALLKINDS do'#13#10'    begin', [Param]));
    var Body: TMatch:= TRegEx.Match(Text, Format('(?s)\{\$REGION ''DB-RAD %0:s hash=\w+''\}\r\n(.*?)\{\$ENDREGION ''DB-RAD %0:s''\}', [Region]));
    Assert.IsTrue(Body.Success, 'region ' + Region);
    var Lines: string:= '';
    for var Column: TMatch in TRegEx.Matches(Body.Value, '(?m)Self\.f(\w+)(?:\s*:=|\s*;|\) and|\) then)') do
      if not Lines.Contains('f' + Column.Groups[1].Value + ':') and not Lines.Contains('f' + Column.Groups[1].Value + ';') then
        Lines:= Lines + Format(if Region = '4' then '      f%0:s:= %0:s;'#13#10 else '      %0:s:= f%0:s;'#13#10, [Column.Groups[1].Value]);
    Text:= Text.Replace(Body.Value, Format('{$REGION ''DB-RAD %0:s''}'#13#10'%1:s{$ENDREGION ''DB-RAD %0:s''}', [Region, Lines]));
  end;
  FRig.Fx.Put(CLASS_UNIT, Text);
end;

function TDLV311OrmCopies.RunCopies: string;
begin
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, PROGRAM_NAME, FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
  Result:= StartProgram(FRig.Fx, 'out', PROGRAM_NAME, []);
end;

procedure TDLV311OrmCopies.NewUnitCopies;
begin
  Assert.Contains(RunCopies, ALL_OK);
end;

procedure TDLV311OrmCopies.ControlOldFormCopiesNothing;
begin
  MakeOld;
  var Output: string:= RunCopies;
  for var Way: string in ['Assign values', 'Assign NULL', 'AssignTo values', 'AssignTo NULL'] do
    Assert.IsTrue(TRegEx.IsMatch(Output, 'FAILED ' + Way + ':(?: f\w+){21}'), Way + ': ' + Output);
  Assert.DoesNotContain(Output, 'Assign(Imc)');
end;

procedure TDLV311OrmCopies.UpdateRepairsOldUnit;
begin
  MakeOld;
  var Output: string:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--no-manifest', '--no-backup', '--apply']).Both;
  Assert.DoesNotContain(Output, 'REFUSED');
  Assert.DoesNotContain(Output, SELF_COPY);
  Assert.Contains(RunCopies, ALL_OK);
end;

procedure TDLV311OrmCopies.KeptOldFormIsNamed;
const
  EXIT_REGIONS_KEPT = 4;
begin
  MakeOld;
  var Text: string:= FRig.Fx.Text(CLASS_UNIT);
  for var Region: string in ['4', '6'] do
    Text:= Text.Replace('{$REGION ''DB-RAD ' + Region + '''}', '{$REGION ''DB-RAD ' + Region + '''}'#13#10 + HAND_LINE);
  FRig.Fx.Put(CLASS_UNIT, Text);
  var Output: string:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--no-manifest', '--no-backup', '--apply'], EXIT_REGIONS_KEPT).Both;
  Assert.Contains(Output, 'TmcALLKINDS.Assign ' + SELF_COPY);
  Assert.Contains(Output, 'TmcALLKINDS.AssignTo ' + SELF_COPY);
  Assert.AreEqual(2, TRegEx.Matches(FRig.Fx.Text(CLASS_UNIT), HAND_LINE.Trim).Count);
end;

procedure TDLV311OrmCopies.OtherOldUnitsAreNamed;
const
  MARK = 'the object is copied onto itself';
  LEFT_OUT = '--table leaves the table of ';
begin
  MakeOld;
  var Old: string:= FRig.Fx.Text(CLASS_UNIT);
  FRig.Fx.Put(UNITS + '\uALLKINDS - Copy.PAS', Old);
  FRig.Fx.Put(UNITS + '\uNO_TABLE.PAS', Old.Replace('ALLKINDS', 'NO_TABLE'));
  FRig.Fx.Put(UNITS + '\uOTHER.PAS', Old.Replace('ALLKINDS', 'OTHER'));
  var Output: string:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--table', 'ALLKINDS', '--no-manifest', '--no-backup', '--apply']).Both;
  Assert.AreEqual(2, TRegEx.Matches(Output, MARK).Count, Output);
  Assert.IsTrue(TRegEx.IsMatch(Output, 'uALLKINDS - Copy\.PAS\(\d+\): TmcALLKINDS\.Assign and TmcALLKINDS\.AssignTo: ' + MARK + '.*it looks like a copy'), Output);
  Assert.IsTrue(TRegEx.IsMatch(Output, 'uNO_TABLE\.PAS\(\d+\): .*' + MARK + '.*the repository has no table NO_TABLE'), Output);
  Assert.AreEqual(Old, FRig.Fx.Text(UNITS + '\uALLKINDS - Copy.PAS'));
  Assert.AreEqual(1, TRegEx.Matches(Output, LEFT_OUT).Count, Output);
  Assert.IsTrue(TRegEx.IsMatch(Output, 'skipped .*uOTHER\.PAS\(\d+\): TmcOTHER\.Assign and TmcOTHER\.AssignTo: .*' + LEFT_OUT + 'OTHER out'), Output);
  Output:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--no-manifest']).Both;
  Assert.DoesNotContain(Output, LEFT_OUT, 'control: every table is in the run');
end;

procedure TDLV311OrmCopies.TableByTheNameOfItsUnit;
const
  DOLLAR = 'dollar.dlrepo';
begin
  FRig.NewRepository(DOLLAR, 'dollar.sql');
  Assert.Contains(FRig.Verb(DOLLAR, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--table', 'FIB_THINGS', '--no-manifest'], EXIT_WRONG_TABLE).Both,
    'Table <FIB_THINGS> is not in the repository; <FIB$THINGS> is');
  Assert.DoesNotContain(FRig.Verb(DOLLAR, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--table', 'NOTHING', '--no-manifest'], EXIT_WRONG_TABLE).Both, '$', 'control');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311OrmCopies);

end.