unit DRagLint.Console.FormatPage;

/// <summary>The Format method page of the Current file tab: one method before and after formatting, then Apply, then Undo.</summary>
/// <remarks>The work is that of the engine verb <c>format-method</c>: the first run only shows, a second one writes after Apply. No index is
/// needed. Main thread only. Every child has a component name for the GUI tests.</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  DRagLint.Console.Question;

type
  /// <summary>Which method.</summary>
  TDLMethodPlace = record
    /// <summary>The unit.</summary>
    FileName: string;
    /// <summary>1-based line of the file; 0 = none.</summary>
    Line: Integer;
    /// <summary>The method by its name, <c>TClass.Method</c>; it goes before the line, because it stays right when the index is older than
    /// the file; '' = none.</summary>
    QName: string;
  end;

  /// <summary>One answer of <c>format-method --json</c> or <c>undo-change --json</c>.</summary>
  TDLMethodAnswer = record
    /// <summary>change, same, refused, failed or undone; '' when the engine gave no such answer.</summary>
    Outcome: string;
    /// <summary>The reason word of a refusal.</summary>
    Reason: string;
    /// <summary>What the page says.</summary>
    Text: string;
    /// <summary>The method as it was, with CRLF line ends for the box.</summary>
    Before: string;
    /// <summary>The method as it becomes, with CRLF line ends for the box.</summary>
    After: string;
    /// <summary>First line of the method; 0 without one.</summary>
    LineStart: Integer;
    /// <summary>True when the file was written.</summary>
    Applied: Boolean;
  end;

  /// <summary>The page.</summary>
  /// <remarks>Freeing it ends an open question; the engine writes a file in one step, so a write is done or not done.</remarks>
  TDLFormatPage = class(TPanel)
  strict private
    FEngine: string;
    FPlace: TDLMethodPlace;   { of the preview on screen }
    FWritten: TDateTime;      { the unit when the preview was asked for }
    FHasPreview: Boolean;
    FQuestions: TDLQuestionList;
    FPoll: TTimer;
    FMessage: TStaticText;
    FBefore: TMemo;
    FAfter: TMemo;
    FBeforeSide: TPanel;
    FButtons: array[0..2] of TButton;
    FOnPlace: TFunc<TDLMethodPlace>;
    procedure BuildControls;
    function AddBox(const pName, pCaption: string; pAlign: TAlign; out pSide: TPanel): TMemo;
    procedure Say(const pText: string);
    procedure UpdateButtons;
    procedure Ask(const pArgs: string; const pOnAnswer: TProc<TDLMethodAnswer>);
    procedure Poll(pSender: TObject);
    procedure PreviewAs(const pSelector: string; const pOrElse: TProc);
    procedure ShowTexts(const pAnswer: TDLMethodAnswer);
    procedure ShowClick(pSender: TObject);
    procedure ApplyClick(pSender: TObject);
    procedure UndoClick(pSender: TObject);
    procedure SidesResized(pSender: TObject);
  public
    /// <summary>Builds the page.</summary>
    /// <param name="pParent">Where it sits (it also owns the page); it must be in a window.</param>
    constructor CreateIn(pParent: TWinControl);
    /// <summary>Ends an open question.</summary>
    destructor Destroy; override;
    /// <summary>Tells the page which engine to ask.</summary>
    /// <param name="pEngine">Full path of drag-lint.exe; '' = none.</param>
    procedure Configure(const pEngine: string);
    /// <summary>Shows a method before and after formatting. Nothing is written.</summary>
    /// <param name="pPlace">The method.</param>
    procedure Preview(const pPlace: TDLMethodPlace);
    /// <summary>Previews the method the tab stands at.</summary>
    procedure PreviewCurrent;
    /// <summary>Writes the form on screen into the file; does nothing without a preview.</summary>
    procedure Apply;
    /// <summary>Takes back the last change drag-lint wrote to the current unit: a formatted method, or a repair of lint --fix.</summary>
    procedure Undo;
    /// <summary>Names the method the tab stands at.</summary>
    property OnPlace: TFunc<TDLMethodPlace> read FOnPlace write FOnPlace;
  end;

/// <summary>Reads an answer of <c>format-method --json</c> or <c>undo-change --json</c>.</summary>
/// <param name="pExit">The exit code of the engine.</param>
/// <param name="pText">Its output; error lines around the JSON are skipped.</param>
/// <returns>The answer; without JSON the output itself is the text to say.</returns>
function MethodAnswerOf(pExit: Integer; const pText: string): TDLMethodAnswer;

