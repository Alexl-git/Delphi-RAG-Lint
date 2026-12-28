unit DLT.V171updateorm.SetColumn;

/// <summary>Region 3 (Initialize) of a column whose enumeration type is a SET: Low(TSomeSet) does not compile (E2008), the
/// type's own FromByte(0) does and is the empty set.</summary>
/// <remarks>A repository with one table is built from `repo init` + `repo backup` + edited backup text + `repo restore`; the
/// engine is spawned.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The default of a set column and, as control, of a plain enumeration column.</summary>
  [TestFixture]
  [Category('v171updateorm')]
  TDLV171UpdateOrmSetColumn = class
  strict private
    FUnit, FUpdate: string;
  public
    /// <summary>Builds the repository and generates the unit of its one table.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The set column starts at T.FromByte(0).</summary>
    [Test] procedure SetColumnStartsEmpty;
    /// <summary>BinRead (region 19) reads a set through FromByte: ReadEnumByte raises on a type that is no enumeration.</summary>
    [Test] procedure BinReadOfASetUsesFromByte;
    /// <summary>Control: BinRead of the enumeration column keeps the range-checked reader.</summary>
    [Test] procedure ControlBinReadOfAnEnumIsRangeChecked;
    /// <summary>update-orm that creates the stream helper unit tells the user to add it to the project.</summary>
    [Test] procedure UpdateOrmNamesTheNewUnitForTheProject;
    /// <summary>Control: the enumeration column still starts at Low(T).</summary>
    [Test] procedure ControlEnumColumnStartsAtLow;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T2c4.Common;

const
  TABLE = 'OPTR';
  FIELD_COUNT = 3;

function FieldRow(const pName, pVarType, pAsType, pEnum: string; pPk: Boolean): string;
begin
  Result:= '[DL_FIELDS_INFO ' + TABLE + '|' + pName + ']'#10'VISIBLE=true'#10'TRIGGERED=false'#10'BG_COLOR=false'#10'FG_COLOR=false'#10 +
    'UNIQUE_FLAG=false'#10'FIELD_KIND=1'#10'PRIMARY_KEY=' + (if pPk then 'true' else 'false') +
    #10'CUSTOM_TYPE=false'#10'ISCALCULATED=false'#10'ISLOOKUP=false'#10'ISENUM=' + (if pEnum = '' then 'false' else 'true') + #10 +
    'VAR_TYPE=' + pVarType + #10'FIELD_AS_TYPE=' + pAsType + #10 + (if pEnum = '' then '' else 'ENUMTYPE=' + pEnum + #10) + #10;
end;

procedure TDLV171UpdateOrmSetColumn.SetupFixture;
var
  Fx: TC4Fx;
  Empty, Backup, Text: string;
  R: TDLProcResult;
begin
  Fx:= TC4Fx.Create('v171updateormset');
  try
    Empty:= Fx.P('empty.dlrepo');
    Backup:= Fx.P('empty.txt');
    TT3.Go(Fx, ['repo', 'init', '--repo', Empty]);
    TT3.Go(Fx, ['repo', 'backup', '--repo', Empty, '--output', Backup]);
    Text:= TFile.ReadAllText(Backup, TEncoding.UTF8).Replace(#13#10, #10).Replace('#end DL_FIELDS_INFO 0'#10,
      FieldRow('ID', 'Integer', 'AsInteger', '', True) + FieldRow('KIND', 'Byte', 'AsInteger', 'TStationType', False) +
      FieldRow('ROLES', 'Byte', 'AsInteger', 'TStationTypeSet', False) + '#end DL_FIELDS_INFO ' + FIELD_COUNT.ToString + #10);
    TFile.WriteAllBytes(Fx.P('r.txt'), TEncoding.UTF8.GetBytes(Text));
    R:= TT3.Go(Fx, ['repo', 'restore', '--repo', Fx.P('r.dlrepo'), '--in', Fx.P('r.txt')]);
    Assert.AreEqual(0, Integer(R.ExitCode), R.Both);
    TDirectory.CreateDirectory(Fx.P('orm'));
    R:= TT3.Go(Fx, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', Fx.P('r.dlrepo'), '--code-dir', Fx.P('orm'), '--table', TABLE, '--apply',
      '--no-backup', '--no-manifest']);
    Assert.AreEqual(0, Integer(R.ExitCode), R.Both);
    FUnit:= TFile.ReadAllText(TPath.Combine(Fx.P('orm'), 'u' + TABLE + '.PAS'), TEncoding.ASCII);
    TFile.Delete(TPath.Combine(Fx.P('orm'), 'uMicStreamFields.PAS'));
    R:= TT3.Go(Fx, ['repo', 'update-orm', '--repo', Fx.P('r.dlrepo'), '--code-dir', Fx.P('orm'), '--table', TABLE]);
    Assert.AreEqual(0, Integer(R.ExitCode), R.Both);
    FUpdate:= R.Both;
  finally
    Fx.Free;
  end;
end;

procedure TDLV171UpdateOrmSetColumn.SetColumnStartsEmpty;
begin
  Assert.IsTrue(TRegEx.IsMatch(FUnit, 'fROLES\s*:= TStationTypeSet\.FromByte\(0\);'), FUnit);
  Assert.IsFalse(FUnit.Contains('Low(TStationTypeSet)'), FUnit);
end;

procedure TDLV171UpdateOrmSetColumn.BinReadOfASetUsesFromByte;
begin
  Assert.IsTrue(TRegEx.IsMatch(FUnit, 'fROLES\s*:= TStationTypeSet\.FromByte\(AReader\.ReadByte\);'), FUnit);
end;

procedure TDLV171UpdateOrmSetColumn.ControlBinReadOfAnEnumIsRangeChecked;
begin
  Assert.IsTrue(FUnit.Contains('AReader.ReadEnumByte<TStationType>(''KIND'')'), FUnit);
end;

procedure TDLV171UpdateOrmSetColumn.UpdateOrmNamesTheNewUnitForTheProject;
begin
  Assert.IsTrue(TRegEx.IsMatch(FUpdate, '(?m)^new .*uMicStreamFields\.PAS'), FUpdate);
  Assert.IsTrue(TRegEx.IsMatch(FUpdate, '(?m)^add to project: .*uMicStreamFields\.PAS'), FUpdate);
end;

procedure TDLV171UpdateOrmSetColumn.ControlEnumColumnStartsAtLow;
begin
  Assert.IsTrue(TRegEx.IsMatch(FUnit, 'fKIND\s*:= Low\(TStationType\);'), FUnit);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171UpdateOrmSetColumn);

end.
