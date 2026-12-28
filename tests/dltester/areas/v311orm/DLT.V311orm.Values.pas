unit DLT.V311orm.Values;

/// <summary>2.11 lane ORM311: generated units compile, and the stream of a row, its component stream and Save / Load return every value.</summary>
/// <remarks>The programs of the fixture folder run on a private embedded Firebird 4. Category v311orm.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Values and names at their borders.</summary>
  [TestFixture]
  [Category('v311orm')]
  TDLV311OrmValues = class
  strict private
    class procedure RunProgram(const pProgram, pScript, pSaveForm: string);
  public
    /// <summary>The largest and smallest numbers of every type, dates from year 1 to 9999, time zones, long and empty texts, letters outside
    /// the code page, BLOBs up to 5 MB. A value the column cannot hold is refused, and the connection works on.</summary>
    /// <param name="pSaveForm">The form of the save parameters; the legacy one with the routine a project names for a time stamp without a value.
    /// </param>
    [Test]
    [TestCase('legacy', 'legacy')]
    [TestCase('current', 'current')]
    procedure BordersAreKept(const pSaveForm: string);
    /// <summary>Tables and columns with reserved words, blanks and 63 characters as names, a computed column, keys of every type, a table
    /// without a key, letters of two other alphabets as keys.</summary>
    /// <param name="pSaveForm">As in BordersAreKept.</param>
    [Test]
    [TestCase('legacy', 'legacy')]
    [TestCase('current', 'current')]
    procedure NamesAndKeysWork(const pSaveForm: string);
  end;

implementation

uses
  DLT.V270ormbin27.Common, DLT.V311orm.Common;

const
  REPO = 'v.dlrepo';
  UNITS = 'orm';
  BIND_UNIT = 'uBindStamp';

class procedure TDLV311OrmValues.RunProgram(const pProgram, pScript, pSaveForm: string);
var
  Rig: TOrmRig;
begin
  Rig:= TOrmRig.Create('v311values');
  try
    Rig.NewRepository(REPO, pScript);
    Rig.Generate(REPO, UNITS);
    if pSaveForm = 'legacy' then
    begin
      Rig.Fx.Put(UNITS + '\' + BIND_UNIT + '.pas', Rig.Fx.Text(BIND_UNIT + '.pas'));
      Rig.Verb(REPO, ['update-orm', '--code-dir', Rig.Fx.P(UNITS), '--server-dir', Rig.Fx.P(UNITS), '--save-form', pSaveForm, '--timestamp-bind',
        BIND_UNIT + '.BindTimeStamp', '--no-backup', '--no-manifest', '--apply']);
      Assert.Contains(Rig.Fx.Text(UNITS + (if pProgram = 'Borders' then '\uNUMS_SERVER.PAS' else '\uLINKS_SERVER.PAS')), '.AsFloat:=', 'the legacy form is there');
    end;
    Assert.AreEqual('', Copy(CompileProgram(Rig.Fx, WIN64_BITS, pProgram, Rig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
    Assert.Contains(StartOnFirebird(Rig.Fx, 'out', pProgram, pScript), 'ALL OK');
  finally
    Rig.Free;
  end;
end;

procedure TDLV311OrmValues.BordersAreKept(const pSaveForm: string);
begin
  RunProgram('Borders', 'borders.sql', pSaveForm);
end;

procedure TDLV311OrmValues.NamesAndKeysWork(const pSaveForm: string);
begin
  RunProgram('Names', 'names.sql', pSaveForm);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311OrmValues);

end.
