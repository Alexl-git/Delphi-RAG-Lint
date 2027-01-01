unit DRagLint.Report.FormCheck;

{ drag-lint 2.10, Form Check, lane FORM-V12: what the verb form-check reports: the findings of the rules of the category `visual`, sorted by
  form, each with the rectangle of its control, and the pictures.

  RULES. They come from a lint-all run with exactly these rules, so config, reviews and excluded folders count as in every lint, and a rule
  that a later unit declares in the category takes part without a change here. A rule that is OFF by default runs too: who asks for a form
  check wants them.

  WHAT IF. With changes (another font, scaling or longer texts) no lint-all runs: the rules that implement IVisualCheck look at each form
  as it is and as it would be, and the frames and pictures are those of the changed form. Nothing is written. Only the forms of the
  project itself are looked at (IsOurs). }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Core.Interfaces,
  DRagLint.Report.FormPicture,
  DRagLint.Report.FormSource,
  DRagLint.Visual.Model,
  DRagLint.Visual.Simulate;  // dl:unit DRagLint.Visual.Simulate accepted -- the names of these constants belong to that unit

const
  /// <summary>TFormCheckFinding.Change: the change makes the finding.</summary>
  FORM_CHANGE_NEW = 'new';
  /// <summary>TFormCheckFinding.Change: the finding is there with and without the change.</summary>
  FORM_CHANGE_KEPT = 'kept';
  /// <summary>TFormCheckFinding.Change: the control could not be judged without the change, so whether the finding is new is not known.</summary>
  FORM_CHANGE_UNSURE = 'unsure';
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
    /// <summary>FORM_CHANGE_NEW, FORM_CHANGE_KEPT or FORM_CHANGE_UNSURE; '' in a check without a change.</summary>
    Change: string;
  end;

  /// <summary>A place the user should look at himself: the form file shows it, but code or a text of the program decides about it.</summary>
  TFormCheckPossible = record
    /// <summary>The rule id.</summary>
    Rule: string;
    /// <summary>The control, named as in its form.</summary>
    Control: string;
    /// <summary>The class of the control.</summary>
    ClsName: string;
    /// <summary>The line in the form file; of its text when the file is binary.</summary>
    Line: Integer;
    /// <summary>What the form file shows.</summary>
    Message: string;
    /// <summary>Why it is no finding, without a full stop.</summary>
    Why: string;
    /// <summary>All of it in one line, for the reader.</summary>
    /// <returns>The line number, the rule, the message and the reason.</returns>
    function InWords: string;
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
    /// <summary>Did the changes touch a value of this form? When not, it has no findings here, also when it has some as it is. False in
    /// a check without a change.</summary>
    Touched: Boolean;
    /// <summary>Findings the change takes away, one sentence each with the line.</summary>
    Gone: TArray<string>;
    /// <summary>What the change did not do and what can no longer be judged.</summary>
    Notes: TArray<string>;
    /// <summary>What the Delphi of the project does to the sizes when it loads the form, or why that is not known; the findings and pictures are about the form
    /// after it. '' = nothing.</summary>
    Loaded: string;
    /// <summary>Places that are no findings, because code or a text of the program decides about them, in the order of the lines. Nil in a check with a
    /// change.</summary>
    Possible: TArray<TFormCheckPossible>;
    /// <summary>Controls a rule would look at and could not judge, without those of Possible: one line for each reason, with the names. Nil in a check with a change, which says
    /// in Notes what it can no longer judge.</summary>
    NotJudged: TArray<string>;
    /// <summary>The same with the names of all controls, for a program that reads the report; NotJudged names the first five.</summary>
    NotJudgedAll: TArray<string>;
    /// <summary>The file with the page of this form; set by the caller that writes it.</summary>
    Page: string;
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
    /// <summary>With pictures: also of forms without findings, and of all their pages.</summary>
    AllPictures: Boolean;
    /// <summary>Changes to try, one after the other; nil = the forms as they are.</summary>
    Changes: TArray<TVisualChange>;
    /// <summary>The same changes for the reader, one text each.</summary>
    ChangeTexts: TArray<string>;
    /// <summary>With changes: does a form belong to the project and not to a library it uses? nil = every form does.</summary>
    IsOurs: TPredicate<string>;
    /// <summary>CompilerVersion of the Delphi of the project; 0 = as the index says.</summary>
    Compiler: Integer;
    /// <summary>Fonts that stand in for others, "Old=New", several with ';' between them; '' = none.</summary>
    FontAs: string;
  end;

  /// <summary>How many texts of the forms were compared with their room, and why the others were not.</summary>
  /// <remarks>A text counts once, on the form or frame whose file holds the control.</remarks>
  TFormCheckTexts = record
    /// <summary>Texts that were measured.</summary>
    Measured: Integer;
    /// <summary>Data fields and labels whose text the program sets: only the height of a line was compared.</summary>
    HeightOnly: Integer;
    /// <summary>Texts that were not compared.</summary>
    NotMeasured: Integer;
    /// <summary>The reasons for them with the number of texts, the most frequent first.</summary>
    Reasons: TArray<TPair<string, Integer>>;
    /// <summary>All of it in one line.</summary>
    /// <returns>Without a full stop; '' when no text was looked at.</returns>
    function InWords: string;
  end;

  /// <summary>The answer.</summary>
  TFormCheckReport = record
    /// <summary>The index of the project.</summary>
    DbPath: string;
    /// <summary>The rules that took part.</summary>
    Rules: TArray<TFormCheckRule>;
    /// <summary>The forms and frames, in the order of the index. Data modules have no picture and are left out.</summary>
    Forms: TArray<TFormCheckForm>;
    /// <summary>Forms that could not be read (nothing is known about them), and forms of which a part is missing: findings on these can be
    /// missing or wrong.</summary>
    Gaps: TArray<TFormGap>;
    /// <summary>The texts that were compared with their room; empty in a check with a change.</summary>
    Texts: TFormCheckTexts;
    /// <summary>What else lint-all said: a rule that did not run, a finding that is on no form.</summary>
    Notes: TArray<string>;
    /// <summary>Fonts of the forms, or of the change, that are not on this PC, one sentence each. Every text in them was measured with another
    /// font, so this belongs at the top of the answer.</summary>
    MissingFonts: TArray<string>;
    /// <summary>The changes that were tried; nil in a check of the forms as they are.</summary>
    WhatIf: TArray<string>;
    /// <summary>The number of findings on all forms.</summary>
    /// <returns>The sum.</returns>
    function FindingCount: Integer;
    /// <summary>The number of findings on all forms that a change makes.</summary>
    /// <returns>The sum of the new ones; 0 in a check without a change.</returns>
    function NewCount: Integer;
    /// <summary>The number of possible places on all forms.</summary>
    /// <returns>The sum; never part of FindingCount.</returns>
    function PossibleCount: Integer;
  end;

