unit DLT.V280sibling28.Forms;

/// <summary>2.8 SIBLING28, forms. (1) lint of a binary .dfm reports what it reports for the text form, at the same places; a
/// damaged one is named; lint --fix leaves the bytes. (2) form-no-ui-path knows a form as opened when the call spells its
/// name in another case or stands bare in a "with form do" block; a form nothing opens stays reported.</summary>
/// <remarks>Category v280sibling28. The binary files are made from the text fixture by the RTL.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One credential form in three shapes, and one program with five forms.</summary>
  [TestFixture]
  [Category('v280sibling28')]
  TDLTV280sibling28FormsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Lints the fixtures once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280sibling28FormCheck(const pId: string);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils;

const
  RULE_FORM_TEXT = 'dfm-hardcoded-credential';
  RULE_NO_PATH    = 'form-no-ui-path';
  CUT_AT          = 40; { inside the first component }
  CT_FORM = '''
    object LoginForm: TLoginForm
      Left = 0
      Caption = 'Login'
      object Connection: TConnection
        Password = 'sesame-4711'
        UserName = 'app'
      end
    end
    ''';
  CT_OPENERS = '''
    unit FxMain;
    interface
    uses
      Classes, Controls, Forms, StdCtrls;
    type
      TMainForm = class(TForm)
        CaseButton: TButton;
        WithButton: TButton;
        ListButton: TButton;
        ClassButton: TButton;
        procedure CaseButtonClick(Sender: TObject);
        procedure WithButtonClick(Sender: TObject);
        procedure ListButtonClick(Sender: TObject);
        procedure ClassButtonClick(Sender: TObject);
      end;
    var
      MainForm: TMainForm;
    implementation
    uses
      FxCase, FxWith, FxList, FxClass, FxNever;
    {$R *.dfm}
    procedure TMainForm.CaseButtonClick(Sender: TObject);
    begin
      CASEFORM.ShowModal;
    end;
    procedure TMainForm.WithButtonClick(Sender: TObject);
    var
      Answer: Integer;
    begin
      with WithForm do
      begin
        Tag := 1;
        Answer := ShowModal;
        if Answer = mrOk then Tag := 2;
      end;
    end;
    procedure TMainForm.ListButtonClick(Sender: TObject);
    begin
      with ListButton, ListForm do Show;
    end;
    procedure TMainForm.ClassButtonClick(Sender: TObject);
    begin
      with NeverForm do
        Tag := 3;
      TCLASSFORM.Create(Self).Show;
    end;
    end.
    ''';
  CT_MAIN_FORM = '''
    object MainForm: TMainForm
      Caption = 'Main'
      object CaseButton: TButton
        Caption = 'Case'
        OnClick = CaseButtonClick
      end
      object WithButton: TButton
        Caption = 'With'
        OnClick = WithButtonClick
      end
      object ListButton: TButton
        Caption = 'List'
        OnClick = ListButtonClick
      end
      object ClassButton: TButton
        Caption = 'Class'
        OnClick = ClassButtonClick
      end
    end
    ''';
  CT_CHILD = '''
    unit Fx%0:s;
    interface
    uses
      Classes, Forms;
    type
      T%0:sForm = class(TForm)
      end;
    var
      %0:sForm: T%0:sForm;
    implementation
    {$R *.dfm}
    end.
    ''';
  CT_CHILD_FORM = '''
    object %0:sForm: T%0:sForm
      Caption = '%0:s'
    end
    ''';
  CT_PROGRAM = '''
    program FxForms;
    uses
      Forms,
      FxMain in 'FxMain.pas' {MainForm},
      FxCase in 'FxCase.pas' {CaseForm},
      FxWith in 'FxWith.pas' {WithForm},
      FxList in 'FxList.pas' {ListForm},
      FxClass in 'FxClass.pas' {ClassForm},
      FxNever in 'FxNever.pas' {NeverForm};
    begin
      Application.Initialize;
      Application.CreateForm(TMainForm, MainForm);
      Application.CreateForm(TCaseForm, CaseForm);
      Application.CreateForm(TWithForm, WithForm);
      Application.CreateForm(TListForm, ListForm);
      Application.CreateForm(TNeverForm, NeverForm);
      Application.Run;
    end.
    ''';
  CT_CHILDREN: array[0..4] of string = ('Case', 'With', 'List', 'Class', 'Never');
  IDS: array[0..9] of string = ('text_reported', 'stream_same', 'resource_same', 'damaged_named', 'fix_keeps_bytes', 'never_reported',
    'other_case_opens', 'with_block_opens', 'with_list_opens', 'class_other_case_opens');

