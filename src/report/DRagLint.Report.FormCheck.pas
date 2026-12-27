unit DRagLint.Report.FormCheck;

{ drag-lint 2.10, Form Check, lane FORM-V12: what the verb form-check reports: the findings of the rules of the category `visual`, sorted by
  form, each with the rectangle of its control, and the pictures.

  RULES. They come from a lint-all run with exactly these rules, so config, reviews and excluded folders count as in every lint, and a rule
  that a later unit declares in the category takes part without a change here. A rule that is OFF by default runs too: who asks for a form
  check wants them.

  WHAT IF. Runs with another font, scale or text length (lane FORM-V9) change the TVisualForm between TVisualRun and the painter: Visit is
  that place. }

interface

uses
  System.SysUtils,
  DRagLint.Core.Interfaces,
  DRagLint.Report.FormPicture,
  DRagLint.Visual.Model;

const
  /// <summary>The verb. The CLI dispatch and the registry entry spell it as a literal, because their guards read it there.</summary>
  FORM_CHECK_VERB = 'form-check';
  /// <summary>The name of the feature in every caption.</summary>
  FORM_CHECK_TITLE = 'Form Check';
  /// <summary>The rule category that is checked.</summary>
  FORM_CHECK_CATEGORY = 'visual';

type
  /// <summary>The check could not be made; the message says why.</summary>
  EFormCheck = class(Exception);

  /// <summary>The index holds no such form.</summary>
  EFormNotFound = class(EFormCheck);

  /// <summary>A rule that took part.</summary>
  TFormCheckRule = record
    /// <summary>The rule id.</summary>
    Id: string;
    /// <summary>What it reports.</summary>
    Title: string;
    /// <summary>Does lint-all run it without being asked?</summary>
    OnByDefault: Boolean;
  end;

  /// <summary>A finding on a form.</summary>
  TFormCheckFinding = record
    /// <summary>1, 2 .. within the form, in the order of the form file; the number of its frame.</summary>
    No: Integer;
    /// <summary>The rule id.</summary>
    Rule: string;
    /// <summary>hint, info, warning or error.</summary>
    Severity: string;
    /// <summary>The text of the finding.</summary>
    Message: string;
    /// <summary>The control, named as in its form; '' for the form.</summary>
    Control: string;
    /// <summary>The class of the control.</summary>
    ClsName: string;
    /// <summary>The line in the form file; of its text when the file is binary.</summary>
    Line: Integer;
    /// <summary>The control in pixels of the form, or why that is not known.</summary>
    Frame: TVisualRect;
    /// <summary>Index into Pictures of the form; -1 when no picture has its frame.</summary>
    Picture: Integer;
  end;

  /// <summary>One form.</summary>
  TFormCheckForm = record
    /// <summary>The form file.</summary>
    Path: string;
    /// <summary>The name of the form object.</summary>
    Name: string;
    /// <summary>The pixels per inch its numbers belong to.</summary>
    PixelsPerInch: Integer;
    /// <summary>Its findings.</summary>
    Findings: TArray<TFormCheckFinding>;
    /// <summary>Its pictures; nil when none were asked for, and in a check of a whole project for a form without findings. Pages
    /// other than the ones the form opens with: all in a check of one form, else the ones with a finding.</summary>
    Pictures: TArray<TFormPicture>;
  end;

  /// <summary>What to check.</summary>
  TFormCheckOptions = record
    /// <summary>The index of the project.</summary>
    DbPath: string;
    /// <summary>The project index, open.</summary>
    Store: ISymbolStore;
    /// <summary>The library index; '' = lint-all looks for it, 'none' = without.</summary>
    LibraryDb: string;
    /// <summary>The library index, open; nil = none.</summary>
    LibStore: ISymbolStore;
    /// <summary>Only this form: its file, the unit beside it, its name or the name of its unit; '' = all.</summary>
    Form: string;
    /// <summary>Are the pictures needed?</summary>
    WithPictures: Boolean;
  end;

  /// <summary>The answer.</summary>
  TFormCheckReport = record
    /// <summary>The index of the project.</summary>
    DbPath: string;
    /// <summary>The rules that took part.</summary>
    Rules: TArray<TFormCheckRule>;
    /// <summary>The forms and frames, in the order of the index. Data modules have no picture and are left out.</summary>
    Forms: TArray<TFormCheckForm>;
    /// <summary>Forms that could not be read, or whose ancestor could not; nothing is known about them.</summary>
    NotRead: TArray<string>;
    /// <summary>What else lint-all said: a rule that did not run, a finding that is on no form.</summary>
    Notes: TArray<string>;
    /// <summary>The number of findings on all forms.</summary>
    /// <returns>The sum.</returns>
    function FindingCount: Integer;
  end;

/// <summary>Checks the forms of an indexed project.</summary>
/// <param name="pOptions">What to check.</param>
/// <returns>The report. Read-only on the index and the sources.</returns>
/// <exception cref="EFormNotFound">The index holds no such form.</exception>
/// <exception cref="EFormCheck">lint-all did not run, or the table of control classes is missing.</exception>
function BuildFormCheck(const pOptions: TFormCheckOptions): TFormCheckReport;