/// <summary>Checks the forms of an indexed project.</summary>
/// <param name="pOptions">What to check.</param>
/// <returns>The report. Read-only on the index and the sources.</returns>
/// <exception cref="EFormNotFound">The index holds no such form.</exception>
/// <exception cref="EFormCheck">lint-all did not run, the table of control classes is missing, or FontAs cannot be read.</exception>
/// <remarks>With FontAs or Compiler the setting stays for the process: the lint-all that is started takes it too.</remarks>
function BuildFormCheck(const pOptions: TFormCheckOptions): TFormCheckReport;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.JSON,
  System.Math,
  System.StrUtils,
  System.Generics.Defaults,
  DRagLint.Lint.Config,
  DRagLint.Lint.RuleCatalog,
  DRagLint.Report.FindingsSource,
  DRagLint.Report.Fonts,
  DRagLint.Report.FontsInstalled,
  DRagLint.Lint.TargetCompiler,
  DRagLint.V151.Api,
  DRagLint.V300.VisualChecks,
  DRagLint.V300.VisualCut,  // dl:unit DRagLint.V300.VisualCut accepted -- the names of the rules belong to that unit
  DRagLint.V300.VisualRun,
  DRagLint.Visual.ClassFacts,
  DRagLint.Visual.LoadScale,
  DRagLint.Visual.MissingFonts;

const
  FORM_EXTENSION = '.dfm';
  UNIT_EXTENSION = '.pas';
  FONT_MISSING = 'the font %s is not on this PC, Windows draws %s instead: sizes and cut-off texts of controls in this font are not reliable here';