{ The form as the RTL writes it: text, a bare stream, or behind a resource header. }
function BinaryForm(const AText: string; AResource: Boolean): TBytes;
begin
  var Source: TStringStream:= TStringStream.Create(AText, TEncoding.ASCII);
  var Target: TBytesStream:= TBytesStream.Create;
  try
    if AResource then ObjectTextToResource(Source, Target) else ObjectTextToBinary(Source, Target);
    Result:= Copy(Target.Bytes, 0, Target.Size);
  finally
    Target.Free;
    Source.Free;
  end;
end;

{ The finding lines of lint on one form file, without the folder. }
function LintForm(AFx: TC4Fx; const AFile: string): string;
begin
  var Found: TArray<string>:= [];
  for var Line: string in AFx.Run(['lint', AFx.P(AFile)]).Out.Split([#10]) do
    if ContainsText(Line, 'LoginForm.dfm:') then Found:= Found + [Trim(Line.Substring(Line.IndexOf('LoginForm.dfm:')))];
  Result:= string.Join(sLineBreak, Found);
end;

procedure CheckBinaryLint(ARec: TC4Rec; AFx: TC4Fx);
const
  CT_TEXT     = 'text\LoginForm.dfm';
  CT_STREAM   = 'stream\LoginForm.dfm';
  CT_RESOURCE = 'resource\LoginForm.dfm';
  CT_CUT      = 'cut\LoginForm.dfm';
begin
  AFx.Put(CT_TEXT, CT_FORM);
  for var Name: string in [CT_STREAM, CT_RESOURCE, CT_CUT] do AFx.Put(Name, '');
  var Stream: TBytes:= BinaryForm(CT_FORM, False);
  var Resource: TBytes:= BinaryForm(CT_FORM, True);
  TFile.WriteAllBytes(AFx.P(CT_STREAM), Stream);
  TFile.WriteAllBytes(AFx.P(CT_RESOURCE), Resource);
  TFile.WriteAllBytes(AFx.P(CT_CUT), Copy(Stream, 0, CUT_AT));
  var Want: string:= LintForm(AFx, CT_TEXT);
  ARec.Add('text_reported', ContainsText(Want, RULE_FORM_TEXT), Want);
  var Got: string:= LintForm(AFx, CT_STREAM);
  ARec.Add('stream_same', (Want <> '') and (Got = Want), Got + ' <> ' + Want);
  Got:= LintForm(AFx, CT_RESOURCE);
  ARec.Add('resource_same', (Want <> '') and (Got = Want), Got + ' <> ' + Want);
  Got:= LintForm(AFx, CT_CUT);
  ARec.Add('damaged_named', ContainsText(Got, 'Binary DFM') and ContainsText(Got, 'damaged'), Got);
  AFx.Run(['lint', AFx.P(CT_STREAM), '--fix']);
  AFx.Run(['lint', AFx.P(CT_RESOURCE), '--fix']);
  ARec.Add('fix_keeps_bytes', C4SameBytes(Stream, AFx.Bytes(CT_STREAM)) and C4SameBytes(Resource, AFx.Bytes(CT_RESOURCE)), 'changed');
end;

procedure CheckUiPath(ARec: TC4Rec; AFx: TC4Fx);
begin
  AFx.Put('ui\FxMain.pas', CT_OPENERS);
  AFx.Put('ui\FxMain.dfm', CT_MAIN_FORM);
  AFx.Put('ui\FxForms.dpr', CT_PROGRAM);
  for var Child: string in CT_CHILDREN do
  begin
    AFx.Put('ui\Fx' + Child + '.pas', Format(CT_CHILD, [Child]));
    AFx.Put('ui\Fx' + Child + '.dfm', Format(CT_CHILD_FORM, [Child]));
  end;
  AFx.Run(['index', AFx.P('ui'), '--db', AFx.P('ui.sqlite'), '--deep', '--library-db', 'none']);
  var Said: string:= AFx.Run(['lint-all', '--db', AFx.P('ui.sqlite'), '--rule', RULE_NO_PATH]).Out;
  ARec.Add('never_reported', ContainsText(Said, 'Form NeverForm'), Said);
  ARec.Add('other_case_opens', not ContainsText(Said, 'Form CaseForm'), Said);
  ARec.Add('with_block_opens', not ContainsText(Said, 'Form WithForm'), Said);
  ARec.Add('with_list_opens', not ContainsText(Said, 'Form ListForm'), Said);
  ARec.Add('class_other_case_opens', not ContainsText(Said, 'Form ClassForm'), Said);
end;

procedure TDLTV280sibling28FormsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v280sibling28forms');
  try
    CheckBinaryLint(FRec, Fx);
    CheckUiPath(FRec, Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV280sibling28FormsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV280sibling28FormsTest.V280sibling28FormCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V280sibling28FormCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLTV280sibling28FormsTest);

end.