/// <summary>The method name <c>format-method</c> takes for a symbol of the index.</summary>
/// <param name="pSymbol">The full name of the index, <c>Unit.TClass.Method</c>.</param>
/// <param name="pFile">The unit it stands in.</param>
/// <returns>The name without the unit.</returns>
function MethodNameIn(const pSymbol, pFile: string): string;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  DRagLint.UI.Theme,
  DRagLint.Console.Engine,
  DRagLint.Console.Model;

const
  POLL_MS = 100;
  BAR_H = 34;
  BTN_W = 110;
  GAP = 5;
  MESSAGE_H = 40;
  TITLE_H = 20;
  HALF = 2;
  VERB = 'format-method --in ';
  UNDO_VERB = 'undo-change --in ';
  RESULT_CHANGE = 'change';
  RESULT_SAME = 'same';
  RESULT_REFUSED = 'refused';
  RESULT_FAILED = 'failed';
  RESULT_UNDONE = 'undone';
  { reasons that are about the name, not about the method }
  NAME_REASONS: array[0..1] of string = ('ambiguous-qname', 'not-found');
  HOW_TO = 'Give a line inside a method, or choose the method in the list on the left. Then press Format this method.';

type
  TPageButton = (pbShow, pbApply, pbUndo);

const
  BUTTON_NAMES: array[TPageButton] of string = ('btnFormatShow', 'btnFormatApply', 'btnFormatUndo');
  BUTTON_CAPTIONS: array[TPageButton] of string = ('F&ormat this method', 'A&pply', '&Undo');

function MethodNameIn(const pSymbol, pFile: string): string;
begin
  var UnitPart: string := TPath.GetFileNameWithoutExtension(pFile) + '.';
  Result := if pSymbol.StartsWith(UnitPart, True) then pSymbol.Substring(Length(UnitPart)) else pSymbol;
end;

function TextOfAnswer(const pAnswer: TDLMethodAnswer; const pMessage, pBackup: string): string;
begin
  if pAnswer.Outcome = RESULT_REFUSED then
    Exit('Not formatted. ' + pMessage);
  if pAnswer.Outcome = RESULT_SAME then
    Exit(Format('The method at line %d has this form already. There is nothing to change.', [pAnswer.LineStart]));
  if pAnswer.Outcome = RESULT_UNDONE then
    Exit('Taken back. The file is again as it was, copied from ' + pBackup);
  if pAnswer.Outcome <> RESULT_CHANGE then
    Exit('Not done. ' + pMessage);
  Result := if pAnswer.Applied then 'Written. Undo gives the old text back. The old file is kept as ' + pBackup
    else 'Preview, nothing is written yet. Apply changes this method and no other byte of the file.';
end;

function MethodAnswerOf(pExit: Integer; const pText: string): TDLMethodAnswer;
begin
  Result := Default(TDLMethodAnswer);
  var First: Integer := pText.IndexOf('{');
  var Doc: TJSONValue := nil;
  if First >= 0 then
    Doc := TJSONObject.ParseJSONValue(pText.Substring(First, pText.LastIndexOf('}') - First + 1));
  try
    if not (Doc is TJSONObject) then
    begin
      Result.Text := Format('The engine gave no answer (exit %d). %s', [pExit, pText.Trim]);
      Exit;
    end;
    Result.Outcome := Doc.GetValue<string>('result', '');
    Result.Reason := Doc.GetValue<string>('reason', '');
    Result.Before := AdjustLineBreaks(Doc.GetValue<string>('before', ''));
    Result.After := AdjustLineBreaks(Doc.GetValue<string>('after', ''));
    Result.LineStart := Doc.GetValue<Integer>('line_start', 0);
    Result.Applied := Doc.GetValue<Boolean>('applied', False);
    Result.Text := TextOfAnswer(Result, Doc.GetValue<string>('message', ''), Doc.GetValue<string>('backup', ''));
  finally
    Doc.Free;
  end;
end;

{ TDLFormatPage }

constructor TDLFormatPage.CreateIn(pParent: TWinControl);
begin
  inherited Create(pParent);
  Parent := pParent;
  Name := 'pnlFormat';
  BevelOuter := bvNone;
  Caption := '';
  Align := alClient;
  FQuestions := TDLQuestionList.Create(True);
  FPoll := TTimer.Create(Self);
  FPoll.Interval := POLL_MS;
  FPoll.Enabled := False;
  FPoll.OnTimer := Poll;
  BuildControls;
  Say(HOW_TO);
  UpdateButtons;
