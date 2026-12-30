unit DLT.V314captions.Sources;

/// <summary>2.14: where `repo read-dfm` finds a caption when no persistent field states one, what it does with several, and that a
/// caption of the repository stays.</summary>
/// <remarks>Spec: docs\wiki\repo-read-dfm.md. Fixture tests\fixtures\fieldrepo\caption314 (uBase, uKid = its descendant, uGrids,
/// uFormats: table PARTS of parts.sql). Category v314captions.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>read-dfm --apply over the fixture forms; each test looks at the stored row.</summary>
  [TestFixture]
  [Category('v314captions')]
  TDLV314CaptionsTest = class
  strict private
    FDir: string;
    FRepo: string;
    function RunRepo(const pArgs: array of string): TDLRunResult;
    function ReadForms(const pForms: string): string;
    function Cell(const pField, pColumn: string): string;
    procedure SetCaption(const pField, pCaption: string);
  public
    /// <summary>A copy of the forms and a repository with the table.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Label left of the edit, label above it, label that names it: stored without mark and colon.</summary>
    [Test] procedure A1_Labels;
    /// <summary>No caption: the unit behind the edit before (`Hrs.`), the designer's name, a label another control separates.</summary>
    [Test] procedure A2_LabelsThatAreNone;
    /// <summary>The caption of a check box; its data source gets the dataset in the unit of the ancestor.</summary>
    [Test] procedure A3_CheckBoxAndDatasetInCode;
    /// <summary>The layout item of the control.</summary>
    [Test] procedure A4_LayoutItem;
    /// <summary>One caption beside three fields that share no word with it, or beside a field another one fits: offered only (a
    /// label copied with its edit).</summary>
    [Test] procedure A5_CopiedLabel;
    /// <summary>Columns of TDBGrid, TdxDBGrid, TwwDBGrid and cxGrid.</summary>
    [Test] procedure B1_GridColumns;
    /// <summary>Two captions with one vote each and no persistent field: both offered, none stored.</summary>
    [Test] procedure B2_TieIsOffered;
    /// <summary>A persistent field states a caption: the one of a grid is neither stored nor listed.</summary>
    [Test] procedure B3_PersistentFieldWins;
    /// <summary>The DisplayLabel of a field the ancestor form declares.</summary>
    [Test] procedure C1_InheritedField;
    /// <summary>A literal in the unit; a comment and two different literals give nothing.</summary>
    [Test] procedure C2_LiteralInCode;
    /// <summary>A caption in the repository is never changed, whatever the forms show.</summary>
    [Test] procedure D1_RepositoryCaptionStays;
    /// <summary>The display format of two of three fields is stored; one against one is offered only.</summary>
    [Test] procedure E1_FormatOfTheMajority;
    /// <summary>read-grid fills the empty caption of a field a column shows, keeps another one, and writes nothing without --apply.</summary>
    [Test] procedure G1_ReadGrid;
    /// <summary>reconcile counts the sources: a label as control vote, and names it.</summary>
    [Test] procedure F1_ReconcileVotes;
    /// <summary>reconcile --apply writes the caption with the origin kind control into DL_FIELD_PROVENANCE.</summary>
    [Test] procedure F2_ReconcileProvenance;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Paths,
  DLT.WorkDir;

const
  READ_ON = 'dfm-to-repo';
  NO_VALUE = '';
  LABEL_COLUMN = 'DISPLAY_LABEL';
  FORMAT_COLUMN = 'DISPLAY_FORMAT';
  KID = 'uBase.dfm;uKid.dfm';
  GRIDS = 'uGrids.dfm';
  FORMATS = 'uFormats.dfm';

procedure TDLV314CaptionsTest.Setup;
var
  VR: TDLRunResult;
