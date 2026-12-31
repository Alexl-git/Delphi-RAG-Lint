unit DRagLint.Report.FormCheckHtml;

{ drag-lint 2.10, Form Check, lane FORM-V12: the page of `form-check --html`. Pure: the report in, one HTML text out. No script: a number in
  the list is a link to its frame in the picture and the frame is a link back. }

interface

uses
  DRagLint.Report.FormCheck; // dl:unit DRagLint.Report.FormCheck accepted -- the title of the page is the name of the check, owned by the report

const
  /// <summary>One page with every form.</summary>
  ALL_FORMS = -1;

/// <summary>The page as one HTML document.</summary>
/// <param name="pReport">The report, built with pictures.</param>
/// <param name="pOnly">Index into Forms: a page with this form alone; ALL_FORMS = one page with every form.</param>
/// <returns>7-bit text; style and pictures are inside and nothing is fetched. The page follows the light or dark setting of the reader; the
/// pictures keep the colours of a Windows form.</returns>
/// <remarks>Each place is a draglint:// link.</remarks>
function FormCheckHtml(const pReport: TFormCheckReport; pOnly: Integer = ALL_FORMS): string;

implementation

uses
  System.SysUtils,
  DRagLint.Charts.Text,
  DRagLint.Report.FormCheckName,  // dl:unit DRagLint.Report.FormCheckName accepted -- the names of these constants belong to that unit
  DRagLint.Site.Html;

const
  LF = #10;
  PAGE_STYLE =
    ':root{color-scheme:light dark;--bg:#f4f6f9;--card:#fff;--ink:#1b2430;--muted:#566274;--line:#d5dbe4;--accent:#1d5fc2;--hit:#fde3e5}' + LF +
    '@media (prefers-color-scheme:dark){:root{--bg:#12161c;--card:#1c232d;--ink:#e5e9ef;--muted:#a0acbb;--line:#364150;--accent:#82b1ff;--hit:#57262c}}' + LF +
    '*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.45 "Segoe UI",system-ui,sans-serif}' + LF +
    'header{padding:12px 20px;background:var(--card);border-bottom:1px solid var(--line)}h1{font-size:19px;margin:0}h2{font-size:16px;margin:0 0 4px}p{margin:4px 0}h1,h2,p{overflow-wrap:anywhere}' + LF +
    'main{max-width:1600px;margin:0 auto;padding:14px 20px}.muted{color:var(--muted)}a{color:var(--accent);text-decoration:none}main a:hover{text-decoration:underline}' + LF +
    ':focus-visible{outline:2px solid var(--accent);outline-offset:2px}' + LF +
    'section{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:12px 16px;margin:0 0 16px}' + LF +
    '.form-body{display:flex;flex-wrap:wrap;gap:16px;align-items:flex-start}.pictures{flex:1 1 480px;min-width:0}.list{flex:1 1 380px;min-width:0}' + LF +
    'figure{margin:8px 0}figcaption{color:var(--muted);font-size:13px;margin-bottom:4px}svg.form{max-width:100%;height:auto;background:#fff;border:1px solid var(--line)}' + LF +
    'svg a:target .mark{fill-opacity:.35;stroke-width:4}' + LF +
    'ol{list-style:none;margin:0;padding:0}li{padding:6px 8px;border-top:1px solid var(--line);overflow-wrap:anywhere}li:target{background:var(--hit)}' + LF +
    '.no{display:inline-block;min-width:22px;padding:0 5px;margin-right:8px;border-radius:4px;background:#d1242f;color:#fff;font-weight:600;text-align:center}' + LF +
    '.rule{color:var(--muted);font-size:13px}.wide{overflow-x:auto}table{border-collapse:collapse}th,td{text-align:left;padding:3px 18px 3px 0;border-bottom:1px solid var(--line)}td.num{text-align:right}';