end;

destructor TDLFormatPage.Destroy;
begin
  FreeAndNil(FQuestions);
  inherited;
end;

function TDLFormatPage.AddBox(const pName, pCaption: string; pAlign: TAlign; out pSide: TPanel): TMemo;
begin
  pSide := TPanel.Create(Self);
  pSide.Name := 'pnl' + pName;
  pSide.Caption := '';
  pSide.BevelOuter := bvNone;
  pSide.Parent := Self;
  pSide.Align := pAlign;
  var Title: TLabel := TLabel.Create(Self);
  Title.AutoSize := False;
  Title.Height := ScaleValue(TITLE_H);
  Title.Caption := pCaption;
  Title.Layout := tlCenter;
  Title.Parent := pSide;
  Title.Align := alTop;
  Result := TMemo.Create(Self);
  Result.Name := 'mem' + pName;
  Result.Parent := pSide;
  Result.Lines.Clear;
  Result.ReadOnly := True;
  Result.WordWrap := False;
  Result.ScrollBars := ssBoth;
  Result.Align := alClient;
  TDLTheme.ApplyCodeFont(Result.Font, Result.CurrentPPI);
end;

procedure TDLFormatPage.BuildControls;
var
  Clicks: array[TPageButton] of TNotifyEvent;
  Side: TPanel;
begin
  Clicks[pbShow] := ShowClick;
  Clicks[pbApply] := ApplyClick;
  Clicks[pbUndo] := UndoClick;
  var Bar: TPanel := TPanel.Create(Self);
  Bar.Name := 'pnlFormatBar';
  Bar.Caption := '';
  Bar.BevelOuter := bvNone;
  Bar.Height := ScaleValue(BAR_H);
  Bar.Parent := Self;
  Bar.Align := alTop;
  for var Index: TPageButton := Low(TPageButton) to High(TPageButton) do
  begin
    var Button: TButton := TButton.Create(Self);
    Button.Name := BUTTON_NAMES[Index];
    Button.Caption := BUTTON_CAPTIONS[Index];
    Button.OnClick := Clicks[Index];
    Button.SetBounds(ScaleValue(GAP + Ord(Index) * (BTN_W + GAP)), ScaleValue(GAP), ScaleValue(BTN_W), Bar.Height - HALF * ScaleValue(GAP));
    Button.Parent := Bar;
    FButtons[Ord(Index)] := Button;
  end;
  FMessage := TStaticText.Create(Self);
  FMessage.Name := 'lblFormat';
  FMessage.AutoSize := False;
  FMessage.ShowAccelChar := False;
  FMessage.Height := ScaleValue(MESSAGE_H);
  FMessage.Top := Bar.Height + 1;
  FMessage.AlignWithMargins := True;
  FMessage.Parent := Self;
  FMessage.Align := alTop;
  FBefore := AddBox('FormatBefore', 'Before', alLeft, FBeforeSide);
  var Split: TSplitter := TSplitter.Create(Self);
  Split.Name := 'splFormat';
  Split.Parent := Self;
  Split.Left := FBeforeSide.Width + 1;
  Split.Align := alLeft;
  FAfter := AddBox('FormatAfter', 'After', alClient, Side);
  OnResize := SidesResized;
end;

procedure TDLFormatPage.SidesResized(pSender: TObject);
begin
  FBeforeSide.Width := ClientWidth div HALF;
end;

procedure TDLFormatPage.Say(const pText: string);
begin
  FMessage.Caption := pText;
end;

procedure TDLFormatPage.UpdateButtons;
begin
  var IsFree: Boolean := (FEngine <> '') and (FQuestions.Count = 0);
  FButtons[Ord(pbShow)].Enabled := IsFree;
  FButtons[Ord(pbApply)].Enabled := IsFree and FHasPreview;
  FButtons[Ord(pbUndo)].Enabled := IsFree;
end;

procedure TDLFormatPage.Configure(const pEngine: string);
begin
  FEngine := pEngine;
  UpdateButtons;
end;

procedure TDLFormatPage.Ask(const pArgs: string; const pOnAnswer: TProc<TDLMethodAnswer>);
begin
  var Notice: string := if FEngine = '' then 'There is no drag-lint.exe beside the console.' else HoldNotice;
  if Notice <> '' then
  begin
    Say(Notice);
    Exit;
  end;
  FQuestions.Add(TDLQuestion.Create(FEngine, pArgs + ' --json',
    procedure(pExit: Integer; pText: string)
    begin
      pOnAnswer(MethodAnswerOf(pExit, pText));
    end));
  FPoll.Enabled := True;
  UpdateButtons;