type
  { A finding as lint-all or a check wrote it. }
  TRawFinding = record
    Rule, Severity, Path, Message, Change: string;
    Line: Integer;
    ObjNo: Integer; { NO_OBJECT: the object is the one the line belongs to }
  end;

  TFormCheck = class
  strict private
    FOptions: TFormCheckOptions;
    FReport: TFormCheckReport;
    FHold: IVisualRunHold;
    FRun: TVisualRun; { of FHold }
    FChecks: TArray<IVisualCheck>;
    FSeverity: TDictionary<string, string>; { by rule }
    FRaw: TObjectDictionary<string, TList<TRawFinding>>; { by form file, lower case }
    FFonts: TFontLookup;
    FReasons: TDictionary<string, Integer>; { texts not measured, by reason }
    procedure CountTexts(const pLook: TVisualLook);
    procedure SortReasons;

    procedure ReadRules;
    procedure ReadFindings;
    function GapPaths: TArray<string>;
    function MakeContext: TV151ProjectCtx;
    function IsAsked(const pPath, pName: string): Boolean;
    function Findings(const pForm: TVisualForm; const pRaw: TArray<TRawFinding>; out pMarks: TArray<TFormMark>): TArray<TFormCheckFinding>;
    function RawOf(const pFindings: TArray<TVisualFinding>; const pChange: string): TArray<TRawFinding>;
    procedure Describe(const pForm: TVisualForm; const pRaw: TArray<TRawFinding>; var pResult: TFormCheckForm);
    procedure TryChanges(const pForm: TVisualForm; var pResult: TFormCheckForm);

    procedure ReadNotJudged(const pForm: TVisualForm; var pResult: TFormCheckForm);
    procedure Visit(const pForm: TVisualForm);
    procedure AddMissing(const pFont, pDrawnWith: string);
    procedure NoteChangedFonts;
    procedure NameTheRest;
  public
    constructor Create(const pOptions: TFormCheckOptions);
    destructor Destroy; override;
    function Run: TFormCheckReport;
  end;

function TFormCheckTexts.InWords: string;
const
  NAMED = 6;
begin
  if Measured + HeightOnly + NotMeasured = 0 then
    Exit('');
  Result:= Format('texts: %d measured, %d compared in height only (data, or a text the program sets), %d not measured', [Measured, HeightOnly, NotMeasured]);
  var Rest:= NotMeasured;
  var Named_: TArray<string>:= [];
  for var Reason in Copy(Reasons, 0, NAMED) do
  begin
    Named_:= Named_ + [Format('%d: %s', [Reason.Value, Reason.Key])];
    Dec(Rest, Reason.Value);
  end;
  if Rest > 0 then
    Named_:= Named_ + [Format('%d for other reasons', [Rest])];
  if Reasons <> nil then
    Result:= Result + ' (' + string.Join('; ', Named_) + ')';
end;

function TFormCheckPossible.InWords: string;
begin
  Result:= Format('line %d [%s] %s Not certain: %s.', [Line, Rule, Message, Why]);
end;

function TFormCheckReport.PossibleCount: Integer;
begin
  Result:= 0;
  for var Form in Forms do
    Inc(Result, Length(Form.Possible));
end;

function TFormCheckReport.FindingCount: Integer;
begin
  Result:= 0;
  for var Form in Forms do
    Inc(Result, Length(Form.Findings));
end;

function TFormCheckReport.NewCount: Integer;
begin
  Result:= 0;
  for var Form in Forms do
    for var Finding in Form.Findings do
      if Finding.Change = FORM_CHANGE_NEW then
        Inc(Result);
end;

constructor TFormCheck.Create(const pOptions: TFormCheckOptions);
begin
  inherited Create;
  FOptions:= pOptions;
  FReport.DbPath:= pOptions.DbPath;
  FRaw:= TObjectDictionary<string, TList<TRawFinding>>.Create([doOwnsValues]);
  FReasons:= TDictionary<string, Integer>.Create;

  FSeverity:= TDictionary<string, string>.Create;
end;

destructor TFormCheck.Destroy;
begin
  FChecks:= nil; { they use the run }
  FHold:= nil;
  FSeverity.Free;

  FReasons.Free;
  FRaw.Free;
  inherited;
end;