type
  TFormCheckPage = class
  strict private
    FReport: TFormCheckReport;
    FOnly: Integer;
    FText: TStringBuilder;
    class function Counted(pCount: Integer; const pOne, pMany: string): string; static;
    function IsAlone: Boolean;
    function Summary: string;
    procedure AddWhatIf;
    procedure AddOverview;
    procedure AddFinding(const pForm: TFormCheckForm; const pFinding: TFormCheckFinding; pFormNo: Integer);
    procedure AddLines(const pHeading: string; const pLines: TArray<string>);
    procedure AddForm(pIndex: Integer);
    procedure AddNamed(const pHeading: string; const pItems: TArray<string>);
    procedure AddGaps;
    procedure AddNotJudged;
    procedure AddPossible(const pForm: TFormCheckForm);
    procedure AddOtherPossible;
    procedure AddRules;
  public
    constructor Create(const pReport: TFormCheckReport; pOnly: Integer);
    destructor Destroy; override;
    function Build: string;
  end;

constructor TFormCheckPage.Create(const pReport: TFormCheckReport; pOnly: Integer);
begin
  inherited Create;
  FReport:= pReport;
  FOnly:= pOnly;
  FText:= TStringBuilder.Create;
end;

destructor TFormCheckPage.Destroy;
begin
  FText.Free;
  inherited;
end;

class function TFormCheckPage.Counted(pCount: Integer; const pOne, pMany: string): string;
begin
  Result:= Format('%d %s', [pCount, if pCount = 1 then pOne else pMany]);
end;

function TFormCheckPage.IsAlone: Boolean;
begin
  Result:= (FOnly <> ALL_FORMS) or (Length(FReport.Forms) = 1);
end;

{ `3 findings in 2 forms`, `3 findings` of one form; with a change the new ones too }
function TFormCheckPage.Summary: string;
begin
  var Count:= FReport.FindingCount;
  var Made:= FReport.NewCount;
  if FOnly <> ALL_FORMS then
  begin
    Count:= Length(FReport.Forms[FOnly].Findings);
    Made:= 0;
    for var Finding in FReport.Forms[FOnly].Findings do
      if Finding.Change = FORM_CHANGE_NEW then
        Inc(Made);
  end;
  var Possible:= if FOnly = ALL_FORMS then FReport.PossibleCount else Length(FReport.Forms[FOnly].Possible);
  Result:= Counted(Count, 'finding', 'findings');
  if FReport.WhatIf <> nil then
    Result:= Result + Format(' (%d new)', [Made]);
  if not IsAlone then
    Result:= Result + ' in ' + Counted(Length(FReport.Forms), 'form', 'forms');
  if Possible > 0 then
    Result:= Result + '; ' + Counted(Possible, 'possible place', 'possible places') + ' to look at yourself';
end;

procedure TFormCheckPage.AddWhatIf;
begin
  if FReport.WhatIf <> nil then
    FText.AppendFormat('<p>What if: %s. The pictures show the changed forms; nothing was written.</p>', [HtmlEscape(string.Join('; ', FReport.WhatIf))]);
end;

{ The forms with findings, each a link to its picture; not needed for one form. }
procedure TFormCheckPage.AddOverview;
begin
  if IsAlone then
    Exit;
  FText.Append('<section><h2>Forms with findings</h2><div class="wide"><table><tr><th>Form</th><th>Findings</th><th>File</th></tr>' + LF);
  var Clean:= 0;
  for var I:= 0 to High(FReport.Forms) do
  begin
    var Form:= FReport.Forms[I];
    if Form.Findings = nil then
      Inc(Clean)
    else
      FText.AppendFormat('<tr><td><a href="#f%d">%s</a></td><td class="num">%d</td><td>%s</td></tr>' + LF, [I + 1, HtmlEscape(Form.Name), Length(Form.Findings),
        HtmlEscape(ExtractFileName(Form.Path))]);
  end;
  FText.AppendFormat('</table></div><p class="muted">Without findings: %s.</p></section>' + LF, [Counted(Clean, 'form', 'forms')]);
end;

