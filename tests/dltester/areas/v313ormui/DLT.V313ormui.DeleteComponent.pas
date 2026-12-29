unit DLT.V313ormui.DeleteComponent;

/// <summary>safe-delete of a component of a form: the field and the object of the form file go together, or nothing goes; on
/// tests\lint-project\deletecomponent.</summary>
/// <remarks>Category v313ormui. Each test has its own copy and index.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Field and object are one thing.</summary>
  [TestFixture]
  [Category('v313ormui')]
  TDLTV313DeleteComponentTest = class
  strict private
    FWork: string;
    function Path(const pName: string): string;
    function Read(const pName: string): string;
    procedure MakeIndex;
    procedure Refuses(const pName, pReason: string);
  public
    /// <summary>Copies the project.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Removes the copy.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Field and object are gone, each file has a backup, no other line changed, and the form loads. Positive control: the form file with the
    /// object does not load without the field.</summary>
    [Test]
    procedure BothGoAndTheFormLoads;
    /// <summary>The run without --apply names the lines of both files and writes nothing.</summary>
    [Test]
    procedure DryRunNamesBothFiles;
    /// <summary>Nothing is written, and the answer says why.</summary>
    [Test]
    [TestCase('Children', 'uBase.TBaseForm.Box|it holds 1 child component(s) in ', '|')]
    [TestCase('Link', 'uBase.TBaseForm.Linked|Holder.Partner of ', '|')]
    [TestCase('Inherited', 'uBase.TBaseForm.Overridden|uDerived.dfm inherits it', '|')]
    [TestCase('LinkElsewhere', 'uBase.TBaseForm.FarLinked|uOther.dfm names it', '|')]
    [TestCase('Code', 'uBase.TBaseForm.Coded|reference(s)', '|')]
    [TestCase('SharedLine', 'uBase.TBaseForm.First|shares its type with other fields', '|')]
    [TestCase('ObjectName', 'BaseForm.Loner|name the field of the form class', '|')]
    procedure Refused(const pName, pReason: string);
    /// <summary>A binary form file is refused.</summary>
    [Test]
    procedure BinaryIsRefused;
    /// <summary>A field of the form class without an object goes alone, as before.</summary>
    [Test]
    procedure FieldWithoutObject;
    /// <summary>A component of the form that inherits is a component of that form.</summary>
    [Test]
    procedure OwnComponentOfTheDerivedForm;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v313ormui';
  BASE_UNIT = 'src\uBase.pas';
  BASE_FORM = 'src\uBase.dfm';

type
  TPart = class(TComponent)
  strict private
    FPartner: TComponent;
  published
    property Partner: TComponent read FPartner write FPartner;  // dl:ok component-missing-free-notification@d7df -- REVIEWED 2026-12-29 ORMUI313: a stand-in that only reads a form file; owner and partner go together
  end;

  { the form as the unit declares it after the deletion: no field has the class TLoner }
  TBaseForm = class(TComponent)
  strict private
    FOnCreate: TNotifyEvent;
  published
    Holder: TPart;
    procedure FormCreate(pSender: TObject);
    property OnCreate: TNotifyEvent read FOnCreate write FOnCreate;
  end;

procedure TBaseForm.FormCreate(pSender: TObject);
begin
  Tag:= 1;
end;

procedure LoadForm(const pFormFile: string);
begin
  var Text:= TFileStream.Create(pFormFile, fmOpenRead or fmShareDenyNone);
  try
    var Stream:= TMemoryStream.Create;
    try
      ObjectTextToBinary(Text, Stream);
      Stream.Position:= 0;
      var Form:= TBaseForm.Create(nil);
      try
        Stream.ReadComponent(Form);
        Assert.IsNotNull(Form.FindComponent('Second'), 'the last object was read');
        Assert.IsNotNull(Form.Holder, 'the field was set');
      finally
        Form.Free;
      end;
    finally
      Stream.Free;
    end;
  finally
    Text.Free;
  end;
end;

function TDLTV313DeleteComponentTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

function TDLTV313DeleteComponentTest.Read(const pName: string): string;
begin
  Result:= TFile.ReadAllText(Path(pName));
end;

procedure TDLTV313DeleteComponentTest.MakeIndex;
begin
  TDLEngine.Run(['index', Path('lib'), '--db', Path('lib.sqlite')], FWork);
  TDLEngine.Run(['index', Path('src'), '--db', Path('app.sqlite'), '--library-db', Path('lib.sqlite')], FWork);
end;

procedure TDLTV313DeleteComponentTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\deletecomponent'), FWork);
end;

procedure TDLTV313DeleteComponentTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV313DeleteComponentTest.BothGoAndTheFormLoads;
const
  FIELD = '    Loner: TLoner;'#13#10;
  FORM_OBJECT = '  object Loner: TLoner'#13#10'    Left = 72'#13#10'    Top = 8'#13#10'  end'#13#10;
