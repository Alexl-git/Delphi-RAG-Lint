unit DLT.V316fieldrepo.FieldLabels;

/// <summary>2.16: gen-orm / update-orm --field-labels: the labels of the repository as attributes of the row classes, and the check that they
/// still match.</summary>
/// <remarks>Spec: docs\wiki\repo-field-marks.md. Category v316fieldrepo.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>One table with two long labels, one of them with a quote and a letter outside ASCII.</summary>
  [TestFixture]
  [Category('v316fieldrepo')]
  TDLV316FieldLabelsTest = class
  strict private
    FRig: TOrmRig;
    procedure SetLabel(const pField, pText: string);
    function Generate(const pMore: TArray<string>): string;
    function Update(const pMore: TArray<string>): string;
    function ClassUnit: string;
  public
    /// <summary>A repository with the table PARTS.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>L1: the units compile and FieldLabelOf reads both labels back, whatever the case of the name; a column without a label and an
    /// unknown name give False.</summary>
    [Test]
    [TestCase('win32', '32')]
    [TestCase('win64', '64')]
    procedure L1_CompilesAndReadsBack(pBits: Integer);
    /// <summary>L2: without the option nothing about labels is written.</summary>
    [Test] procedure L2_OffByDefault;
    /// <summary>L3: update-orm without the option keeps the labels and changes nothing; off takes them out, on puts them in again.</summary>
    [Test] procedure L3_KeepsWhatTheUnitHas;
    /// <summary>L4: a label changed in the repository is named by update-orm and by check-all, also in the JSON, and --apply repairs it.</summary>
    [Test] procedure L4_ChangedLabelIsNamed;
    /// <summary>L5: --save makes it the setting of the repository: gen-orm then writes them without the option.</summary>
    [Test] procedure L5_Saved;
    /// <summary>L6: a wrong value and another verb are refused.</summary>
    [Test] procedure L6_Refused;
    /// <summary>L7: a region somebody edited stays, and the label in it.</summary>
    [Test] procedure L7_EditedRegionStays;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, DLT.T3s1.Common, DLT.Process, DLT.V270ormbin27.Common;

const
  REPO = 'l.dlrepo';
  UNITS = 'orm';
  SCRIPT = 'parts.sql';
  DDL = 'CREATE TABLE PARTS (ID INTEGER NOT NULL PRIMARY KEY, QTY INTEGER, NAME VARCHAR(40), NOTE VARCHAR(40));'#13#10;
  LABEL_QTY = 'Quantity ordered, in ''pieces''';
  LABEL_NOTE = 'Stra'#$DF'e';
  OPTION = '--field-labels';
  ATTRIBUTE_MARK = '[FieldLabel(';
  SAME = '0 new, 0 changed';
  EXIT_FAIL = 1;
  PROGRAM_TEXT = 'program Labels;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses System.SysUtils, uMicFieldLabels, uPARTS;'#13#10'var S, L: string;'#13#10'begin'#13#10 +
    '  if not FieldLabelOf(TmcPARTS, ''qty'', S, L) or (L <> ''Quantity ordered, in ''''pieces'''''') then Halt(2);'#13#10 +
    '  if not FieldLabelOf(TmcPARTS, ''NOTE'', S, L) or (L <> ''Stra''#$DF''e'') then Halt(3);'#13#10 +
    '  if FieldLabelOf(TmcPARTS, ''NAME'', S, L) or FieldLabelOf(TmcPARTS, ''NONE'', S, L) then Halt(4);'#13#10'  Writeln(''ALL OK'');'#13#10'end.'#13#10;

procedure TDLV316FieldLabelsTest.Setup;
begin
  FRig:= TOrmRig.Create('v316labels');
  FRig.Fx.Put(SCRIPT, DDL);
  FRig.NewRepository(REPO, SCRIPT);
  SetLabel('QTY', LABEL_QTY);
  SetLabel('NOTE', LABEL_NOTE);
end;

procedure TDLV316FieldLabelsTest.TearDown;
begin
  FreeAndNil(FRig);
end;

procedure TDLV316FieldLabelsTest.SetLabel(const pField, pText: string);
begin
  FRig.Verb(REPO, ['long-label', '--set', 'PARTS.' + pField + '=' + pText]);
end;

function TDLV316FieldLabelsTest.Generate(const pMore: TArray<string>): string;
begin
  TDirectory.CreateDirectory(FRig.Fx.P(UNITS));
  Result:= FRig.Verb(REPO, ['gen-orm', '--code-dir', FRig.Fx.P(UNITS), '--base-units', 'on', '--no-backup', '--no-manifest', '--apply'] + pMore).Both;
end;

function TDLV316FieldLabelsTest.Update(const pMore: TArray<string>): string;
begin
  Result:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--base-units', 'on', '--no-backup', '--no-manifest'] + pMore).Both;
end;

function TDLV316FieldLabelsTest.ClassUnit: string;
begin
  Result:= FRig.Fx.Text(UNITS + '\uPARTS.PAS');
end;

procedure TDLV316FieldLabelsTest.L1_CompilesAndReadsBack(pBits: Integer);
begin
  Generate([OPTION, 'on']);
  FRig.Fx.Put('Labels.dpr', PROGRAM_TEXT);
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, pBits, 'Labels', FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
  Assert.Contains(StartProgram(FRig.Fx, 'out', 'Labels', []), 'ALL OK');
end;

procedure TDLV316FieldLabelsTest.L2_OffByDefault;
begin
  Generate([]);
  Assert.DoesNotContain(ClassUnit, 'FieldLabel');
  Assert.IsFalse(TFile.Exists(FRig.Fx.P(UNITS + '\uMicFieldLabels.PAS')));
  Assert.Contains(Update([]), SAME);
end;

procedure TDLV316FieldLabelsTest.L3_KeepsWhatTheUnitHas;
begin
  Generate([OPTION, 'on']);
  var Before: string:= ClassUnit;
  Assert.Contains(Before, ATTRIBUTE_MARK);
  Assert.Contains(Update([]), SAME, 'without the option');
  Assert.Contains(Update([OPTION, 'on']), SAME, 'with it');
  Assert.Contains(Update([OPTION, 'off']), 'label QTY: ', 'the preview names it');
  Update([OPTION, 'off', '--apply']);
  Assert.DoesNotContain(ClassUnit, ATTRIBUTE_MARK);
  Assert.Contains(Update([]), SAME, 'a unit without labels stays without');
  Update([OPTION, 'on', '--apply']);
  Assert.AreEqual(Before, ClassUnit);
end;

procedure TDLV316FieldLabelsTest.L4_ChangedLabelIsNamed;
const
  CHECK: array[0..5] of string = ('check-all', '--code-dir', '', '--skip', 'database,forms', '--json');
  LINE = 'label QTY: '''', ''Quantity ordered, in ''''pieces'''''' -> '''', ''Pieces''';