end;

procedure TDLFormatPage.Poll(pSender: TObject);
begin
  FQuestions.PollAll;
  if FQuestions.Count = 0 then
  begin
    FPoll.Enabled := False;
    UpdateButtons;
  end;
end;

procedure TDLFormatPage.ShowTexts(const pAnswer: TDLMethodAnswer);
begin
  FBefore.Text := pAnswer.Before;
  FAfter.Text := pAnswer.After;
end;

procedure TDLFormatPage.PreviewAs(const pSelector: string; const pOrElse: TProc);
begin
  Ask(VERB + QuoteArg(FPlace.FileName) + pSelector,
    procedure(pAnswer: TDLMethodAnswer)
    begin
      if MatchText(pAnswer.Reason, NAME_REASONS) and Assigned(pOrElse) then
      begin
        pOrElse();
        Exit;
      end;
      FHasPreview := pAnswer.Outcome = RESULT_CHANGE;
      if pAnswer.LineStart > 0 then
        FPlace.Line := pAnswer.LineStart;
      ShowTexts(pAnswer);
      Say(pAnswer.Text);
    end);
end;

procedure TDLFormatPage.Preview(const pPlace: TDLMethodPlace);
begin
  if FQuestions.Count > 0 then
    Exit;
  FPlace := pPlace;
  FHasPreview := False;
  ShowTexts(Default(TDLMethodAnswer));
  UpdateButtons;
  if not TFile.Exists(pPlace.FileName) then
  begin
    Say(if pPlace.FileName = '' then HOW_TO else 'There is no file ' + pPlace.FileName);
    Exit;
  end;
  if (pPlace.Line < 1) and (pPlace.QName = '') then
  begin
    Say(HOW_TO);
    Exit;
  end;
  FWritten := TFile.GetLastWriteTimeUtc(pPlace.FileName);
  Say('Formatting ...');
  var ByLine: string := ' --line ' + pPlace.Line.ToString;
  if pPlace.QName = '' then
  begin
    PreviewAs(ByLine, nil);
    Exit;
  end;
  { a name that stands for several methods, or is only the last part of one: the line chooses }
  var OrElse: TProc := nil;
  if pPlace.Line > 0 then
    OrElse :=
      procedure
      begin
        PreviewAs(ByLine, nil);
      end;
  PreviewAs(' --qname ' + QuoteArg(pPlace.QName), OrElse);
end;

procedure TDLFormatPage.PreviewCurrent;
begin
  if Assigned(FOnPlace) then
    Preview(FOnPlace());
end;

{ The line of the preview says which method: a name can stand for several. The file must be the one that was previewed. }
procedure TDLFormatPage.Apply;
begin
  if not FHasPreview or (FQuestions.Count > 0) then
    Exit;
  FHasPreview := False;
  if not TFile.Exists(FPlace.FileName) or (TFile.GetLastWriteTimeUtc(FPlace.FileName) <> FWritten) then
  begin
    UpdateButtons;
    Say('Not written: the file was changed after the preview. Press Format this method again.');
    Exit;
  end;
  Say('Writing ...');
  Ask(VERB + QuoteArg(FPlace.FileName) + ' --line ' + FPlace.Line.ToString + ' --apply',
    procedure(pAnswer: TDLMethodAnswer)
    begin
      if pAnswer.Outcome = RESULT_CHANGE then
        ShowTexts(pAnswer);
      Say(pAnswer.Text);
    end);
end;

procedure TDLFormatPage.Undo;
begin
  if (FQuestions.Count > 0) or not Assigned(FOnPlace) then
    Exit;
  var FileName: string := FOnPlace().FileName;
  if not TFile.Exists(FileName) then
  begin
    Say('Choose the unit first.');
    Exit;
  end;
  FHasPreview := False;
  Say('Taking back ...');
  Ask(UNDO_VERB + QuoteArg(FileName),
    procedure(pAnswer: TDLMethodAnswer)
    begin
      if pAnswer.Outcome <> RESULT_FAILED then
        ShowTexts(pAnswer);
      Say(pAnswer.Text);
    end);
end;

procedure TDLFormatPage.ShowClick(pSender: TObject);
begin
  PreviewCurrent;
end;

procedure TDLFormatPage.ApplyClick(pSender: TObject);
begin
  Apply;
end;

procedure TDLFormatPage.UndoClick(pSender: TObject);
begin
  Undo;
end;

end.