procedure TFormCheckPage.AddFinding(const pForm: TFormCheckForm; const pFinding: TFormCheckFinding; pFormNo: Integer);
begin
  FText.AppendFormat('<li id="f%dr%d">', [pFormNo, pFinding.No]);
  if pFinding.Picture >= 0 then
    FText.AppendFormat('<a class="no" href="#f%dm%d">%1:d</a>', [pFormNo, pFinding.No])
  else
    FText.AppendFormat('<span class="no">%d</span>', [pFinding.No]);
  if pFinding.Change = FORM_CHANGE_NEW then
    FText.Append('<b>new</b> ')
  else if pFinding.Change = FORM_CHANGE_UNSURE then
    FText.Append('<b>not judged before</b> ');
  FText.AppendFormat('%s <span class="rule">%s, <a href="%s">line %d</a>', [HtmlEscape(pFinding.Message), HtmlEscape(pFinding.Rule), RowHref(pForm.Path, pFinding.Line),
    pFinding.Line]);
  if pFinding.Picture < 0 then
    FText.Append('; not in the picture: ').Append(HtmlEscape(if pFinding.Frame.Known then 'its page is hidden' else pFinding.Frame.Why));
  FText.Append('</span></li>' + LF);
end;

procedure TFormCheckPage.AddLines(const pHeading: string; const pLines: TArray<string>);
begin
  if pLines = nil then
    Exit;
  FText.AppendFormat('<p><b>%s</b></p><ul>', [HtmlEscape(pHeading)]);
  for var Line in pLines do
    FText.Append('<li>').Append(HtmlEscape(Line)).Append('</li>' + LF);
  FText.Append('</ul>');
end;

{ Closed at first: these are no findings. }
procedure TFormCheckPage.AddPossible(const pForm: TFormCheckForm);
begin
  if pForm.Possible = nil then
    Exit;
  FText.AppendFormat('<details><summary><b>Possible, look yourself (%d)</b></summary><ul>', [Length(pForm.Possible)]);
  for var Place in pForm.Possible do
    FText.AppendFormat('<li>%s <i>Not certain: %s.</i> <span class="rule">%s, <a href="%s">line %d</a></span></li>' + LF, [HtmlEscape(Place.Message), HtmlEscape(Place.Why),
      HtmlEscape(Place.Rule), RowHref(pForm.Path, Place.Line), Place.Line]);
  FText.Append('</ul></details>');
end;

{ The forms without findings have no section of their own. }
procedure TFormCheckPage.AddOtherPossible;
begin
  if FOnly <> ALL_FORMS then
    Exit;
  var IsFirst:= True;
  for var Form in FReport.Forms do
    if (Form.Findings = nil) and (Form.Pictures = nil) and (Form.Possible <> nil) then
    begin
      if IsFirst then
        FText.Append('<section><h2>Possible, on forms without findings</h2>');
      IsFirst:= False;
      FText.Append('<p>').Append(HtmlEscape(Form.Name)).Append('</p>');
      AddPossible(Form);
    end;
  if not IsFirst then
    FText.Append('</section>' + LF);
end;

procedure TFormCheckPage.AddForm(pIndex: Integer);
begin
  var Form:= FReport.Forms[pIndex];
  if (Form.Findings = nil) and (Form.Pictures = nil) then
    Exit;
  FText.AppendFormat('<section id="f%d"><h2>%s</h2><p class="muted">%s, <a href="%s">%s</a>, %d pixels per inch</p>' + LF + '<div class="form-body"><div class="pictures">',
    [pIndex + 1, HtmlEscape(Form.Name), Counted(Length(Form.Findings), 'finding', 'findings'), RowHref(Form.Path, 1), HtmlEscape(Form.Path), Form.PixelsPerInch]);
  for var Picture in Form.Pictures do
    FText.Append('<figure><figcaption>').Append(if Picture.PageName = '' then 'As it opens' else 'Page ' + HtmlEscape(Picture.PageName)).Append('</figcaption>' + LF)
      .Append(Picture.Svg).Append(LF + '</figure>' + LF);
  FText.Append('</div><div class="list">');
  if Form.Findings <> nil then
  begin
    FText.Append('<ol>' + LF);
    for var Finding in Form.Findings do
      AddFinding(Form, Finding, pIndex + 1);
    FText.Append('</ol>');
  end
  else
    FText.Append('<p>No findings.</p>');
  if Form.Loaded <> '' then
    AddLines('When the form is loaded', [Form.Loaded]);
  AddLines('No longer a finding', Form.Gone);
  AddLines('Notes', Form.Notes);
  AddPossible(Form);
  AddLines('Not judged', Form.NotJudged);
  FText.Append('</div></div></section>' + LF);