implementation

uses
  System.JSON,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Lint.Config,
  DRagLint.Lint.RuleCatalog,
  DRagLint.Report.FindingsSource,
  DRagLint.V151.Api,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.ClassFacts;

const
  FORM_EXTENSION = '.dfm';
  UNIT_EXTENSION = '.pas';

type
  { A finding as lint-all wrote it. }
  TRawFinding = record
    Rule, Severity, Path, Message: string;
    Line: Integer;
  end;

  TFormCheck = class
  strict private
    FOptions: TFormCheckOptions;
    FReport: TFormCheckReport;
    FRun: TVisualRun;
    FRaw: TObjectDictionary<string, TList<TRawFinding>>; { by form file, lower case }
    FSeen: TDictionary<string, Boolean>;
    FFormFiles: TArray<string>;
    procedure ReadRules;
    procedure ReadFindings;
    function MakeContext: TV151ProjectCtx;
    function IsAsked(const pPath, pName: string): Boolean;
    function Findings(const pForm: TVisualForm; out pMarks: TArray<TFormMark>): TArray<TFormCheckFinding>;
    procedure Visit(const pForm: TVisualForm);
    procedure NameTheRest;
  public
    constructor Create(const pOptions: TFormCheckOptions);
    destructor Destroy; override;
    function Run: TFormCheckReport;
  end;

function TFormCheckReport.FindingCount: Integer;
begin
  Result:= 0;
  for var Form in Forms do
    Inc(Result, Length(Form.Findings));
end;

constructor TFormCheck.Create(const pOptions: TFormCheckOptions);
begin
  inherited Create;
  FOptions:= pOptions;
  FReport.DbPath:= pOptions.DbPath;
  FRaw:= TObjectDictionary<string, TList<TRawFinding>>.Create([doOwnsValues]);
  FSeen:= TDictionary<string, Boolean>.Create;
end;

destructor TFormCheck.Destroy;
begin
  FRun.Free;
  FSeen.Free;
  FRaw.Free;
  inherited;
end;

procedure TFormCheck.ReadRules;
begin
  for var Info in TRuleCatalog.BuildCatalog('', FORM_CHECK_CATEGORY, False) do
  begin
    var Rule: TFormCheckRule;
    Rule.Id:= Info.Id;
    Rule.Title:= Info.Title;
    Rule.OnByDefault:= Info.DefaultEnabled;
    FReport.Rules:= FReport.Rules + [Rule];
  end;
end;

{ A finding on a form goes to that form, any other becomes a note of a check of the whole project. }
procedure TFormCheck.ReadFindings;
begin
  var Ids: TArray<string>:= nil;
  for var Rule in FReport.Rules do
    Ids:= Ids + [Rule.Id];
  var More: TArray<string>:= ['--rule', string.Join(',', Ids)];
  if FOptions.LibraryDb <> '' then
    More:= More + ['--library-db', FOptions.LibraryDb];
  var Note: string;
  var Items:= RunLintAllFindings(FOptions.DbPath, '', Note, nil, More);
  try
    if Note <> '' then
      FReport.Notes:= FReport.Notes + [Note];
    for var Item in Items do
    begin
      var Raw: TRawFinding;
      Raw.Rule:= Item.GetValue<string>('rule', '');
      Raw.Severity:= Item.GetValue<string>('severity', '');
      Raw.Path:= Item.GetValue<string>('file_path', '');
      Raw.Message:= Item.GetValue<string>('message', '');
      Raw.Line:= Item.GetValue<Integer>('start_line', 0);
      if not SameText(ExtractFileExt(Raw.Path), FORM_EXTENSION) then
      begin
        if FOptions.Form = '' then
          FReport.Notes:= FReport.Notes + [Format('%s:%d %s: %s', [Raw.Path, Raw.Line, Raw.Rule, Raw.Message])];
        Continue;
      end;
      var List: TList<TRawFinding>;
      if not FRaw.TryGetValue(LowerCase(Raw.Path), List) then
      begin
        List:= TList<TRawFinding>.Create;
        FRaw.Add(LowerCase(Raw.Path), List);
      end;
      List.Add(Raw);
    end;
  finally
    Items.Free;
  end;
  for var List in FRaw.Values do
    List.Sort(TComparer<TRawFinding>.Construct(
      function(const pLeft, pRight: TRawFinding): Integer
      begin
        Result:= pLeft.Line - pRight.Line;
        if Result = 0 then
          Result:= CompareStr(pLeft.Rule + pLeft.Message, pRight.Rule + pRight.Message);
      end));
end;

function TFormCheck.MakeContext: TV151ProjectCtx;
begin
  var Files: TArray<string>:= nil;
  for var Stamp in FOptions.Store.GetAllFileStamps do
    if SameText(ExtractFileExt(Stamp.Path), UNIT_EXTENSION) then
    begin
      Files:= Files + [Stamp.Path];
      if FileExists(ChangeFileExt(Stamp.Path, FORM_EXTENSION)) then
        FFormFiles:= FFormFiles + [ChangeFileExt(Stamp.Path, FORM_EXTENSION)];
    end;
  Result:= TV151ProjectCtx.Make(FOptions.Store, FOptions.LibStore, Default(TLintConfig), '', Files, '');
