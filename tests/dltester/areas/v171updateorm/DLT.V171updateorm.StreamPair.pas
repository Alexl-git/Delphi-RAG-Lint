unit DLT.V171updateorm.StreamPair;

/// <summary>2.18, two faults in regenerated units (ORM3, 1 Jan 2027): a new Writer beside a kept old Reader, and Low(T) as the
/// start value of a column whose type is a number.</summary>
/// <remarks>A repository with one table is built from `repo init` + `repo backup` + edited backup text + `repo restore`; the
/// engine is spawned. A stale region = its marker without a hash and one generated line less: generator output of an older
/// version, which update-orm writes again. A hand region = the same marker and a line no generator writes.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Regions 10 / 11 (Writer / Reader) are kept or written together; number types start at T_None or 0.</summary>
  [TestFixture]
  [Category('v171updateorm')]
  TDLV171UpdateOrmStreamPair = class
  strict private
    FFx: TC4Fx;
    FFresh: string;
    function UnitFile: string;
    function UnitText: string;
    function Update(const pExtra: TArray<string>): TDLProcResult;
    procedure MakeStale(const pId: string);
    procedure MakeHand(const pId: string);
  public
    /// <summary>Builds the repository with its type unit and generates the units of the one table.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Hand code in one region of a pair: the other one, though stale, stays byte for byte and is named.</summary>
    [TestCase('reader', '11,10')]
    [TestCase('writer', '10,11')]
    procedure HandCodeKeepsBoth(const pHand, pStale: string);
    /// <summary>Control: without hand code in the pair the stale region is written again.</summary>
    [TestCase('writer', '10')]
    [TestCase('reader', '11')]
    [TestCase('both binary bodies', '19')]
    procedure ControlStaleAloneIsWritten(const pStale: string);
    /// <summary>Control: hand code in another region (19, BinWrite and BinRead) keeps no stale Writer.</summary>
    [Test] procedure ControlOtherRegionDoesNotCount;
    /// <summary>--overwrite-edited with both ids writes both; naming the kept one alone is enough.</summary>
    [TestCase('both', '10;11')]
    [TestCase('kept one', '11')]
    procedure OverwriteWritesBoth(const pIds: string);
    /// <summary>A pair in which nothing would change is not named beside the hand-edited region.</summary>
    [Test] procedure CurrentPartnerIsNotNamed;
    /// <summary>T = type SmallInt, T = Integer and a subrange with 0 inside start at the constant T_None, without one at 0.</summary>
    [TestCase('with None', 'LEVEL,TLevel_None')]
    [TestCase('alias', 'ALIASED,0')]
    [TestCase('subrange round 0', 'AROUND,0')]
    procedure NumberTypeStart(const pColumn, pValue: string);
    /// <summary>Control: an enumeration, a subrange without 0 and a type that is a number only in a comment start at Low(T).</summary>
    [TestCase('enumeration', 'KIND,TStationType')]
    [TestCase('subrange above 0', 'ABOVE,TAbove')]
    [TestCase('comment', 'REMARK,TRemark')]
    procedure ControlOthersStartAtLow(const pColumn, pType: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common;

const
  TABLE     = 'PAIRED';
  HAND_LINE = '    if fID = 9 then Beep;'#13#10;
  EXIT_KEPT = 4;
  MSG_LEN   = 1500;
  TYPES     = 'unit MSCTYPES;'#13#10'interface'#13#10'type'#13#10'  TStationType = (stNone, stLab);'#13#10'  TLevel = type SmallInt;'#13#10 +
    '  TAliased = Integer;'#13#10'  TAround = -3..3;'#13#10'  TAbove = 1..5;'#13#10'  { TRemark = type SmallInt; }'#13#10'  TRemark = (rmA, rmB);'#13#10'const'#13#10'  TLevel_None: TLevel = -3;'#13#10'  TLevel_S3: TLevel = 0;'#13#10'  { TAround_None = -3; }'#13#10 +
    'implementation'#13#10'end.'#13#10;

function FieldRow(const pName, pVarType, pAsType, pEnum: string; pPk: Boolean): string;
begin
  Result:= '[DL_FIELDS_INFO ' + TABLE + '|' + pName + ']'#10'VISIBLE=true'#10'TRIGGERED=false'#10'BG_COLOR=false'#10'FG_COLOR=false'#10 +
    'UNIQUE_FLAG=false'#10'FIELD_KIND=1'#10'PRIMARY_KEY=' + (if pPk then 'true' else 'false') +
    #10'CUSTOM_TYPE=false'#10'ISCALCULATED=false'#10'ISLOOKUP=false'#10'ISENUM=' + (if pEnum = '' then 'false' else 'true') + #10 +
    'VAR_TYPE=' + pVarType + #10'FIELD_AS_TYPE=' + pAsType + #10 + (if pEnum = '' then '' else 'ENUMTYPE=' + pEnum + #10) + #10;
end;

{ the pattern of a whole region: 1 = the text up to the id in its marker, 2 = hash, 3 = end of the marker line, 4 = body,
  5 = end line }
function RegionPattern(const pId: string): string;
begin
  Result:= '(?s)\A(.*\{\$REGION ''[\w-]+ ' + pId + ')([^''\r\n]*)(''\}\r\n)(.*?)(\{\$ENDREGION)';
end;

function BodyOf(const pText, pId: string): string;
const
  GROUP_BODY = 4;
begin
  var M: TMatch:= TRegEx.Match(pText, RegionPattern(pId));
  Assert.IsTrue(M.Success, 'region ' + pId + ' is missing');
  Result:= M.Groups[GROUP_BODY].Value;
end;

procedure TDLV171UpdateOrmStreamPair.SetupFixture;
begin
  FFx:= TC4Fx.Create('v171updateormpair');
  var Empty: string:= FFx.P('empty.dlrepo');
  var Backup: string:= FFx.P('empty.txt');
  TT3.Go(FFx, ['repo', 'init', '--repo', Empty]);
  TT3.Go(FFx, ['repo', 'backup', '--repo', Empty, '--output', Backup]);
  var Rows: TArray<string>:= [FieldRow('ID', 'Integer', 'AsInteger', '', True), FieldRow('NOTE', 'string', 'AsString', '', False),
    FieldRow('KIND', 'Byte', 'AsInteger', 'TStationType', False), FieldRow('LEVEL', 'SmallInt', 'AsInteger', 'TLevel', False),
    FieldRow('ALIASED', 'Integer', 'AsInteger', 'TAliased', False), FieldRow('AROUND', 'SmallInt', 'AsInteger', 'TAround', False),
    FieldRow('ABOVE', 'SmallInt', 'AsInteger', 'TAbove', False), FieldRow('REMARK', 'Byte', 'AsInteger', 'TRemark', False)];
  var Text: string:= TFile.ReadAllText(Backup, TEncoding.UTF8).Replace(#13#10, #10).Replace('#end DL_FIELDS_INFO 0'#10,
    string.Join('', Rows) + '#end DL_FIELDS_INFO ' + Length(Rows).ToString + #10);
  TFile.WriteAllBytes(FFx.P('r.txt'), TEncoding.UTF8.GetBytes(Text));
  var R: TDLProcResult:= TT3.Go(FFx, ['repo', 'restore', '--repo', FFx.P('r.dlrepo'), '--in', FFx.P('r.txt')]);
  Assert.AreEqual(0, Integer(R.ExitCode), R.Both);
  TDirectory.CreateDirectory(FFx.P('orm'));
  TFile.WriteAllText(FFx.P('orm\MSCTYPES.PAS'), TYPES, TEncoding.ASCII);
  R:= TT3.Go(FFx, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', FFx.P('r.dlrepo'), '--code-dir', FFx.P('orm'), '--table', TABLE, '--apply',
    '--no-backup', '--no-manifest']);
  Assert.AreEqual(0, Integer(R.ExitCode), R.Both);
  FFresh:= UnitText;
end;

procedure TDLV171UpdateOrmStreamPair.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV171UpdateOrmStreamPair.UnitFile: string;
begin
  Result:= FFx.P('orm\u' + TABLE + '.PAS');
end;

function TDLV171UpdateOrmStreamPair.UnitText: string;
begin
  Result:= TFile.ReadAllText(UnitFile, TEncoding.ASCII);
end;

function TDLV171UpdateOrmStreamPair.Update(const pExtra: TArray<string>): TDLProcResult;
begin
  var Args: TArray<string>:= ['repo', 'update-orm', '--repo', FFx.P('r.dlrepo'), '--code-dir', FFx.P('orm'), '--table', TABLE, '--apply', '--no-backup',
    '--no-manifest'];
  Result:= TT3.Go(FFx, Args + pExtra);
end;

procedure TDLV171UpdateOrmStreamPair.MakeStale(const pId: string);
begin
  var Old: string:= BodyOf(UnitText, pId);
  var Short: string:= TRegEx.Replace(Old, '(?m)^[^\r\n]*\bfLEVEL\b[^\r\n]*\r\n', '');
  Assert.AreNotEqual(Old, Short, False, 'control: region ' + pId + ' has a line with fLEVEL');
  TFile.WriteAllText(UnitFile, TRegEx.Replace(UnitText, RegionPattern(pId), '$1$3' + Short.Replace('$', '$$') + '$5'), TEncoding.ASCII);
end;

procedure TDLV171UpdateOrmStreamPair.MakeHand(const pId: string);
begin
  TFile.WriteAllText(UnitFile, TRegEx.Replace(UnitText, RegionPattern(pId), '$1$3' + HAND_LINE + '$4$5'), TEncoding.ASCII);
  Assert.Contains(BodyOf(UnitText, pId), HAND_LINE);
end;

procedure TDLV171UpdateOrmStreamPair.HandCodeKeepsBoth(const pHand, pStale: string);
begin
  TFile.WriteAllText(UnitFile, FFresh, TEncoding.ASCII);
  MakeStale(pStale);
  MakeHand(pHand);
  var Before: string:= UnitText;
  var R: TDLProcResult:= Update([]);
  Assert.AreEqual(EXIT_KEPT, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(BodyOf(Before, pHand), BodyOf(UnitText, pHand), 'the hand code');
  Assert.AreEqual(BodyOf(Before, pStale), BodyOf(UnitText, pStale), 'its partner');
  Assert.Contains(R.Both, 'REFUSED region ' + pStale + ', it has to fit region ' + pHand);
end;

procedure TDLV171UpdateOrmStreamPair.ControlStaleAloneIsWritten(const pStale: string);
begin
  TFile.WriteAllText(UnitFile, FFresh, TEncoding.ASCII);
  MakeStale(pStale);
  var R: TDLProcResult:= Update([]);
  Assert.AreEqual(0, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(BodyOf(FFresh, pStale), BodyOf(UnitText, pStale));
end;

procedure TDLV171UpdateOrmStreamPair.ControlOtherRegionDoesNotCount;
begin
  TFile.WriteAllText(UnitFile, FFresh, TEncoding.ASCII);
  MakeStale('10');
  MakeHand('19');
  var R: TDLProcResult:= Update([]);
  Assert.AreEqual(EXIT_KEPT, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(BodyOf(FFresh, '10'), BodyOf(UnitText, '10'));
end;

procedure TDLV171UpdateOrmStreamPair.OverwriteWritesBoth(const pIds: string);
begin
  TFile.WriteAllText(UnitFile, FFresh, TEncoding.ASCII);
  MakeStale('10');
  MakeHand('11');
  var R: TDLProcResult:= Update(['--overwrite-edited', pIds.Replace(';', ',')]);
  Assert.AreEqual(0, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(BodyOf(FFresh, '10'), BodyOf(UnitText, '10'), 'Writer');
  Assert.AreEqual(BodyOf(FFresh, '11'), BodyOf(UnitText, '11'), 'Reader');
end;

procedure TDLV171UpdateOrmStreamPair.CurrentPartnerIsNotNamed;
begin
  TFile.WriteAllText(UnitFile, FFresh, TEncoding.ASCII);
  MakeHand('11');
  var R: TDLProcResult:= Update([]);
  Assert.AreEqual(EXIT_KEPT, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.Contains(R.Both, 'REFUSED region 11');
  Assert.IsFalse(R.Both.Contains('REFUSED region 10'), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV171UpdateOrmStreamPair.NumberTypeStart(const pColumn, pValue: string);
begin
  Assert.IsTrue(TRegEx.IsMatch(BodyOf(FFresh, '3'), 'f' + pColumn + '\s*:= ' + pValue + ';'), BodyOf(FFresh, '3'));
end;

procedure TDLV171UpdateOrmStreamPair.ControlOthersStartAtLow(const pColumn, pType: string);
begin
  Assert.IsTrue(TRegEx.IsMatch(BodyOf(FFresh, '3'), 'f' + pColumn + '\s*:= Low\(' + pType + '\);'), BodyOf(FFresh, '3'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171UpdateOrmStreamPair);

end.