procedure TFormCheck.ReadRules;
begin
  var Others: TArray<string>:= nil;
  var Comparing:= VisualCheckRules;
  for var Info in TRuleCatalog.BuildCatalog('', FORM_CHECK_CATEGORY, False) do
  begin
    FSeverity.AddOrSetValue(Info.Id, Info.DefaultSeverity);
    if (FOptions.Changes <> nil) and not MatchText(Info.Id, Comparing) then
    begin
      Others:= Others + [Info.Id];
      Continue;
    end;
    var Rule: TFormCheckRule;
    Rule.Id:= Info.Id;
    Rule.Title:= Info.Title;
    Rule.OnByDefault:= Info.DefaultEnabled;
    FReport.Rules:= FReport.Rules + [Rule];
  end;
  if Others <> nil then
    FReport.Notes:= FReport.Notes + ['these rules cannot compare a form with a change and were left out: ' + string.Join(', ', Others)];
end;

function TFormCheck.GapPaths: TArray<string>;
begin
  Result:= nil;
  for var Gap in FRun.Tree.Gaps do
    Result:= Result + [Gap.Path];
end;

{ A finding on a form goes to that form, any other becomes a note of a check of the whole project. }
procedure TFormCheck.ReadFindings;
const
  DEFINE_FACTOR = 10; { CompilerVersion 13 = VER130 }
begin
  var Ids: TArray<string>:= nil;
  for var Rule in FReport.Rules do
    Ids:= Ids + [Rule.Id];
  var More: TArray<string>:= ['--rule', string.Join(',', Ids)];
  if FOptions.LibraryDb <> '' then
    More:= More + ['--library-db', FOptions.LibraryDb];
  if FOptions.Compiler > 0 then
    More:= More + ['--target-compiler', Format('VER%d', [FOptions.Compiler * DEFINE_FACTOR])]; { a plain 13 would be Delphi 13 }
  var Note: string;
  var Items:= RunLintAllFindings(FOptions.DbPath, '', Note, nil, More);
  try
    Note:= NoteWithoutFiles(Note, GapPaths);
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
      Raw.ObjNo:= NO_OBJECT;
      Raw.Change:= '';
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
end;

function TFormCheck.MakeContext: TV151ProjectCtx;
begin
  var Files: TArray<string>:= nil;
  for var Stamp in FOptions.Store.GetAllFileStamps do
    if SameText(ExtractFileExt(Stamp.Path), UNIT_EXTENSION) then
      Files:= Files + [Stamp.Path];
  Result:= TV151ProjectCtx.Make(FOptions.Store, FOptions.LibStore, Default(TLintConfig), '', Files, '');
end;

function TFormCheck.IsAsked(const pPath, pName: string): Boolean;
begin
  Result:= (FOptions.Form = '') or MatchText(FOptions.Form, [pPath, ChangeFileExt(pPath, UNIT_EXTENSION), ChangeFileExt(ExtractFileName(pPath), '')]) or
    ((pName <> '') and SameText(FOptions.Form, pName)) or MatchText(ExpandFileName(FOptions.Form), [pPath, ChangeFileExt(pPath, UNIT_EXTENSION)]);
end;

{ The object a line belongs to: values stand before the objects inside, so it is the last one that begins at or before the line. }
function ObjectAt(const pForm: TVisualForm; pLine: Integer): TVisualObject;
begin
  Result:= pForm.Root;
  for var Obj in pForm.Objects do
    if SameText(Obj.Path, pForm.Path) and (Obj.Line <= pLine) and (Obj.Line >= Result.Line) then
      Result:= Obj;
end;

function TFormCheck.Findings(const pForm: TVisualForm; const pRaw: TArray<TRawFinding>; out pMarks: TArray<TFormMark>): TArray<TFormCheckFinding>;
begin
  Result:= nil;
  pMarks:= nil;
  var Sorted:= Copy(pRaw);
  TArray.Sort<TRawFinding>(Sorted, TComparer<TRawFinding>.Construct(
    function(const pLeft, pRight: TRawFinding): Integer
    begin
      Result:= pLeft.Line - pRight.Line;
      if Result = 0 then
        Result:= CompareStr(pLeft.Rule + pLeft.Message, pRight.Rule + pRight.Message);
    end));
  for var Raw in Sorted do
  begin
    var Obj:= if Raw.ObjNo = NO_OBJECT then ObjectAt(pForm, Raw.Line) else pForm.Objects[Raw.ObjNo];
    var Found: TFormCheckFinding;
    Found.No:= Length(Result) + 1;
    Found.Rule:= Raw.Rule;
    Found.Severity:= Raw.Severity;
    Found.Message:= Raw.Message;
    Found.Line:= Raw.Line;
    Found.Control:= Obj.Key;
    Found.ClsName:= Obj.ClsName;
    Found.Picture:= -1;
    Found.Change:= Raw.Change;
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