begin
  MakeIndex;
  Assert.WillRaise(procedure begin LoadForm(Path(BASE_FORM)); end, EClassNotFound, 'control: the object without the field');
  var OldUnit:= Read(BASE_UNIT);
  var OldForm:= Read(BASE_FORM);
  var Answer:= TDLEngine.Run(['safe-delete', '--name', 'uBase.TBaseForm.Loner', '--apply', '--no-compile-gate', '--db', Path('app.sqlite')], FWork);
  Assert.AreEqual(0, Answer.ExitCode, Answer.Both);
  Assert.AreEqual(OldUnit.Replace(FIELD, ''), Read(BASE_UNIT));
  Assert.AreEqual(OldForm.Replace(FORM_OBJECT, ''), Read(BASE_FORM));
  Assert.AreEqual(OldUnit, Read(BASE_UNIT + '.bak'));
  Assert.AreEqual(OldForm, Read(BASE_FORM + '.bak'));
  LoadForm(Path(BASE_FORM));
end;

procedure TDLTV313DeleteComponentTest.DryRunNamesBothFiles;
begin
  MakeIndex;
  var OldForm:= Read(BASE_FORM);
  var Answer:= TDLEngine.Run(['safe-delete', '--name', 'uBase.TBaseForm.Loner', '--db', Path('app.sqlite')], FWork);
  Assert.AreEqual(0, Answer.ExitCode, Answer.Both);
  Assert.Contains(Answer.StdOut, 'uBase.pas'#13#10'  delete lines 12..12');
  Assert.Contains(Answer.StdOut, 'uBase.dfm'#13#10'  delete lines 12..15');
  Assert.AreEqual(OldForm, Read(BASE_FORM));
end;

procedure TDLTV313DeleteComponentTest.Refuses(const pName, pReason: string);
begin
  var OldUnit:= Read(BASE_UNIT);
  var OldForm:= TFile.ReadAllBytes(Path(BASE_FORM));
  var Answer:= TDLEngine.Run(['safe-delete', '--name', pName, '--apply', '--no-compile-gate', '--db', Path('app.sqlite')], FWork);
  Assert.AreEqual(2, Answer.ExitCode, Answer.Both);
  Assert.Contains(Answer.StdOut, 'REFUSED: ');
  Assert.Contains(Answer.StdOut, pReason);
  Assert.AreEqual(OldUnit, Read(BASE_UNIT));
  Assert.AreEqual(TEncoding.ANSI.GetString(OldForm), TEncoding.ANSI.GetString(TFile.ReadAllBytes(Path(BASE_FORM))));
end;

procedure TDLTV313DeleteComponentTest.Refused(const pName, pReason: string);
begin
  MakeIndex;
  Refuses(pName, pReason);
end;

procedure TDLTV313DeleteComponentTest.BinaryIsRefused;
begin
  var Text:= TBytesStream.Create(TFile.ReadAllBytes(Path(BASE_FORM)));
  try
    var Binary:= TFileStream.Create(Path(BASE_FORM), fmCreate);
    try
      ObjectTextToResource(Text, Binary);
    finally
      Binary.Free;
    end;
  finally
    Text.Free;
  end;
  MakeIndex;
  Refuses('uBase.TBaseForm.Loner', 'uBase.dfm is a binary form file');
end;

procedure TDLTV313DeleteComponentTest.FieldWithoutObject;
begin
  MakeIndex;
  var OldForm:= Read(BASE_FORM);
  var Answer:= TDLEngine.Run(['safe-delete', '--name', 'uBase.TBaseForm.NoObject', '--apply', '--no-compile-gate', '--db', Path('app.sqlite')], FWork);
  Assert.AreEqual(0, Answer.ExitCode, Answer.Both);
  Assert.DoesNotContain(Read(BASE_UNIT), 'NoObject');
  Assert.AreEqual(OldForm, Read(BASE_FORM));
end;

procedure TDLTV313DeleteComponentTest.OwnComponentOfTheDerivedForm;
begin
  MakeIndex;
  var Answer:= TDLEngine.Run(['safe-delete', '--name', 'uDerived.TDerivedForm.Own', '--apply', '--no-compile-gate', '--db', Path('app.sqlite')], FWork);
  Assert.AreEqual(0, Answer.ExitCode, Answer.Both);
  Assert.DoesNotContain(Read('src\uDerived.pas'), 'Own:');
  Assert.AreEqual('inherited DerivedForm: TDerivedForm'#13#10'  inherited Overridden: TPart'#13#10'    Left = 140'#13#10'  end'#13#10'end'#13#10, Read('src\uDerived.dfm'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313DeleteComponentTest);

end.