begin
  Generate([OPTION, 'on']);
  var Args: TArray<string>:= [CHECK[0], CHECK[1], FRig.Fx.P(UNITS), CHECK[3], CHECK[4]];
  Assert.DoesNotContain(FRig.Verb(REPO, Args).Both, 'label ', 'control: they match');
  SetLabel('QTY', 'Pieces');
  Assert.Contains(Update([]), LINE);
  Assert.Contains(FRig.Verb(REPO, Args, EXIT_FAIL).Both, LINE);
  Assert.Contains(Update([CHECK[5]]), '"labels":[');
  Update(['--apply']);
  Assert.Contains(ClassUnit, '''Pieces'')]');
  Assert.Contains(Update([]), SAME);
end;

procedure TDLV316FieldLabelsTest.L5_Saved;
begin
  Generate([OPTION, 'on', '--save']);
  TFile.Delete(FRig.Fx.P(UNITS + '\uPARTS.PAS'));
  Generate([]);
  Assert.Contains(ClassUnit, ATTRIBUTE_MARK);
  Update([OPTION, 'off', '--save', '--apply']);
  TFile.Delete(FRig.Fx.P(UNITS + '\uPARTS.PAS'));
  Generate([]);
  Assert.DoesNotContain(ClassUnit, ATTRIBUTE_MARK);
end;

procedure TDLV316FieldLabelsTest.L6_Refused;
begin
  Assert.Contains(FRig.Verb(REPO, ['gen-orm', '--code-dir', FRig.Fx.Work, OPTION, 'maybe'], EXIT_FAIL).Both, 'takes on or off');
  Assert.AreNotEqual(0, TT3.Go(FRig.Fx, ['repo', 'gen-dataservice', '--code-dir', FRig.Fx.Work, '--server-dir', FRig.Fx.Work, OPTION, 'on', '--repo', FRig.Fx.P(REPO)]).ExitCode);
end;

procedure TDLV316FieldLabelsTest.L7_EditedRegionStays;
begin
  Generate([OPTION, 'on']);
  FRig.Fx.Put(UNITS + '\uPARTS.PAS', ClassUnit.Replace('    property QTY ', '    // mine'#13#10'    property QTY '));
  SetLabel('QTY', 'Pieces');
  FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--base-units', 'on', '--no-backup', '--no-manifest', '--apply'], 4);
  Assert.Contains(ClassUnit, '// mine');
  Assert.Contains(ClassUnit, 'in ''''pieces''''');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV316FieldLabelsTest);

end.