{ The findings and pictures of a form in its present state. }
procedure TFormCheck.Describe(const pForm: TVisualForm; const pRaw: TArray<TRawFinding>; var pResult: TFormCheckForm);
begin
  var Marks: TArray<TFormMark>;
  pResult.PixelsPerInch:= pForm.PixelsPerInch.Value;
  pResult.Loaded:= LoadText(pForm);
  pResult.Findings:= Findings(pForm, pRaw, Marks);
  var All:= FOptions.AllPictures or (FOptions.Form <> '');
  if not FOptions.WithPictures or (pForm.RootKind = rkDataModule) or (pResult.Findings = nil) and not All then
    Exit;
  var Painter:= TFormPainter.Create(pForm, FRun.Meter, Format('f%d', [Length(FReport.Forms) + 1]));
  try
    pResult.Pictures:= Painter.Draw(Marks, All);
  finally
    Painter.Free;
  end;
  for var I:= 0 to High(pResult.Pictures) do
    for var No in pResult.Pictures[I].Marks do
      pResult.Findings[No - 1].Picture:= I;
end;

function TFormCheck.RawOf(const pFindings: TArray<TVisualFinding>; const pChange: string): TArray<TRawFinding>;
begin
  Result:= nil;
  for var Finding in pFindings do
  begin
    var Raw: TRawFinding;
    Raw.Rule:= Finding.Rule;
    if not FSeverity.TryGetValue(Finding.Rule, Raw.Severity) then
      Raw.Severity:= '';
    Raw.Path:= Finding.Path;
    Raw.Message:= Finding.Text;
    Raw.Change:= pChange;
    Raw.Line:= Finding.Line;
    Raw.ObjNo:= Finding.ObjNo;
    Result:= Result + [Raw];
  end;
end;

procedure TFormCheck.TryChanges(const pForm: TVisualForm; var pResult: TFormCheckForm);
begin
  var Difference:= SimulateChange(pForm, FOptions.Changes, FChecks, FRun.Loading);
  pResult.Touched:= Difference.Touched;
  pResult.Notes:= Difference.Notes;
  if not Difference.Touched then
  begin
    pResult.Notes:= pResult.Notes + ['the change touches no value of this form; it is shown as it is, without its findings'];
    var AsItIs:= pResult;
    WhileChanged(pForm, FRun.Loading,
      procedure
      begin
        Describe(pForm, nil, AsItIs);
      end);
    pResult:= AsItIs;
    Exit;
  end;
  for var Finding in Difference.Gone do
    pResult.Gone:= pResult.Gone + [Format('line %d %s: %s', [Finding.Line, Finding.Rule, Finding.Text])];
  if Difference.NoLonger <> nil then
    pResult.Notes:= pResult.Notes + [Format('%d control(s) cannot be judged after the change, the first one is %s: %s',
      [Length(Difference.NoLonger), Difference.NoLonger[0].Key, Difference.NoLonger[0].Why])];
  var Raw:= RawOf(Difference.New, FORM_CHANGE_NEW) + RawOf(Difference.Kept, FORM_CHANGE_KEPT) + RawOf(Difference.Unsure, FORM_CHANGE_UNSURE);
  var Changed:= pResult;
  WhileChanged(pForm, FOptions.Changes + FRun.Loading,
    procedure
    begin
      Describe(pForm, Raw, Changed);
    end);
  pResult:= Changed;
end;

{ A finding of another form about the same text is not counted here: a check is asked for the controls of its form only. }
procedure TFormCheck.CountTexts(const pLook: TVisualLook);
const
  HIDDEN = ' has Visible = False';