begin
  FDir := TDLWorkDir.New('v314captions');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\caption314'), FDir);
  FRepo := TPath.Combine(FDir, 'r.sqlite');
  VR := RunRepo(['init']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VR := RunRepo(['seed-fb', '--ddl', 'parts.sql', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
end;

procedure TDLV314CaptionsTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV314CaptionsTest.RunRepo(const pArgs: array of string): TDLRunResult;
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['repo'];
  for VArg in pArgs do
    VArgs := VArgs + [VArg];
  Result := TDLEngine.Run(VArgs + ['--repo', FRepo], FDir);
end;

{ read-dfm --apply; the report. }
function TDLV314CaptionsTest.ReadForms(const pForms: string): string;
var
  VR: TDLRunResult;
begin
  VR := RunRepo(['read-dfm', '--dfm', pForms, '--direction', READ_ON, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Result := VR.Both;
end;

function TDLV314CaptionsTest.Cell(const pField, pColumn: string): string;
var
  VConn: TFDConnection;
  VValue: Variant;
begin
  VConn := OpenRepository(FRepo, True);
  try
    VValue := VConn.ExecSQLScalar('SELECT COALESCE(CAST("' + pColumn + '" AS TEXT), '''') FROM "DL_FIELDS_INFO" '
      + 'WHERE "TABLE_NAME" = ''PARTS'' AND "FIELD_NAME" = ' + QuotedStr(pField));
    Result := VValue;
  finally
    VConn.Free;
  end;
end;

{ A person writes a caption into the repository. }
procedure TDLV314CaptionsTest.SetCaption(const pField, pCaption: string);
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FRepo, False);
  try
    VConn.ExecSQL('UPDATE "DL_FIELDS_INFO" SET "DISPLAY_LABEL" = ' + QuotedStr(pCaption)
      + ' WHERE "TABLE_NAME" = ''PARTS'' AND "FIELD_NAME" = ' + QuotedStr(pField));
  finally
    VConn.Free;
  end;
end;

procedure TDLV314CaptionsTest.A1_Labels;
begin
  ReadForms(KID);
  Assert.AreEqual('Lot number', Cell('LOT', LABEL_COLUMN), 'left');
  Assert.AreEqual('Remarks', Cell('NOTE', LABEL_COLUMN), 'above');
  Assert.AreEqual('Storage place', Cell('PLACE', LABEL_COLUMN), 'FocusControl');
end;

procedure TDLV314CaptionsTest.A2_LabelsThatAreNone;
var
  VReport: string;
begin
  VReport := ReadForms(KID);
  Assert.AreEqual('Lot number', Cell('LOT', LABEL_COLUMN), 'control: labels are read');
  Assert.AreEqual(NO_VALUE, Cell('HOURS', LABEL_COLUMN));
  Assert.AreEqual(NO_VALUE, Cell('MADE', LABEL_COLUMN), 'the unit of the edit before');
  Assert.AreEqual(NO_VALUE, Cell('GRADE', LABEL_COLUMN), 'Label7');
  Assert.AreEqual(NO_VALUE, Cell('SHAPE', LABEL_COLUMN), 'a button between');
  Assert.DoesNotContain(VReport, 'Label7');
end;

procedure TDLV314CaptionsTest.A3_CheckBoxAndDatasetInCode;
begin
  ReadForms(KID);
  Assert.AreEqual('In use', Cell('ACTIVE', LABEL_COLUMN));
end;

procedure TDLV314CaptionsTest.A4_LayoutItem;
begin
  ReadForms(KID);
  Assert.AreEqual('Supplied by', Cell('VENDOR', LABEL_COLUMN));
end;

procedure TDLV314CaptionsTest.A5_CopiedLabel;
var
  VReport: string;
begin
  VReport := ReadForms('uCopy.dfm');
  Assert.AreEqual('Place', Cell('PLACE', LABEL_COLUMN), 'the field the caption fits');
  Assert.AreEqual('Paint', Cell('COLOR', LABEL_COLUMN), 'control: one field, no common word');
  Assert.AreEqual(NO_VALUE, Cell('SHAPE', LABEL_COLUMN));
  Assert.AreEqual(NO_VALUE, Cell('LOT', LABEL_COLUMN));
  Assert.Contains(VReport, 'PARTS|LOT DISPLAY_LABEL:  -> Company');
  Assert.AreEqual(NO_VALUE, Cell('WEIGHT', LABEL_COLUMN), 'part of a sentence');
  Assert.AreEqual(NO_VALUE, Cell('QTY', LABEL_COLUMN), 'a unit');
  Assert.AreEqual('quality grade', Cell('GRADE', LABEL_COLUMN), 'control: it has the word of the field');
  Assert.Contains(VReport, 'PARTS|WEIGHT DISPLAY_LABEL:  -> over');
end;

procedure TDLV314CaptionsTest.B1_GridColumns;
begin
  ReadForms(GRIDS);
  Assert.AreEqual('Paint color', Cell('COLOR', LABEL_COLUMN), 'TDBGrid');
  Assert.AreEqual('Strip width', Cell('WIDTH', LABEL_COLUMN), 'TdxDBGrid');
  Assert.AreEqual('Unit price', Cell('PRICE', LABEL_COLUMN), 'cxGrid');
  Assert.AreEqual('Steel grade', Cell('GRADE', LABEL_COLUMN), 'TwwDBGrid');
  Assert.AreEqual('Bought from', Cell('VENDOR', LABEL_COLUMN), 'TwwDBGrid, the second line');
  Assert.AreEqual(NO_VALUE, Cell('SHAPE', LABEL_COLUMN), 'a column without a title');
end;

procedure TDLV314CaptionsTest.B2_TieIsOffered;
var
  VReport: string;
begin
  VReport := ReadForms(GRIDS);
  Assert.AreEqual(NO_VALUE, Cell('FINISH', LABEL_COLUMN));
  Assert.Contains(VReport, 'PARTS|FINISH DISPLAY_LABEL:  -> Surface');
  Assert.Contains(VReport, 'PARTS|FINISH DISPLAY_LABEL:  -> Coating');
end;

procedure TDLV314CaptionsTest.B3_PersistentFieldWins;
var
  VReport: string;
begin
  VReport := ReadForms('uBase.dfm;' + GRIDS);
  Assert.AreEqual('Pieces', Cell('QTY', LABEL_COLUMN));
  Assert.AreEqual('Strip width', Cell('WIDTH', LABEL_COLUMN), 'control: the grid was read');
  Assert.DoesNotContain(VReport, 'Number of pieces');
end;

procedure TDLV314CaptionsTest.C1_InheritedField;
begin
  ReadForms(KID);
  Assert.AreEqual('Heat number', Cell('HEAT', LABEL_COLUMN));
end;

procedure TDLV314CaptionsTest.C2_LiteralInCode;
begin
  ReadForms(KID);
  Assert.AreEqual('Net weight', Cell('WEIGHT', LABEL_COLUMN));
  Assert.AreEqual(NO_VALUE, Cell('FINISH', LABEL_COLUMN), 'comment');
  Assert.AreEqual(NO_VALUE, Cell('LEVEL_NO', LABEL_COLUMN), 'two literals');
end;

procedure TDLV314CaptionsTest.D1_RepositoryCaptionStays;
begin
  SetCaption('LOT', 'Batch');
  SetCaption('WIDTH', 'Width in mm');
  SetCaption('HEAT', 'Melt');
  ReadForms(KID + ';' + GRIDS);
  Assert.AreEqual('Batch', Cell('LOT', LABEL_COLUMN));
  Assert.AreEqual('Width in mm', Cell('WIDTH', LABEL_COLUMN));
  Assert.AreEqual('Melt', Cell('HEAT', LABEL_COLUMN));
  Assert.AreEqual('Paint color', Cell('COLOR', LABEL_COLUMN), 'control: an empty one is filled');
end;

procedure TDLV314CaptionsTest.E1_FormatOfTheMajority;
var
  VReport: string;
begin
  VReport := ReadForms(FORMATS);
  Assert.AreEqual('0.00', Cell('WEIGHT', FORMAT_COLUMN));
  Assert.Contains(VReport, 'PARTS|WEIGHT DISPLAY_FORMAT:  -> #,##0');
  Assert.AreEqual(NO_VALUE, Cell('PRICE', FORMAT_COLUMN), 'one against one');
end;

procedure TDLV314CaptionsTest.G1_ReadGrid;
var
  VR: TDLRunResult;
begin
  SetCaption('PRICE', 'My price');
  VR := RunRepo(['read-grid', '--dfm', GRIDS]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'PARTS|COLOR DISPLAY_LABEL');
  Assert.AreEqual(NO_VALUE, Cell('COLOR', LABEL_COLUMN), 'dry run');
  VR := RunRepo(['read-grid', '--dfm', GRIDS, '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual('Paint color', Cell('COLOR', LABEL_COLUMN));
  Assert.AreEqual('My price', Cell('PRICE', LABEL_COLUMN));
end;

procedure TDLV314CaptionsTest.F1_ReconcileVotes;
var
  VR: TDLRunResult;
begin
  VR := RunRepo(['reconcile', '--dfm', KID, '--property', LABEL_COLUMN, '--json']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdOut, '"controlVotes"');
  Assert.Contains(VR.StdOut, 'Lot number');
  Assert.Contains(VR.StdOut, '"control"');
end;

procedure TDLV314CaptionsTest.F2_ReconcileProvenance;
var
  VR: TDLRunResult;
  VConn: TFDConnection;
  VKind: Variant;
  VPicks: string;
begin
  VR := RunRepo(['reconcile', '--dfm', KID]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VPicks := TRegEx.Match(VR.StdOut, '# plan \w+').Value;
  TFile.WriteAllText(TPath.Combine(FDir, 'picks.txt'), VPicks + #13#10'PARTS|LOT|DISPLAY_LABEL'#9'preselect'#13#10, TEncoding.ASCII);
  VR := RunRepo(['reconcile', '--dfm', KID, '--select', 'picks.txt', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual('Lot number', Cell('LOT', LABEL_COLUMN));
  VConn := OpenRepository(FRepo, True);
  try
    VKind := VConn.ExecSQLScalar('SELECT "ORIGIN_KIND" FROM "DL_FIELD_PROVENANCE" WHERE "FIELD_NAME" = ''LOT''');
  finally
    VConn.Free;
  end;
  Assert.AreEqual('control', string(VKind));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314CaptionsTest);

end.