end;

function TFormCheck.IsAsked(const pPath, pName: string): Boolean;
begin
  Result:= (FOptions.Form = '') or MatchText(FOptions.Form, [pPath, ChangeFileExt(pPath, UNIT_EXTENSION), ChangeFileExt(ExtractFileName(pPath), '')]) or
    ((pName <> '') and SameText(FOptions.Form, pName));
end;

{ The object a line belongs to: values stand before the objects inside, so it is the last one that begins at or before the line. }
function ObjectAt(const pForm: TVisualForm; pLine: Integer): TVisualObject;
begin
  Result:= pForm.Root;
  for var Obj in pForm.Objects do
    if SameText(Obj.Path, pForm.Path) and (Obj.Line <= pLine) and (Obj.Line >= Result.Line) then
      Result:= Obj;
end;

function TFormCheck.Findings(const pForm: TVisualForm; out pMarks: TArray<TFormMark>): TArray<TFormCheckFinding>;
begin
  Result:= nil;
  pMarks:= nil;
  var List: TList<TRawFinding>;
  if not FRaw.TryGetValue(LowerCase(pForm.Path), List) then
    Exit;
  for var Raw in List do
  begin
    var Obj:= ObjectAt(pForm, Raw.Line);
    var Found: TFormCheckFinding;
    Found.No:= Length(Result) + 1;
    Found.Rule:= Raw.Rule;
    Found.Severity:= Raw.Severity;
    Found.Message:= Raw.Message;
    Found.Line:= Raw.Line;
    Found.Control:= Obj.Key;
    Found.ClsName:= Obj.ClsName;
    Found.Picture:= -1;
    Found.Frame:= if Obj.Shown = vsNoControl then TVisualRect.NotKnown(Obj.WhyNotShown)
      else TFormPainter.FrameOf(Obj, FRun.Meter, pForm.PixelsPerInch.Value);
    Result:= Result + [Found];
    if not Found.Frame.Known then
      Continue;
    var Mark: TFormMark;
    Mark.No:= Found.No;
    Mark.Obj:= Obj;
    Mark.Tip:= Raw.Message;
    pMarks:= pMarks + [Mark];
  end;
end;

procedure TFormCheck.Visit(const pForm: TVisualForm);
begin
  FSeen.AddOrSetValue(LowerCase(pForm.Path), True);
  if not IsAsked(pForm.Path, pForm.Root.ObjName) then
    Exit;
  var Marks: TArray<TFormMark>;
  var Form: TFormCheckForm:= Default(TFormCheckForm);
  Form.Path:= pForm.Path;
  Form.Name:= pForm.Root.ObjName;
  Form.PixelsPerInch:= pForm.PixelsPerInch.Value;
  Form.Findings:= Findings(pForm, Marks);
  if (pForm.RootKind = rkDataModule) and (Form.Findings = nil) then
    Exit;
  if FOptions.WithPictures and (pForm.RootKind <> rkDataModule) and ((Form.Findings <> nil) or (FOptions.Form <> '')) then
  begin
    var Painter:= TFormPainter.Create(pForm, FRun.Meter, Format('f%d', [Length(FReport.Forms) + 1]));
    try
      Form.Pictures:= Painter.Draw(Marks, FOptions.Form <> '');
    finally
      Painter.Free;
    end;
    for var I:= 0 to High(Form.Pictures) do
      for var No in Form.Pictures[I].Marks do
        Form.Findings[No - 1].Picture:= I;
  end;
  FReport.Forms:= FReport.Forms + [Form];
end;

procedure TFormCheck.NameTheRest;
begin
  for var Path in FFormFiles do
    if not FSeen.ContainsKey(LowerCase(Path)) and IsAsked(Path, '') then
      FReport.NotRead:= FReport.NotRead + [Path];
  if (FOptions.Form <> '') and (FReport.Forms = nil) and (FReport.NotRead = nil) then
    raise EFormNotFound.CreateFmt('no form %s in %s', [FOptions.Form, FOptions.DbPath]);
end;

function TFormCheck.Run: TFormCheckReport;
begin
  ReadRules;
  FRun:= TVisualRun.Create(MakeContext);
  ReadFindings;
  FRun.ForEach(Visit);
  NameTheRest;
  Result:= FReport;
end;

function BuildFormCheck(const pOptions: TFormCheckOptions): TFormCheckReport;
begin
  Result:= Default(TFormCheckReport);
  try
    var Check:= TFormCheck.Create(pOptions);
    try
      Result:= Check.Run;
    finally
      Check.Free;
    end;
  except
    on E: EFindingsSource do
      Exception.RaiseOuterException(EFormCheck.Create(E.Message));
    on E: EVisualClassTable do
      Exception.RaiseOuterException(EFormCheck.Create('the table of control classes: ' + E.Message));
  end;
end;

end.