begin
  Inc(FReport.Texts.Measured, pLook.MeasuredCount(False));
  Inc(FReport.Texts.HeightOnly, pLook.MeasuredCount(True));
  for var Item in pLook.NotJudged do
  begin
    if not MatchStr(Item.Rule, [RULE_TEXT_CUT, RULE_CAPTION_CUT]) then
      Continue;
    Inc(FReport.Texts.NotMeasured);
    var Why:= Item.Why;
    if EndsText(HIDDEN, Why) then { the name of the hidden control or parent stands before it }
      Why:= 'the control or a parent' + HIDDEN;
    var Count: Integer;
    if not FReasons.TryGetValue(Why, Count) then
      Count:= 0;
    FReasons.AddOrSetValue(Why, Count + 1);
  end;
end;

procedure TFormCheck.SortReasons;
begin
  FReport.Texts.Reasons:= FReasons.ToArray;
  TArray.Sort<TPair<string, Integer>>(FReport.Texts.Reasons, TComparer<TPair<string, Integer>>.Construct(
    function(const pLeft, pRight: TPair<string, Integer>): Integer
    begin
      Result:= pRight.Value - pLeft.Value;
      if Result = 0 then
        Result:= CompareText(pLeft.Key, pRight.Key);
    end));
end;

procedure ReadPossible(const pForm: TVisualForm; const pLook: TVisualLook; var pResult: TFormCheckForm);
begin
  for var Item in pLook.Possible do
  begin
    var Place: TFormCheckPossible;
    Place.Rule:= Item.Finding.Rule;
    Place.Control:= Item.Finding.Key;
    Place.ClsName:= pForm.Objects[Item.Finding.ObjNo].ClsName;
    Place.Line:= Item.Finding.Line;
    Place.Message:= Item.Finding.Text;
    Place.Why:= Item.Why;
    pResult.Possible:= pResult.Possible + [Place];
  end;
  TArray.Sort<TFormCheckPossible>(pResult.Possible, TComparer<TFormCheckPossible>.Construct(
    function(const pLeft, pRight: TFormCheckPossible): Integer
    begin
      Result:= pLeft.Line - pRight.Line;
      if Result = 0 then
        Result:= CompareText(pLeft.Rule + pLeft.Message, pRight.Rule + pRight.Message);
    end));
end;

{ Does a possible place name the control, for the same rule or with the same reason? Then nothing is left to say. }
function IsPossible(const pLook: TVisualLook; const pItem: TVisualNotJudged): Boolean;
begin
  Result:= False;
  for var Place in pLook.Possible do
    if (SameText(Place.Finding.Rule, pItem.Rule) or Place.Why.EndsWith(pItem.Why)) and ((Place.Finding.ObjNo = pItem.ObjNo) or (Place.Finding.OtherNo = pItem.ObjNo)) then
      Exit(True);
end;

{ One line for each reason, in the order of the form. A control that several rules could not judge is named once. }
procedure TFormCheck.ReadNotJudged(const pForm: TVisualForm; var pResult: TFormCheckForm);
const
  NAMED = 5;
begin
  var Look:= TVisualLook.Create;
  var Controls:= TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
  try
    for var Check in FChecks do
      Check.Look(pForm, Look);
    CountTexts(Look);
    ReadPossible(pForm, Look, pResult);
    var Reasons: TArray<string>:= nil;
    for var Item in Look.NotJudged do
    begin
      if IsPossible(Look, Item) then
        Continue;
      var Keys: TStringList;
      if not Controls.TryGetValue(Item.Why, Keys) then
      begin
        Keys:= TStringList.Create;
        Controls.Add(Item.Why, Keys);
        Reasons:= Reasons + [Item.Why];
      end;
      if Keys.IndexOf(Item.Key) < 0 then
        Keys.Add(Item.Key);
    end;
    for var Reason in Reasons do
    begin
      var Keys:= Controls[Reason];
      var Names:= string.Join(', ', Keys.ToStringArray, 0, Min(NAMED, Keys.Count));
      if Keys.Count > NAMED then
        Names:= Format('%s and %d more', [Names, Keys.Count - NAMED]);
      pResult.NotJudged:= pResult.NotJudged + [Format('%s: %s', [Names, Reason])];
      pResult.NotJudgedAll:= pResult.NotJudgedAll + [Format('%s: %s', [string.Join(', ', Keys.ToStringArray), Reason])];
    end;
  finally
    Controls.Free;
    Look.Free;
  end;