end;

procedure TFormCheckPage.AddNamed(const pHeading: string; const pItems: TArray<string>);
begin
  if pItems = nil then
    Exit;
  FText.AppendFormat('<section><h2>%s</h2><ol>', [HtmlEscape(pHeading)]);
  for var Item in pItems do
    FText.Append('<li>').Append(HtmlEscape(Item)).Append('</li>' + LF);
  FText.Append('</ol></section>' + LF);
end;

{ On the page of one form only its own gap. }
procedure TFormCheckPage.AddGaps;
begin
  var Lines: TArray<string>:= nil;
  for var Gap in FReport.Gaps do
    if (FOnly = ALL_FORMS) or SameText(Gap.Path, FReport.Forms[FOnly].Path) then
      Lines:= Lines + [Gap.Path + ': ' + Gap.Reason];
  AddNamed('Forms that could not be read, or only partly', Lines);
end;

{ A form without findings has no section of its own, but it is not proved to be in order. }
procedure TFormCheckPage.AddNotJudged;
begin
  if FOnly <> ALL_FORMS then
    Exit;
  var Lines: TArray<string>:= nil;
  for var Form in FReport.Forms do
    if (Form.Findings = nil) and (Form.Pictures = nil) then
      for var Line in Form.NotJudged do
        Lines:= Lines + [Form.Name + ', ' + Line];
  AddNamed('Not judged, on forms without findings', Lines);
end;

procedure TFormCheckPage.AddRules;
begin
  FText.Append('<section><h2>Rules</h2><div class="wide"><table><tr><th>Rule</th><th>Reports</th><th>In lint-all</th></tr>' + LF);
  for var Rule in FReport.Rules do
    FText.AppendFormat('<tr><td>%s</td><td>%s</td><td>%s</td></tr>' + LF, [HtmlEscape(Rule.Id), HtmlEscape(Rule.Title), if Rule.OnByDefault then 'on' else 'off']);
  FText.Append('</table></div></section>' + LF);
end;

function TFormCheckPage.Build: string;
begin
  var Subject:= if FOnly <> ALL_FORMS then FReport.Forms[FOnly].Name else if IsAlone then FReport.Forms[0].Name else ChangeFileExt(ExtractFileName(FReport.DbPath), '');
  FText.AppendFormat('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>%s: %s</title><style>' + LF,
    [FORM_CHECK_TITLE, HtmlEscape(Subject)]);
  FText.Append(PAGE_STYLE).Append(LF + '</style></head><body>' + LF);
  FText.AppendFormat('<header><h1>%s: %s</h1><p class="muted">%s. Drawn from the form files, not from the running program: colours, images and data are missing.</p>' + LF,
    [FORM_CHECK_TITLE, HtmlEscape(Subject), Summary]);
  for var Font in FReport.MissingFonts do
    FText.AppendFormat('<p><strong>Warning:</strong> %s.</p>' + LF, [HtmlEscape(Font)]);
  AddWhatIf;
  if (FOnly = ALL_FORMS) and (FReport.Texts.InWords <> '') then
    FText.AppendFormat('<p class="muted">%s.</p>' + LF, [HtmlEscape(FReport.Texts.InWords)]);
  FText.Append('</header><main>' + LF);
  AddOverview;
  for var I:= 0 to High(FReport.Forms) do
    if (FOnly = ALL_FORMS) or (FOnly = I) then
      AddForm(I);
  AddGaps;
  AddNamed('Notes', FReport.Notes);
  AddOtherPossible;
  AddNotJudged;
  AddRules;
  FText.Append('</main></body></html>' + LF);
  Result:= FText.ToString;
end;

function FormCheckHtml(const pReport: TFormCheckReport; pOnly: Integer): string;
begin
  var Page:= TFormCheckPage.Create(pReport, pOnly);
  try
    Result:= Page.Build;
  finally
    Page.Free;
  end;
end;

end.