end;

procedure TFormCheck.AddMissing(const pFont, pDrawnWith: string);
begin
  var Line:= Format(FONT_MISSING, [pFont, if pDrawnWith = '' then 'another font' else pDrawnWith]);
  if not MatchStr(Line, FReport.MissingFonts) then
    FReport.MissingFonts:= FReport.MissingFonts + [Line];
end;

{ The font to try can be missing as well. }
procedure TFormCheck.NoteChangedFonts;
begin
  for var Change in FOptions.Changes do
    if Change.Kind = vcFont then
    begin
      var Here:= LookAtFont(FFonts, Change.ToFont);
      if Here.State = fstMissing then
        AddMissing(Change.ToFont, Here.DrawnWith);
    end;
end;

procedure TFormCheck.Visit(const pForm: TVisualForm);
begin
  if not IsAsked(pForm.Path, pForm.Root.ObjName) then
    Exit;
  var Form: TFormCheckForm:= Default(TFormCheckForm);
  Form.Path:= pForm.Path;
  Form.Name:= pForm.Root.ObjName;
  if FOptions.Changes <> nil then
  begin
    if (pForm.RootKind = rkDataModule) or Assigned(FOptions.IsOurs) and not FOptions.IsOurs(pForm.Path) then
      Exit;
    TryChanges(pForm, Form);
  end
  else
  begin
    var List: TList<TRawFinding>;
    var Raw: TArray<TRawFinding>:= if FRaw.TryGetValue(LowerCase(pForm.Path), List) then List.ToArray else nil;
    if (pForm.RootKind = rkDataModule) and (Raw = nil) then
      Exit;
    Describe(pForm, Raw, Form);
    if pForm.RootKind <> rkDataModule then
      ReadNotJudged(pForm, Form);
  end;
  for var Place in MissingFontsOf(pForm, FFonts) do
    AddMissing(Place.Font, Place.DrawnWith);
  FReport.Forms:= FReport.Forms + [Form];
end;

{ A form asked for by the name of its object, not of its file, is known by the forms that were checked. }
procedure TFormCheck.NameTheRest;
begin
  FReport.Gaps:= NameFormGaps(FRun.Tree.Gaps,
    function(pPath: string): Boolean
    begin
      Result:= IsAsked(pPath, '');
      for var Form in FReport.Forms do
        Result:= Result or SameText(Form.Path, pPath);
    end);
  if (FOptions.Form <> '') and (FReport.Forms = nil) and (FReport.Gaps = nil) then
    raise EFormNotFound.CreateFmt('no form %s in %s', [FOptions.Form, FOptions.DbPath]);
end;

function TFormCheck.Run: TFormCheckReport;
begin
  ReadRules;
  if FOptions.Compiler > 0 then
    SetActiveTargetCompiler(FOptions.Compiler);
  if FOptions.FontAs <> '' then
    SetEnvironmentVariable(ENV_FONT_AS, PChar(FOptions.FontAs));
  FHold:= TVisualSharing.Take(MakeContext);
  FRun:= FHold.Run;
  if FOptions.Compiler > 0 then
    FRun.Compiler:= FOptions.Compiler;
  if FOptions.FontAs <> '' then
  begin
    var Fault:= FRun.UseFontsAs(FOptions.FontAs);
    if Fault <> '' then
      raise EFormCheck.Create(Fault);
  end;
  if LoadBehaviourOf(FRun.Compiler) = lbNotKnown then
    FReport.Notes:= FReport.Notes + [Format('what %s does with TextHeight when it loads a form was not measured: the forms are shown with the numbers of their files', [CompilerDisplayName(FRun.Compiler)])];
  FReport.WhatIf:= FOptions.ChangeTexts;
  FFonts:= InstalledFontLookup();
  NoteChangedFonts;
  if FOptions.Changes = nil then
    ReadFindings;
  FChecks:= AllVisualChecks(FRun);
  if FOptions.Changes = nil then
    FRun.ForEachLoaded(Visit)
  else
    FRun.ForEach(Visit); { SimulateChange loads the form both times }
  NameTheRest;
  SortReasons;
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
